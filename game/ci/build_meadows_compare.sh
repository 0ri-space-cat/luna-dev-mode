#!/usr/bin/env bash
# Build a separate, locally signed test app. No changes to the source project.
set -euo pipefail
out="${1:?absolute output .app path required}"
[[ "$out" == /*.app && ! -e "$out" ]]
godot="${GODOT:-godot}"
project="$(cd "$(dirname "$0")/.." && pwd)"
stage="$(mktemp -d)"
trap 'rm -rf "$stage"' EXIT
rsync -a --exclude=.godot --exclude=export_presets.cfg "$project/" "$stage/"
cp "$project/ci/meadows_render_compare.gd" "$stage/compare.gd"
python3 - "$stage" <<'PY'
import pathlib,sys,os
root=pathlib.Path(sys.argv[1])
p=root/'project.godot'
s=p.read_text().replace('LUNA: DEV MODE','Meadows Compare').replace('res://scenes/skeleton/adventure.tscn','res://scenes/meadows/interface_demo.tscn')
assert 'run/main_scene="res://scenes/meadows/interface_demo.tscn"' in s
p.write_text(s.replace('[rendering]', '[rendering]\ntextures/vram_compression/import_etc2_astc=true'))
p=root/'scenes/meadows/interface_demo.tscn'
s=p.read_text().replace('load_steps=3','load_steps=4').replace('[node name="MeadowsInterfaceDemo"', '[ext_resource type="Script" path="res://compare.gd" id="3"]\n\n[node name="MeadowsInterfaceDemo"')
p.write_text(s+'\n[node name="RenderCompare" type="CanvasLayer" parent="."]\nscript = ExtResource("3")\n')
preset=(root/'ci/macos_alpha.cfg').read_text().replace('com.orispace.luna.adventure.alpha','com.orispace.luna.meadows.compare').replace('data/*.json,data/**/*.json','*.json')
if os.getenv('MACOS_TEMPLATE'):
    preset+='\ncustom_template/release="'+os.environ['MACOS_TEMPLATE']+'"\n'
(root/'export_presets.cfg').write_text(preset)
PY
"$godot" --headless --log-file "$stage/import.log" --path "$stage" --editor --import --quit
"$godot" --headless --log-file "$stage/test.log" --path "$stage" --fixed-fps 60 --quit-after 600 -s res://ci/test_meadows_compare.gd
grep -q 'MEADOWS COMPARE OK' "$stage/test.log"
"$godot" --headless --log-file "$stage/export.log" --path "$stage" --export-release "macOS Alpha" "$out"
codesign --verify --deep --strict "$out"
