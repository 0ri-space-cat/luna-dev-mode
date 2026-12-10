"""Export transparent UI from the approved Pillow source, not a screenshot.
Run with Pillow and NumPy: python3 export_window.py PATH_TO_HACK_NEON_APPROVED OUT.
Use the archive copy of hack-neon-approved for the v36/v42 composition.
"""
import argparse
from pathlib import Path
from PIL import Image

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("reference", type=Path)
    parser.add_argument("out", type=Path)
    args = parser.parse_args()
    args.out.mkdir(parents=True, exist_ok=True)
    source = args.reference.resolve() / "hack_reference.py"
    original = source.read_text(encoding="utf-8").split("def ease(", 1)[0]
    for name, recipe in (
        ("base", original),
        ("lift", original.replace("surface='#3a225b'", "surface='#3c245e'")
                         .replace("row_alt='#482b6b'", "row_alt='#4a2d6e'")),
    ):
        env = {"__file__": str(source), "__name__": "embedded_reference"}
        exec(compile(recipe, str(source), "exec"), env)
        crop = env["box"]((724, 51, 1200, 664))

        def write(picture, label, size=(318, 410)):
            image = picture.crop(crop).resize(size, Image.Resampling.LANCZOS)
            assert image.mode == "RGBA" and image.getchannel("A").getextrema() == (0, 255)
            image.save(args.out / f"{name}-{label}.png")

        panel = env["panel"]
        # The shell here includes the sample header and action artwork.
        # It is a fixture, not a flat replacement for live controls.
        write(panel, "shell-with-sample-header")
        if name == "base":
            for label, layer in (
                ("fox-on", env["general"][8]),
                ("fox-off", env["general"][0]),
                ("color", env["appearance"][20]),
                ("physics", env["physics"]),
            ):
                p = panel.copy()
                p.alpha_composite(layer)
                write(p, label)
            # Same shell geometry; artwork for the editable header/footer remains separate.
            shell_end = recipe.index("d=ImageDraw.Draw(panel)\navatar_b=")
            shell_env = {"__file__": str(source), "__name__": "embedded_shell"}
            exec(compile(recipe[:shell_end], str(source), "exec"), shell_env)
            write(shell_env["panel"], "shell-empty")
        else:
            shell_end = recipe.index("d=ImageDraw.Draw(panel)\navatar_b=")
            shell_env = {"__file__": str(source), "__name__": "embedded_shell"}
            exec(compile(recipe[:shell_end], str(source), "exec"), shell_env)
            write(shell_env["panel"], "shell-empty")

if __name__ == "__main__":
    main()
