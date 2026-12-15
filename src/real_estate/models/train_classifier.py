"""آموزش مدل دسته‌بندی قیمت (بازه‌های قیمتی).

مثال:
    uv run python -m real_estate.models.train_classifier --model xgboost --sample 300000
    uv run python -m real_estate.models.train_classifier --model random_forest --nrows 200000
"""

from __future__ import annotations

import argparse
import json
from typing import Any

import joblib
import numpy as np
import pandas as pd
from sklearn.metrics import accuracy_score, classification_report, confusion_matrix, f1_score
from sklearn.model_selection import train_test_split

from real_estate.config import (
    CLASSIFICATION_METRICS_PATH,
    CLASSIFIER_PATH,
    FEATURE_COLUMNS,
    MODELS_DIR,
    RANDOM_STATE,
    REPORTS_DIR,
    SALE_PROPERTY_SLUGS,
    TARGET,
    TEST_SIZE,
)
from real_estate.data.load import load_dataset
from real_estate.features.build import SUPPORTED_CLASSIFIERS, build_classifier_pipeline
from real_estate.features.target import (
    assign_bins,
    class_price_stats,
    price_bin_edges,
    price_range_labels,
)
from real_estate.plots import (
    confusion_matrix_plot,
    feature_importance,
    save_figure,
    set_theme,
)


def _json_safe(value: Any) -> Any:
    if isinstance(value, dict):
        return {str(k): _json_safe(v) for k, v in value.items()}
    if isinstance(value, (list, tuple)):
        return [_json_safe(v) for v in value]
    if isinstance(value, (np.integer, np.floating)):
        return value.item()
    if isinstance(value, np.ndarray):
        return value.tolist()
    return value


def _feature_names(pipeline) -> list[str]:
    preprocessor = pipeline.named_steps["preprocessor"]
    try:
        return list(preprocessor.get_feature_names_out())
    except Exception:
        return FEATURE_COLUMNS


