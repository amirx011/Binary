"""خروجی گرفتن از مدل دسته‌بندی برای کتابخانه C (FFI).

خروجی: models/classifier.bin — یک فایل باینری مستقل شامل پیش‌پردازش
(میانه/اسکیل/کدگذاری دسته‌ای)، درخت‌های XGBoost، برچسب‌های فارسی/انگلیسی
و آمار کلاس‌ها. کتابخانه C بدون پایتون و بدون وابستگی این فایل را می‌خواند.

اجرا:
    uv run python -m real_estate.models.export_ffi
"""

from __future__ import annotations

import json
import struct
import tempfile
from pathlib import Path

import joblib
import numpy as np

from real_estate.config import (
    BOOLEAN_FEATURES,
    CATEGORICAL_FEATURES,
    CLASSIFIER_PATH,
    FFI_META_PATH,
    FFI_MODEL_PATH,
    NUMERIC_FEATURES,
)
from real_estate.features.target import price_range_labels

MAGIC = b"REMODL1\0"
# v3: preprocessing statistics are stored as float64 so the C layer reproduces
# scikit-learn transforms exactly enough for XGBoost's float32 split thresholds.
# v3 also carries the derived ratio/flags features added for all-sale training.
# v4 adds the class tip band (20th..80th percentile of prices in each class)
# right after the class mean, so the app can show a short typical range.
FORMAT_VERSION = 4


class Writer:
    def __init__(self) -> None:
        self.parts: list[bytes] = []

    def u32(self, value: int) -> None:
        self.parts.append(struct.pack("<I", int(value)))

    def i32(self, value: int) -> None:
        self.parts.append(struct.pack("<i", int(value)))

    def f32(self, value: float) -> None:
        self.parts.append(struct.pack("<f", float(value)))

    def f64(self, value: float) -> None:
        self.parts.append(struct.pack("<d", float(value)))

    def raw(self, data: bytes) -> None:
        self.parts.append(data)

    def text(self, value: str) -> None:
        data = value.encode("utf-8")
        self.u32(len(data))
        self.raw(data)

    def bytes(self) -> bytes:
        return b"".join(self.parts)


def _extract_categories(preprocessor):
    cat_pipe = preprocessor.named_transformers_["cat"]
    te = cat_pipe.named_steps["target_encoder"]
    oe = te.ordinal_encoder

    result = []
    for index in range(len(CATEGORICAL_FEATURES)):
        ordinal_map = oe.mapping[index]["mapping"]
        target_map = te.mapping[index]

        unknown = float(target_map.get(-1, np.nan))
        missing = float(target_map.get(-2, unknown))
        if np.isnan(unknown):
            unknown = 0.0
        if np.isnan(missing):
            missing = unknown

        categories = []
        for category, ordinal in ordinal_map.items():
            if category is None:
                continue
            try:
                if np.isscalar(category) and np.isnan(category):
                    continue
            except TypeError:
                pass
            value = target_map.get(ordinal, np.nan)
            if value is None or (isinstance(value, float) and np.isnan(value)):
                continue
            categories.append((str(category), float(value)))

        result.append(
            {
                "unknown": unknown,
                "missing": missing,
                "categories": categories,
            }
        )
    return result


def _extract_trees(model):
    booster = model.get_booster()
    with tempfile.NamedTemporaryFile(suffix=".json", delete=False) as handle:
        temp_path = handle.name
    try:
        booster.save_model(temp_path)
        payload = json.loads(Path(temp_path).read_text(encoding="utf-8"))
    finally:
        Path(temp_path).unlink(missing_ok=True)

    learner = payload["learner"]
    param = learner["learner_model_param"]
    base_score = [float(x) for x in json.loads(param["base_score"])]
    booster_model = learner["gradient_booster"]["model"]
    trees = booster_model["trees"]
    tree_info = booster_model["tree_info"]

    exported = []
    for tree, class_id in zip(trees, tree_info):
        left = tree["left_children"]
        right = tree["right_children"]
        feature = tree["split_indices"]
        threshold = tree["split_conditions"]
        leaf = tree["split_conditions"]
        nodes = []
        for index in range(len(left)):
            nodes.append(
                (
                    int(feature[index]),
                    int(left[index]),
                    int(right[index]),
                    float(threshold[index]),
                    float(leaf[index]),
                )
            )
        exported.append((int(class_id), nodes))

    return base_score, exported


