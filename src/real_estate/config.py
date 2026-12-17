"""تنظیمات مرکزی پروژه: مسیرها، ستون‌ها و پارامترهای مدل."""

from pathlib import Path

# --- مسیرها -----------------------------------------------------------------
PROJECT_ROOT = Path(__file__).resolve().parents[2]

DATA_DIR = PROJECT_ROOT / "data"
RAW_DIR = DATA_DIR / "raw"
INTERIM_DIR = DATA_DIR / "interim"
PROCESSED_DIR = DATA_DIR / "processed"
MODELS_DIR = PROJECT_ROOT / "models"
REPORTS_DIR = PROJECT_ROOT / "reports"
FIGURES_DIR = REPORTS_DIR / "figures"

RAW_DATA_PATH = RAW_DIR / "real_estate_ads.csv"
# نسخه فشرده‌شده (xz) که pandas مستقیم می‌خواند؛ برای کاهش حجم ۷۴۵MB به ~۷۰MB
RAW_ARCHIVE_PATH = RAW_DIR / "real_estate_ads.csv.xz"
MODEL_PATH = MODELS_DIR / "model.joblib"
CLASSIFIER_PATH = MODELS_DIR / "classifier.joblib"
FFI_MODEL_PATH = MODELS_DIR / "classifier.bin"
FFI_META_PATH = MODELS_DIR / "classifier_meta.json"
METRICS_PATH = REPORTS_DIR / "metrics.json"
CLASSIFICATION_METRICS_PATH = REPORTS_DIR / "classification.json"

# --- هدف --------------------------------------------------------------------
TARGET = "price_value"          # قیمت فروش (تومان)
LOG_TARGET = True               # آموزش روی log1p قیمت؛ توزیع قیمت به‌شدت چوله است

# --- ستون‌ها -----------------------------------------------------------------
ID_COLUMNS = ["title", "description", "created_at_month", "rent_mode", "price_mode"]

NUMERIC_FEATURES = [
    "land_size",
    "building_size",
    "rooms_count",
    "floor",
    "total_floors_count",
    "unit_per_floor",
    "construction_year",
    "building_age",
    "location_latitude",
    "location_longitude",
    "location_radius",
    "regular_person_capacity",
    "extra_person_capacity",
    "cost_per_extra_person",
    "rent_price_on_regular_days",
    "rent_price_on_special_days",
    "rent_price_at_weekends",
    # Derived ratios: they are computed in data.load.clean for both training
    # and single-listing inference, so the C layer can reproduce them.
    "land_to_building_ratio",
    "floor_ratio",
    "size_per_room",
    "total_area",
]

BOOLEAN_FEATURES = [
    "has_business_deed",
    "has_balcony",
    "has_elevator",
    "has_warehouse",
    "has_parking",
    "is_rebuilt",
    "has_water",
    "has_warm_water_provider",
    "has_electricity",
    "has_gas",
    "has_heating_system",
    "has_cooling_system",
    "has_restroom",
    "has_security_guard",
    "has_barbecue",
    "has_pool",
    "has_jacuzzi",
    "has_sauna",
    # Derived flags, also mirrored by ffi/src/real_estate.c.
    "has_all_core_amenities",
    "is_new_build",
    "is_high_floor",
    "is_ground_floor",
    "is_apartment",
    "is_villa",
    "is_plot",
    "is_commercial",
]

CATEGORICAL_FEATURES = [
    "cat2_slug",
    "cat3_slug",
    "city_slug",
    "neighborhood_slug",
    "user_type",
    "deed_type",
    "building_direction",
    "floor_material",
    "property_type",
]

DERIVED_NUMERIC = [
    "land_to_building_ratio",
    "floor_ratio",
    "size_per_room",
    "total_area",
]
DERIVED_BOOLEAN = [
    "has_all_core_amenities",
    "is_new_build",
    "is_high_floor",
    "is_ground_floor",
    "is_apartment",
    "is_villa",
    "is_plot",
    "is_commercial",
]
DERIVED_FEATURES = DERIVED_NUMERIC + DERIVED_BOOLEAN

FEATURE_COLUMNS = NUMERIC_FEATURES + BOOLEAN_FEATURES + CATEGORICAL_FEATURES

# Sale listing categories present in the dataset. Rentals are excluded because
# their price_value means rent/deposit, not a sale price.
SALE_PROPERTY_SLUGS = [
    "apartment-sell",
    "house-villa-sell",
    "plot-old",
    "shop-sell",
    "industry-agriculture-business-sell",
    "office-sell",
    "presell",
    "partnership",
]

# ستون‌هایی که موقع خواندن CSV لازم داریم (بقیه، از جمله description، خوانده نمی‌شوند)
# building_age در clean ساخته می‌شود و ستون CSV نیست.
READ_COLUMNS = sorted(
    (set(FEATURE_COLUMNS) - {"building_age"} - set(DERIVED_FEATURES))
    | {TARGET, "created_at_month"}
)

# --- آموزش -------------------------------------------------------------------
RANDOM_STATE = 42
TEST_SIZE = 0.2
SAMPLE_SIZE = None              # None یعنی کل دیتاست
MIN_TARGET = 1_000_000          # حذف قیمت‌های غیرواقعی/صفر
TARGET_QUANTILE_UPPER = 0.999   # حذف ۰.۱٪ گران‌ترین آگهی‌ها به‌عنوان پرت
