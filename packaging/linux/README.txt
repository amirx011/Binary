Property Valuer — ارزشیاب ملک
=============================

نسخه آفلاین برآورد بازه قیمتی املاک ایران.
Offline Iranian property price-range estimator (Persian / English).

نصب برای کاربر فعلی / Install for the current user
--------------------------------------------------
    ./install.sh
    real-estate-valuator

نصب سیستمی / System-wide install
--------------------------------
    sudo ./install.sh --system

نصب در مسیر دلخواه / Custom prefix
-----------------------------------
    ./install.sh --prefix "$HOME/.local"
    ./install.sh --prefix /opt/valuator

حذف / Uninstall
---------------
    ./uninstall.sh              # or: sudo ./uninstall.sh --system

جزئیات / Notes
--------------
* The app contains the trained model; no Python, no internet, no XGBoost.
* مدل داخل برنامه است؛ به پایتون، اینترنت یا XGBoost نیاز ندارد.
* Requires a desktop with GTK 3 and OpenGL (standard on Ubuntu/Fedora/Arch).
* اگر آیکون در منوی برنامه‌ها دیده نشد، یک‌بار از حساب خارج و وارد شو.
* Uninstall leaves no user data behind; the app stores nothing on disk.

اسکریپت نصب به فایل app/ دست نمی‌زند؛ می‌توانی قبل از نصب آن را تست کنی:
    ./app/real-estate-valuator