def export(force_path: Path | None = None) -> Path:
    source = force_path or CLASSIFIER_PATH
    if not source.exists():
        raise FileNotFoundError(
            f"مدل دسته‌بندی پیدا نشد: {source}\nاول make train-classifier را اجرا کن."
        )

    artifact = joblib.load(source)
    pipeline = artifact["pipeline"]
    preprocessor = pipeline.named_steps["preprocessor"]
    model = pipeline.named_steps["model"]

    numeric = preprocessor.named_transformers_["num"]
    boolean = preprocessor.named_transformers_["bool"]
    num_impute = numeric.named_steps["imputer"].statistics_
    num_mean = numeric.named_steps["scaler"].mean_
    num_scale = numeric.named_steps["scaler"].scale_
    bool_impute = boolean.named_steps["imputer"].statistics_
    categories = _extract_categories(preprocessor)
    base_score, trees = _extract_trees(model)

    labels_fa = artifact.get("class_labels") or price_range_labels(
        np.array(artifact["bin_edges"], dtype="float64"), lang="fa"
    )
    edges = np.array(artifact["bin_edges"], dtype="float64")
    labels_en = artifact.get("class_labels_en") or price_range_labels(edges, lang="en")
    stats = artifact["class_stats"]
    n_classes = len(labels_fa)

    if len(labels_en) != n_classes:
        raise ValueError("English and Persian class label counts do not match.")

    edges_meta = [
        None if np.isneginf(x) else (None if np.isposinf(x) else float(x)) for x in edges
    ]

    writer = Writer()
    n_nodes = sum(len(nodes) for _, nodes in trees)

    # header
    writer.raw(MAGIC)
    for value in [
        FORMAT_VERSION,
        len(NUMERIC_FEATURES) + len(BOOLEAN_FEATURES) + len(CATEGORICAL_FEATURES),
        len(NUMERIC_FEATURES),
        len(BOOLEAN_FEATURES),
        len(CATEGORICAL_FEATURES),
        n_classes,
        len(trees),
        n_nodes,
        0,
    ]:
        writer.u32(value)

    for arr in (num_impute, num_mean, num_scale):
        for value in np.asarray(arr, dtype="float64"):
            writer.f64(value)
    for value in np.asarray(bool_impute, dtype="float64"):
        writer.f64(value)

    for item in categories:
        writer.u32(len(item["categories"]))
        writer.f64(item["unknown"])
        writer.f64(item["missing"])
        for text, value in item["categories"]:
            writer.text(text)
            writer.f64(value)

    for value in base_score:
        writer.f64(value)

    for index in range(n_classes):
        median = float(stats[index]["median"])
        writer.f64(median)
        writer.f64(stats[index]["mean"])
        # v4: central 60% band of the listings in this class, so the app can
        # show a short "typical" range without changing the model or its bins.
        writer.f64(float(stats[index].get("tip_low", median)))
        writer.f64(float(stats[index].get("tip_high", median)))
        writer.text(labels_fa[index])
        writer.text(labels_en[index])

    for class_id, nodes in trees:
        writer.u32(class_id)
        writer.u32(len(nodes))
        for feature, left, right, threshold, value in nodes:
            writer.i32(feature)
            writer.i32(left)
            writer.i32(right)
            writer.f32(threshold)
            writer.f32(value)

    FFI_MODEL_PATH.parent.mkdir(parents=True, exist_ok=True)
    FFI_MODEL_PATH.write_bytes(writer.bytes())

    meta = {
        "format_version": FORMAT_VERSION,
        "model_name": artifact.get("model_name"),
        "training_scope": artifact.get("training_scope"),
        "n_features": len(NUMERIC_FEATURES) + len(BOOLEAN_FEATURES) + len(CATEGORICAL_FEATURES),
        "n_numeric": len(NUMERIC_FEATURES),
        "n_bool": len(BOOLEAN_FEATURES),
        "n_cat": len(CATEGORICAL_FEATURES),
        "n_classes": n_classes,
        "n_trees": len(trees),
        "n_nodes": n_nodes,
        "numeric_features": NUMERIC_FEATURES,
        "boolean_features": BOOLEAN_FEATURES,
        "categorical_features": CATEGORICAL_FEATURES,
        "class_labels_fa": labels_fa,
        "class_labels_en": labels_en,
        "class_stats": stats,
        "base_score": base_score,
        "bin_edges": edges_meta,
    }
    FFI_META_PATH.write_text(json.dumps(meta, indent=2, ensure_ascii=False), encoding="utf-8")
    print(
        f"FFI model exported: {FFI_MODEL_PATH} "
        f"({FFI_MODEL_PATH.stat().st_size / 1024:.0f} KB, {n_nodes} nodes, {len(trees)} trees)"
    )
    return FFI_MODEL_PATH


def main() -> None:
    export()


if __name__ == "__main__":
    main()
