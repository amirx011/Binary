"""خواندن و پاک‌سازی داده خام."""

from __future__ import annotations

import re
from pathlib import Path

import numpy as np
import pandas as pd

from real_estate.config import (
    BOOLEAN_FEATURES,
    CATEGORICAL_FEATURES,
    NUMERIC_FEATURES,
    RAW_ARCHIVE_PATH,
    RAW_DATA_PATH,
    RAW_DIR,
    READ_COLUMNS,
    TARGET,
)

# ارقام فارسی/عربی -> انگلیسی
_DIGIT_TABLE = str.maketrans(
    "۰۱۲۳۴۵۶۷۸۹٠١٢٣٤٥٦٧٨٩",
    "01234567890123456789",
)

# حذف جداکننده‌های هزارگان و فاصله‌ها
_SEPARATORS = re.compile(r"[,\u066c\u060c\s\u200c]")

_ROOMS_MAP = {
    "بدون": 0,
    "بدون اتاق": 0,
    "یک": 1,
    "دو": 2,
    "سه": 3,
    "چهار": 4,
    "پنج": 5,
    "پنج یا بیشتر": 5,
    "شش": 6,
}

_FLOOR_MAP = {
    "همکف": 0,
    "زیر همکف": -1,
}

_TRUE_VALUES = {"true", "1", "1.0", "بله", "دارد", "yes"}
_FALSE_VALUES = {"false", "0", "0.0", "خیر", "ندارد", "no"}


def to_number(series: pd.Series) -> pd.Series:
    """تبدیل ستون متنی دارای ارقام فارسی و کاما به عدد اعشاری."""
    text = series.astype("string").str.translate(_DIGIT_TABLE)
    text = text.str.replace(_SEPARATORS, "", regex=True)
    text = text.replace("", pd.NA)
    return pd.to_numeric(text, errors="coerce").astype("float64")


def parse_bool(series: pd.Series) -> pd.Series:
    """تبدیل true/false/بله/خیر به 1/0 (خالی -> NaN)."""
    text = series.astype("string").str.strip().str.lower().fillna("")
    values = text.map(
        lambda v: 1.0 if v in _TRUE_VALUES else (0.0 if v in _FALSE_VALUES else np.nan)
    )
    return values.astype("float64")


def _parse_rooms(series: pd.Series) -> pd.Series:
    text = series.astype("string").str.strip().str.translate(_DIGIT_TABLE)
    mapped = text.map(_ROOMS_MAP)
    numeric = pd.to_numeric(text, errors="coerce")
    return mapped.fillna(numeric).astype("float64")


def _parse_floor(series: pd.Series) -> pd.Series:
    text = series.astype("string").str.strip().str.translate(_DIGIT_TABLE)
    mapped = text.map(_FLOOR_MAP)
    numeric = pd.to_numeric(text, errors="coerce")
    return mapped.fillna(numeric).astype("float64")


def resolve_raw_path(path=None) -> Path:
    """پیدا کردن فایل داده: اول CSV ساده، بعد نسخه فشرده (xz/gz/zip)."""
    if path is not None:
        resolved = Path(path)
        if not resolved.exists():
            raise FileNotFoundError(f"فایل داده پیدا نشد: {resolved}")
        return resolved

    candidates = [
        RAW_DATA_PATH,
        RAW_ARCHIVE_PATH,
        RAW_DIR / "real_estate_ads.csv.gz",
        RAW_DIR / "real_estate_ads.csv.zip",
        RAW_DIR / "real_estate_ads.csv.zst",
        RAW_DIR / "real_estate_ads.csv.bz2",
    ]
    for candidate in candidates:
        if candidate.exists():
            return candidate

    matches = sorted(RAW_DIR.glob("real_estate_ads*"))
    for match in matches:
        if match.is_file() and match.suffix not in {".md", ".gitkeep"}:
            return match

    raise FileNotFoundError(
        f"فایل داده پیدا نشد در {RAW_DIR}\n"
        "فایل real_estate_ads.csv (یا نسخه .xz آن) را داخل data/raw/ بگذار."
    )


def load_raw(path=None, nrows: int | None = None, usecols=None) -> pd.DataFrame:
    """خواندن CSV خام (ساده یا فشرده). pandas فشرده‌سازی را خودکار باز می‌کند."""
    path = resolve_raw_path(path)
    return pd.read_csv(
        path,
        nrows=nrows,
        usecols=usecols if usecols is not None else READ_COLUMNS,
        low_memory=False,
        encoding="utf-8-sig",
    )


