"""Register complete hand-reviewed trial sheets; do not recolor or splice artwork."""
import argparse
import json
import statistics
from pathlib import Path
from PIL import Image, ImageOps

# Source trial from before the rejected lighter pass. Westward variants are
# packed from the same source sheet, without runtime mirroring or shader edits.
BANKS = {
    "walk": {"east":"east", "west":"east", "south":"south",
             "south_east":"south_east", "south_west":"south_east"},
    "run": {"south":"south", "north":"north", "north_east":"north_east",
            "north_west":"north_east"},
}
SIZE = (242, 319)
PIVOT = (121, 298)

def pack(src, mode, flip):
    sheet = Image.open(src).convert("RGBA")
    cells = []
    for row in range(2):
        for col in range(2):
            w, h = sheet.width // 2, sheet.height // 2
            crop = sheet.crop((col*w, row*h, col*w+w, row*h+h))
            alpha = crop.getchannel("A")
            bounds = alpha.point(lambda value: 255 if value >= 128 else 0).getbbox()
            assert bounds is not None, src
            # Preserve the authentic antialiased border; faint isolated pixels
            # far outside the drawing cannot dictate alignment or scale.
            x0, y0, x1, y1 = bounds
            sprite = crop.crop((max(0,x0-2),max(0,y0-2),min(w,x1+2),min(h,y1+2)))
            cells.append(sprite)
    contact_height = statistics.mean(cells[i].height for i in [0,2])
    scale = 277 / contact_height
    packed = Image.new("RGBA",(2*SIZE[0],2*SIZE[1]))
    for i, sprite in enumerate(cells):
        sprite = sprite.resize(tuple(round(d*scale) for d in sprite.size), Image.Resampling.LANCZOS)
        if flip:
            sprite = ImageOps.mirror(sprite)
        flight = 7 if mode == "run" and i%2 else 0
        canvas = Image.new("RGBA",SIZE)
        x = PIVOT[0] - sprite.width//2
        y = PIVOT[1] - sprite.height - flight
        assert x >= 0 and y >= 0, (src,i,sprite.size)
        canvas.alpha_composite(sprite,(x,y))
        packed.alpha_composite(canvas,((i%2)*SIZE[0],(i//2)*SIZE[1]))
    return packed

def configure(bank_dir, sources):
    stub = bank_dir/"manifest.json"
    pal = bank_dir/"luna_palette.json"
    manifest = json.loads(stub.read_text())
    palette = json.loads(pal.read_text())
    for mode, entries in BANKS.items():
        for direction, source in entries.items():
            key = f"empty/{mode}/{direction}"
            target = f"empty/motion-review/{mode}/{direction}.webp"
            output = bank_dir/target
            output.parent.mkdir(parents=True,exist_ok=True)
            pack(sources/f"{mode}-{source}.png",mode,direction!=source).save(output,lossless=True)
            old = manifest["banks"][key]
            manifest["banks"][key] = dict(
                atlas=target,status="playtest_f6",source_canvas=list(SIZE),
                pivot=list(PIVOT),allow_mirror=False,registration="whole_registered_f6",
                pixel_density=1.72,previous_atlas=old.get("previous_atlas",old.get("atlas")),
                frames=[dict(rect=[(i%2)*SIZE[0],(i//2)*SIZE[1],*SIZE],ms=ms)
                        for i,ms in enumerate([117,273,117,273] if mode=="walk" else [120]*4)],
            )
            # The outgoing banks carry RGB deltas, ink cleanup and head fits
            # calibrated to old textures. Apply no such compensation here.
            palette["poses"][key] = {str(i):dict(y=[0,319],ink_finish=0.0)
                                      for i in range(4)}
    stub.write_text(json.dumps(manifest,ensure_ascii=False,indent=2)+"\n")
    pal.write_text(json.dumps(palette,ensure_ascii=False,separators=(",",":"))+"\n")

if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("source_dir", type=Path, help="Folder containing the six pre-lightening 2x2 PNG sheets")
    cli.add_argument("--bank", type=Path, default=Path(__file__).resolve().parents[1]/"assets/meadows_slice/characters/luna")
    args=cli.parse_args()
    configure(args.bank,args.source_dir)
