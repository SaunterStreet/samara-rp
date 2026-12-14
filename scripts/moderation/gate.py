"""Offline import gate. Approvals belong to image bytes, never a package filename."""
import argparse
import json
import os
import tempfile
import shutil
from pathlib import Path

from inventory import IMAGE, MANIFEST, ROOT, digest, roots, scan
from roblox_media import key, read_refs, script_refs

MAP_FIELDS = {"colorMap", "normalMap", "roughnessMap", "metalnessMap", "emissiveMask"}
UNSUPPORTED = {".zip", ".rar", ".7z", ".gltf", ".obj", ".mtl", ".dae", ".rbxl", ".rbxlx", ".usdz", ".3ds", ".psd", ".ico", ".hdr", ".jfif", ".jxl", ".apng", ".psb", ".texture", ".svgz", ".avifseq"}


def approve_bytes(data, location, images):
    if images.get(digest(data), {}).get("status") != "проверено":
        raise ValueError(f"{location} — нет визуального допуска SHA-256")


def verify(paths, strict_package=True):
    manifest = json.loads(MANIFEST.read_text())["images"]
    remote = json.loads((MANIFEST.parent / "remote.json").read_text())
    errors = []
    result = scan(paths)
    for entry in result["entries"]:
        if manifest.get(entry["sha"], {}).get("status") != "проверено":
            errors.append(entry["path"] + " — нет визуального допуска SHA-256 " + entry["sha"])
    errors.extend(f"{r[0]} — недоступен ресурс {r[1]}" for r in result["issues"])
    for root in paths:
        if not root.exists():
            errors.append(f"{root} — путь не существует")
        for p in root.rglob("*") if root.is_dir() else [root]:
            if not p.is_file():
                continue
            try:
                ext = p.suffix.lower()
                if ext in {".rbxm", ".rbxmx", ".luau", ".lua"}:
                    refs = script_refs(p.read_text()) if ext in {".luau", ".lua"} else read_refs(p)
                    for uri in refs:
                        rec = remote.get(key(uri), {})
                        if rec.get("status") != "проверено" or manifest.get(rec.get("sha"), {}).get("status") != "проверено":
                            errors.append(f"{p} — неподтверждённое изображение {uri}")
                elif p.name.endswith(".roblox-materials.json"):
                    for part, spec in json.loads(p.read_text()).items():
                        for field in MAP_FIELDS.intersection(spec):
                            name = spec[field]
                            if not isinstance(name, str) or Path(name).name != name:
                                raise ValueError(f"{part}/{field} — требуется имя файла в комплекте")
                            approve_bytes((p.parent/name).read_bytes(), f"{p}/{part}/{field}", manifest)
                elif (strict_package or 'import_ready' in p.parts or 'import-package' in p.parts) and ext in UNSUPPORTED | {'.blend'}:
                    errors.append(f"{p} — формат не имеет проверяемой схемы импорта")
                elif ext not in IMAGE | {'.fbx', '.glb'}:
                    with p.open('rb') as stream:
                        header = stream.read(128)
                    if header.startswith((b'\x89PNG', b'\xff\xd8\xff', b'GIF8', b'glTF', b'Kaydara FBX', b'<roblox!', b'DDS ')) or header[8:12] == b'WEBP' or b'<svg' in header:
                        errors.append(f"{p} — содержимое медиа не соответствует расширению")
            except (KeyError, OSError, ValueError, TypeError, RuntimeError) as exc:
                errors.append(f"{p} — {exc}")
    if errors:
        raise ValueError("Поставка заблокирована (" + str(len(errors)) + ")\n" + "\n".join(errors[:30]))
    return len(result["entries"])


def check_paths(paths):
    return verify([Path(p).resolve() for p in paths])


def staging(destination):
    folder = ROOT / "build/moderation-staging"
    folder.mkdir(parents=True, exist_ok=True)
    return Path(tempfile.mkdtemp(prefix=destination.name + "-", dir=folder))


def promote(stage, destination, retired=()):
    retired = set(retired)
    if any(Path(name).name != name for name in retired):
        raise ValueError("Имя архивируемого файла должно быть локальным")
    check_paths([stage])
    if destination.exists():
        # Some legacy deliveries retain optional files from the previous build.
        # Verify that exact merged tree before publishing a single file.
        with tempfile.TemporaryDirectory(prefix="merged-", dir=stage.parent) as folder:
            combined = Path(folder)
            for source in (stage, destination):
                for file in source.rglob("*"):
                    if not file.is_file():
                        continue
                    relative = file.relative_to(source)
                    if source == destination and str(relative) in retired:
                        continue
                    target = combined / relative
                    if target.exists():
                        continue
                    target.parent.mkdir(parents=True, exist_ok=True)
                    try:
                        os.link(file, target)
                    except OSError:
                        shutil.copyfile(file, target)
            check_paths([combined])
    if retired:
        archive_root = ROOT / "assets/sources/_pipeline/_archive"
        archive_root.mkdir(parents=True, exist_ok=True)
        archive = Path(tempfile.mkdtemp(prefix=destination.name + "-", dir=archive_root))
        for name in sorted(retired):
            old = destination / name
            if old.is_file() and not (stage / name).exists():
                shutil.move(old, archive / name)
    shutil.copytree(stage, destination, dirs_exist_ok=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("package", nargs="*", type=Path)
    args = parser.parse_args()
    try:
        count = check_paths(args.package) if args.package else verify([p for p in roots() if p.exists()] + [ROOT / "src"], False)
    except ValueError as exc:
        parser.exit(1, str(exc) + "\n")
    print(f"Модерация пройдена. Проверено {count} файлов изображений и связей FBX/GLB.")
