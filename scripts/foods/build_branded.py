#!/usr/bin/env python3
# scripts/foods/build_branded.py — builds the bundled branded.json from a USDA branded foods download.
#
# Usage (rules are in state/plan.md 2.11 "Branded file rules"):
#   python3 -I scripts/foods/build_branded.py <unzipped FDC branded folder> <output branded.json>
#
# The folder comes from https://fdc.nal.usda.gov/fdc-datasets/ and stays outside the repo:
#   FoodData_Central_branded_food_csv_2024-10-31.zip
# The script never downloads anything. Python standard library only.
# The same input always gives the same file.
import csv
import json
import re
import sys
from pathlib import Path

MAIN_NUTRIENTS = {"1008": "kcal", "1003": "protein", "1005": "carbs", "1004": "fat"}
OPTIONAL_NUTRIENTS = {"1079": "fiber", "2000": "sugar", "1258": "satFat", "1093": "sodiumMg"}
WANTED_NUTRIENTS = {**MAIN_NUTRIENTS, **OPTIONAL_NUTRIENTS}

MAX_ROWS = 100_000
MAX_BYTES = 12_000_000
MAX_NAME = 80
MAX_BRAND = 40


def tidy(number):
    """Two decimals are plenty per 100 g. Whole numbers lose their '.0' to keep the file small."""
    value = round(float(number), 2)
    return int(value) if value == int(value) else value


def number(text):
    try:
        return float(text)
    except (TypeError, ValueError):
        return None


def sentence_case(text):
    """When the whole text is in capitals, lower it and capitalise only the first letter."""
    text = re.sub(r"\s+", " ", text).strip()
    letters = [c for c in text if c.isalpha()]
    if letters and all(c.isupper() for c in letters):
        text = text.lower()
        for i, c in enumerate(text):
            if c.isalpha():
                return text[:i] + c.upper() + text[i + 1:]
    return text


def clean_name(description):
    return sentence_case(description)[:MAX_NAME].strip()


def clean_brand(row):
    raw = row["brandName"].strip() or row["brandOwner"].strip()
    return sentence_case(raw)[:MAX_BRAND].strip()


def barcode13(gtin):
    """Digits only, leading zeros removed, then 13 digits. Anything longer than 13 digits is dropped."""
    gtin = gtin.strip()
    if not gtin or not gtin.isdigit():
        return None
    digits = gtin.lstrip("0")
    if len(digits) > 13:
        return None
    return digits.zfill(13)


def valid_nutrients(values):
    """Rule 3: real numbers in range, and the macros roughly add up to the calories."""
    if any(name not in values for name in MAIN_NUTRIENTS.values()):
        return False
    kcal = values["kcal"]
    protein, carbs, fat = values["protein"], values["carbs"], values["fat"]
    if kcal < 0 or kcal > 900:
        return False
    if any(v < 0 or v > 100 for v in (protein, carbs, fat)):
        return False
    if protein + carbs + fat > 105:
        return False
    calculated = 4 * protein + 4 * carbs + 9 * fat
    difference = abs(calculated - kcal)
    if difference > 0.35 * kcal and difference > 40:
        return False
    return True


def load_products(branded_path):
    """Rule 2 on branded_food.csv. Returns fdc_id -> raw fields, printing the count kept."""
    products = {}
    read = 0
    with open(branded_path, newline="", encoding="utf-8") as file:
        for row in csv.DictReader(file):
            read += 1
            if row["market_country"].strip() != "United States":
                continue
            if row["discontinued_date"].strip():
                continue
            code = barcode13(row["gtin_upc"])
            if code is None:
                continue
            unit = row["serving_size_unit"].strip().lower()
            if unit not in ("g", "grm", "ml", "mlt"):
                continue
            serving = number(row["serving_size"])
            if serving is None or serving <= 0 or serving > 1000:
                continue
            fdc_id = int(row["fdc_id"])
            products[fdc_id] = {
                "fdc_id": fdc_id,
                "barcode": code,
                "description": "",
                "brandName": row["brand_name"],
                "brandOwner": row["brand_owner"],
                "modified": row["modified_date"].strip(),
                "serving": serving,
                "liquid": 1 if unit in ("ml", "mlt") else 0,
                "label": row["household_serving_fulltext"].strip(),
            }
    print(f"Rule 2: read {read} rows, kept {len(products)} products (US, not discontinued, barcode, serving)")
    return products


def load_descriptions(food_path, products):
    """Fill descriptions from food.csv for the products that are still candidates."""
    found = 0
    with open(food_path, newline="", encoding="utf-8") as file:
        reader = csv.reader(file)
        next(reader, None)
        for row in reader:
            if len(row) < 3:
                continue
            try:
                fdc_id = int(row[0])
            except ValueError:
                continue
            product = products.get(fdc_id)
            if product is not None:
                product["description"] = row[2]
                found += 1
    print(f"Rule 2: descriptions found for {found} products")
    return found