def clean(df: pd.DataFrame) -> pd.DataFrame:
    """نرمال‌سازی ارقام، تبدیل بولین‌ها، ساخت سن بنا و قیمت هر متر."""
    df = df.copy()

    if "created_at_month" in df.columns:
        created = pd.to_datetime(df["created_at_month"], errors="coerce")
        df["created_year"] = created.dt.year.astype("float64")
    else:
        df["created_year"] = np.nan

    for col in NUMERIC_FEATURES:
        if col in df.columns and col not in {"rooms_count", "floor", "building_age"}:
            df[col] = to_number(df[col])

    if TARGET in df.columns:
        df[TARGET] = to_number(df[TARGET])

    if "rooms_count" in df.columns:
        df["rooms_count"] = _parse_rooms(df["rooms_count"])
    if "floor" in df.columns:
        df["floor"] = _parse_floor(df["floor"])

    # ساخت‌سال جلالی است؛ تقریب میلادی = جلالی + 621
    if "construction_year" in df.columns:
        cy = to_number(df["construction_year"])
        solar = (cy >= 1200) & (cy <= 1600)
        gregorian_year = np.where(solar, cy + 621, cy)
        df["building_age"] = (df["created_year"] - gregorian_year).clip(0, 100)
        df["construction_year"] = cy

    for col in BOOLEAN_FEATURES:
        if col in df.columns:
            df[col] = parse_bool(df[col])

    for col in CATEGORICAL_FEATURES:
        if col in df.columns:
            text = df[col].astype("string").str.strip()
            text = text.mask(text.isin(["", "unselect"]))
            # sklearn با StringDtype و pd.NA مشکل دارد؛ object + np.nan امن‌تر است
            df[col] = text.astype("object").where(text.notna(), np.nan)

    _add_derived_features(df)

    if TARGET in df.columns and "building_size" in df.columns:
        size = df["building_size"].replace(0, np.nan)
        df["price_per_meter"] = df[TARGET] / size

    return df


def _numeric_column(df: pd.DataFrame, name: str) -> pd.Series:
    """Return a float column, or an all-NaN one when the input is missing."""
    if name in df.columns:
        return df[name].astype("float64")
    return pd.Series(np.nan, index=df.index, dtype="float64")


def _add_derived_features(df: pd.DataFrame) -> None:
    """Add cross-field features that are cheap at inference time.

    Keep the formulas in sync with `ffi/src/real_estate.c`. All ratios use NaN
    when their inputs are unknown so the model imputer can handle them.
    """
    building_size = _numeric_column(df, "building_size")
    land_size = _numeric_column(df, "land_size")
    safe_size = building_size.mask(building_size <= 0)
    safe_land = land_size.mask(land_size <= 0)

    df["land_to_building_ratio"] = (safe_land / safe_size).clip(0.0, 20.0)

    total_floors = _numeric_column(df, "total_floors_count")
    safe_floors = total_floors.mask(total_floors <= 0)
    df["floor_ratio"] = (_numeric_column(df, "floor") / safe_floors).clip(-1.0, 2.0)

    rooms = _numeric_column(df, "rooms_count")
    room_divisor = rooms.clip(lower=1)
    df["size_per_room"] = (building_size / room_divisor).where(rooms.notna(), np.nan)

    total_area = building_size.fillna(0.0) + land_size.fillna(0.0)
    df["total_area"] = total_area.where(
        building_size.notna() | land_size.notna(), np.nan
    )

    core = pd.DataFrame(
        {
            "elevator": _numeric_column(df, "has_elevator"),
            "parking": _numeric_column(df, "has_parking"),
            "warehouse": _numeric_column(df, "has_warehouse"),
        },
        index=df.index,
    )
    core_known = core.notna().all(axis=1)
    df["has_all_core_amenities"] = np.where(
        core_known,
        core.fillna(0.0).eq(1).all(axis=1).astype("float64"),
        np.nan,
    )

    age = _numeric_column(df, "building_age")
    df["is_new_build"] = np.where(age.notna(), (age <= 2).astype("float64"), np.nan)

    floor = _numeric_column(df, "floor")
    df["is_high_floor"] = np.where(floor.notna(), (floor >= 10).astype("float64"), np.nan)
    df["is_ground_floor"] = np.where(floor.notna(), (floor == 0).astype("float64"), np.nan)

    if "cat3_slug" in df.columns:
        cat3 = df["cat3_slug"].astype("string")
    else:
        cat3 = pd.Series(pd.NA, index=df.index, dtype="string")
    known_type = cat3.notna()
    df["is_apartment"] = cat3.eq("apartment-sell").astype("float64").where(known_type, np.nan)
    df["is_villa"] = cat3.eq("house-villa-sell").astype("float64").where(known_type, np.nan)
    df["is_plot"] = cat3.eq("plot-old").astype("float64").where(known_type, np.nan)
    df["is_commercial"] = (
        cat3.isin(
            [
                "shop-sell",
                "office-sell",
                "industry-agriculture-business-sell",
                "partnership",
            ]
        )
        .astype("float64")
        .where(known_type, np.nan)
    )


def filter_target(
    df: pd.DataFrame,
    min_value: float = 1_000_000,
    upper_quantile: float | None = 0.999,
) -> pd.DataFrame:
    """فقط آگهی‌های فروش با قیمت معتبر نگه داشته می‌شوند."""
    if TARGET not in df.columns:
        raise KeyError(f"ستون هدف «{TARGET}» در داده نیست.")

    mask = df[TARGET].notna() & (df[TARGET] >= min_value)
    df = df.loc[mask].copy()

    if upper_quantile is not None and len(df) > 0:
        upper = df[TARGET].quantile(upper_quantile)
        df = df.loc[df[TARGET] <= upper].copy()

    return df


def load_dataset(
    nrows: int | None = None,
    sample: int | None = None,
    filter_rows: bool = True,
    random_state: int = 42,
) -> pd.DataFrame:
    """خواندن + پاک‌سازی + فیلتر در یک فراخوانی."""
    df = load_raw(nrows=nrows)
    df = clean(df)
    if filter_rows:
        df = filter_target(df)
    if sample is not None and len(df) > sample:
        df = df.sample(n=sample, random_state=random_state)
    return df.reset_index(drop=True)
