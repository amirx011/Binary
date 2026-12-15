"""ساخت پیش‌پردازش و خط لوله مدل‌ها."""

from __future__ import annotations

from category_encoders import TargetEncoder
from sklearn.compose import ColumnTransformer
from sklearn.ensemble import RandomForestClassifier, RandomForestRegressor
from sklearn.impute import SimpleImputer
from sklearn.linear_model import LinearRegression, Ridge
from sklearn.pipeline import Pipeline
from sklearn.preprocessing import StandardScaler
from xgboost import XGBClassifier, XGBRegressor

from real_estate.config import (
    BOOLEAN_FEATURES,
    CATEGORICAL_FEATURES,
    NUMERIC_FEATURES,
    RANDOM_STATE,
)

SUPPORTED_MODELS = ("linear", "ridge", "random_forest", "xgboost")
SUPPORTED_CLASSIFIERS = ("random_forest", "xgboost")


def build_preprocessor() -> ColumnTransformer:
    numeric = Pipeline(
        steps=[
            ("imputer", SimpleImputer(strategy="median", keep_empty_features=True)),
            ("scaler", StandardScaler()),
        ]
    )

    boolean = Pipeline(
        steps=[("imputer", SimpleImputer(strategy="most_frequent", keep_empty_features=True))]
    )

    categorical = Pipeline(
        steps=[
            ("imputer", SimpleImputer(strategy="constant", fill_value="missing")),
            (
                "target_encoder",
                TargetEncoder(
                    smoothing=10.0,
                    min_samples_leaf=20,
                    handle_missing="value",
                    handle_unknown="value",
                ),
            ),
        ]
    )

    return ColumnTransformer(
        transformers=[
            ("num", numeric, NUMERIC_FEATURES),
            ("bool", boolean, BOOLEAN_FEATURES),
            ("cat", categorical, CATEGORICAL_FEATURES),
        ],
        remainder="drop",
        verbose_feature_names_out=False,
    )


def build_model(name: str, **overrides):
    """ساخت مدل با پارامترهای پیش‌فرض معقول."""
    if name == "linear":
        params = {}
        params.update(overrides)
        return LinearRegression(**params)

    if name == "ridge":
        params = {"alpha": 10.0}
        params.update(overrides)
        return Ridge(**params)

    if name == "random_forest":
        params = {
            "n_estimators": 300,
            "max_depth": None,
            "min_samples_leaf": 2,
            "max_features": 0.6,
            "n_jobs": -1,
            "random_state": RANDOM_STATE,
        }
        params.update(overrides)
        return RandomForestRegressor(**params)

    if name == "xgboost":
        params = {
            "n_estimators": 600,
            "learning_rate": 0.05,
            "max_depth": 8,
            "min_child_weight": 5,
            "subsample": 0.8,
            "colsample_bytree": 0.8,
            "reg_lambda": 1.0,
            "tree_method": "hist",
            "objective": "reg:squarederror",
            "n_jobs": -1,
            "random_state": RANDOM_STATE,
        }
        params.update(overrides)
        return XGBRegressor(**params)

    raise ValueError(f"مدل ناشناخته: {name!r}. گزینه‌ها: {SUPPORTED_MODELS}")


def build_pipeline(name: str = "xgboost", **overrides) -> Pipeline:
    return Pipeline(
        steps=[
            ("preprocessor", build_preprocessor()),
            ("model", build_model(name, **overrides)),
        ]
    )


def build_classifier(name: str = "xgboost", **overrides):
    """مدل دسته‌بندی قیمت (بازه‌های قیمتی)."""
    if name == "random_forest":
        params = {
            "n_estimators": 300,
            "max_depth": None,
            "min_samples_leaf": 2,
            "max_features": 0.6,
            "n_jobs": -1,
            "random_state": RANDOM_STATE,
        }
        params.update(overrides)
        return RandomForestClassifier(**params)

    if name == "xgboost":
        params = {
            "n_estimators": 700,
            "learning_rate": 0.06,
            "max_depth": 8,
            "min_child_weight": 5,
            "subsample": 0.85,
            "colsample_bytree": 0.85,
            "reg_lambda": 1.0,
            "tree_method": "hist",
            "objective": "multi:softprob",
            "eval_metric": "mlogloss",
            "n_jobs": -1,
            "random_state": RANDOM_STATE,
        }
        params.update(overrides)
        return XGBClassifier(**params)

    raise ValueError(f"مدل دسته‌بندی ناشناخته: {name!r}. گزینه‌ها: {SUPPORTED_CLASSIFIERS}")


def build_classifier_pipeline(name: str = "xgboost", **overrides) -> Pipeline:
    return Pipeline(
        steps=[
            ("preprocessor", build_preprocessor()),
            ("model", build_classifier(name, **overrides)),
        ]
    )


# جست‌وجوی تصادفی فراپارامترها (کوچک و سریع)
PARAM_DISTRIBUTIONS: dict[str, dict] = {
    "ridge": {"model__alpha": [0.1, 1.0, 10.0, 100.0, 300.0]},
    "random_forest": {
        "model__n_estimators": [200, 300, 500],
        "model__max_depth": [None, 12, 20],
        "model__min_samples_leaf": [1, 2, 5],
        "model__max_features": [0.4, 0.6, 1.0],
    },
    "xgboost": {
        "model__n_estimators": [300, 600, 900],
        "model__learning_rate": [0.02, 0.05, 0.1],
        "model__max_depth": [6, 8, 10],
        "model__min_child_weight": [1, 5, 10],
        "model__subsample": [0.7, 0.8, 0.9],
        "model__colsample_bytree": [0.6, 0.8, 1.0],
    },
}
