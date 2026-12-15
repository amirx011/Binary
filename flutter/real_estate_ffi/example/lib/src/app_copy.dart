import 'text_utils.dart';

/// Bilingual UI copy. Keeping both languages in one class keeps the layout
/// code free of scattered ternaries.
class AppCopy {
  const AppCopy({required this.fa});

  final bool fa;

  String pick(String persian, String english) => fa ? persian : english;

  String get appName => pick('ارزشیاب ملک', 'Property Valuer');
  String get appTagline => pick(
    'برآورد بازه قیمتی با مدل یادگیری ماشین',
    'Machine-learning price ranges',
  );
  String get languagePersian => 'فارسی';
  String get languageEnglish => 'English';
  String get copyResult => pick('کپی نتیجه', 'Copy result');
  String get copied => pick('نتیجه در کلیپ‌بورد کپی شد.', 'Result copied to clipboard.');
  String get howItWorks => pick('چطور کار می‌کند؟', 'How it works');
  String get stepOne => pick(
    'مشخصات ملک را وارد کن یا یک جمله بنویس.',
    'Fill in the details or type one sentence.',
  );
  String get stepTwo => pick(
    'دکمه «برآورد قیمت» را بزن.',
    'Tap “Estimate price”.',
  );
  String get stepThree => pick(
    'بازه، احتمال و برآورد تقریبی را ببین.',
    'See the range, confidence and estimate.',
  );

  String get inputTitle => pick('مشخصات ملک', 'Property details');
  String get inputSubtitle => pick(
    'توضیح کوتاه یا جزئیات دقیق را وارد کن.',
    'Start with a sentence or fill in the exact details.',
  );
  String get quickLabel => pick('توضیح سریع', 'Quick description');
  String get quickHint => pick(
    'مثلاً: خانه ۱۰۰ متری تهران با پارکینگ',
    'e.g. 100 m² apartment in Tehran with parking',
  );
  String get applyText => pick('اعمال متن', 'Apply text');
  String get examples => pick('نمونه‌ها', 'Examples');
  String get orDetails => pick('یا جزئیات دقیق', 'Or exact details');
  String get city => pick('شهر', 'City');
  String get cityHint => pick('تهران', 'Tehran');
  String get size => pick('متراژ بنا', 'Building size');
  String get sizeSuffix => pick('متر مربع', 'm²');
  String get landSize => pick('متراژ زمین', 'Land size');
  String get landSizeHint => pick('برای ویلا / زمین', 'For villas / land');
  String get rooms => pick('تعداد خواب', 'Bedrooms');
  String get year => pick('سال ساخت', 'Construction year');
  String get yearHint => pick('شمسی، مثلاً ۱۳۹۵', 'Jalali, e.g. 1395');
  String get floor => pick('طبقه', 'Floor');
  String get totalFloors => pick('کل طبقات', 'Total floors');
  String get totalFloorsHint => pick('مثلاً ۶', 'e.g. 6');
  String get unitsPerFloor => pick('واحد در طبقه', 'Units per floor');
  String get unitsPerFloorHint => pick('مثلاً ۲', 'e.g. 2');
  String get neighborhood => pick('محله (اختیاری)', 'Neighborhood (optional)');
  String get propertyType => pick('نوع ملک', 'Property type');
  String get apartment => pick('آپارتمان', 'Apartment');
  String get villa => pick('ویلا / خانه', 'Villa / house');
  String get presell => pick('پیش‌فروش', 'Presale');
  String get amenities => pick('امکانات', 'Amenities');
  String get elevator => pick('آسانسور', 'Elevator');
  String get parking => pick('پارکینگ', 'Parking');
  String get storage => pick('انباری', 'Storage');
  String get balcony => pick('بالکن', 'Balcony');
  String get pool => pick('استخر', 'Pool');
  String get rebuilt => pick('بازسازی', 'Renovated');
  String get businessDeed => pick('سند تجاری', 'Business deed');
  String get unknown => pick('نامشخص', 'Unknown');
  String get has => pick('دارد', 'Yes');
  String get hasNot => pick('ندارد', 'No');
  String get optional => pick('اختیاری', 'optional');
  String get moreDetails => pick('جزئیات بیشتر', 'More details');
  String get predict => pick('برآورد قیمت', 'Estimate price');
  String get predicting => pick('در حال محاسبه…', 'Calculating…');
  String get reset => pick('بازنشانی فرم', 'Reset form');
  String get localModelNote => pick(
    'مدل به‌صورت محلی و بدون اینترنت اجرا می‌شود.',
    'The model runs locally, no internet required.',
  );
  String get sizeRequired => pick(
    'متراژ باید بزرگ‌تر از صفر باشد.',
    'Size must be greater than zero.',
  );
  String get numberRequired =>
      pick('یک عدد معتبر وارد کن.', 'Enter a valid number.');
  String get cityRequired => pick('نام شهر را وارد کن.', 'Enter a city.');
  String get invalidLandSize => pick(
    'متراژ زمین باید یک عدد مثبت باشد.',
    'Land size must be a positive number.',
  );
  String get quickTextApplied => pick(
    'مشخصات متن در فرم اعمال شد.',
    'The description was applied to the form.',
  );
  String get quickTextMissingSize => pick(
    'متراژ را در متن پیدا نکردم؛ مثلاً «خانه ۱۰۰ متری تهران».',
    'I could not find a size; try “100 m² apartment in Tehran”.',
  );

