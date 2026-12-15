"""آموزش و ارزیابی مدل قیمت املاک.

مثال:
    uv run python -m real_estate.models.train --model xgboost --sample 200000
    uv run python -m real_estate.models.train --model random_forest --search
"""

from __future__ import annotations

import argparse
import json
from typing import Any

import joblib
import numpy as np
import pandas as pd
from sklearn.model_selection import RandomizedSearchCV, train_test_split

from real_estate.config import (
    FEATURE_COLUMNS,
    FIGURES_DIR,
    LOG_TARGET,
    METRICS_PATH,
    MODEL_PATH,
    MODELS_DIR,
    RANDOM_STATE,
    REPORTS_DIR,
    TARGET,
    TEST_SIZE,
)
from real_estate.data.load import load_dataset
from real_estate.features.build import PARAM_DISTRIBUTIONS, SUPPORTED_MODELS, build_pipeline
from real_estate.models.evaluate import format_metrics, regression_metrics, save_metrics
from real_estate.plots import (
    feature_importance,
    predicted_vs_actual,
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
    df = load_dataset(nrows=args.nrows, sample=args.sample)
    if df.empty:
        raise SystemExit("بعد از فیلتر، داده‌ای باقی نماند. ستون price_value را بررسی کن.")

    missing = [c for c in FEATURE_COLUMNS if c not in df.columns]
    if missing:
        raise SystemExit(f"این ستون‌ها در داده نیستند: {missing}")

    X = df[FEATURE_COLUMNS]
    y = df[TARGET].astype("float64")
    if LOG_TARGET:
        y = np.log1p(y)

    X_train, X_test, y_train, y_test = train_test_split(
        X, y, test_size=args.test_size, random_state=RANDOM_STATE
    )
    print(f"آموزش: {len(X_train):,} ردیف | تست: {len(X_test):,} ردیف")

    pipeline = build_pipeline(args.model)

    if args.search and args.model in PARAM_DISTRIBUTIONS:
        print(f"جست‌وجوی تصادفی ({args.n_iter} ترکیب، cv={args.cv}) ...")
        search = RandomizedSearchCV(
            pipeline,
            param_distributions=PARAM_DISTRIBUTIONS[args.model],
            n_iter=args.n_iter,
            cv=args.cv,
            scoring="neg_root_mean_squared_error",
            random_state=RANDOM_STATE,
            n_jobs=1,
            verbose=1,
        )
        search.fit(X_train, y_train)
        best_pipeline = search.best_estimator_
        best_params = search.best_params_
        print(f"بهترین پارامترها: {best_params}")
    else:
        best_pipeline = pipeline.fit(X_train, y_train)
        best_params = {}

    y_pred_transformed = best_pipeline.predict(X_test)
    if LOG_TARGET:
        y_pred = np.expm1(y_pred_transformed)
        y_true = np.expm1(y_test)
    else:
        y_pred = y_pred_transformed
        y_true = y_test.to_numpy()

    metrics = regression_metrics(y_true, y_pred)
    print("\n--- نتیجه روی داده تست ---")
    print(format_metrics(metrics))

    # ذخیره مدل و متادیتا
    MODELS_DIR.mkdir(parents=True, exist_ok=True)
    artifact = {
        "pipeline": best_pipeline,
        "model_name": args.model,
        "log_target": LOG_TARGET,
        "features": FEATURE_COLUMNS,
        "metrics": metrics,
        "params": best_params,
    }
    joblib.dump(artifact, MODEL_PATH, compress=3)
    print(f"\nمدل ذخیره شد: {MODEL_PATH}")

    REPORTS_DIR.mkdir(parents=True, exist_ok=True)
    report = {
        "model": args.model,
        "n_train": int(len(X_train)),
        "n_test": int(len(X_test)),
        "log_target": LOG_TARGET,
        "best_params": _json_safe(best_params),
        "metrics": metrics,
    }
    save_metrics(report, METRICS_PATH)

    # نمودارها
    save_figure(predicted_vs_actual(y_true, y_pred), "predicted_vs_actual")
    model = best_pipeline.named_steps["model"]
    if hasattr(model, "feature_importances_"):
        names = _feature_names(best_pipeline)
        importance = pd.Series(model.feature_importances_, index=names).sort_values(ascending=False)
        importance.to_csv(REPORTS_DIR / "feature_importance.csv")
        save_figure(feature_importance(importance), "feature_importance")

    print(f"گزارش‌ها: {REPORTS_DIR} | نمودارها: {FIGURES_DIR}")
    return metrics


def parse_args(argv=None) -> argparse.Namespace:
    parser = argparse.ArgumentParser(description="آموزش مدل قیمت املاک")
    parser.add_argument(
        "--model",
        default="xgboost",
        choices=SUPPORTED_MODELS,
        help="نوع مدل (پیش‌فرض: xgboost)",
    )
    parser.add_argument(
        "--sample",
        type=int,
        default=None,
        help="آموزش روی نمونه‌ای با این تعداد ردیف (برای تست سریع)",
    )
    parser.add_argument(
        "--nrows",
        type=int,
        default=None,
        help="فقط این تعداد خط اول CSV را بخوان (تست سریع‌تر)",
    )
    parser.add_argument(
        "--search",
        action="store_true",
        help="جست‌وجوی تصادفی فراپارامترها",
    )
    parser.add_argument("--n-iter", type=int, default=10, help="تعداد ترکیب‌های جست‌وجو")
    parser.add_argument("--cv", type=int, default=3, help="تعداد فولدهای اعتبارسنجی متقابل")
    parser.add_argument("--test-size", type=float, default=TEST_SIZE, help="سهم داده تست")
    return parser.parse_args(argv)


def main(argv=None) -> None:
    train(parse_args(argv))


if __name__ == "__main__":
    main()
