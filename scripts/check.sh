#!/usr/bin/env bash
# Repository checks: formatting, lint, place build and rule tests. Used locally and in CI.
set -euo pipefail
cd "$(dirname -- "${BASH_SOURCE[0]}")/.."

for tool in stylua selene rojo luau python3; do
	command -v "$tool" >/dev/null || { echo "Missing tool: $tool (see README.md)" >&2; exit 1; }
done

# Generated mesh/texture payloads are data, not hand-written code.
mapfile -t sources < <(
	find src tests/studio -type f -name '*.luau' \
		! -path 'src/server/world/meshes/*' ! -path 'src/server/world/textures/*' \
		! -path 'src/server/world/EditableMeshFallback.luau' | sort
)

echo "== StyLua"; stylua --check "${sources[@]}"
echo "== Selene"; selene "${sources[@]}"

echo "== Rojo build"
mkdir -p build
rojo build default.project.json --output build/samara-rp.rbxlx
rojo build handbuilt-test.project.json --output build/handbuilt-test.rbxlx

echo "== Rule tests"
for spec in tests/cli/*.luau; do
	luau "$spec" || { echo "FAILED: $spec" >&2; exit 1; }
done
python3 tests/cli/check_news_payroll.py "$(command -v luau)"
python3 tests/cli/check_localization.py
python3 tests/cli/check_driving_touch_targets.py

echo "All checks passed."
