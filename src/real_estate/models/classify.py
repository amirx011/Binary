"""پیش‌بینی بازه قیمتی یک ملک با مدل دسته‌بندی.

حالت تعاملی:
    uv run python -m real_estate.models.classify

حالت خط فرمان:
    uv run python -m real_estate.models.classify --city tehran --size 100 --rooms 2 --year 1395

متن آزاد (فارسی یا انگلیسی):
    uv run python -m real_estate.models.classify --text "خانه ۱۰۰ متری تهران"
    uv run python -m real_estate.models.classify --text "2 bedroom apartment 85 m2 in Tehran with parking"
"""

from __future__ import annotations

import argparse
import re

import joblib
import numpy as np
import pandas as pd

from real_estate.config import CATEGORICAL_FEATURES, CLASSIFIER_PATH, FEATURE_COLUMNS
from real_estate.data.load import clean
from real_estate.features.target import (
    format_toman,
    format_toman_en,
    price_range_labels,
)

CITY_MAP = {
    "تهران": "tehran",
    "کرج": "karaj",
    "مشهد": "mashhad",
    "اصفهان": "isfahan",
    "شیراز": "shiraz",
    "تبریز": "tabriz",
    "اهواز": "ahvaz",
    "قم": "qom",
    "رشت": "rasht",
    "کیش": "kish",
    "کرمان": "kerman",
    "یزد": "yazd",
    "اردبیل": "ardabil",
    "همدان": "hamedan",
    "کرمانشاه": "kermanshah",
    "ارومیه": "urmia",
    "زاهدان": "zahedan",
    "بندرعباس": "bandar-abbas",
    "ساری": "sari",
    "گرگان": "gorgan",
    "قزوین": "qazvin",
    "خرم‌آباد": "khorramabad",
    "سنندج": "sanandaj",
    "اراک": "arak",
    "بوشهر": "bushehr",
    "بیرجند": "birjand",
    "نوشهر": "nowshahr",
    "چالوس": "chalous",
    "رامسر": "ramsar",
    "فولادشهر": "foolad-shahr",
    "پرند": "parand-city",
    "پردیس": "pardis-city",
    "اندیشه": "andisheh-new-town",
    "شهریار": "shahriar-city",
    "اسلامشهر": "eslamshahr",
    "ورامین": "varamin",
    "پاکدشت": "pakdasht-city",
    "رباط‌کریم": "robat-karim",
    "مرند": "marand",
    "مراغه": "maragheh",
    "نجف‌آباد": "najafabad",
    "خمینی‌شهر": "khomeyni-shahr",
    "شاهین‌شهر": "shahin-shahr",
    "قدس": "qods",
    "ملارد": "malard",
    "نسیم‌شهر": "nasimshahr",
    "گلستان": "golestan",
    "بهارستان": "baharestan",
    "شهرکرد": "shahrekord",
    "بجنورد": "bojnurd",
    "خوی": "khoy",
    "زنجان": "zanjan",
    "قائم‌شهر": "qaem-shahr",
    "لاهیجان": "lahijan",
    "آمل": "amol",
    "بابل": "babol",
    "بابلسر": "babolsar",
    "تنکابن": "tonekabon",
    "انزلی": "bandar-anzali",
    "آبادان": "abadan",
    "دزفول": "dezful",
    "اندیمشک": "andimeshk",
    "ایلام": "ilam",
    "یاسوج": "yasuj",
    "بندرلنگه": "bandar-lengeh",
    "میناب": "minab",
    "جهرم": "jahrom",
    "فسا": "fasa",
    "مرودشت": "marvdasht",
    "کازرون": "kazerun",
    "بروجرد": "borujerd",
    "دورود": "dorud",
    "ملایر": "malayer",
    "ساوه": "saveh",
}

PROPERTY_MAP = {
    "apartment": "apartment-sell",
    "flat": "apartment-sell",
    "villa": "house-villa-sell",
    "house": "house-villa-sell",
    "آپارتمان": "apartment-sell",
    "ویلا": "house-villa-sell",
    "خانه": "house-villa-sell",
    "plot": "plot-old",
    "land": "plot-old",
    "زمین": "plot-old",
    "shop": "shop-sell",
    "store": "shop-sell",
    "مغازه": "shop-sell",
    "office": "office-sell",
    "دفتر": "office-sell",
    "presell": "presell",
    "presale": "presell",
    "پیش فروش": "presell",
    "پیش‌فروش": "presell",
    "partnership": "partnership",
    "مشارکت": "partnership",
}

