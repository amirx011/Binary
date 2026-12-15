"""تست‌های بازه‌بندی قیمت و ورودی مدل دسته‌بندی."""

import numpy as np

from real_estate.features.target import (
    assign_bins,
    class_price_stats,
    price_bin_edges,
    price_range_labels,
)
from real_estate.models.classify import (
    build_listing,
    parse_listing_text,
    resolve_city,
    resolve_property,
)


def test_price_bins_and_labels():
    y = np.arange(1, 101, dtype="float64")
    edges = price_bin_edges(y, n_bins=4)

    assert len(edges) == 5
    assert np.isneginf(edges[0])
    assert np.isposinf(edges[-1])

    labels = price_range_labels(edges)
    assert len(labels) == 4
    assert labels[0].startswith("کمتر از")
    assert labels[-1].startswith("بیشتر از")

    labels_en = price_range_labels(edges, lang="en")
    assert len(labels_en) == 4
    assert labels_en[0].startswith("Under")
    assert labels_en[-1].startswith("Over")

    classes = assign_bins(y, edges)
    assert classes.min() == 0
    assert classes.max() == 3
    assert len(set(classes)) == 4


def test_class_stats_counts():
    y = np.array([1, 2, 3, 4, 5, 6, 7, 8], dtype="float64")
    edges = price_bin_edges(y, n_bins=4)
    labels = price_range_labels(edges)
    classes = assign_bins(y, edges)

    stats = class_price_stats(y, classes, labels)
    assert sum(item["count"] for item in stats) == len(y)
    assert all(item["median"] > 0 for item in stats)


def test_city_and_property_resolution():
    assert resolve_city("تهران") == "tehran"
    assert resolve_city("کرج") == "karaj"
    assert resolve_city("TEHRAN") == "tehran"
    assert resolve_property("آپارتمان") == "apartment-sell"
    assert resolve_property("villa") == "house-villa-sell"


def test_build_listing_has_all_features():
    listing = build_listing(city="tehran", size=100, rooms="2", year="1395")
    assert len(listing) == 1
    assert listing.loc[0, "cat3_slug"] == "apartment-sell"
    assert listing.loc[0, "cat2_slug"] == "residential-sell"
    assert listing.loc[0, "building_size"] == 100


def test_build_listing_maps_commercial_cat2():
    shop = build_listing(city="tehran", size=60, property_slug="shop-sell")
    presell = build_listing(city="tehran", size=100, property_slug="presell")
    office = build_listing(city="tehran", size=90, property_slug="office-sell")

    assert shop.loc[0, "cat2_slug"] == "commercial-sell"
    assert office.loc[0, "cat2_slug"] == "commercial-sell"
    assert presell.loc[0, "cat2_slug"] == "real-estate-services"


def test_derived_features_match_c_layer():
    from real_estate.data.load import clean

    listing = build_listing(
        city="tehran",
        size=100,
        rooms="2",
        year="1395",
        floor="3",
        total_floors="5",
        unit_per_floor="2",
        land_size=200,
        elevator="true",
        parking="true",
        warehouse="true",
        balcony="true",
    )
    df = clean(listing).iloc[0]

    assert df["land_to_building_ratio"] == 2.0
    assert df["total_area"] == 300.0
    assert df["floor_ratio"] == 0.6
    assert df["size_per_room"] == 50.0
    assert df["has_all_core_amenities"] == 1.0
    assert df["is_high_floor"] == 0.0
    assert df["is_ground_floor"] == 0.0
    assert df["is_apartment"] == 1.0
    assert df["is_villa"] == 0.0
    assert df["has_balcony"] == 1.0


def test_parse_persian_and_english_listing_text():
    persian = parse_listing_text("خانه ۱۰۰ متری تهران")
    assert persian["city"] == "tehran"
    assert persian["size"] == 100
    assert persian["property_slug"] == "apartment-sell"
    assert persian["parking"] == "nan"

    villa = parse_listing_text("ویلای ۲۵۰ متری کرج")
    assert villa["property_slug"] == "house-villa-sell"

    negated = parse_listing_text("آپارتمان ۹۰ متری مشهد بدون پارکینگ با آسانسور")
    assert negated["parking"] == "false"
    assert negated["elevator"] == "true"

    english = parse_listing_text(
        "2 bedroom apartment 85 m2 in Tehran with parking and elevator"
    )
    assert english["city"] == "tehran"
    assert english["size"] == 85
    assert english["rooms"] == "2"
    assert english["parking"] == "true"
    assert english["elevator"] == "true"

    detailed = parse_listing_text(
        "آپارتمان ۱۲۰ متری کرج، طبقه ۳، سال ساخت ۱۳۹۵، پارکینگ دارد"
    )
    assert detailed["city"] == "karaj"
    assert detailed["floor"] == "3"
    assert detailed["year"] == "1395"
    assert detailed["parking"] == "true"

    assert parse_listing_text("villa 250 m2 in Karaj, built 2021")["year"] == "1400"


def test_parse_listing_text_requires_size():
    import pytest

    with pytest.raises(ValueError):
        parse_listing_text("آپارتمان در تهران")
