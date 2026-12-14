#!/usr/bin/env python3
"""Extract/check runtime display strings using a Luau lexical scanner.

The default check reads sources without changing them. Cyrillic syntax/validation patterns,
private moderation keys and machine JSON are explicitly exempt from translation.
"""
import argparse, csv, hashlib, json, re, shutil, subprocess, sys
from pathlib import Path
ROOT=Path(__file__).resolve().parents[2]
CYR=re.compile('[А-Яа-яЁё]')
L10N='local L10n = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("localization"):WaitForChild("Text"))'
EXEMPT_JSON={'src/server/game/EconomyConfig.luau','src/shared/world/RoadData.luau',
             'src/shared/world/LandmarkLayout.luau','src/shared/world/ProductionLayout.luau',
             'src/server/world/ResidentialLandscapeLayout.luau'}


def literals(source):
    i=0
    while i<len(source):
        if source.startswith('--',i):
            m=re.match(r'--\[(=*)\[',source[i:])
            if m:
                end=source.find(']'+m[1]+']',i+len(m[0]));i=len(source)if end<0 else end+len(m[1])+2
            else:
                end=source.find('\n',i);i=len(source)if end<0 else end+1
        elif source[i]in'"\'`':
            start=i;quote=source[i];i+=1
            while i<len(source):
                if source[i]=='\\':i+=2
                elif source[i]==quote:i+=1;break
                else:i+=1
            yield start,i,source[start:i],quote
        elif source[i]=='[' and (m:=re.match(r'\[(=*)\[',source[i:])):
            start=i;end=source.find(']'+m[1]+']',i+len(m[0]));i=len(source)if end<0 else end+len(m[1])+2
            yield start,i,source[start:i],'long'
        else:i+=1


def decode(raw,kind):
    if kind=='long':
        m=re.match(r'\[(=*)\[',raw);v=raw[len(m[0]):-len(m[1])-2];return v[1:]if v.startswith('\n')else v
    assert kind!='`','Cyrillic interpolation needs explicit named format parameters'
    text=raw[1:-1]
    def escape(m):
        ch=m[1]
        known={'n':'\n','r':'\r','t':'\t','a':'\a','b':'\b','f':'\f','v':'\v','\\':'\\','"':'"',"'":"'",'\n':'\n'}
        if ch in known:return known[ch]
        if ch.isdigit():return chr(int(ch))
        if ch.startswith('x'):return chr(int(ch[1:],16))
        if ch.startswith('u{'):return chr(int(ch[2:-1],16))
        raise ValueError('Unsupported escape '+repr(ch))
    return re.sub(r'\\(\d{1,3}|x[0-9a-fA-F]{2}|u\{[0-9a-fA-F]+\}|.)',escape,text,flags=re.S)


def exemption(path,source,start,raw,kind):
    if not CYR.search(raw):return 'not Cyrillic'
    if path=='src/shared/civic/DocumentConstants.luau'and decode(raw,kind)=='СР63':return 'persisted fictional document identifier; language invariant'
    if path=='src/shared/vehicle/CarFinish.luau' and decode(raw,kind) in {
        'А 007 МР','В 063 ОТ','К 777 СА','М 555 ВО','С %03d РА  |  63',
    }:return 'fictional vehicle registration; identical plate on both clients'
    if kind=='long':
        try:machine=json.loads(decode(raw,kind))
        except ValueError:machine=None
        if isinstance(machine,(dict,list))and path in EXEMPT_JSON:return 'technical JSON / native geographic or layout names; not a display template' 
    value=decode(raw,kind)
    if re.search(r'(?:А-Я|а-я)',value):
        return 'Unicode validation/alphabet literal'
    line=source[source.rfind('\n',0,start)+1:source.find('\n',start)if'\n'in source[start:]else len(source)]
    if path=='src/server/game/CivicService.luau'and re.search(r'\[\s*'+re.escape(raw)+r'\s*\]\s*=\s*true',line):
        return 'private moderation comparison key'
    if path=='src/shared/vehicle/SurfaceZone.luau'and re.search(r'\[\s*'+re.escape(raw)+r'\s*\]\s*=\s*true',line):
        return 'map part name lookup key; never displayed'
    return None


def snapshot():
    rows=[];exceptions=[]
    for f in sorted((ROOT/'src').rglob('*.luau')):
        path=f.relative_to(ROOT).as_posix()
        if path.startswith('src/shared/localization/CatalogData/') or path in {'src/shared/localization/Sources.luau', 'src/shared/localization/English.luau'} or '/meshes/' in path or '/textures/' in path:continue
        source=f.read_text()
        for a,z,raw,k in literals(source):
            if not CYR.search(raw):continue
            reason=exemption(path,source,a,raw,k)
            row={'file':path,'line':source.count('\n',0,a)+1,'raw':raw}
            if reason:exceptions.append({**row,'reason':reason});continue
            rows.append({**row,'start':a,'end':z,'source':decode(raw,k)})
    return rows,exceptions


