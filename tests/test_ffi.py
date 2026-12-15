"""تست خروجی FFI و تطابق لایه C با Pipeline پایتون.

اگر کتابخانه C ساخته نشده باشد، تست‌های ctypes رد می‌شوند:
    make ffi-build
"""

from __future__ import annotations

import ctypes
import json
from pathlib import Path

import joblib
import numpy as np
import pytest

from real_estate.config import (
    CATEGORICAL_FEATURES,
    CLASSIFIER_PATH,
    FEATURE_COLUMNS,
    FFI_MODEL_PATH,
)
from real_estate.data.load import clean
from real_estate.models.classify import build_listing

LIBRARY_CANDIDATES = [
    Path("ffi/build/libreal_estate.so"),
    Path("ffi/build/libreal_estate.dylib"),
    Path("ffi/build/real_estate.dll"),
    Path("ffi/build/Release/real_estate.dll"),
]


def _library_path() -> Path | None:
    for candidate in LIBRARY_CANDIDATES:
        if candidate.exists():
            return candidate
    return None


def test_ffi_model_artifact_exists():
    assert FFI_MODEL_PATH.exists(), "make ffi-export را اجرا کن."
    data = FFI_MODEL_PATH.read_bytes()
    assert data[:8] == b"REMODL1\0"
    assert len(data) > 1_000_000


def test_ffi_binary_header_matches_meta():
    meta_path = FFI_MODEL_PATH.with_name("classifier_meta.json")
    from real_estate.config import BOOLEAN_FEATURES, CATEGORICAL_FEATURES, NUMERIC_FEATURES

    meta = json.loads(meta_path.read_text(encoding="utf-8"))
    assert meta["format_version"] == 3
    assert meta["n_features"] == len(FEATURE_COLUMNS)
    assert meta["n_numeric"] == len(NUMERIC_FEATURES)
    assert meta["n_bool"] == len(BOOLEAN_FEATURES)
    assert meta["n_cat"] == len(CATEGORICAL_FEATURES)
    assert len(meta["class_labels_fa"]) == len(meta["class_labels_en"])
    assert meta["class_labels_fa"][0].startswith("کمتر از")
    assert meta["class_labels_en"][0].startswith("Under")


