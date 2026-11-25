#!/usr/bin/env bash
# Run the cloud saves smoke test. Usage: smoke/run-cloud.sh
# Needs CB_GAME_ID and CB_SESSION (see CloudSmoke.gd), as env vars or in smoke/.env.
# Requires a Godot 4 binary on PATH as `godot4` or `godot`, or set GODOT=/path/to/godot
set -euo pipefail
cd "$(dirname "$0")"
GODOT="${GODOT:-$(command -v godot4 || command -v godot || true)}"
[ -n "$GODOT" ] || { echo "Godot 4 binary not found; set GODOT=/path/to/godot" >&2; exit 2; }

rm -rf addons
mkdir -p addons
cp -r ../addons/cheddaboards addons/cheddaboards

"$GODOT" --headless --path . --import >/dev/null 2>&1 || true

"$GODOT" --headless --path . cloud.tscn
