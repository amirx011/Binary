"""پیش‌بینی قیمت با مدل ذخیره‌شده.

مثال:
    uv run python -m real_estate.models.predict --input data/raw/real_estate_ads.csv --nrows 500
"""

from __future__ import annotations

import argparse
from pathlib import Path

import joblib
import numpy as np
import pandas as pd

from real_estate.config import FEATURE_COLUMNS, MODEL_PATH, PROCESSED_DIR
from real_estate.data.load import clean, load_raw


def load_artifact(path: Path = MODEL_PATH) -> dict:
    if not path.exists():
        raise FileNotFoundError(
            f"مدل پیدا نشد: {path}\nاول دستور آموزش را اجرا کن: make train-quick"
        )
    return joblib.load(path)


def predict_frame(df: pd.DataFrame, artifact: dict) -> pd.Series:
    clean_df = clean(df)
    features = artifact.get("features", FEATURE_COLUMNS)
    X = clean_df.reindex(columns=features)
    transformed = artifact["pipeline"].predict(X)
    if artifact.get("log_target", False):
        transformed = np.expm1(transformed)
    return pd.Series(transformed, index=df.index, name="predicted_price")


def main(argv=None) -> None:
    parser = argparse.ArgumentParser(description="پیش‌بینی قیمت آگهی‌ها")
    parser.add_argument(
        "--input",
        type=Path,
        default=None,
        help="مسیر CSV ورودی (پیش‌فرض: data/raw/real_estate_ads.csv)",
    )
    parser.add_argument("--nrows", type=int, default=1000, help="تعداد ردیف برای پیش‌بینی")
    parser.add_argument(
        "--output",
        type=Path,
        default=PROCESSED_DIR / "predictions.csv",
        help="مسیر CSV خروجی",
    )
    args = parser.parse_args(argv)

    artifact = load_artifact()
    df = load_raw(path=args.input, nrows=args.nrows)
    predictions = predict_frame(df, artifact)

    result = df.copy()
    result["predicted_price"] = predictions
    extra = [c for c in ["title", "city_slug", "building_size", "price_value"] if c in result.columns]
    result = result[extra + ["predicted_price"]]

    args.output.parent.mkdir(parents=True, exist_ok=True)
    result.to_csv(args.output, index=False)
    print(f"{len(result):,} پیش‌بینی ذخیره شد: {args.output}")
    print(result.head(10).to_string(index=False))


if __name__ == "__main__":
    main()