class CModel:
    def __init__(self, library: Path, model_path: Path) -> None:
        self.lib = ctypes.CDLL(str(library))
        self.lib.re_model_load.argtypes = [ctypes.c_char_p, ctypes.c_char_p, ctypes.c_size_t]
        self.lib.re_model_load.restype = ctypes.c_void_p
        self.lib.re_model_load_from_memory.argtypes = [
            ctypes.c_void_p,
            ctypes.c_size_t,
            ctypes.c_char_p,
            ctypes.c_size_t,
        ]
        self.lib.re_model_load_from_memory.restype = ctypes.c_void_p
        self.lib.re_model_free.argtypes = [ctypes.c_void_p]
        self.lib.re_predict_simple.argtypes = [
            ctypes.c_void_p,
            ctypes.c_char_p,
            ctypes.c_char_p,
            ctypes.c_char_p,
            ctypes.c_double,
            ctypes.c_int,
            ctypes.c_int,
            ctypes.c_int,
            ctypes.c_int,
            ctypes.c_int,
            ctypes.c_int,
            ctypes.c_int,
            ctypes.POINTER(ctypes.c_char_p),
            ctypes.c_char_p,
            ctypes.c_size_t,
        ]
        self.lib.re_predict_simple.restype = ctypes.c_int
        self.lib.re_predict_full.argtypes = [
            ctypes.c_void_p,
            ctypes.c_char_p,
            ctypes.c_char_p,
            ctypes.c_char_p,
            ctypes.c_double,
            ctypes.c_double,
            ctypes.c_int,
            ctypes.c_int,
            ctypes.c_int,
            ctypes.c_int,
            ctypes.c_int,
            ctypes.c_int,
            ctypes.c_int,
            ctypes.c_int,
            ctypes.c_int,
            ctypes.c_int,
            ctypes.c_int,
            ctypes.c_int,
            ctypes.c_int,
            ctypes.POINTER(ctypes.c_char_p),
            ctypes.c_char_p,
            ctypes.c_size_t,
        ]
        self.lib.re_predict_full.restype = ctypes.c_int
        self.lib.re_free_string.argtypes = [ctypes.c_char_p]

        self.error = ctypes.create_string_buffer(1024)
        self.model = self.lib.re_model_load(
            str(model_path).encode("utf-8"), self.error, len(self.error)
        )
        assert self.model, self.error.value.decode("utf-8", "replace")

    def predict(
        self,
        city: str,
        size: float,
        lang: str = "fa",
        rooms: int = 2,
        year: int = 1395,
        floor: int = 0,
        elevator: int = -1,
        parking: int = -1,
        warehouse: int = -1,
        property_name: str | None = None,
        neighborhood: str | None = None,
    ) -> dict:
        output = ctypes.c_char_p()
        status = self.lib.re_predict_simple(
            self.model,
            city.encode("utf-8"),
            neighborhood.encode("utf-8") if neighborhood else None,
            property_name.encode("utf-8") if property_name else None,
            size,
            rooms,
            year,
            floor,
            elevator,
            parking,
            warehouse,
            0 if lang == "fa" else 1,
            ctypes.byref(output),
            self.error,
            len(self.error),
        )
        assert status == 0, self.error.value.decode("utf-8", "replace")
        try:
            return json.loads(output.value.decode("utf-8"))
        finally:
            self.lib.re_free_string(output)

    def predict_full(
        self,
        city: str,
        size: float,
        land_size: float = float("nan"),
        rooms: int = 2,
        year: int = 1395,
        floor: int = 0,
        total_floors: int = -1,
        unit_per_floor: int = -1,
        elevator: int = -1,
        parking: int = -1,
        warehouse: int = -1,
        balcony: int = -1,
        rebuilt: int = -1,
        pool: int = -1,
        business_deed: int = -1,
        property_name: str | None = None,
        lang: str = "fa",
    ) -> dict:
        output = ctypes.c_char_p()
        status = self.lib.re_predict_full(
            self.model,
            city.encode("utf-8"),
            None,
            property_name.encode("utf-8") if property_name else None,
            size,
            land_size,
            rooms,
            year,
            floor,
            total_floors,
            unit_per_floor,
            elevator,
            parking,
            warehouse,
            balcony,
            rebuilt,
            pool,
            business_deed,
            0 if lang == "fa" else 1,
            ctypes.byref(output),
            self.error,
            len(self.error),
        )
        assert status == 0, self.error.value.decode("utf-8", "replace")
        try:
            return json.loads(output.value.decode("utf-8"))
        finally:
            self.lib.re_free_string(output)

    def close(self) -> None:
        if self.model:
            self.lib.re_model_free(self.model)
            self.model = None


def _python_probabilities(case: dict) -> np.ndarray:
    artifact = joblib.load(CLASSIFIER_PATH)
    pipeline = artifact["pipeline"]
    elevator = case.get("elevator", -1)
    parking = case.get("parking", -1)
    warehouse = case.get("warehouse", -1)
    def flag(value: int) -> str:
        return "true" if value == 1 else ("false" if value == 0 else "nan")

    listing = build_listing(
        city=case.get("city", "tehran"),
        size=case["size"],
        rooms=str(case.get("rooms", 2)),
        year=str(case.get("year", 1395)),
        floor=str(case.get("floor", 0)),
        neighborhood=case.get("neighborhood"),
        property_slug=case.get("property_slug", "apartment-sell"),
        elevator=flag(elevator),
        parking=flag(parking),
        warehouse=flag(warehouse),
        land_size=case.get("land_size"),
        total_floors=None if case.get("total_floors", -1) < 0 else str(case["total_floors"]),
        unit_per_floor=None if case.get("unit_per_floor", -1) < 0 else str(case["unit_per_floor"]),
        balcony=flag(case.get("balcony", -1)),
        rebuilt=flag(case.get("rebuilt", -1)),
        pool=flag(case.get("pool", -1)),
        business_deed=flag(case.get("business_deed", -1)),
    )
    X = clean(listing).reindex(columns=FEATURE_COLUMNS)
    for column in CATEGORICAL_FEATURES:
        X[column] = X[column].astype("object")
    return pipeline.predict_proba(X)[0]


