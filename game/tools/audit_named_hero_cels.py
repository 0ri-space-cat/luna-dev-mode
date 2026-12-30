"""Audit current illustrated full-body registrations (never rewrite art).

Run with Pillow: python game/tools/audit_named_hero_cels.py /tmp/hero-review
The contact sheets use the registered world units, not per-cel normalization.
Only ordinary standing/walking heights are comparable; crouch, swim, flight
and special poses deliberately change the bounding rectangle.
"""
import argparse
import json
from collections import defaultdict
from functools import lru_cache
from pathlib import Path
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[1] / "assets/meadows_slice/characters/hero_locomotion"
SPECIAL = ("ride", "knockdown", "weightless", "carry", "flute", "peek")
SCALE = .55

@lru_cache(maxsize=3)
def atlas(path):
    return Image.open(path).convert("RGBA")

def crop(hero, cell):
    path = ROOT / cell["file"]
    assert path.resolve().is_relative_to((ROOT / hero).resolve()), cell
    assert path.suffix == ".webp", cell
    x, y, w, h = cell["rect"]
    image = atlas(path)
    assert x >= 0 and y >= 0 and w >= 180 and h >= 300
    assert x + w <= image.width and y + h <= image.height, cell
    # Chibi’s approved source has four virtual floor anchors 0.5–4 px
    # below a tight atlas crop. Preserve them; she is not a player profile.
    foot_margin = 4 if hero == "chibi" else 0
    assert 0 < cell["unit"] < 1 and 0 <= cell["pivot"][0] <= w and 0 <= cell["pivot"][1] <= h+foot_margin, cell
    return image.crop((x,y,x+w,y+h))

def silhouette(image):
    bounds = image.getchannel("A").point(lambda v: 255 if v > 100 else 0).getbbox()
    assert bounds is not None, "blank cel"
    return bounds

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path)
    out = parser.parse_args().output
    out.mkdir(parents=True, exist_ok=True)
    data = json.loads((ROOT / "manifest.json").read_text())
    assert data["edition"] == "illustrated_full_cels_v1"
    all_results = {}
    lineup = Image.new("RGB",(8*154,200),"#c1d5ce")
    ld = ImageDraw.Draw(lineup)
    luna=Image.open(ROOT.parent/"luna/empty/idle/south.webp").convert("RGBA")
    luna=luna.crop(silhouette(luna))
    luna=luna.resize((round(luna.width*228*SCALE/luna.height),round(228*SCALE)),Image.Resampling.LANCZOS)
    lineup.paste(luna,((154-luna.width)//2,164-luna.height),luna)
    ld.text((12,172),"Luna: 228",fill="#20232c")
    for n,(hero, bank) in enumerate(data["heroes"].items(),1):
        buckets = defaultdict(list)
        for face, view in bank["views"].items():
            buckets["base"].append((face+"/idle",view["idle"]))
            buckets["base"].extend((face+"/walk-"+str(i),r) for i,r in enumerate(view["walk"]))
        for group in ("motion","hold",*SPECIAL):
            manifest=ROOT/hero/group/"manifest.json"
            if not manifest.exists():
                continue
            frames=json.loads(manifest.read_text())["frames"]
            if isinstance(frames,dict):
                for key, cell in frames.items():
                    buckets[group+"/"+key.split("/")[-1].split("-")[0]].append((key,cell))
            else:
                buckets[group].extend((str(i),cell) for i,cell in enumerate(frames))
        stats={}
        for group, rows in buckets.items():
            heights=[]
            # Shared registered foot line and same world-to-pixel scale for all.
            sheet=Image.new("RGB",(154*min(len(rows),8),190*((len(rows)+7)//8)),"#c1d5ce")
            draw=ImageDraw.Draw(sheet)
            for i,(name, cell) in enumerate(rows):
                image=crop(hero,cell)
                bb=silhouette(image)
                height=(bb[3]-bb[1])*cell["unit"]
                heights.append(height)
                s=cell["unit"]*SCALE
                sprite=image.crop(bb).resize((max(1,round((bb[2]-bb[0])*s)),max(1,round((bb[3]-bb[1])*s))),Image.Resampling.LANCZOS)
                x=(i%8)*154+77+round((bb[0]-cell["pivot"][0])*s)
                y=(i//8)*190+151+round((bb[1]-cell["pivot"][1])*s)
                sheet.paste(sprite,(x,y),sprite)
                draw.line(((i%8)*154,(i//8)*190+151,(i%8+1)*154,(i//8)*190+151),fill="#8dada5")
                draw.text(((i%8)*154+3,(i//8)*190+163),name,fill="#283535")
            sheet.save(out/(hero+"-"+group.replace("/","-")+".png"))
            stats[group]={"count":len(rows),"min":round(min(heights),2),"max":round(max(heights),2)}
            if group=="base":
                # Never auto-rescale individual walk frames: this catches a
                # wrong bank or registration, not articulated action poses.
                nominal=bank["nominal_height"]
                assert min(heights)>=nominal*.96 and max(heights)<=nominal*1.04,(hero,stats[group])
        ref=bank["views"]["south"]["idle"]
        im=crop(hero,ref); bb=silhouette(im); im=im.crop(bb); s=ref["unit"]*SCALE
        im=im.resize((round(im.width*s),round(im.height*s)),Image.Resampling.LANCZOS)
        lineup.paste(im,(n*154+(154-im.width)//2,164-im.height),im)
        ld.text((n*154+7,172),f"{hero}: {bank['nominal_height']}",fill="#20232c")
        all_results[hero]=stats
    lineup.save(out/"registered-idle-lineup.png")
    (out/"report.json").write_text(json.dumps(all_results,indent=2)+"\n")
    print("PASS",sum(b["count"] for hero in all_results.values() for b in hero.values()),"full-body registrations; base dimensions and world heights match all seven illustrated banks")

if __name__=="__main__":
    main()