def train(args: argparse.Namespace) -> dict:
    set_theme()

    print("در حال خواندن و پاک‌سازی داده ...")
    df = load_dataset(nrows=args.nrows)
    if df.empty:
        raise SystemExit("بعد از فیلتر، داده‌ای باقی نماند.")

    # Rentals store rent/deposit in price_value, so they must never reach the
    # sale-price model. Everything else with a valid price is fair game.
    df = df[df["cat3_slug"].astype("string").isin(SALE_PROPERTY_SLUGS)].copy()
    if df.empty:
        raise SystemExit("آگهی فروش با قیمت معتبر پیدا نشد.")

    if args.residential_only:
        df = df[df["cat3_slug"].astype("string").isin(["apartment-sell", "house-villa-sell"])].copy()
        if df.empty:
            raise SystemExit("آگهی مسکونی فروش پیدا نشد.")
        print(f"فقط آگهی‌های مسکونی فروش: {len(df):,} ردیف")
    else:
        print(f"همه آگهی‌های فروش (مسکونی، زمین، تجاری، پیش‌فروش): {len(df):,} ردیف")
        print(df["cat3_slug"].value_counts().to_string())

    if args.sample is not None and len(df) > args.sample:
        df = df.sample(n=args.sample, random_state=RANDOM_STATE).reset_index(drop=True)

    # Keep only what the model consumes; this roughly halves peak memory on the
    # full 558k-row sale dataset.
    df = df[FEATURE_COLUMNS + [TARGET]].copy()
    X = df[FEATURE_COLUMNS]
    y = df[TARGET].astype("float64")
    del df

    X_train, X_test, y_train, y_test = train_test_split(
        X, y, test_size=args.test_size, random_state=RANDOM_STATE
    )
    del X, y

    edges = price_bin_edges(y_train, n_bins=args.bins)
    labels = price_range_labels(edges)
    labels_en = price_range_labels(edges, lang="en")
    if len(labels) < 2:
        raise SystemExit("تعداد بازه‌های قیمتی کمتر از ۲ شد؛ داده کافی نیست.")

    y_train_class = assign_bins(y_train, edges)
    y_test_class = assign_bins(y_test, edges)

    print(f"آموزش: {len(X_train):,} ردیف | تست: {len(X_test):,} ردیف | کلاس‌ها: {len(labels)}")
    for item in class_price_stats(y_train, y_train_class, labels):
        print(f"  {item['class_id'] + 1}) {item['label']}  ({item['count']:,} نمونه)")

    overrides: dict[str, Any] = {}
    if args.estimators is not None:
        overrides["n_estimators"] = args.estimators
    if args.max_depth is not None:
        overrides["max_depth"] = args.max_depth
    if args.learning_rate is not None:
        overrides["learning_rate"] = args.learning_rate
    pipeline = build_classifier_pipeline(args.model, **overrides)
    pipeline.fit(X_train, y_train_class)

    predictions = pipeline.predict(X_test)
    metrics = {
        "accuracy": float(accuracy_score(y_test_class, predictions)),
        "f1_macro": float(f1_score(y_test_class, predictions, average="macro")),
        "f1_weighted": float(f1_score(y_test_class, predictions, average="weighted")),
        "n_train": int(len(X_train)),
        "n_test": int(len(X_test)),
        "n_classes": len(labels),
        "per_class": classification_report(
            y_test_class,
            predictions,
            labels=list(range(len(labels))),
            target_names=labels,
            output_dict=True,
            zero_division=0,
        ),
    }

    residential_mask = X_test["cat3_slug"].astype("string").isin(
        ["apartment-sell", "house-villa-sell"]
    ).to_numpy()
    if residential_mask.any():
        metrics["residential"] = {
            "n_test": int(residential_mask.sum()),
            "accuracy": float(accuracy_score(y_test_class[residential_mask], predictions[residential_mask])),
            "f1_macro": float(f1_score(y_test_class[residential_mask], predictions[residential_mask], average="macro")),
        }

    print("\n--- نتیجه روی داده تست ---")
    print(f"دقت (Accuracy) = {metrics['accuracy']:.3f}")
    print(f"F1 ماکرو       = {metrics['f1_macro']:.3f}")
    print(f"F1 وزنی        = {metrics['f1_weighted']:.3f}")
    if "residential" in metrics:
        print(
            "فقط مسکونی    = "
            f"دقت {metrics['residential']['accuracy']:.3f} | "
            f"F1 {metrics['residential']['f1_macro']:.3f} "
            f"({metrics['residential']['n_test']:,} نمونه)"
        )

    stats = class_price_stats(y_train, y_train_class, labels)
    artifact = {
        "pipeline": pipeline,
        "model_name": args.model,
        "features": FEATURE_COLUMNS,
        "bin_edges": [float(edge) for edge in edges],
        "class_labels": labels,
        "class_labels_en": labels_en,
        "class_stats": stats,
        "metrics": metrics,
        "training_scope": "residential" if args.residential_only else "all-sale",
        "property_slugs": list(SALE_PROPERTY_SLUGS),
    }

    MODELS_DIR.mkdir(parents=True, exist_ok=True)
    # zlib keeps the 2800-tree pipeline at ~11MB instead of ~28MB; joblib.load
    # detects the compression transparently.
    joblib.dump(artifact, CLASSIFIER_PATH, compress=3)
    print(f"\nمدل دسته‌بندی ذخیره شد: {CLASSIFIER_PATH}")

    REPORTS_DIR.mkdir(parents=True, exist_ok=True)
    report = {
        "model": args.model,
        "training_scope": "residential" if args.residential_only else "all-sale",
        "metrics": metrics,
        "class_labels": labels,
        "class_labels_en": labels_en,
        "class_stats": stats,
        "bin_edges": [
            None if np.isneginf(edge) else (None if np.isposinf(edge) else edge)
            for edge in edges
        ],
    }
    CLASSIFICATION_METRICS_PATH.write_text(
        json.dumps(_json_safe(report), indent=2, ensure_ascii=False), encoding="utf-8"
    )

    matrix = confusion_matrix(y_test_class, predictions, labels=list(range(len(labels))))
    save_figure(
        confusion_matrix_plot(matrix, [f"C{i + 1}" for i in range(len(labels))]),
        "classification_confusion_matrix",
    )

    model = pipeline.named_steps["model"]
    if hasattr(model, "feature_importances_"):
        names = _feature_names(pipeline)
        importance = pd.Series(model.feature_importances_, index=names).sort_values(ascending=False)
        importance.to_csv(REPORTS_DIR / "classification_feature_importance.csv")
        save_figure(feature_importance(importance), "classification_feature_importance")

    print(f"گزارش: {CLASSIFICATION_METRICS_PATH}")
    return metrics


def parse_args(argv=None) -> argparse.Namespace:
    parser = argparse.ArgumentParser(description="آموزش مدل دسته‌بندی بازه قیمت")
    parser.add_argument(
        "--model",
        default="xgboost",
        choices=SUPPORTED_CLASSIFIERS,
        help="نوع مدل دسته‌بندی (پیش‌فرض: xgboost)",
    )
    parser.add_argument("--bins", type=int, default=4, help="تعداد بازه‌های قیمتی")
    parser.add_argument("--sample", type=int, default=None, help="آموزش روی نمونه‌ای با این تعداد ردیف")
    parser.add_argument("--nrows", type=int, default=None, help="فقط این تعداد خط اول CSV را بخوان")
    parser.add_argument("--test-size", type=float, default=TEST_SIZE, help="سهم داده تست")
    parser.add_argument(
        "--residential-only",
        action="store_true",
        help="فقط آپارتمان/ویلا (پیش‌فرض: همه آگهی‌های فروش)",
    )
    parser.add_argument("--estimators", type=int, default=None, help="تعداد درخت‌های XGBoost")
    parser.add_argument("--max-depth", type=int, default=None, help="عمق بیشینه درخت")
    parser.add_argument("--learning-rate", type=float, default=None, help="نرخ یادگیری")
    return parser.parse_args(argv)


def main(argv=None) -> None:
    train(parse_args(argv))


if __name__ == "__main__":
    main()
