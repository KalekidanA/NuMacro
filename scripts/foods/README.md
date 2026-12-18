# Food data scripts

Branded foods: download the USDA branded CSV folder (see `state/plan.md` 2.11), then run `python3 -I scripts/foods/build_branded.py <unzipped folder> NuMacroKit/Sources/NuMacroKit/Resources/branded.json` from the repo root.
Bundled foods: run `python3 scripts/foods/build_foods.py <survey zip> <sr legacy zip>` (rules in `state/plan.md` 2.9).
Both scripts use only the Python standard library and give byte-identical output on the same input.
