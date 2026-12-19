#!/usr/bin/env bash
# Export Adventure by default; opt into the Meadows title and its own alpha profile.
set -euo pipefail
mode="${2:-adventure}"
if [[ "$#" -lt 1 || "$#" -gt 2 || "$1" != /*.zip || ( "$mode" != adventure && "$mode" != meadows ) ]]; then
  echo "Usage: bash ci/build_macos_alpha.sh /absolute/path/to/LUNA-Alpha.zip [meadows]" >&2
  exit 2
fi
output="$1"
project="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
stage="$(mktemp -d)"
trap 'rm -rf "$stage"' EXIT
rsync -a --exclude=.godot --exclude=export_presets.cfg "$project/" "$stage/"
cp "$project/ci/macos_alpha.cfg" "$stage/export_presets.cfg"
python3 - "$stage/project.godot" "$mode" <<'PY'
import sys
from pathlib import Path

project = Path(sys.argv[1])
source = project.read_text()
marker = 'config/name="LUNA: DEV MODE"'
assert source.count(marker) == 1
if sys.argv[2] == "meadows":
    source = source.replace("res://scenes/skeleton/adventure.tscn", "res://scenes/meadows/alpha_title.tscn", 1)
    preset = project.with_name("export_presets.cfg")
    preset.write_text(preset.read_text().replace("luna.adventure.alpha","luna.meadows.alpha").replace("data/*.json,data/**/*.json", "*.json"))
name = "LUNA Meadows Alpha" if sys.argv[2] == "meadows" else "LUNA Adventure Alpha"
project.write_text(source.replace(marker, '\n'.join((
    f'config/name="{name}"',
    'config/use_custom_user_dir=true',
    f'config/custom_user_dir_name="{name}"',
    'config/version="0.1.0-alpha"',
))).replace('[rendering]\n', '[rendering]\n\ntextures/vram_compression/import_etc2_astc=true\n'))
PY
mkdir -p "$(dirname "$output")"
godot --headless --editor --path "$stage" --import --quit
godot --headless --path "$stage" --export-release "macOS Alpha" "$output"
