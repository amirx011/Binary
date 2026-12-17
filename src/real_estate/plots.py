"""نمودارهای EDA و ارزیابی مدل."""

from __future__ import annotations

from pathlib import Path

import matplotlib

matplotlib.use("Agg")

import matplotlib.pyplot as plt
import numpy as np
import pandas as pd
import seaborn as sns

from real_estate.config import FIGURES_DIR


def set_theme() -> None:
    sns.set_theme(
        context="notebook",
        style="whitegrid",
        palette="viridis",
        font="DejaVu Sans",
    )
    plt.rcParams["figure.dpi"] = 120
    plt.rcParams["savefig.bbox"] = "tight"


def target_distribution(df: pd.DataFrame, target: str = "price_value") -> plt.Figure:
    fig, axes = plt.subplots(1, 2, figsize=(12, 4))

    sns.histplot(df[target], bins=60, ax=axes[0], color="#2a9d8f")
    axes[0].set_title("توزیع قیمت")
    axes[0].set_xlabel("قیمت (تومان)")

    sns.histplot(np.log1p(df[target]), bins=60, ax=axes[1], color="#e76f51")
    axes[1].set_title("توزیع log(1 + قیمت)")
    axes[1].set_xlabel("log1p قیمت")

    return fig


def price_per_meter_by_city(df: pd.DataFrame, top_n: int = 10) -> plt.Figure:
    data = (
        df.dropna(subset=["price_per_meter", "city_slug"])
        .groupby("city_slug")["price_per_meter"]
        .median()
        .nlargest(top_n)
        .sort_values()
    )
    fig, ax = plt.subplots(figsize=(9, 5))
    data.plot.barh(ax=ax, color="#264653")
    ax.set_title("میانه قیمت هر متر مربع به تفکیک شهر")
    ax.set_xlabel("تومان")
    ax.set_ylabel("")
    return fig


def correlation_heatmap(df: pd.DataFrame, columns: list[str], target: str = "price_value") -> plt.Figure:
    cols = [c for c in columns if c in df.columns]
    corr = df[cols + [target]].corr(numeric_only=True)
    fig, ax = plt.subplots(figsize=(11, 8))
    sns.heatmap(corr, cmap="RdBu_r", center=0, annot=False, ax=ax)
    ax.set_title("همبستگی ویژگی‌های عددی")
    return fig


def predicted_vs_actual(y_true, y_pred) -> plt.Figure:
    fig, ax = plt.subplots(figsize=(6, 6))
    ax.scatter(y_true, y_pred, s=8, alpha=0.3, color="#457b9d")
    limit = [0, max(float(np.max(y_true)), float(np.max(y_pred)))]
    ax.plot(limit, limit, "r--", linewidth=1)
    ax.set_xlabel("قیمت واقعی")
    ax.set_ylabel("قیمت پیش‌بینی‌شده")
    ax.set_title("واقعی در برابر پیش‌بینی")
    return fig


def feature_importance(importance: pd.Series, top_n: int = 25) -> plt.Figure:
    data = importance.nlargest(top_n).sort_values()
    fig, ax = plt.subplots(figsize=(8, max(4, 0.3 * len(data))))
    data.plot.barh(ax=ax, color="#2a9d8f")
    ax.set_title("مهم‌ترین ویژگی‌ها")
    ax.set_xlabel("اهمیت")
    return fig


def confusion_matrix_plot(matrix, labels: list[str] | None = None) -> plt.Figure:
    fig, ax = plt.subplots(figsize=(6, 5))
    sns.heatmap(
        matrix,
        annot=True,
        fmt="d",
        cmap="Blues",
        cbar=False,
        xticklabels=labels,
        yticklabels=labels,
        ax=ax,
    )
    ax.set_xlabel("Predicted")
    ax.set_ylabel("Actual")
    ax.set_title("Confusion matrix")
    return fig


def save_figure(fig: plt.Figure, name: str, directory: Path | None = None) -> Path:
    directory = directory or FIGURES_DIR
    directory.mkdir(parents=True, exist_ok=True)
    path = directory / f"{name}.png"
    fig.savefig(path)
    plt.close(fig)
    return path
