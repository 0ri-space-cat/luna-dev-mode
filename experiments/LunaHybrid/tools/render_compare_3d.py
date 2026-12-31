#!/usr/bin/env python3
"""Compare real gameplay captures across Godot renderers; never change project settings."""
import argparse
import json
import os
from pathlib import Path
import subprocess
import sys
import time

ROOT = Path(__file__).resolve().parents[1]
RENDERERS = ("gl_compatibility", "mobile", "forward_plus")
FRAMES = ("01-gameplay-wand", "02-close-wand", "03-water-front", "04-water-side",
          "05-gameplay-prism", "06-close-prism")

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", default="godot", help="Path to Godot 4.8")
    parser.add_argument("--out", required=True, type=Path)
    parser.add_argument("--renderers", nargs="+", choices=RENDERERS, default=list(RENDERERS))
    parser.add_argument("--logic-only", action="store_true", help="Headless interaction check; explicitly not a comparison of rendered frames")
    parser.add_argument("--matched", action="store_true", help="Lock capture steps to 30 FPS and omit the performance benchmark")
    parser.add_argument("--timeout", type=int, default=120)
    args = parser.parse_args()
    args.out = args.out.resolve()
    args.out.mkdir(parents=True, exist_ok=True)
    env = os.environ.copy()
    # Only one headless check: switching a nominal renderer while using a
    # dummy driver cannot establish actual graphics compatibility.
    renderers = ["logic-only"] if args.logic_only else args.renderers
    report = []
    for mode in renderers:
        directory = args.out / mode
        directory.mkdir(exist_ok=True)
        for fname in [*(f"{f}.png" for f in FRAMES), "render.json"]:
            (directory/fname).unlink(missing_ok=True)
        renderer = "gl_compatibility" if args.logic_only else mode
        env.update(LUNA_RENDER_MATCHED="1" if args.matched else "0",
                   LUNA_RENDER_EXPECTED=renderer,LUNA_RENDER_LOGIC_ONLY="1" if args.logic_only else "0",
                   LUNA_RENDER_PROBE_OUT=str(directory))
        cmd = [args.godot, "--path", str(ROOT), "--rendering-method", renderer,
               "--resolution", "1280x720", "--script", "res://qa/render_contract_3d.gd"]
        if args.logic_only:
            cmd.insert(1, "--headless")
        else:
            cmd[1:1] = ["--disable-vsync", "--max-fps", "0"]
        if args.matched:
            cmd[1:1] = ["--fixed-fps", "30", "--audio-driver", "Dummy"]
        start = time.monotonic()
        row = {"mode":mode}
        with (directory/"godot.log").open("w") as log:
            try:
                result = subprocess.run(cmd, env=env, stdout=log, stderr=subprocess.STDOUT,
                                        timeout=args.timeout, check=False)
                row["exit"] = result.returncode
            except subprocess.TimeoutExpired:
                row["exit"] = 124
        row["elapsed_seconds_including_startup"] = round(time.monotonic()-start,2)
        log_text=(directory/"godot.log").read_text(errors="replace")
        row["logic_pass"] = row["exit"] == 0 and "PASS RENDER CONTRACT" in log_text and not any(marker in log_text for marker in ("SCRIPT ERROR:", "SHADER ERROR:", "Shader compilation failed", "Parse Error:"))
        row["native_frames_verified"] = False
        if not args.logic_only and row["logic_pass"] and (directory/"render.json").is_file():
            meta = json.loads((directory/"render.json").read_text())
            row["metadata"] = meta
            row["native_frames_verified"] = (meta.get("renderer")==mode and meta.get("size")==[1280,720]
                    and meta.get("display")!="headless" and all((directory/(name+".png")).stat().st_size>0
                    if (directory/(name+".png")).exists() else False for name in FRAMES))
        report.append(row)
        print(mode, "PASS" if (row["logic_pass"] if args.logic_only else row["native_frames_verified"]) else "FAIL",flush=True)
    (args.out/"summary.json").write_text(json.dumps({"logic_only":args.logic_only,"runs":report},indent=2))
    good = all(r["logic_pass"] if args.logic_only else r["native_frames_verified"] for r in report)
    return 0 if good else 1

if __name__ == "__main__":
    sys.exit(main())
