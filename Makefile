PY := uv run python

.PHONY: setup data train train-quick train-classifier classify ffi-export ffi-build ffi-test flutter-sync flutter-test flutter-run clean-flutter predict test eda clean package package-linux package-android package-windows package-ios package-clean icons size help

setup:            ## ساخت محیط و نصب وابستگی‌ها
	uv sync

data:             ## اگر CSV ساده باشد، خودکار سبک و فشرده می‌کند (۷۴۵MB → ~۱۸MB)
	$(PY) -m real_estate.data.compress --slim --remove-source

train: data       ## آموزش کامل با XGBoost
	$(PY) -m real_estate.models.train --model xgboost

train-quick: data ## آموزش سریع روی نمونه ۱۰۰ هزار ردیفی
	$(PY) -m real_estate.models.train --model ridge --nrows 300000 --sample 100000

train-classifier: data ## آموزش مدل دسته‌بندی بازه قیمت + خروجی FFI
	$(PY) -m real_estate.models.train_classifier --model xgboost
	$(PY) -m real_estate.models.export_ffi

classify:         ## پیش‌بینی تعاملی بازه قیمت یک ملک (ARGS="--text '...'")
	$(PY) -m real_estate.models.classify $(ARGS)

ffi-export:       ## ساخت فایل باینری مدل برای لایه C
	$(PY) -m real_estate.models.export_ffi

ffi-build: ffi-export ## ساخت کتابخانه C (Linux/macOS/Windows/Android با CMake)
	cmake -S ffi -B ffi/build -DCMAKE_BUILD_TYPE=Release
	cmake --build ffi/build -j

ffi-test: ffi-build ## تست سریع لایه C با یک ملک نمونه
	./ffi/build/real_estate_predict models/classifier.bin تهران 100 fa 2 1395 3 1 1 0
	./ffi/build/real_estate_predict models/classifier.bin tehran 100 en 2 1395 3 1 1 0

flutter-sync: ffi-export ## همگام‌سازی کد C و مدل با پلاگین فلاتر
	cp ffi/src/real_estate.c flutter/real_estate_ffi/src/real_estate.c
	cp ffi/include/real_estate.h flutter/real_estate_ffi/src/real_estate.h
	cp models/classifier.bin flutter/real_estate_ffi/assets/classifier.bin

flutter-test: flutter-sync ## تحلیل و تست پلاگین فلاتر (Linux)
	cd flutter/real_estate_ffi && flutter analyze
	cmake -S flutter/real_estate_ffi/src -B flutter/real_estate_ffi/build/test-native -DCMAKE_BUILD_TYPE=Release >/dev/null
	cmake --build flutter/real_estate_ffi/build/test-native -j >/dev/null
	cd flutter/real_estate_ffi && \
		LD_LIBRARY_PATH="$$PWD/build/test-native" \
		DYLD_LIBRARY_PATH="$$PWD/build/test-native" \
		flutter test test/real_estate_ffi_test.dart

flutter-run: flutter-sync ## اجرای اپ نمونه فلاتر روی لینوکس
	cd flutter/real_estate_ffi/example && flutter run -d linux

predict: data     ## پیش‌بینی روی ۵۰۰ آگهی
	$(PY) -m real_estate.models.predict --nrows 500

test:             ## اجرای تست‌ها
	uv run pytest -q

eda:              ## باز کردن نوتبوک‌ها (Jupyter فقط همان لحظه نصب می‌شود)
	uv run --group notebook jupyter lab notebooks

clean:            ## پاک کردن خروجی‌های تولیدشده
	rm -f models/*.joblib reports/figures/*.png reports/*.json
	rm -rf ffi/build

clean-flutter:    ## پاک کردن خروجی‌های build فلاتر (فضای دیسک)
	rm -rf flutter/real_estate_ffi/build flutter/real_estate_ffi/example/build
	rm -rf flutter/real_estate_ffi/.dart_tool flutter/real_estate_ffi/example/.dart_tool
	rm -rf flutter/real_estate_ffi/example/android/.gradle flutter/real_estate_ffi/example/android/.cxx
	rm -rf flutter/real_estate_ffi/example/android/app/.cxx

# ---------------------------------------------------------------------------
# بسته‌بندی و نصب / Packaging and installers
# ---------------------------------------------------------------------------
icons:            ## ساخت دوباره آیکون‌های برنامه برای همه پلتفرم‌ها
	$(PY) packaging/make_icons.py

package: package-linux package-android ## بسته‌های قابل ساخت روی همین میزبان

package-linux:    ## بسته نصبی لینوکس: dist/*.tar.gz
	bash packaging/linux/build.sh

package-android:  ## APK یونیورسال: dist/*-universal.apk
	bash packaging/android/build.sh

package-windows:  ## ویندوزی: روی ویندوز «.\\package.ps1 windows» را اجرا کن
	@echo "Windows packages must be built on Windows: .\\package.ps1 windows"
	@exit 1

package-ios:      ## iOS: روی macOS با Xcode (flutter build ipa)
	bash packaging/ios/build.sh

package-clean:    ## پاک کردن dist/ و خروجی‌های موقت فلاتر
	rm -rf dist
	$(MAKE) clean-flutter

size:             ## نمایش حجم پروژه و پوشه‌های سنگین (سقف ۵۰۰MB)
	@du -sh .venv data models flutter dist 2>/dev/null || true
	@echo "---"
	@du -sh .

help:             ## نمایش همین راهنما
	@awk 'BEGIN {FS = ":.*?## "} /^[a-zA-Z_-]+:.*?## / {printf "  \033[36m%-18s\033[0m %s\n", $$1, $$2}' $(MAKEFILE_LIST)
