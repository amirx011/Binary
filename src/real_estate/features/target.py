"""ساخت بازه‌های قیمتی برای مدل دسته‌بندی."""

from __future__ import annotations

import numpy as np
import pandas as pd


def format_toman(value: float) -> str:
    """نمایش خوانا از مبلغ تومانی (فارسی)."""
    if not np.isfinite(value):
        return "?"
    if abs(value) >= 1_000_000_000:
        return f"{value / 1_000_000_000:.1f} میلیارد"
    if abs(value) >= 1_000_000:
        return f"{value / 1_000_000:.0f} میلیون"
    return f"{value:,.0f}"


def format_toman_en(value: float) -> str:
    """Human readable Toman amount (English)."""
    if not np.isfinite(value):
        return "?"
    if abs(value) >= 1_000_000_000:
        return f"{value / 1_000_000_000:.1f}B Toman"
    if abs(value) >= 1_000_000:
        return f"{value / 1_000_000:.0f}M Toman"
    return f"{value:,.0f} Toman"


def price_bin_edges(y, n_bins: int = 4) -> np.ndarray:
    """مرزهای چارک‌های قیمت؛ ابتدا و انتها بی‌نهایت می‌شوند."""
    values = np.asarray(y, dtype="float64")
    quantiles = np.linspace(0.0, 1.0, n_bins + 1)
    edges = np.unique(np.quantile(values, quantiles)).astype("float64")
    if len(edges) < 2:
        raise ValueError("برای ساخت بازه‌ها حداقل دو قیمت متفاوت لازم است.")
    edges[0] = -np.inf
    edges[-1] = np.inf
    return edges


def _compact_pair(low: float, high: float, lang: str) -> str | None:
    """یک واحد برای هر دو سر بازه تا برچسب کوتاه بماند: «2.9 تا 6.0 میلیارد»."""
    for scale, fa_unit, en_unit in (
        (1_000_000_000, "میلیارد", "B"),
        (1_000_000, "میلیون", "M"),
    ):
        if low >= scale and high >= scale:
            if lang == "en":
                return f"{low / scale:.1f}–{high / scale:.1f}{en_unit} Toman"
            return f"{low / scale:.1f} تا {high / scale:.1f} {fa_unit} تومان"
    return None


def price_range_labels(edges: np.ndarray, lang: str = "fa") -> list[str]:
    """برچسب فارسی/انگلیسی برای هر بازه قیمتی."""
    labels = []
    for low, high in zip(edges[:-1], edges[1:]):
        if lang == "en":
            if np.isneginf(low):
                labels.append(f"Under {format_toman_en(high)}")
            elif np.isposinf(high):
                labels.append(f"Over {format_toman_en(low)}")
            else:
                labels.append(
                    _compact_pair(low, high, "en")
                    or f"{format_toman_en(low)} to {format_toman_en(high)}"
                )
            continue

        if np.isneginf(low):
            labels.append(f"کمتر از {format_toman(high)} تومان")
        elif np.isposinf(high):
            labels.append(f"بیشتر از {format_toman(low)} تومان")
        else:
            labels.append(
                _compact_pair(low, high, "fa")
                or f"{format_toman(low)} تا {format_toman(high)} تومان"
            )
    return labels


def assign_bins(y, edges: np.ndarray) -> np.ndarray:
    """تبدیل قیمت به شماره کلاس (۰ تا n-1)."""
    bins = pd.cut(y, bins=edges, labels=False, include_lowest=True)
    return bins.astype("int64")


def class_price_stats(
    y, class_ids, labels: list[str], tip_quantiles=(0.2, 0.8)
) -> list[dict]:
    """میانه و میانگین قیمت واقعی هر کلاس برای نمایش و برآورد."""
    y = np.asarray(y, dtype="float64")
    class_ids = np.asarray(class_ids)
    stats = []
    for index, label in enumerate(labels):
        mask = class_ids == index
        values = y[mask]
        stats.append(
            {
                "class_id": index,
                "label": label,
                "count": int(mask.sum()),
                "median": float(np.median(values)) if len(values) else float("nan"),
                "mean": float(np.mean(values)) if len(values) else float("nan"),
                "tip_low": float(np.quantile(values, tip_quantiles[0]))
                if len(values)
                else float("nan"),
                "tip_high": float(np.quantile(values, tip_quantiles[1]))
                if len(values)
                else float("nan"),
            }
        )
    return stats