def load_nutrients(nutrient_path, products):
    """Fill per-100 g values from food_nutrient.csv for the products that are still candidates."""
    found = 0
    with open(nutrient_path, newline="", encoding="utf-8") as file:
        reader = csv.reader(file)
        next(reader, None)
        for row in reader:
            if len(row) < 4 or row[2] not in WANTED_NUTRIENTS:
                continue
            try:
                fdc_id = int(row[1])
            except ValueError:
                continue
            product = products.get(fdc_id)
            if product is None:
                continue
            value = number(row[3])
            if value is None:
                continue
            values = product.setdefault("nutrients", {})
            if WANTED_NUTRIENTS[row[2]] not in values:
                values[WANTED_NUTRIENTS[row[2]]] = value
                found += 1
    print(f"Rule 2: nutrient values found: {found}")
    return found


def make_row(product):
    """Rules 3, 5 and 6: one [gtin13, name, brand, ...] row, or None when the row fails."""
    values = product.get("nutrients", {})
    if not valid_nutrients(values):
        return None
    name = clean_name(product["description"])
    if not name:
        return None
    brand = clean_brand(product)
    label = product["label"]
    if not (3 <= len(label) <= 40):
        label = "serving"
    return [
        product["barcode"],
        name,
        brand,
        tidy(values["kcal"]),
        tidy(values["protein"]),
        tidy(values["carbs"]),
        tidy(values["fat"]),
        tidy(values["fiber"]) if "fiber" in values else None,
        tidy(values["sugar"]) if "sugar" in values else None,
        tidy(values["satFat"]) if "satFat" in values else None,
        tidy(values["sodiumMg"]) if "sodiumMg" in values else None,
        tidy(product["serving"]),
        label,
        product["liquid"],
    ]


def serialize(rows):
    lines = ",\n".join(json.dumps(row, ensure_ascii=False, separators=(",", ":")) for row in rows)
    return f'{{"v":1,"rows":[\n{lines}\n]}}\n'


def main():
    if len(sys.argv) != 3:
        sys.exit("Usage: build_branded.py <FDC branded folder> <output branded.json>")
    source = Path(sys.argv[1])
    output = Path(sys.argv[2])

    products = load_products(source / "branded_food.csv")
    load_descriptions(source / "food.csv", products)
    load_nutrients(source / "food_nutrient.csv", products)

    # Rules 3, 5 and 6, with the newest date and id kept for sorting.
    candidates = []
    failed = 0
    for product in products.values():
        row = make_row(product)
        if row is None:
            failed += 1
            continue
        candidates.append((product["modified"], product["fdc_id"], row))
    print(f"Rules 2-3: dropped {failed}, kept {len(candidates)} products with usable numbers")

    # Rule 4: one row per barcode, newest modified_date then highest fdc_id.
    by_barcode = {}
    for modified, fdc_id, row in candidates:
        current = by_barcode.get(row[0])
        key = (modified, fdc_id)
        if current is None or key > (current[0], current[1]):
            by_barcode[row[0]] = (modified, fdc_id, row)
    print(f"Rule 4 (one per barcode): kept {len(by_barcode)}")
    candidates = list(by_barcode.values())

    # Rule 4: modified in 2021 or later.
    candidates = [c for c in candidates if c[0] >= "2021-01-01"]
    print(f"Rule 4 (modified 2021 or later): kept {len(candidates)}")

    # Rule 4: one row per (brand, name, kcal rounded to the nearest 5), the newest.
    by_product = {}
    for modified, fdc_id, row in candidates:
        kcal_bucket = int(row[3] / 5 + 0.5) * 5
        key = (row[2], row[1], kcal_bucket)
        current = by_product.get(key)
        if current is None or (modified, fdc_id) > (current[0], current[1]):
            by_product[key] = (modified, fdc_id, row)
    print(f"Rule 4 (one per brand, name and kcal): kept {len(by_product)}")
    candidates = list(by_product.values())

    # Rule 7: at most 100,000 rows, dropping the oldest first (then the lowest fdc_id).
    candidates.sort(key=lambda c: (c[0], c[1]))
    if len(candidates) > MAX_ROWS:
        print(f"Rule 7 (size): dropped {len(candidates) - MAX_ROWS} oldest rows over {MAX_ROWS}")
        candidates = candidates[len(candidates) - MAX_ROWS:]

    # Rule 7: at most 12 MB. Drop the oldest rows one by one (by prefix) until it fits.
    rows = [c[2] for c in candidates]
    serialized_rows = [json.dumps(row, ensure_ascii=False, separators=(",", ":")) for row in rows]
    overhead = len('{"v":1,"rows":[\n\n]}\n'.encode("utf-8"))
    total = overhead + sum(len(s.encode("utf-8")) for s in serialized_rows) + 2 * max(len(rows) - 1, 0)
    start = 0
    while total > MAX_BYTES and start < len(rows):
        total -= len(serialized_rows[start].encode("utf-8")) + 2
        start += 1
    if start:
        print(f"Rule 7 (12 MB): dropped {start} oldest rows over the size limit")
    rows = rows[start:]

    # Rule 8: sorted by barcode.
    rows.sort(key=lambda r: r[0])
    text = serialize(rows)
    size = len(text.encode("utf-8"))
    if size > MAX_BYTES:
        sys.exit(f"File is {size} bytes, over the {MAX_BYTES} byte limit")
    output.write_text(text, encoding="utf-8")
    print(f"Rule 7-8: wrote {len(rows)} rows, {size / 1_000_000:.2f} MB to {output}")


if __name__ == "__main__":
    main()
