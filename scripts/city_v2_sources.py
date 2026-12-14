"""Stable hash of the offline inputs, shared by the baker and stdlib scanner."""
import hashlib
from pathlib import Path

ROOT=Path(__file__).resolve().parents[1]
INPUTS=(
 'scripts/build_city_v2.py','scripts/city_v2_geometry.py','scripts/city_v2_paint.py',
 'tests/studio/city-v2/OfflineBaker.luau','assets/city-v2/road-wear.png',
 'assets/city-v2/surface-assets.json','assets/city-v2/asphalt-material.rbxm',
 'assets/city-v2/paving-material.rbxm',
)


def generator_hash():
 digest=hashlib.sha256()
 for relative in INPUTS:
  digest.update(relative.encode());digest.update(b'\0');digest.update((ROOT/relative).read_bytes())
 return digest.hexdigest()