# Matches the cat3 -> cat2 relation in the Divar dataset. cat2 is a model
# feature, so a shop listed as residential-sell would feed garbage to the
# target encoder.
CAT2_BY_CAT3 = {
    "apartment-sell": "residential-sell",
    "house-villa-sell": "residential-sell",
    "plot-old": "residential-sell",
    "shop-sell": "commercial-sell",
    "office-sell": "commercial-sell",
    "industry-agriculture-business-sell": "commercial-sell",
    "presell": "real-estate-services",
    "partnership": "real-estate-services",
}


_DIGITS = str.maketrans(
    "۰۱۲۳۴۵۶۷۸۹٠١٢٣٤٥٦٧٨٩",
    "01234567890123456789",
)


def _normalize(text: str) -> str:
    text = str(text).strip().lower().translate(_DIGITS)
    return text.replace("ي", "ی").replace("ك", "ک").replace("\u200c", "")


def _city_key(text: str) -> str:
    return re.sub(r"[\s\-_]+", "", _normalize(text))


_CITY_LOOKUP = {_city_key(name): slug for name, slug in CITY_MAP.items()}


def resolve_city(value: str) -> str:
    if not value:
        return "tehran"
    if value.isascii():
        return value.strip().lower().replace(" ", "-")
    return _CITY_LOOKUP.get(_city_key(value), value.strip())


def resolve_property(value: str) -> str:
    if not value:
        return "apartment-sell"
    key = _normalize(value)
    return PROPERTY_MAP.get(key, value.strip())


_SIZE_RE = re.compile(
    r"(\d+(?:\.\d+)?)\s*"
    r"(?:متر\s*مربع|مترمربع|متری|متر|m2|m²|sqm|square\s*met(?:er|re)s?|met(?:er|re)s?)"
)
_ROOMS_RE = re.compile(
    r"(\d+)\s*(?:خواب(?:ه)?|اتاق|bed\s*rooms?|bedrooms?|beds?|rooms?)"
)
_YEAR_RE = re.compile(
    r"(?:سال\s*(?:ساخت|سازه)?|ساخت|built(?:\s*in)?|year)\s*[:=]?\s*(\d{4})"
)
_YEAR_AFTER_RE = re.compile(r"(\d{4})\s*(?:ساخت|built)")
_FLOOR_RE = re.compile(r"(?:طبقه|floor)\s*[:=]?\s*(-?\d+)")

_CITY_KEYS = sorted(
    ((_city_key(name), slug) for name, slug in CITY_MAP.items()),
    key=lambda item: len(item[0]),
    reverse=True,
)
_CITY_SLUGS = sorted(
    ((_city_key(slug), slug) for slug in set(CITY_MAP.values())),
    key=lambda item: len(item[0]),
    reverse=True,
)


def _compact(text: str) -> str:
    return re.sub(r"[\s\-_،,.;:()]+", "", _normalize(text))


def _find_city(text: str) -> str:
    compact = _compact(text)
    for key, slug in _CITY_KEYS:
        if len(key) >= 3 and key in compact:
            return slug
    for key, slug in _CITY_SLUGS:
        if len(key) >= 3 and key in compact:
            return slug
    for key, slug in _CITY_KEYS:
        if key == compact:
            return slug
    return "tehran"


def _amenity_flag(text: str, words: tuple[str, ...]) -> str:
    """Return "true", "false" (explicitly negated), or "nan" (not mentioned)."""
    negations = ("بدون", "no ", "without", "non-", "بدونِ")
    for word in words:
        start = text.find(word)
        while start != -1:
            tail = text[max(0, start - 16):start][-12:]
            if any(negation in tail for negation in negations):
                return "false"
            return "true"
    return "nan"


