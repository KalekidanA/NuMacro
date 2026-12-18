"""Contact sheet for a pose batch, for review on a phone.

  python3 contact.py --batch 0 --sex male    -> review/batch-00.jpg
  python3 contact.py --batch 0 --sex female  -> review/batch-00-female.jpg
  python3 contact.py --batch 0 --sex both    -> review/batch-00-both.jpg
  (also: fig.sh sheet --batch 0 --sex male)

Reads batches.json. Each exercise is one cell with its start and end image
side by side on white (240 px each), the id written under the cell in dark
grey, 3 exercises per row. With --sex both each exercise gets two rows:
male above female. A missing render shows a grey square with "missing".
"""
import argparse
import json
import os
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
RENDERS = os.path.join(HERE, 'build', 'renders')
REVIEW = os.path.join(HERE, 'review')
CELL = 240
LABEL_H = 28
GAP = 12
PER_ROW = 3
WHITE = (255, 255, 255)
TEXT = (0x44, 0x44, 0x44)
MISSING_BG = (0xD8, 0xD8, 0xD8)
MAX_BYTES = 3 * 1000 * 1000


def _font(size):
    for path in ('/System/Library/Fonts/Helvetica.ttc',
                 '/System/Library/Fonts/Supplemental/Arial.ttf'):
        try:
            return ImageFont.truetype(path, size)
        except Exception:
            pass
    return ImageFont.load_default()


def _tile(sex, eid, phase, missing_font):
    path = os.path.join(RENDERS, sex, '%s-%s.png' % (eid, phase))
    if not os.path.exists(path):
        tile = Image.new('RGB', (CELL, CELL), MISSING_BG)
        d = ImageDraw.Draw(tile)
        d.text((CELL / 2, CELL / 2), 'missing', fill=TEXT, font=missing_font, anchor='mm')
        return tile
    im = Image.open(path).convert('RGBA')
    im = im.resize((CELL, CELL), Image.LANCZOS)
    tile = Image.new('RGB', (CELL, CELL), WHITE)
    tile.paste(im, (0, 0), im)
    return tile


def make_sheet(batch, sex):
    with open(os.path.join(HERE, 'batches.json')) as f:
        ids = json.load(f)[str(batch)]
    sexes = ['male', 'female'] if sex == 'both' else [sex]
    label_font = _font(18)
    missing_font = _font(16)
    cell_w = CELL * 2
    row_h = CELL + LABEL_H
    cols = min(PER_ROW, max(1, len(ids)))
    rows_count = max(1, (len(ids) + cols - 1) // cols)
    width = GAP + cols * (cell_w + GAP)
    height = GAP + len(sexes) * rows_count * (row_h + GAP)
    out = Image.new('RGB', (width, height), WHITE)
    d = ImageDraw.Draw(out)
    y_block = GAP
    for s in sexes:
        for k, eid in enumerate(ids):
            col, row = k % cols, k // cols
            x = GAP + col * (cell_w + GAP)
            y = y_block + row * (row_h + GAP)
            out.paste(_tile(s, eid, 'start', missing_font), (x, y))
            out.paste(_tile(s, eid, 'end', missing_font), (x + CELL, y))
            label = eid if sex != 'both' else '%s (%s)' % (eid, s)
            d.text((x + cell_w / 2, y + CELL + LABEL_H / 2), label, fill=TEXT,
                   font=label_font, anchor='mm')
        y_block += rows_count * (row_h + GAP)
    os.makedirs(REVIEW, exist_ok=True)
    suffix = '' if sex == 'male' else '-' + sex
    path = os.path.join(REVIEW, 'batch-%02d%s.jpg' % (batch, suffix))
    quality = 80
    while True:
        out.save(path, 'JPEG', quality=quality, optimize=True)
        size = os.path.getsize(path)
        if size <= MAX_BYTES or quality <= 50:
            break
        quality -= 10
    return path, len(ids), size


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--batch', type=int, required=True)
    ap.add_argument('--sex', choices=('male', 'female', 'both'), default='male')
    a = ap.parse_args()
    path, count, size = make_sheet(a.batch, a.sex)
    print('%s (%d exercises, %.2f MB)' % (os.path.relpath(path, HERE), count, size / 1e6))


if __name__ == '__main__':
    main()
