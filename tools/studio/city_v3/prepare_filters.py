"""Reuse the moderation audit for palette instances cloned by the district installer."""
import json
from pathlib import Path
import re
root = Path(__file__).resolve().parents[3]
cleanup = (root / 'tools/studio/moderation_cleanup.luau').read_text()
parts = json.loads(re.search(r'\[==\[(\{.*?\})\]==\]', cleanup).group(1))
remote = json.loads((root / 'assets/moderation/remote.json').read_text())
target = root / 'build/city_v3/public'
target.mkdir(parents=True,exist_ok=True)
(target / 'filters.json').write_text(json.dumps({
    'parts': {name:dict.fromkeys(names,True) for name,names in parts.items()},
    'ids': {i:True for i,value in remote.items() if value['status']!='проверено'}
},ensure_ascii=False))