def parse_listing_text(text: str) -> dict:
    """Parse a short Persian/English listing sentence into build_listing kwargs.

    Examples:
        "خانه ۱۰۰ متری تهران"
        "2 bedroom apartment 85 m2 in Tehran with parking and elevator"
    """
    normalized = _normalize(text)
    size_match = _SIZE_RE.search(normalized)
    if size_match is None:
        raise ValueError(
            "متراژ خانه را پیدا نکردم؛ مثلاً بنویس «خانه ۱۰۰ متری تهران».\n"
            'Could not find the building size; try "100 m2 apartment in Tehran".'
        )
    size = float(size_match.group(1))

    rooms_match = _ROOMS_RE.search(normalized)
    rooms = rooms_match.group(1) if rooms_match else "2"

    year = "1395"
    year_match = _YEAR_RE.search(normalized) or _YEAR_AFTER_RE.search(normalized)
    if year_match is not None:
        year_value = int(year_match.group(1))
        if 1900 <= year_value <= 2100:
            year_value -= 621
        if 1200 <= year_value <= 1500:
            year = str(year_value)

    floor = "0"
    floor_match = _FLOOR_RE.search(normalized)
    if floor_match is not None:
        floor = floor_match.group(1)
    elif "همکف" in normalized or "ground floor" in normalized:
        floor = "0"

    if re.search(r"ویلا|villa|حیاط|yard", normalized):
        property_slug = "house-villa-sell"
    else:
        # "خانه" in everyday Persian usually means "home", not the Divar
        # house/villa category, so it stays an apartment unless "ویلا" is said.
        property_slug = "apartment-sell"

    elevator = _amenity_flag(normalized, ("آسانسور", "elevator", "lift"))
    parking = _amenity_flag(normalized, ("پارکینگ", "parking", "garage"))
    warehouse = _amenity_flag(normalized, ("انباری", "storage", "warehouse"))

    return {
        "city": _find_city(normalized),
        "size": size,
        "rooms": rooms,
        "year": year,
        "floor": floor,
        "property_slug": property_slug,
        "elevator": elevator,
        "parking": parking,
        "warehouse": warehouse,
    }


def build_listing(
    city: str,
    size: float,
    rooms: str = "2",
    year: str = "1395",
    floor: str = "0",
    neighborhood: str | None = None,
    property_slug: str = "apartment-sell",
    elevator: str = "false",
    parking: str = "false",
    warehouse: str = "false",
    land_size: float | None = None,
    total_floors: str | None = None,
    unit_per_floor: str | None = None,
    balcony: str = "nan",
    rebuilt: str = "nan",
    pool: str = "nan",
    business_deed: str = "nan",
) -> pd.DataFrame:
    row = {column: np.nan for column in FEATURE_COLUMNS}
    row.update(
        {
            "cat2_slug": CAT2_BY_CAT3.get(property_slug, "residential-sell"),
            "cat3_slug": property_slug,
            "city_slug": city,
            "neighborhood_slug": neighborhood or np.nan,
            "building_size": float(size),
            "land_size": float(land_size) if land_size is not None else np.nan,
            "rooms_count": str(rooms),
            "construction_year": str(year),
            "floor": str(floor),
            "total_floors_count": str(total_floors) if total_floors is not None else np.nan,
            "unit_per_floor": str(unit_per_floor) if unit_per_floor is not None else np.nan,
            "has_elevator": elevator,
            "has_parking": parking,
            "has_warehouse": warehouse,
            "has_balcony": balcony,
            "is_rebuilt": rebuilt,
            "has_pool": pool,
            "has_business_deed": business_deed,
            "user_type": "شخصی",
        }
    )
    return pd.DataFrame([row])


def _class_labels(artifact: dict) -> tuple[list[str], list[str]]:
    labels_fa = list(artifact.get("class_labels") or [])
    if not labels_fa:
        edges = np.array(artifact["bin_edges"], dtype="float64")
        labels_fa = price_range_labels(edges, lang="fa")
    labels_en = list(artifact.get("class_labels_en") or [])
    if not labels_en:
        edges = np.array(artifact["bin_edges"], dtype="float64")
        labels_en = price_range_labels(edges, lang="en")
    return labels_fa, labels_en


