#!/usr/bin/env bash
# Lokaler Check: Import + Rauchtest (+ GUT, sobald installiert).
# Nutzung: GODOT=/pfad/zu/godot tools/check.sh
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"

echo "== Import =="
"$GODOT" --headless --path . --import

echo "== Rauchtest =="
"$GODOT" --headless --path . -s res://tests/smoke/smoke_main_scene.gd

if [ -f addons/gut/gut_cmdln.gd ]; then
  echo "== GUT-Tests =="
  "$GODOT" --headless --path . -s res://addons/gut/gut_cmdln.gd -gdir=res://tests/unit -ginclude_subdirs -gexit
else
  echo "== GUT nicht installiert, übersprungen (siehe docs/ROADMAP.md, AP 1.1) =="
fi
