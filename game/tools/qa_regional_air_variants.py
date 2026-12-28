#!/usr/bin/env python3
"""Build two derived F6 load fixtures, without copying the whole base catalog in Git."""
import json
from pathlib import Path

FIXTURES = Path(__file__).resolve().parents[1] / "tests" / "fixtures"
BASE = FIXTURES / "meadow_regional_population_catalog.json"

for mode in ("breath", "static"):
    catalog = json.loads(BASE.read_text(encoding="utf-8"))
    region = next(row for row in catalog["locations"] if row["id"] == "QA_POP_04")
    source = next(row for row in region["entities"] if row["id"] == "LEVEL_SCALE_4_ITEM_8")
    source.clear()
    source.update(id="LEVEL_SCALE_4_ITEM_8", form="emot", point=[7035, -380],
                  daily_schedule=[{"at": 0, "action": "REST", "path": [[7035, -380, 0]]}])
    field = {"id": "QA_REGIONAL_BREATH_PROBE", "bounds": [7055, -415, 180, 60],
             "bottom": 0, "top": 100, "force": [380, 0, 0]}
    if mode == "breath":
        field["breath"] = {"entity": source["id"], "period_minutes": 4}
    region["spatial"]["air_fields"] = [field]
    output = FIXTURES / f"meadow_regional_air_{mode}_generated.json"
    output.write_text(json.dumps(catalog, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(output.name)
