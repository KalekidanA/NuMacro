#!/usr/bin/env bash
# NuMacro exercise figure pipeline. Run from anywhere:
#   tools/exercise-figure/fig.sh setup            one time: MakeHuman data + Python packages
#   tools/exercise-figure/fig.sh build            build the male and female figures (build/*.blend)
#   tools/exercise-figure/fig.sh check  --sex both --ids a,b    pose checks only (fast, no images)
#   tools/exercise-figure/fig.sh render --sex both --batch 1    render start, end and icon
#   tools/exercise-figure/fig.sh maps             body maps (front/back base + muscle masks)
#   tools/exercise-figure/fig.sh sheet --batch 1  contact sheet JPG in review/
#   tools/exercise-figure/fig.sh export           optimise and copy into the app's asset catalog
#   tools/exercise-figure/fig.sh marks            landmarks and limb lengths for writing poses
# Uses Blender from /Applications (brew install --cask blender) or $BLENDER,
# or a Python with the bpy module (cloud machines).
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
cd "$HERE"
MH="$HERE/vendor/makehuman"

blender_bin() {
  if [ -n "${BLENDER:-}" ]; then echo "$BLENDER"; return; fi
  if [ -x /Applications/Blender.app/Contents/MacOS/Blender ]; then echo /Applications/Blender.app/Contents/MacOS/Blender; return; fi
  if command -v blender >/dev/null; then command -v blender; return; fi
  echo ""
}

run() {  # run a script inside Blender: run script.py args...
  local script="$1"; shift
  local bl; bl="$(blender_bin)"
  if [ -n "$bl" ]; then
    "$bl" -b --factory-startup --python-exit-code 1 -P "$HERE/$script" -- "$@" 2>&1 | grep -vE "^(Fra:|Blender |Read |Saved:|  Time:|$)|^[0-9]{2}:[0-9]{2}\.[0-9]+ " || true
    return "${PIPESTATUS[0]}"
  else
    python3 "$HERE/$script" -- "$@"
  fi
}

cmd="${1:-help}"; shift || true
case "$cmd" in
  setup)
    if [ ! -d "$MH/makehuman/data/targets" ]; then
      mkdir -p "$HERE/vendor"
      git clone --depth 1 --filter=blob:none --no-checkout https://github.com/makehumancommunity/makehuman "$MH"
      git -C "$MH" sparse-checkout init --no-cone
      printf '/LICENSE*\n/makehuman/data/3dobjs/base.obj\n/makehuman/data/rigs/default*\n/makehuman/data/targets/**/*.target\n!/makehuman/data/targets/expression/\n' > "$MH/.git/info/sparse-checkout"
      git -C "$MH" checkout
    fi
    bl="$(blender_bin)"
    if [ -n "$bl" ]; then
      "$bl" -b --factory-startup --python-expr "import sys,subprocess;subprocess.check_call([sys.executable,'-m','pip','install','--quiet','numpy','pillow'])" >/dev/null
    else
      python3 -m pip install --quiet --break-system-packages bpy numpy pillow 2>/dev/null || python3 -m pip install --quiet bpy numpy pillow
    fi
    command -v pngquant >/dev/null || { command -v brew >/dev/null && brew install pngquant || echo "pngquant not found: export will use Pillow instead"; }
    echo "setup done" ;;
  build)
    mkdir -p build
    for s in male female; do run mh.py "$s" "$MH/makehuman/data" "$HERE/build/$s.blend"; done ;;
  check)  run render_exercise.py --check "$@" ;;
  render) run render_exercise.py "$@" ;;
  maps)   python3 bodymap/render.py "$@" ;;
  sheet)  python3 contact.py "$@" ;;
  export) python3 export.py "$@" ;;
  look)   run look.py "$@" ;;
  marks)  run marks.py "$@" ;;
  *) sed -n '2,12p' "$0" ;;
esac
