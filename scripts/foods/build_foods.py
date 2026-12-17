#!/usr/bin/env python3
# scripts/foods/build_foods.py — builds the bundled foods.json from two USDA downloads.
#
# Usage (rules are in state/plan.md 2.9 "Build rules"):
#   python3 scripts/foods/build_foods.py <survey zip> <sr legacy zip>
#
# The zips come from https://fdc.nal.usda.gov/fdc-datasets/ and stay outside the repo:
#   FoodData_Central_survey_food_json_2024-10-31.zip
#   FoodData_Central_sr_legacy_food_json_2018-04.zip
# Python standard library only. The same input always gives the same file.
import csv
import json
import re
import sys
import zipfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
OUTPUT = HERE.parents[1] / "NuMacroKit/Sources/NuMacroKit/Resources/foods.json"

MAIN_NUTRIENTS = {"208": "kcal", "203": "protein", "205": "carbs", "204": "fat"}
OTHER_NUTRIENTS = {"291": "fiber", "269": "sugar", "606": "saturatedFat", "307": "sodiumMg"}

SKIPPED_CATEGORIES = ("Baby", "Formula", "Human milk")
SKIPPED_NAME_STARTS = ("Infant", "Baby Toddler", "Toddler")
SKIPPED_NAME_PARTS = ("as ingredient", "for use with", "for use on", "school")
SKIPPED_PORTIONS = ("Quantity not specified", "Guideline", "yields", "cubic inch", "surface inch", "NFS")
# On raw foods these are cooked weights, or plain weight units the app already offers.
SKIPPED_LEGACY_PORTIONS = re.compile(r"cooked from|yield from|^(oz|lb)\b", re.IGNORECASE)
# Survey jargon and filler that nobody types.
NOISE_WORDS = set(
    "a added all an and any as brands cooking flavors for from in include includes kind made method nfs no not ns of or "
    "other shape source spray such the to type types with without".split()
)
USUAL_SERVING = "Quantity not specified"


def load_zip(path):
    with zipfile.ZipFile(path) as archive:
        name = next(n for n in archive.namelist() if n.endswith(".json"))
        return next(iter(json.loads(archive.read(name)).values()))


def load_picks(name):
    picks = {}
    with open(HERE / name, newline="", encoding="utf-8") as file:
        for row in csv.DictReader(file):
            fdc_id = int(row["fdcId"])
            if fdc_id in picks:
                sys.exit(f"{name}: {fdc_id} is listed twice")
            picks[fdc_id] = (row["name"].strip(), split_words(row["words"]))
    return picks


def tidy(number):
    """Two decimals are plenty per 100 g. Whole numbers lose their '.0' to keep the file small."""
    value = round(float(number), 2)
    return int(value) if value == int(value) else value


def nutrients(food):
    """Nutrients per 100 g, or None when a main value is missing. Unknown optional values are left out."""
    amounts = {}
    for item in food["foodNutrients"]:
        if "amount" in item:
            amounts.setdefault(item["nutrient"]["number"], item["amount"])
    if any(number not in amounts for number in MAIN_NUTRIENTS):
        return None
    wanted = {**MAIN_NUTRIENTS, **OTHER_NUTRIENTS}
    return {key: tidy(amounts[number]) for number, key in wanted.items() if number in amounts}


def clean_name(description):
    name = description.replace("NS as to light, heavy, or half and half", "NS as to type")
    name = re.sub(r",? NS as to [^,]*", "", name)
    name = re.sub(r"(,| or) NFS\b", "", name)
    return re.sub(r"\s+", " ", name).strip(" ,")


def portion(label, grams):
    return {"label": label, "grams": tidy(grams)}


def unique_portions(portions):
    seen = set()
    return [p for p in portions if p["grams"] > 0 and not (p["label"] in seen or seen.add(p["label"]))]


def survey_portions(food, name):
    usual = None
    portions = []
    for item in sorted(food["foodPortions"], key=lambda p: p["sequenceNumber"]):
        label = item.get("portionDescription", "")
        grams = item.get("gramWeight", 0)
        if label == USUAL_SERVING:
            usual = grams
        if label and not any(part in label for part in SKIPPED_PORTIONS):
            portions.append(portion(re.sub(r"^1 |, NS as to [^,]*", "", label).strip(), grams))
    portions = unique_portions(portions)
    if usual:
        match = next((p for p in portions if abs(p["grams"] - usual) <= 0.6), None)
        if match:
            portions.remove(match)
        portions.insert(0, match or portion("serving", usual))
    return portions or [portion("100 g", 100)]


