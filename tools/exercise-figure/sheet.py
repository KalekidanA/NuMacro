"""Preview helper: composite renders on the dark (#17191C) and light (#FFFFFF) cards."""
import sys
from PIL import Image, ImageDraw
def sheet(paths, out, cols=None, cell=None, labels=None):
    ims = [Image.open(p).convert('RGBA') for p in paths]
    if cell: ims = [i.resize((cell, cell), Image.LANCZOS) for i in ims]
    w, h = ims[0].size
    cols = cols or len(ims)
    rows = (len(ims) + cols - 1) // cols
    lab = 22 if labels else 0
    out_im = Image.new('RGB', (cols * w, rows * (2 * h + lab)), (0x0D, 0x0E, 0x10))
    d = ImageDraw.Draw(out_im)
    for k, i in enumerate(ims):
        x, y = (k % cols) * w, (k // cols) * (2 * h + lab)
        for j, c in enumerate(((0x17, 0x19, 0x1C), (255, 255, 255))):
            bg = Image.new('RGBA', (w, h), c + (255,)); bg.alpha_composite(i)
            out_im.paste(bg.convert('RGB'), (x, y + lab + j * h))
        if labels: d.text((x + 6, y + 4), labels[k], fill=(220, 220, 220))
    out_im.save(out)
if __name__ == '__main__':
    sheet(sys.argv[2:], sys.argv[1])
