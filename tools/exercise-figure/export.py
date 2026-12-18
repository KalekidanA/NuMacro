#!/usr/bin/env python3
"""Export rendered exercise images and body maps into the app's asset catalog.

Usage (from the project root):
    tools/exercise-figure/fig.sh export --sex male|female|both

Reads build/renders/<sex>/*.png and build/maps/musclemap-<sex>-*.png, quantises
each file with pngquant (or Pillow when pngquant is missing or the result is
still too big) and writes one .imageset into Sources/Resources/ExerciseImages.xcassets.
Every exercise image must be under 150 KB, every body map under 250 KB.
Asset names follow plan 2.15:
    male exercise   <id>-start, <id>-end, <id>-icon
    female exercise <id>-start-female, <id>-end-female, <id>-icon-female
    body maps       musclemap-<sex>-<view>[-<group>] (the source file name)
Imagesets of the exported sex that no longer have a source file are removed.
"""
import argparse
import json
import os
import shutil
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, '..', '..'))
CATALOG = os.path.join(ROOT, 'Sources', 'Resources', 'ExerciseImages.xcassets')
RENDERS = os.path.join(HERE, 'build', 'renders')
MAPS = os.path.join(HERE, 'build', 'maps')

EXERCISE_LIMIT = 150 * 1024
MAP_LIMIT = 250 * 1024
QUALITY_STEPS = [(70, 95), (55, 90), (40, 85), (30, 80)]


def pngquant_path():
    return shutil.which('pngquant')


def quantise_pngquant(src, dest, qmin, qmax):
    exe = pngquant_path()
    if not exe:
        return False
    cmd = [exe, '--force', '--strip', '--quality', '%d-%d' % (qmin, qmax), '--output', dest, src]
    res = subprocess.run(cmd, stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    return res.returncode == 0 and os.path.exists(dest)


def quantise_pillow(src, dest):
    from PIL import Image
    im = Image.open(src)
    if im.mode == 'RGBA':
        out = im.quantize(colors=256, method=Image.Quantize.FASTOCTREE)
    else:
        out = im.convert('RGB').quantize(colors=256)
    out.save(dest, format='PNG', optimize=True)
    return os.path.exists(dest)


def export_one(src, asset, limit, out_dir):
    """Quantise src until it fits under limit. Returns the size in bytes."""
    dest = os.path.join(out_dir, asset + '.png')
    tmp = dest + '.tmp.png'
    for qmin, qmax in QUALITY_STEPS:
        if os.path.exists(tmp):
            os.remove(tmp)
        if not quantise_pngquant(src, tmp, qmin, qmax):
            continue
        size = os.path.getsize(tmp)
        if size < limit:
            os.replace(tmp, dest)
            return size
        os.remove(tmp)
    # Fallback: Pillow 256-colour quantise keeping alpha.
    if os.path.exists(tmp):
        os.remove(tmp)
    if quantise_pillow(src, tmp):
        size = os.path.getsize(tmp)
        if size < limit:
            os.replace(tmp, dest)
            return size
        os.remove(tmp)
    raise RuntimeError('%s is still over %d KB after quantising' % (asset, limit // 1024))


def imageset_contents(asset):
    return {
        'images': [{'filename': asset + '.png', 'idiom': 'universal'}],
        'info': {'author': 'xcode', 'version': 1},
    }


def owned_by_sex(name, sex):
    if name.startswith('musclemap-%s-' % sex):
        return True
    if name.startswith('musclemap-'):
        return False
    if sex == 'female':
        return name.endswith('-start-female') or name.endswith('-end-female') or name.endswith('-icon-female')
    return name.endswith('-start') or name.endswith('-end') or name.endswith('-icon')


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--sex', default='both', choices=['male', 'female', 'both'])
    a = ap.parse_args()
    sexes = ['male', 'female'] if a.sex == 'both' else [a.sex]

    os.makedirs(CATALOG, exist_ok=True)
    total = 0
    for sex in sexes:
        max_kb = 0.0
        sources = []          # (src path, asset name, limit)
        rdir = os.path.join(RENDERS, sex)
        if os.path.isdir(rdir):
            for fn in sorted(os.listdir(rdir)):
                if not fn.endswith('.png'):
                    continue
                stem = fn[:-4]
                asset = stem if sex == 'male' else stem + '-female'
                sources.append((os.path.join(rdir, fn), asset, EXERCISE_LIMIT))
        if not sources:
            print('no exercise renders in %s, nothing exported for %s' % (rdir, sex))
            continue

        map_assets = set()
        if os.path.isdir(MAPS):
            prefix = 'musclemap-%s-' % sex
            for fn in sorted(os.listdir(MAPS)):
                if fn.startswith(prefix) and fn.endswith('.png'):
                    map_assets.add(fn[:-4])
                    sources.append((os.path.join(MAPS, fn), fn[:-4], MAP_LIMIT))

        expected = set()
        for src, asset, limit in sources:
            iset = os.path.join(CATALOG, asset + '.imageset')
            os.makedirs(iset, exist_ok=True)
            # Drop any stale image files in the imageset.
            for old in os.listdir(iset):
                if old.endswith('.png') and old != asset + '.png':
                    os.remove(os.path.join(iset, old))
            size = export_one(src, asset, limit, iset)
            with open(os.path.join(iset, 'Contents.json'), 'w') as f:
                json.dump(imageset_contents(asset), f, indent=2)
                f.write('\n')
            expected.add(asset)
            total += 1
            kb = size / 1024.0
            max_kb = max(max_kb, kb)

        removed = 0
        for entry in sorted(os.listdir(CATALOG)):
            if not entry.endswith('.imageset'):
                continue
            name = entry[:-len('.imageset')]
            if not owned_by_sex(name, sex):
                continue
            if name.startswith('musclemap-') and not map_assets:
                # No body map sources for this sex yet; leave existing map assets alone.
                continue
            if name not in expected:
                shutil.rmtree(os.path.join(CATALOG, entry))
                removed += 1
                print('removed stale imageset %s' % entry)
        print('%s: %d imagesets, %d removed, largest %.0f KB' % (sex, len(expected), removed, max_kb))
    print('exported %d images' % total)


if __name__ == '__main__':
    try:
        main()
    except Exception as e:
        print('export failed: %s' % e)
        sys.exit(1)
