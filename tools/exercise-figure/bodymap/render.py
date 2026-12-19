"""Renders the body map SVGs to PNGs (run by `fig.sh maps`). Needs rsvg-convert (brew install librsvg).

Output in build/maps/: musclemap-<sex>-<view>.png (base, 600x1200, transparent outside the body),
musclemap-<sex>-<view>-<group>.png (white mask, only that group's muscles) and maps.json
(index of which masks exist per view). Also writes review/bodymaps.jpg for male.
Usage: python3 render.py [--sex male|female|both]
"""
import json, os, subprocess, sys
import xml.etree.ElementTree as ET
from PIL import Image, ImageChops

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
OUT = os.path.join(ROOT, "build", "maps")
GROUPS = ["chest", "shoulders", "back", "biceps", "triceps", "core", "glutes", "quads", "hamstrings", "calves"]
NS = "http://www.w3.org/2000/svg"
ET.register_namespace("", NS)


def rsvg(svg_path, png_path):
    subprocess.run(["rsvg-convert", "-w", "600", "-h", "1200", svg_path, "-o", png_path], check=True)


def mask_svg(src, group, dst):
    tree = ET.parse(src)
    root = tree.getroot()
    out = ET.Element(f"{{{NS}}}svg", {"viewBox": root.get("viewBox"), "width": "600", "height": "1200"})
    # the muscle group is inside a scaled <g>; keep that transform
    for g in root.iter(f"{{{NS}}}g"):
        if g.get("id") == "muscles":
            parent_t = None
            for p in root.iter(f"{{{NS}}}g"):
                if g in list(p):
                    parent_t = p.get("transform")
            wrap = ET.SubElement(out, f"{{{NS}}}g", {"transform": parent_t} if parent_t else {})
            n = 0
            for p in g:
                if p.get("id") and p.get("class") == group:
                    ET.SubElement(wrap, f"{{{NS}}}path", {"d": p.get("d"), "fill": "#fff"})
                    n += 1
            if n == 0:
                return False
    ET.ElementTree(out).write(dst)
    return True


def build(sex):
    index = {}
    for view in ("front", "back"):
        src = os.path.join(HERE, f"{sex}-{view}.svg")
        if not os.path.exists(src):
            print(f"no drawing for {sex} {view} yet ({src}); skipped")
            return None
        rsvg(src, os.path.join(OUT, f"musclemap-{sex}-{view}.png"))
        masks = []
        for grp in GROUPS:
            tmp = os.path.join(OUT, "_tmp.svg")
            if mask_svg(src, grp, tmp):
                rsvg(tmp, os.path.join(OUT, f"musclemap-{sex}-{view}-{grp}.png"))
                masks.append(grp)
            os.remove(tmp) if os.path.exists(tmp) else None
        index[view] = {"base": f"musclemap-{sex}-{view}.png", "masks": masks}
    return index


def tint(base, masks, colours):
    """Multiply each group's colour over the base."""
    out = base.convert("RGB")
    out = Image.eval(out, lambda v: min(255, int(v * 1.12)))
    for grp, hexc in colours.items():
        m = masks.get(grp)
        if m is None:
            continue
        alpha = m.split()[3]
        c = Image.new("RGB", base.size, hexc)
        mult = ImageChops.multiply(out, c)
        out = Image.composite(mult, out, alpha)
    return out


def sheet(allidx):
    sexes = [s for s in ("male", "female") if s in allidx]
    img = Image.new("RGB", (600 * 4, 1200 * len(sexes)), "white")
    for row, sex in enumerate(sexes):
        sheet_row(img, allidx[sex], sex, row * 1200)
    img.save(os.path.join(ROOT, "review", "bodymaps.jpg"), quality=88)


def sheet_row(img, index, sex, y0):
    colours = {"chest": "#FF5A1F", "shoulders": "#FFBB95", "triceps": "#FFBB95"}
    W = 600
    for i, view in enumerate(("front", "back")):
        base = Image.open(os.path.join(OUT, index[view]["base"])).convert("RGBA")
        flat = Image.new("RGB", base.size, "white")
        flat.paste(base, mask=base.split()[3])
        masks = {g: Image.open(os.path.join(OUT, f"musclemap-{sex}-{view}-{g}.png")).convert("RGBA") for g in index[view]["masks"]}
        t = tint(flat, masks, colours)
        # keep the background white: only paint where the body is
        bg = Image.new("RGB", base.size, "white")
        bg.paste(t, mask=base.split()[3])
        img.paste(flat, (i * W, y0))
        img.paste(bg, ((i + 2) * W, y0))


def main():
    sex = "male"
    if "--sex" in sys.argv:
        sex = sys.argv[sys.argv.index("--sex") + 1]
    sexes = ["male", "female"] if sex == "both" else [sex]
    os.makedirs(OUT, exist_ok=True)
    idx_path = os.path.join(OUT, "maps.json")
    allidx = json.load(open(idx_path)) if os.path.exists(idx_path) else {}
    for s in sexes:
        idx = build(s)
        if idx:
            allidx[s] = idx
    sheet(allidx)
    json.dump(allidx, open(idx_path, "w"), indent=1)
    print("maps:", {s: {v: len(d["masks"]) for v, d in i.items()} for s, i in allidx.items()})


if __name__ == "__main__":
    main()