  String get outputTitle => pick('برآورد مدل', 'Model estimate');
  String get outputSubtitle => pick(
    'نتیجه بر اساس آگهی‌های فروش املاک ایران',
    'Based on Iranian sale listings',
  );
  String get modelReady => pick('مدل آماده', 'Model ready');
  String get modelLoading => pick('در حال بارگذاری', 'Loading');
  String get modelError => pick('مدل بارگذاری نشد', 'Model failed to load');
  String get emptyTitle => pick('هنوز برآوردی نداریم', 'No estimate yet');
  String get emptyBody => pick(
    'مشخصات ملک را وارد کن و دکمه «برآورد قیمت» را بزن.',
    'Enter the property details and tap “Estimate price”.',
  );
  String get loadingTitle => pick('در حال خواندن مدل…', 'Loading the model…');
  String get calculatingTitle => pick('در حال محاسبه…', 'Calculating…');
  String get predictedRange => pick('بازه پیش‌بینی‌شده', 'Predicted range');
  String get typicalBandTitle => pick('محدوده معمول', 'Typical range');
  String get typicalBandHint => pick(
    '۶۰٪ میانی آگهی‌های همین بازه',
    'Middle 60% of listings in this bracket',
  );
  String get modelRange => pick('بازه مدل', 'Model range');
  String get rangeProbability => pick('احتمال بازه', 'Range probability');
  String get confidence => pick('اطمینان', 'Confidence');
  String get estimatedPrice => pick('برآورد تقریبی', 'Estimated price');
  String get distribution => pick('توزیع احتمال', 'Probability distribution');
  String get distributionHint => pick(
    'چهار بازه از ارزان‌ترین تا گران‌ترین',
    'Four buckets, cheapest to most expensive',
  );
  String get resultNote => pick(
    'این خروجی یک بازه آماری است، نه قیمت قطعی. برای تصمیم معامله از کارشناس هم کمک بگیر.',
    'This is a statistical range, not a guaranteed price. Pair it with expert advice.',
  );
  String get errorTitle => pick('محاسبه انجام نشد', 'Could not calculate');
  String get errorBody => pick(
    'ورودی‌ها را بررسی کن و دوباره تلاش کن.',
    'Check the inputs and try again.',
  );
  String get modelLoadError => pick(
    'فایل مدل پیدا نشد یا معتبر نیست. ابتدا make flutter-sync را اجرا کن.',
    'The model asset is missing or invalid. Run make flutter-sync first.',
  );
  String get footerNote => pick(
    'Flutter + XGBoost • اجرای کاملاً محلی',
    'Flutter + XGBoost • fully on-device',
  );
  String get dataNote => pick(
    'آموزش‌دیده روی آگهی‌های فروش املاک ایران',
    'Trained on Iranian property sale listings',
  );

  String get toman => pick('تومان', 'Toman');
  String get billion => pick('میلیارد', 'B');
  String get million => pick('میلیون', 'M');

  List<String> get exampleList => fa
      ? const [
          'خانه ۱۰۰ متری تهران با پارکینگ',
          'آپارتمان ۸۵ متری کرج، طبقه ۳، آسانسور',
          'ویلای ۲۵۰ متری کرج با انباری',
        ]
      : const [
          '100 m² apartment in Tehran with parking',
          '85 m2 apartment in Karaj, floor 3, elevator',
          'Villa 250 m2 in Karaj with storage',
        ];

  /// Localises digits inside a model label without touching its words.
  String localize(String text) => fa ? toPersianDigits(text) : text;

  String formatToman(double value) {
    if (!value.isFinite || value <= 0) {
      return pick('نامشخص', 'n/a');
    }
    if (value >= 1e9) {
      return '${_number(value / 1e9, 1)} $billion $toman';
    }
    if (value >= 1e6) {
      return '${_number(value / 1e6, 0)} $million $toman';
    }
    return '${_number(value, 0)} $toman';
  }

  String formatRange(double low, double high) {
    if (!low.isFinite || !high.isFinite || low <= 0 || high <= 0) {
      return pick('نامشخص', 'n/a');
    }
    if (high >= 1e9) {
      final a = _number(low / 1e9, 1);
      final b = _number(high / 1e9, 1);
      return fa
          ? '$a تا $b $billion $toman'
          : '$a–$b $billion $toman';
    }
    if (high >= 1e6) {
      final a = _number(low / 1e6, 0);
      final b = _number(high / 1e6, 0);
      return fa
          ? '$a تا $b $million $toman'
          : '$a–$b $million $toman';
    }
    return '${_number(low, 0)}–${_number(high, 0)} $toman';
  }

  String formatPercent(double probability) {
    final text = '${_number(probability * 100, 1)}${fa ? '٪' : '%'}';
    return text;
  }

  String _number(double value, int decimals) {
    final text = value.toStringAsFixed(decimals);
    return fa ? toPersianDigits(text) : text;
  }
}
