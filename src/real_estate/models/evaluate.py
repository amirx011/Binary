"""معیارهای ارزیابی و ذخیره نتایج."""

from __future__ import annotations

import json
from pathlib import Path

import numpy as np


def regression_metrics(y_true, y_pred) -> dict[str, float]:
    """MAE، MSE، RMSE، R² و MAPE (درصد)."""
    y_true = np.asarray(y_true, dtype="float64")
    y_pred = np.asarray(y_pred, dtype="float64")

    mae = float(np.mean(np.abs(y_true - y_pred)))
    mse = float(np.mean((y_true - y_pred) ** 2))
    rmse = float(np.sqrt(mse))

    ss_res = float(np.sum((y_true - y_pred) ** 2))
    ss_tot = float(np.sum((y_true - y_true.mean()) ** 2))
    r2 = 1.0 - ss_res / ss_tot if ss_tot > 0 else float("nan")

    non_zero = y_true != 0
    mape = float(np.mean(np.abs((y_true[non_zero] - y_pred[non_zero]) / y_true[non_zero])) * 100)

    return {
        "mae": mae,
        "mse": mse,
        "rmse": rmse,
        "r2": r2,
        "mape": mape,
    }


def save_metrics(metrics: dict, path: Path) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(metrics, indent=2, ensure_ascii=False), encoding="utf-8")


def format_metrics(metrics: dict) -> str:
    return (
        f"MAE  = {metrics['mae']:,.0f} تومان\n"
        f"RMSE = {metrics['rmse']:,.0f} تومان\n"
        f"R²   = {metrics['r2']:.4f}\n"
        f"MAPE = {metrics['mape']:.1f}%"
    )