@pytest.mark.skipif(_library_path() is None, reason="کتابخانه C ساخته نشده است")
def test_c_layer_matches_python_pipeline():
    library = _library_path()
    assert library is not None
    model = CModel(library, FFI_MODEL_PATH)
    try:
        cases = [
            {
                "city": "tehran",
                "size": 100.0,
                "rooms": 2,
                "year": 1395,
                "floor": 3,
                "elevator": 1,
                "parking": 1,
            },
            {
                "city": "karaj",
                "size": 200.0,
                "property_slug": "house-villa-sell",
                "parking": 1,
            },
            {
                "city": "tehran",
                "size": 60.0,
                "property_slug": "shop-sell",
                "floor": 0,
                "parking": 0,
            },
        ]
        for case in cases:
            result = model.predict(
                city=case["city"],
                size=case["size"],
                rooms=case.get("rooms", 2),
                year=case.get("year", 1395),
                floor=case.get("floor", 0),
                elevator=case.get("elevator", -1),
                parking=case.get("parking", -1),
                warehouse=case.get("warehouse", -1),
                property_name=case.get("property_slug"),
            )
            c_probabilities = np.array(
                [item["probability"] for item in result["probabilities"]]
            )
            python_probabilities = _python_probabilities(case)
            assert np.max(np.abs(c_probabilities - python_probabilities)) < 1e-5
    finally:
        model.close()


@pytest.mark.skipif(_library_path() is None, reason="کتابخانه C ساخته نشده است")
def test_c_layer_full_api_matches_python():
    library = _library_path()
    assert library is not None
    model = CModel(library, FFI_MODEL_PATH)
    try:
        case = {
            "city": "tehran",
            "size": 120.0,
            "land_size": 300.0,
            "rooms": 3,
            "year": 1390,
            "floor": 4,
            "total_floors": 6,
            "unit_per_floor": 2,
            "elevator": 1,
            "parking": 1,
            "warehouse": 1,
            "balcony": 1,
            "rebuilt": 0,
            "pool": 0,
            "business_deed": -1,
        }
        result = model.predict_full(
            city=case["city"],
            size=case["size"],
            land_size=case["land_size"],
            rooms=case["rooms"],
            year=case["year"],
            floor=case["floor"],
            total_floors=case["total_floors"],
            unit_per_floor=case["unit_per_floor"],
            elevator=case["elevator"],
            parking=case["parking"],
            warehouse=case["warehouse"],
            balcony=case["balcony"],
            rebuilt=case["rebuilt"],
            pool=case["pool"],
            business_deed=case["business_deed"],
            property_name="house-villa-sell",
        )
        c_probabilities = np.array(
            [item["probability"] for item in result["probabilities"]]
        )
        python_probabilities = _python_probabilities(
            {**case, "property_slug": "house-villa-sell"}
        )
        assert np.max(np.abs(c_probabilities - python_probabilities)) < 1e-5
    finally:
        model.close()


@pytest.mark.skipif(_library_path() is None, reason="کتابخانه C ساخته نشده است")
def test_c_layer_loads_model_from_memory():
    library = _library_path()
    assert library is not None
    data = FFI_MODEL_PATH.read_bytes()
    buffer = ctypes.create_string_buffer(data, len(data))

    lib = ctypes.CDLL(str(library))
    lib.re_model_load_from_memory.argtypes = [
        ctypes.c_void_p,
        ctypes.c_size_t,
        ctypes.c_char_p,
        ctypes.c_size_t,
    ]
    lib.re_model_load_from_memory.restype = ctypes.c_void_p
    lib.re_model_free.argtypes = [ctypes.c_void_p]

    error = ctypes.create_string_buffer(512)
    model = lib.re_model_load_from_memory(
        ctypes.cast(buffer, ctypes.c_void_p), len(data), error, len(error)
    )
    assert model, error.value.decode("utf-8", "replace")
    lib.re_model_free(model)

    garbage = ctypes.create_string_buffer(b"not a model", 11)
    failed = lib.re_model_load_from_memory(
        ctypes.cast(garbage, ctypes.c_void_p), 11, error, len(error)
    )
    assert not failed
    assert error.value


@pytest.mark.skipif(_library_path() is None, reason="کتابخانه C ساخته نشده است")
def test_c_layer_language_and_errors():
    library = _library_path()
    assert library is not None
    model = CModel(library, FFI_MODEL_PATH)
    try:
        persian = model.predict(city="تهران", size=100.0, lang="fa")
        english = model.predict(city="Tehran", size=100.0, lang="en")
        assert persian["label"] == persian["label_fa"]
        assert english["label"] == english["label_en"]
        assert persian["class_id"] == english["class_id"]
        assert abs(persian["probability"] - english["probability"]) < 1e-12
        assert persian["currency"] == "IRT"

        with pytest.raises(AssertionError):
            model.predict(city="tehran", size=0.0)
    finally:
        model.close()