def predict_listing(listing: pd.DataFrame, artifact: dict) -> dict:
    cleaned = clean(listing)
    features = artifact["features"]
    X = cleaned.reindex(columns=features)
    for column in CATEGORICAL_FEATURES:
        if column in X.columns:
            X[column] = X[column].astype("object")

    raw_probabilities = artifact["pipeline"].predict_proba(X)[0]
    classes = artifact["pipeline"].named_steps["model"].classes_
    labels_fa, labels_en = _class_labels(artifact)
    probabilities = np.zeros(len(labels_fa), dtype="float64")
    for class_id, probability in zip(classes, raw_probabilities):
        probabilities[int(class_id)] = probability

    best = int(np.argmax(probabilities))
    stats = artifact["class_stats"]
    medians = np.array([item["median"] for item in stats], dtype="float64")
    valid = np.isfinite(medians)
    weight = probabilities[valid].sum()
    estimated = float(np.sum(probabilities[valid] * medians[valid]) / weight) if weight > 0 else float("nan")

    return {
        "class_id": best,
        "label": labels_fa[best],
        "label_fa": labels_fa[best],
        "label_en": labels_en[best],
        "probability": float(probabilities[best]),
        "estimated_price": estimated,
        "typical_low": float(stats[best].get("tip_low", medians[best])),
        "typical_high": float(stats[best].get("tip_high", medians[best])),
        "probabilities": probabilities,
    }


def print_result(result: dict, artifact: dict, lang: str = "fa") -> None:
    labels_fa, labels_en = _class_labels(artifact)
    labels = labels_en if lang == "en" else labels_fa
    if lang == "en":
        print("\n=== Result ===")
        print(f"Price range:      {result['label_en']}")
        if "typical_low" in result:
            print(
                "Typical range:    "
                f"{format_toman_en(result['typical_low'])} to "
                f"{format_toman_en(result['typical_high'])}"
            )
        print(f"Range probability: {result['probability'] * 100:.1f}%")
        print(f"Estimated price:  {format_toman_en(result['estimated_price'])}")
        print("\nProbability distribution:")
    else:
        print("\n=== نتیجه ===")
        print(f"بازه قیمتی: {result['label_fa']}")
        if "typical_low" in result:
            print(
                "محدوده معمول: "
                f"{format_toman(result['typical_low'])} تا "
                f"{format_toman(result['typical_high'])} تومان"
            )
        print(f"احتمال این بازه: {result['probability'] * 100:.1f}%")
        print(f"برآورد تقریبی: {format_toman(result['estimated_price'])} تومان")
        print("\nتوزیع احتمال:")

    order = np.argsort(result["probabilities"])[::-1]
    for index in order:
        print(f"  {labels[index]}: {result['probabilities'][index] * 100:.1f}%")

    if lang == "en":
        print("\nNote: the model predicts a price range, not an exact price.")
    else:
        print("\nتوجه: خروجی مدل یک بازه قیمتی است، نه قیمت دقیق.")


def _ask(prompt: str, default: str | None = None) -> str:
    suffix = f" [{default}]" if default not in (None, "") else ""
    value = input(f"{prompt}{suffix}: ").strip()
    return value or (default or "")


def _ask_float(prompt: str, default: float | None = None, lang: str = "fa") -> float:
    while True:
        value = _ask(prompt, str(default) if default is not None else None)
        try:
            number = float(value.translate(_DIGITS).replace(",", ""))
        except ValueError:
            print("عدد معتبر وارد کن." if lang == "fa" else "Enter a valid number.")
            continue
        if number > 0:
            return number
        print("مقدار باید بزرگ‌تر از صفر باشد." if lang == "fa" else "Value must be greater than zero.")


def _ask_yes_no(prompt: str, default: str = "n", lang: str = "fa") -> str:
    while True:
        value = _ask(prompt + " (y/n)", default).lower()
        if value in {"y", "yes", "بله", "true", "1"}:
            return "true"
        if value in {"n", "no", "خیر", "false", "0"}:
            return "false"
        print("y یا n وارد کن." if lang == "fa" else "Enter y or n.")


def interactive(artifact: dict, lang: str = "fa") -> dict:
    if lang == "en":
        print("Enter property details (Enter = default).")
        city = resolve_city(_ask("City", "Tehran"))
        size = _ask_float("Building size (m²)", lang=lang)
        rooms = _ask("Bedrooms", "2")
        year = _ask("Construction year (Jalali)", "1395")
        floor = _ask("Floor", "0")
        neighborhood = _ask("Neighborhood (optional)", "") or None
        property_slug = resolve_property(_ask("Property type: apartment/villa", "apartment"))
        elevator = _ask_yes_no("Elevator?", lang=lang)
        parking = _ask_yes_no("Parking?", lang=lang)
        warehouse = _ask_yes_no("Storage?", lang=lang)
    else:
        print("جزئیات ملک را وارد کن (Enter = مقدار پیش‌فرض).")
        city = resolve_city(_ask("شهر", "تهران"))
        size = _ask_float("متراژ بنا (متر)", lang=lang)
        rooms = _ask("تعداد خواب", "2")
        year = _ask("سال ساخت (شمسی)", "1395")
        floor = _ask("طبقه", "0")
        neighborhood = _ask("محله (اختیاری)", "") or None
        property_slug = resolve_property(_ask("نوع ملک: apartment/villa", "apartment"))
        elevator = _ask_yes_no("آسانسور؟", lang=lang)
        parking = _ask_yes_no("پارکینگ؟", lang=lang)
        warehouse = _ask_yes_no("انباری؟", lang=lang)

    listing = build_listing(
        city=city,
        size=size,
        rooms=rooms,
        year=year,
        floor=floor,
        neighborhood=neighborhood,
        property_slug=property_slug,
        elevator=elevator,
        parking=parking,
        warehouse=warehouse,
    )
    return predict_listing(listing, artifact)


