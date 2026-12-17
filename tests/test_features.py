"""تست‌های واحد برای پاک‌سازی داده."""

import numpy as np
import pandas as pd

from real_estate.data.load import clean, parse_bool, to_number


def test_to_number_handles_persian_digits_and_commas():
    series = pd.Series(["۱۳۸۴", "۱,۲۵۰,۰۰۰", "500", "", None])
    result = to_number(series)
    assert result.iloc[0] == 1384
    assert result.iloc[1] == 1_250_000
    assert result.iloc[2] == 500
    assert result.iloc[3:].isna().all()


def test_parse_bool_variants():
    series = pd.Series(["true", "false", "بله", "خیر", "", None])
    result = parse_bool(series)
    assert result.iloc[0] == 1
    assert result.iloc[1] == 0
    assert result.iloc[2] == 1
    assert result.iloc[3] == 0
    assert result.iloc[4:].isna().all()


def test_clean_builds_age_and_price_per_meter():
    df = pd.DataFrame(
        {
            "created_at_month": ["2024-08-01 00:00:00"],
            "construction_year": ["۱۳۹۰"],
            "building_size": ["۱۰۰"],
            "price_value": ["۵,۰۰۰,۰۰۰,۰۰۰"],
            "rooms_count": ["سه"],
            "floor": ["همکف"],
            "has_elevator": ["true"],
            "city_slug": ["tehran"],
        }
    )
    cleaned = clean(df)

    assert cleaned.loc[0, "construction_year"] == 1390
    assert cleaned.loc[0, "building_age"] == 2024 - (1390 + 621)
    assert cleaned.loc[0, "rooms_count"] == 3
    assert cleaned.loc[0, "floor"] == 0
    assert cleaned.loc[0, "has_elevator"] == 1
    assert cleaned.loc[0, "price_per_meter"] == 50_000_000
