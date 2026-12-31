#!/usr/bin/env python3
"""Check that the refactor retains the three original cel-band parameter sets."""
from pathlib import Path
import re
ROOT = Path(__file__).resolve().parents[1]
# Profiles from the pre-refactor 8e63254, in old smoothstep and mix order.
EXPECTED = {
    "luna/cel.gdshader": (-.22,-.01,.48,.67,.64,.55,.72,.019,.006,.020,1.03,1.025,1.04,.008,.006,.01),
    "fox/paint.gdshader": (-.26,-.04,.50,.70,.71,.61,.76,.016,.006,.02,1.03,1.025,1.04,.008,.006,.01),
    "tools3d/tool_paint.gdshader": (-.22,-.01,.48,.67,.69,.60,.77,.012,.006,.02,1.05,1.04,1.06,.008,.003,.008),
}
for path, expected in EXPECTED.items():
    text = (ROOT/path).read_text()
    call = re.search(r"luna_toon_ramp\((\w+),d,(.*?)\);",text,re.S)
    assert call, path
    numbers = tuple(float(n) for n in re.findall(r"[-+]?(?:\d*\.\d+|\d+\.?)(?!\w)", re.sub(r"vec[23]", "",call[2])))
    assert numbers == expected, (path,numbers,expected)
    print(path, "unchanged cel palette and thresholds")
core = re.sub(r"\s+", "", (ROOT/"rendering/toon_style_3d.gdshaderinc").read_text())
for formula in (
    "return dot(normal_world_unit,normalize(vec3(-.52,.78,.43)));",
    "float half_light=smoothstep(shadow_band.x,shadow_band.y,d);",
    "float sunlight=smoothstep(sun_band.x,sun_band.y,d);",
    "vec3 shaded=mix(paint*shadow_mul+shadow_add,paint,half_light);",
    "return mix(shaded,paint*sun_mul+sun_add,sunlight);",
    "return .5 * viewport_height * abs(projection_y);",
):
    assert re.sub(r"\s+","",formula) in core, formula
print("PASS source-level cel formulas, palette parameters, key light and pixel conversion; not a GPU draw")