def parse_args(argv=None) -> argparse.Namespace:
    parser = argparse.ArgumentParser(description="پیش‌بینی بازه قیمتی ملک / Property price range")
    parser.add_argument("--city", default=None, help="شهر (فارسی یا slug) / city name or slug")
    parser.add_argument("--size", type=float, default=None, help="متراژ بنا / building size")
    parser.add_argument(
        "--text",
        default=None,
        help='متن آگهی، مثلاً "خانه ۱۰۰ متری تهران" / free-text listing',
    )
    parser.add_argument("--rooms", default="2", help="تعداد خواب / bedrooms")
    parser.add_argument("--year", default="1395", help="سال ساخت شمسی / Jalali year")
    parser.add_argument("--floor", default="0", help="طبقه / floor")
    parser.add_argument("--neighborhood", default=None, help="محله / neighborhood")
    parser.add_argument(
        "--property",
        default="apartment",
        help="apartment، villa، plot، shop، office، presell / property type",
    )
    parser.add_argument("--land-size", type=float, default=None, help="متراژ زمین / land size")
    parser.add_argument("--total-floors", default=None, help="تعداد کل طبقات / total floors")
    parser.add_argument("--unit-per-floor", default=None, help="واحد در هر طبقه / units per floor")
    parser.add_argument("--elevator", choices=["y", "n"], default="n")
    parser.add_argument("--parking", choices=["y", "n"], default="n")
    parser.add_argument("--warehouse", choices=["y", "n"], default="n")
    parser.add_argument("--balcony", choices=["y", "n"], default=None)
    parser.add_argument("--rebuilt", choices=["y", "n"], default=None)
    parser.add_argument("--pool", choices=["y", "n"], default=None)
    parser.add_argument("--business-deed", choices=["y", "n"], default=None)
    parser.add_argument("--lang", choices=["fa", "en"], default="fa", help="زبان خروجی / output language")
    return parser.parse_args(argv)


def main(argv=None) -> None:
    args = parse_args(argv)

    if not CLASSIFIER_PATH.exists():
        raise SystemExit(
            "مدل دسته‌بندی پیدا نشد.\nاول این را اجرا کن:\n  make train-classifier"
        )

    artifact = joblib.load(CLASSIFIER_PATH)

    if args.text:
        try:
            listing = build_listing(**parse_listing_text(args.text))
        except ValueError as exc:
            raise SystemExit(str(exc)) from exc
        result = predict_listing(listing, artifact)
    elif args.size is None:
        result = interactive(artifact, lang=args.lang)
    else:
        def flag(value):
            return "nan" if value is None else ("true" if value == "y" else "false")

        listing = build_listing(
            city=resolve_city(args.city or "tehran"),
            size=args.size,
            rooms=args.rooms,
            year=args.year,
            floor=args.floor,
            neighborhood=args.neighborhood,
            property_slug=resolve_property(args.property),
            elevator="true" if args.elevator == "y" else "false",
            parking="true" if args.parking == "y" else "false",
            warehouse="true" if args.warehouse == "y" else "false",
            land_size=args.land_size,
            total_floors=args.total_floors,
            unit_per_floor=args.unit_per_floor,
            balcony=flag(args.balcony),
            rebuilt=flag(args.rebuilt),
            pool=flag(args.pool),
            business_deed=flag(args.business_deed),
        )
        result = predict_listing(listing, artifact)

    print_result(result, artifact, lang=args.lang)


if __name__ == "__main__":
    main()
