#!/usr/bin/env python3
"""Generate the app icon for every target from one deterministic drawing.

Run from anywhere:

    uv run python packaging/make_icons.py

Outputs are committed, so packaging does not need this step, but it keeps the
Linux, Windows, Android, iOS and macOS icons visually identical.
"""

from __future__ import annotations

import json
from pathlib import Path

from PIL import Image, ImageDraw

PACKAGING_DIR = Path(__file__).resolve().parent
ROOT = PACKAGING_DIR.parent
EXAMPLE = ROOT / "flutter" / "real_estate_ffi" / "example"
ASSETS = PACKAGING_DIR / "assets"

BRAND = (207, 188, 247)      # pastel lavender
BRAND_DARK = (150, 120, 214)  # deeper lavender for the gradient tail
PAPER = (46, 27, 86)          # plum ink for the house mark
ACCENT = (180, 100, 47)       # warm accent bars

MASTER = 1024
SUPERSAMPLE = 4


def _draw_master() -> Image.Image:
    side = MASTER * SUPERSAMPLE
    image = Image.new("RGB", (side, side), BRAND)
    draw = ImageDraw.Draw(image)

    # Vertical gradient keeps the flat mark from looking muddy on dark docks.
    for y in range(side):
        t = y / (side - 1)
        color = tuple(
            round(BRAND[i] + (BRAND_DARK[i] - BRAND[i]) * t) for i in range(3)
        )
        draw.line([(0, y), (side, y)], fill=color)

    # Roof.
    draw.polygon(
        [
            (0.500 * side, 0.190 * side),
            (0.120 * side, 0.492 * side),
            (0.880 * side, 0.492 * side),
        ],
        fill=PAPER,
    )
    # House body.
    draw.rounded_rectangle(
        [0.235 * side, 0.462 * side, 0.765 * side, 0.812 * side],
        radius=0.022 * side,
        fill=PAPER,
    )
    # Ascending value bars inside the body.
    bars = (
        (0.330, 0.712),
        (0.452, 0.655),
        (0.574, 0.585),
    )
    bar_width = 0.084
    for left, top in bars:
        draw.rounded_rectangle(
            [left * side, top * side, (left + bar_width) * side, 0.756 * side],
            radius=0.014 * side,
            fill=ACCENT,
        )
    # Baseline under the bars.
    draw.rounded_rectangle(
        [0.306 * side, 0.766 * side, 0.694 * side, 0.786 * side],
        radius=0.010 * side,
        fill=BRAND,
    )

    return image.resize((MASTER, MASTER), Image.LANCZOS)


def _rounded(image: Image.Image, radius_fraction: float = 0.225,
             padding_fraction: float = 0.0) -> Image.Image:
    """Return an RGBA copy with rounded corners and optional transparent padding."""
    if padding_fraction:
        inner = round(MASTER * (1 - 2 * padding_fraction))
        scaled = image.resize((inner, inner), Image.LANCZOS)
        canvas = Image.new("RGBA", (MASTER, MASTER), (0, 0, 0, 0))
        offset = (MASTER - inner) // 2
        canvas.paste(scaled, (offset, offset))
        image = canvas
    else:
        image = image.convert("RGBA")

    side = image.size[0]
    mask = Image.new("L", (side, side), 0)
    ImageDraw.Draw(mask).rounded_rectangle(
        [0, 0, side - 1, side - 1],
        radius=round(side * radius_fraction),
        fill=255,
    )
    image.putalpha(mask)
    return image


def _save(image: Image.Image, path: Path, px: int) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    resized = image.resize((px, px), Image.LANCZOS)

    if path.suffix == ".png" and resized.mode == "RGBA":
        # Alpha is required for transparent corners, except on iOS where Apple
        # rejects icons that contain an alpha channel.
        resized.save(path, optimize=True)
    else:
        resized.convert("RGB" if resized.mode != "RGBA" else "RGBA").save(path)
    print(f"  {path.relative_to(ROOT)}  {px}x{px}")


def generate_ios(full: Image.Image) -> None:
    appicon = EXAMPLE / "ios" / "Runner" / "Assets.xcassets" / "AppIcon.appiconset"
    contents = json.loads((appicon / "Contents.json").read_text(encoding="utf-8"))
    for entry in contents.get("images", []):
        filename = entry.get("filename")
        if not filename:
            continue
        width = float(entry["size"].split("x")[0])
        scale = float(entry["scale"].rstrip("x"))
        _save(full, appicon / filename, round(width * scale))


def generate_macos(rounded: Image.Image) -> None:
    appicon = EXAMPLE / "macos" / "Runner" / "Assets.xcassets" / "AppIcon.appiconset"
    contents = json.loads((appicon / "Contents.json").read_text(encoding="utf-8"))
    for entry in contents.get("images", []):
        filename = entry.get("filename")
        if not filename:
            continue
        width = float(entry["size"].split("x")[0])
        scale = float(entry["scale"].rstrip("x"))
        _save(rounded, appicon / filename, round(width * scale))


def generate_android(rounded: Image.Image) -> None:
    densities = {
        "mipmap-mdpi": 48,
        "mipmap-hdpi": 72,
        "mipmap-xhdpi": 96,
        "mipmap-xxhdpi": 144,
        "mipmap-xxxhdpi": 192,
    }
    res = EXAMPLE / "android" / "app" / "src" / "main" / "res"
    for folder, px in densities.items():
        _save(rounded, res / folder / "ic_launcher.png", px)


def generate_windows(rounded: Image.Image) -> None:
    target = EXAMPLE / "windows" / "runner" / "resources" / "app_icon.ico"
    target.parent.mkdir(parents=True, exist_ok=True)
    sizes = [(16, 16), (24, 24), (32, 32), (48, 48), (64, 64), (128, 128), (256, 256)]
    base = rounded.resize((256, 256), Image.LANCZOS)
    base.save(target, format="ICO", sizes=sizes)
    print(f"  {target.relative_to(ROOT)}  multi-size ICO")
    installer_icon = ASSETS / "real-estate-valuator.ico"
    base.save(installer_icon, format="ICO", sizes=sizes)
    print(f"  {installer_icon.relative_to(ROOT)}  multi-size ICO")


def main() -> None:
    full = _draw_master()
    rounded = _rounded(full)
    macOS = _rounded(full, radius_fraction=0.20, padding_fraction=0.08)

    print("Writing icons...")
    _save(full.convert("RGB"), ASSETS / "icon-1024.png", MASTER)
    _save(rounded, ASSETS / "icon-rounded-1024.png", MASTER)
    _save(rounded, ASSETS / "real-estate-valuator.png", 256)
    generate_android(rounded)
    generate_ios(full.convert("RGB"))
    generate_macos(macOS)
    generate_windows(rounded)


if __name__ == "__main__":
    main()