def legacy_portions(food, name):
    """Raw and dry foods are weighed, so they start with 100 g. Sugars, flours and powders keep their cup or spoon."""
    portions = [portion("100 g", 100)] if re.search(r"\b(raw|dry)\b", name) else []
    for item in sorted(food["foodPortions"], key=lambda p: (p.get("sequenceNumber", 0), p["id"])):
        unit = item["measureUnit"]["name"]
        words = [unit if unit != "undetermined" else "", item.get("modifier", "")]
        label = " ".join(word for word in words if word).strip()
        amount = item.get("amount") or 1
        if label and not any(part in label for part in SKIPPED_PORTIONS) \
                and not SKIPPED_LEGACY_PORTIONS.search(label):
            portions.append(portion(re.sub(r"\s+", " ", label), item["gramWeight"] / amount))
    return unique_portions(portions) or [portion("100 g", 100)]


def entry(food, name, words, portions, is_common):
    result = {"id": f"usda:{food['fdcId']}", "name": name, "per100g": nutrients(food), "portions": portions}
    if words:
        result["searchWords"] = words
    if is_common:
        result["isCommon"] = True
    return result


def extra_words(food):
    """The survey's 'Additional Description' text, as lowercase words that aren't in the name yet."""
    text = " ".join(
        str(a["value"]) for a in food["foodAttributes"]
        if a.get("foodAttributeType", {}).get("name") == "Additional Description"
    )
    return [word for word in split_words(text) if word not in NOISE_WORDS]


def is_skipped(food):
    name = food["description"]
    return (
        food["wweiaFoodCategory"]["wweiaFoodCategoryDescription"].startswith(SKIPPED_CATEGORIES)
        or name.startswith(SKIPPED_NAME_STARTS)
        or any(part in name for part in SKIPPED_NAME_PARTS)
        or nutrients(food) is None
    )


def main():
    if len(sys.argv) != 3:
        sys.exit("Usage: build_foods.py <survey zip> <sr legacy zip>")
    common = load_picks("common_foods.csv")
    raw = load_picks("raw_foods.csv")
    survey = {f["fdcId"]: f for f in load_zip(sys.argv[1]) if not is_skipped(f)}
    legacy = {f["fdcId"]: f for f in load_zip(sys.argv[2]) if nutrients(f) is not None}

    missing = sorted(set(common) - set(survey)) + sorted(set(raw) - set(legacy))
    if missing:
        sys.exit(f"These CSV ids aren't in the data (or have no main values): {missing}")

    entries = []
    used_names = set()

    # Picked foods go first, so a plain food with the same name is the one that gets dropped.
    for picks, foods, portions_of, is_common in (
        (common, survey, survey_portions, True), (raw, legacy, legacy_portions, False)
    ):
        for fdc_id in sorted(picks):
            name, words = picks[fdc_id]
            if name.lower() in used_names:
                sys.exit(f"Two picked foods are called {name!r}")
            used_names.add(name.lower())
            food = foods[fdc_id]
            if is_common:
                words = words + extra_words(food)
            entries.append(entry(food, name, unique_words(words, name), portions_of(food, name), is_common))

    for fdc_id in sorted(set(survey) - set(common)):
        food = survey[fdc_id]
        name = clean_name(food["description"])
        if name.lower() in used_names:
            continue
        used_names.add(name.lower())
        entries.append(entry(food, name, unique_words(extra_words(food), name), survey_portions(food, name), False))

    entries.sort(key=lambda e: e["id"])
    lines = ",\n".join(json.dumps(e, ensure_ascii=False, separators=(",", ":")) for e in entries)
    OUTPUT.write_text(f"[\n{lines}\n]\n", encoding="utf-8")
    size = OUTPUT.stat().st_size / 1_000_000
    print(f"Kept {len(entries)} foods ({len(common)} common, {len(raw)} raw or dry), {size:.2f} MB")


def split_words(text):
    """Same rule as FoodSearch: apostrophes vanish, anything else that isn't a letter or number splits."""
    return re.findall(r"[^\W_]+", re.sub(r"['\u2019]", "", text.lower()))


def unique_words(words, name):
    seen = set(split_words(name))
    return [w for w in words if not (w in seen or seen.add(w))]


if __name__ == "__main__":
    main()
