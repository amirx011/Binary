"""فشرده‌سازی CSV خام به xz تا حجم پروژه کم شود.

`make train` این ماژول را خودکار اجرا می‌کند:
    python -m real_estate.data.compress --slim --remove-source

حالت `--slim` فقط ستون‌های لازم مدل را نگه می‌دارد (title/description حذف می‌شوند)
و حجم آرشیو را از ~۱۰۳ به ~۱۸ مگابایت می‌رساند.

اگر CSV ساده وجود نداشته باشد و فقط آرشیو .xz باشد، کاری نمی‌کند؛
pandas آرشیو را مستقیم می‌خواند و نیازی به استخراج دستی نیست.
"""

from __future__ import annotations

import argparse
import os
import shutil
import subprocess

import pandas as pd

from real_estate.config import RAW_ARCHIVE_PATH, RAW_DATA_PATH, READ_COLUMNS


def _compress(source, target) -> None:
    """فشرده‌سازی با xz چندهسته‌ای؛ در نبود xz از lzma پایتون استفاده می‌شود."""
    if shutil.which("xz"):
        with open(target, "wb") as out:
            subprocess.run(
                ["xz", "-9", "-T0", "-c", str(source)],
                stdout=out,
                check=True,
            )
        return

    import lzma

    with open(source, "rb") as src, lzma.open(target, "wb", preset=9) as dst:
        shutil.copyfileobj(src, dst)


def _count_rows(path, compression="infer") -> int:
    rows = 0
    for chunk in pd.read_csv(
        path, usecols=[0], chunksize=500_000, low_memory=False, compression=compression
    ):
        rows += len(chunk)
    return rows


def _make_slim_csv(source, target) -> None:
    """نوشتن نسخه سبک فقط با ستون‌های موردنیاز مدل (بدون متن آگهی)."""
    reader = pd.read_csv(
        source,
        usecols=READ_COLUMNS,
        chunksize=300_000,
        low_memory=False,
        encoding="utf-8-sig",
    )
    first = True
    for chunk in reader:
        chunk.to_csv(target, mode="w" if first else "a", header=first, index=False)
        first = False


def ensure_compressed(
    source=RAW_DATA_PATH,
    target=RAW_ARCHIVE_PATH,
    remove_source: bool = False,
    force: bool = False,
    slim: bool = False,
) -> str:
    if not source.exists():
        if target.exists():
            size_mb = target.stat().st_size / 1_048_576
            return f"داده فشرده آماده است: {target.name} ({size_mb:.0f} مگابایت)"
        raise FileNotFoundError(
            f"نه {source.name} هست و نه {target.name}. داده را در data/raw/ بگذار."
        )

    if target.exists() and not force and target.stat().st_mtime >= source.stat().st_mtime:
        return f"آرشیو به‌روز است: {target.name}"

    tmp_archive = target.with_suffix(target.suffix + ".tmp")
    tmp_csv = source.with_name(source.name + ".slim")
    tmp_archive.unlink(missing_ok=True)
    tmp_csv.unlink(missing_ok=True)

    try:
        print(f"در حال فشرده‌سازی {source.name} ...")
        to_compress = source
        if slim:
            print("حذف ستون‌های غیرضروری (title/description) ...")
            _make_slim_csv(source, tmp_csv)
            to_compress = tmp_csv

        _compress(to_compress, tmp_archive)

        source_rows = _count_rows(source)
        # پسوند tmp برای pandas گمراه‌کننده است؛ فشرده‌سازی را صریح می‌دهیم
        archive_rows = _count_rows(tmp_archive, compression="xz")
        if source_rows != archive_rows:
            raise RuntimeError(
                f"تعداد ردیف‌ها یکی نیست: منبع {source_rows:,} / آرشیو {archive_rows:,}"
            )
    except Exception:
        tmp_archive.unlink(missing_ok=True)
        tmp_csv.unlink(missing_ok=True)
        raise

    os.replace(tmp_archive, target)
    tmp_csv.unlink(missing_ok=True)
    size_mb = target.stat().st_size / 1_048_576
    message = f"آرشیو ساخته شد: {target.name} ({size_mb:.0f} مگابایت، {archive_rows:,} ردیف)"

    if remove_source:
        source.unlink()
        message += " | CSV اصلی حذف شد"
    return message


def main(argv=None) -> None:
    parser = argparse.ArgumentParser(description="فشرده‌سازی داده خام")
    parser.add_argument("--remove-source", action="store_true", help="حذف CSV بعد از فشرده‌سازی مطمئن")
    parser.add_argument("--force", action="store_true", help="حتی اگر آرشیو به‌روز است دوباره بساز")
    parser.add_argument("--slim", action="store_true", help="فقط ستون‌های لازم مدل را نگه دار")
    args = parser.parse_args(argv)

    print(
        ensure_compressed(
            remove_source=args.remove_source,
            force=args.force,
            slim=args.slim,
        )
    )


if __name__ == "__main__":
    main()
