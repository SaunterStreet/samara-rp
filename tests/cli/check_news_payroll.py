"""Run the real city-news payroll and Studio spec with local module bindings."""
import json
from pathlib import Path
import re
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[2]
GAME = ROOT / "src/server/game"


def literal(value):
    if isinstance(value, list):
        return "{" + ",".join(literal(v) for v in value) + "}"
    if isinstance(value, dict):
        return "{" + ",".join(f"[{literal(k)}]={literal(v)}" for k, v in value.items()) + "}"
    return json.dumps(value, ensure_ascii=False)


def bindings(source):
    source = re.sub(r"local L10n = require\(.*?\n\)", "local L10n = {source=function(key) return key end}", source, flags=re.S)
    return re.sub(r"require\((?:script.Parent|root.game)\.(\w+)\)", r"modules.\1", source)


modules = {"NewsRules": (GAME / "NewsRules.luau").read_text()}
config = (GAME / "EconomyConfig.luau").read_text()
blob = re.search(r'game:GetService\("HttpService"\):JSONDecode\(\[==\[(.*?)\]==\]\)', config, re.S)
assert blob
# Only the JSON decoder and the reference to a live route are engine-specific.
config = config[:blob.start()] + literal(json.loads(blob[1])) + config[blob.end():]
config = re.sub(r"local registry = .*?\nlocal function freeze", "local function freeze", config, flags=re.S)
modules["EconomyConfig"] = config
modules["CareerRules"] = (GAME / "CareerRules.luau").read_text()
modules["spec"] = (ROOT / "tests/studio/CityNewsPayroll.luau").read_text()
bundle = ["local modules = {}"]
for name, raw in modules.items():
    source = bindings(raw)
    assert "require(" not in source and "game:GetService" not in source, name
    bundle.append(f"modules.{name} = (function()\n{source}\nend)()")
bundle.append("print(modules.spec(nil))")
out = ROOT / "build/news-payroll-unit.luau"
out.parent.mkdir(exist_ok=True)
out.write_text("\n".join(bundle))
subprocess.run([sys.argv[1], str(out)], check=True)