def quote(text):return json.dumps(text,ensure_ascii=False)


def validate_entries(entries):
    """Named parameters may move; positional printf arguments must keep their order and format."""
    from collections import Counter
    keys = set()
    for row in entries:
        key, ru, en = row["key"], row["source"], row.get("en")
        if key in keys or not isinstance(en, str) or not en.strip() or not ru.strip():
            raise ValueError(f"{key}: duplicate key or missing translation")
        keys.add(key)
        named = r"\{[A-Za-z_]\w*\}"
        printf = r"%%|%[-+#0]*\d*(?:\.\d+)?[cdiouxXeEfgGqs]"
        if Counter(re.findall(named, ru)) != Counter(re.findall(named, en)):
            raise ValueError(f"{key}: named arguments differ: {ru!r} -> {en!r}")
        if re.findall(printf, ru) != re.findall(printf, en):
            raise ValueError(f"{key}: printf arguments differ: {ru!r} -> {en!r}")
        if CYR.search(en):
            raise ValueError(f"{key}: untranslated Cyrillic in English: {en!r}")


def module_chunks(entries, column):
    # Studio limits assignment to a ModuleScript's Source to 200,000 UTF-8 bytes.
    chunks, current, size = [], [], 0
    for row in entries:
        item = f"\t[{quote(row['key'])}] = {quote(row[column])},\n"
        length = len(item.encode("utf-8"))
        if current and size + length > 150000:
            chunks.append("".join(current))
            current, size = [], 0
        current.append(item)
        size += length
    chunks.append("".join(current))
    return chunks


def module_paths(module, count):
    folder = ROOT / "src/shared/localization"
    return [folder / f"{module}.luau", *(
        folder / "CatalogData" / f"{module}{i}.luau" for i in range(2, count + 1)
    )]


def export_catalog(data):
    entries = data["entries"]
    validate_entries(entries)
    for module, column in (("Sources", "source"), ("English", "en")):
        chunks = module_chunks(entries, column)
        paths = module_paths(module, len(chunks))
        formatter = shutil.which("stylua") or ROOT / ".tools/bin/stylua"
        header = "--!strict\n-- Generated from scripts/localization/catalog.json.\n"
        for index, (path, chunk) in enumerate(zip(paths, chunks)):
            body = "return table.freeze({\n" + chunk + "})\n"
            if index == 0 and len(paths) > 1:
                body = "local values: { [string]: string } = {\n" + chunk + "}\n"
                for part in paths[1:]:
                    body += (f"local {part.stem} = if script then require(script.Parent.CatalogData.{part.stem}) else require(\"./CatalogData/{part.stem}\")\n"
                             f"for key, value in {part.stem} do\n"
                             "\tvalues[key] = value\nend\n")
                body += "return table.freeze(values)\n"
            path.parent.mkdir(exist_ok=True)
            path.write_text(header + body)
            if Path(formatter).is_file():
                subprocess.run([str(formatter), str(path)], check=True, cwd=ROOT)
            assert path.stat().st_size < 200000, f"Studio source limit exceeded: {path}"
    with (ROOT / "scripts/localization/GameText.csv").open("w", newline="") as file:
        # Sentence fragments may end in a meaningful space. Quoting preserves
        # that space even in editors that trim line endings.
        writer = csv.writer(file, lineterminator="\n", quoting=csv.QUOTE_ALL)
        writer.writerow(["Key", "Source", "Context", "Example", "ru", "en"])
        for row in entries:
            writer.writerow([row["key"], row["source"], "HUD" if row["key"].startswith("Hud.") else "", "; ".join(row["contexts"]), row["source"], row["en"]])


def migrate():
    """Replace literals after their bilingual entries have been supplied."""
    rows, exceptions = snapshot()
    if not rows:
        print("No new Russian display literals.")
        return
    path = ROOT / "scripts/localization/catalog.json"
    metadata = json.loads(path.read_text())
    validate_entries(metadata["entries"])
    by_source = {r["source"]: r for r in metadata["entries"]}
    by_file = {}
    missing = set()
    for row in rows:
        entry = by_source.get(row["source"])
        if entry is None:
            missing.add(row["source"])
            continue
        ref = f"{row['file']}:{row['line']}"
        if ref not in entry["contexts"]:
            entry["contexts"].append(ref)
        by_file.setdefault(row["file"], []).append((row, entry["key"]))
    if missing:
        for value in sorted(missing):
            key = "Text." + hashlib.sha256(value.encode()).hexdigest()[:12]
            print(f"Add an English entry in catalog.json before migrating: {key} = {value!r}")
        raise SystemExit(1)
    # Validate the complete set before touching either the source files or the catalog.
    updates = {}
    for file, edits in by_file.items():
        target = ROOT / file
        original = target.read_text()
        method = "source" if file.startswith("src/server/") else "text"
        for row, key in reversed(edits):
            replacement = f"L10n.{method}({quote(key)})"
            original = original[:row["start"]] + replacement + original[row["end"]:]
        if "local L10n" not in original:
            original = original.replace("--!strict\n", "--!strict\n\n" + L10N + "\n", 1)
        updates[target] = original
    for target, source in updates.items():
        target.write_text(source)
    metadata["files"] = sorted(set(metadata["files"]) | set(by_file))
    metadata["occurrences"] += len(rows)
    metadata["exemptions"] = exceptions
    path.write_text(json.dumps(metadata, ensure_ascii=False, indent=2) + "\n")
    export_catalog(metadata)
    print(f"Migrated {len(rows)} occurrences in {len(updates)} files.")


