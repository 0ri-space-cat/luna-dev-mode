"""Reassemble archived ZIPs from Git without downloading files one by one."""
from pathlib import Path
from argparse import ArgumentParser
import hashlib
import json
from zipfile import ZipFile

here = Path(__file__).resolve().parent
index = json.loads((here / "manifest.json").read_text())
parser = ArgumentParser(description=__doc__)
parser.add_argument("name", choices=[*index, "all"])
parser.add_argument("--out", type=Path, default=Path("luna-recovered-sources"))
args = parser.parse_args()
args.out.mkdir(parents=True, exist_ok=True)
for name in (index if args.name == "all" else [args.name]):
    row = index[name]
    data = b"".join((here / part).read_bytes() for part in row["parts"])
    assert len(data) == row["bytes"] and hashlib.sha256(data).hexdigest() == row["sha256"], name
    target = args.out / name
    target.write_bytes(data)
    with ZipFile(target) as verified:
        assert verified.testzip() is None, name
    print(target)