def check():
    rows, exceptions = snapshot()
    if rows:
        for row in rows:
            print("UNLOCALIZED", row["file"], row["line"], row["source"][:100])
        raise SystemExit(1)
    entries = json.loads((ROOT / "scripts/localization/catalog.json").read_text())["entries"]
    validate_entries(entries)
    keys = {row["key"] for row in entries}
    for module, column in (("Sources", "source"), ("English", "en")):
        paths = module_paths(module, len(module_chunks(entries, column)))
        root = paths[0].read_text()
        assert re.findall(r"require\(script\.Parent\.CatalogData\.(\w+)\)", root) == [p.stem for p in paths[1:]]
        assert all(p.stat().st_size < 200000 for p in paths), "Studio module source limit"
        tokens = [token for p in paths for token in literals(p.read_text().split("local " + module + "2 =", 1)[0])]
        values = [decode(raw, kind) for _, _, raw, kind in tokens]
        assert len(values) == len(keys) * 2 and dict(zip(values[::2], values[1::2])) == {
            r["key"]: r[column] for r in entries
        }, f"Stale generated {module}. Run catalog.py --export."
    with (ROOT / "scripts/localization/GameText.csv").open(newline="") as file:
        actual = [(r["Key"], r["Source"], r["ru"], r["en"]) for r in csv.DictReader(file)]
    assert actual == [(r["key"], r["source"], r["source"], r["en"]) for r in entries], "Stale CSV"
    known_sources = {r["source"] for r in entries}
    def check_data(value, path):
        if isinstance(value, dict):
            for child in value.values():
                check_data(child, path)
        elif isinstance(value, list):
            for child in value:
                check_data(child, path)
        elif isinstance(value, str) and CYR.search(value):
            assert value in known_sources, f"Missing geographic or layout label in {path}: {value}"
    # Rojo embeds editable room signage from this model, outside the Luau scanner.
    import xml.etree.ElementTree as ET
    template = ROOT / "assets/interiors/templates.rbxmx"
    for prop in ET.parse(template).iter("string"):
        if prop.get("name") in ("Text", "PlaceholderText", "ActionText", "ObjectText") and prop.text:
            check_data(prop.text, template)
    for path in EXEMPT_JSON:
        for _, _, raw, kind in literals((ROOT / path).read_text()):
            if kind == "long" and CYR.search(raw):
                check_data(json.loads(decode(raw, kind)), path)
    for file in (ROOT / "src").rglob("*.luau"):
        if file.parent.name == "CatalogData" or file.name in ("Sources.luau", "English.luau"):
            continue
        source = file.read_text()
        if "/server/" in file.as_posix():
            assert "L10n.text(" not in source, f"Server chose presentation locale: {file}"
        refs = set(re.findall(r'"((?:Text\.[a-f0-9]{12}|Hud\.[A-Za-z0-9_]+))"', source))
        assert not refs - keys, f"{file}: missing {refs - keys}"
    print(f"PASS localization: {len(keys)} Russian and English entries, matching placeholders, "
          f"runtime and CSV exports, {len(exceptions)} syntax, data or private literals checked")

if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('--migrate',action='store_true');p.add_argument('--scan',action='store_true');p.add_argument('--export',action='store_true');args=p.parse_args()
    if args.scan:
        (ROOT/".research/art-v3").mkdir(parents=True, exist_ok=True)
        rows,exceptions=snapshot();(ROOT/'.research/art-v3/localization-scan.json').write_text(json.dumps({'rows':rows,'exceptions':exceptions},ensure_ascii=False,indent=2))
        from collections import Counter
        print(Counter(r['file']for r in rows));print('EXEMPT',[(r['file'],r['line'],r['raw'][:80],r['reason'])for r in exceptions])
    elif args.export:export_catalog(json.loads((ROOT/'scripts/localization/catalog.json').read_text()))
    elif args.migrate:migrate()
    else:check()
