import 'app_types.dart';
import 'text_utils.dart';

/// The values found in a free-text listing sentence.
///
/// Null means "not mentioned" so the caller can merge the draft with values
/// the person already typed into the form.
class ListingDraft {
  const ListingDraft({
    this.city,
    this.size,
    this.rooms,
    this.year,
    this.floor,
    this.propertyKind,
    this.elevator,
    this.parking,
    this.storage,
  });

  final String? city;
  final double? size;
  final int? rooms;
  final int? year;
  final int? floor;
  final PropertyKind? propertyKind;
  final TriState? elevator;
  final TriState? parking;
  final TriState? storage;

  ListingDraft merge(ListingDraft other) {
    return ListingDraft(
      city: other.city ?? city,
      size: other.size ?? size,
      rooms: other.rooms ?? rooms,
      year: other.year ?? year,
      floor: other.floor ?? floor,
      propertyKind: other.propertyKind ?? propertyKind,
      elevator: other.elevator ?? elevator,
      parking: other.parking ?? parking,
      storage: other.storage ?? storage,
    );
  }
}

class ListingParseException implements Exception {
  ListingParseException(this.message);

  final String message;

  @override
  String toString() => message;
}

const Map<String, String> _cityAliases = {
  'تهران': 'tehran',
  'کرج': 'karaj',
  'مشهد': 'mashhad',
  'اصفهان': 'isfahan',
  'شیراز': 'shiraz',
  'تبریز': 'tabriz',
  'اهواز': 'ahvaz',
  'قم': 'qom',
  'رشت': 'rasht',
  'کیش': 'kish',
  'کرمان': 'kerman',
  'یزد': 'yazd',
  'اردبیل': 'ardabil',
  'همدان': 'hamedan',
  'کرمانشاه': 'kermanshah',
  'ارومیه': 'urmia',
  'زاهدان': 'zahedan',
  'بندرعباس': 'bandar-abbas',
  'ساری': 'sari',
  'گرگان': 'gorgan',
  'قزوین': 'qazvin',
  'خرم‌آباد': 'khorramabad',
  'سنندج': 'sanandaj',
  'اراک': 'arak',
  'بوشهر': 'bushehr',
  'بیرجند': 'birjand',
  'نوشهر': 'nowshahr',
  'چالوس': 'chalous',
  'رامسر': 'ramsar',
  'فولادشهر': 'foolad-shahr',
  'پرند': 'parand-city',
  'پردیس': 'pardis-city',
  'اندیشه': 'andisheh-new-town',
  'شهریار': 'shahriar-city',
  'اسلامشهر': 'eslamshahr',
  'ورامین': 'varamin',
  'پاکدشت': 'pakdasht-city',
  'رباط‌کریم': 'robat-karim',
  'مرند': 'marand',
  'مراغه': 'maragheh',
  'نجف‌آباد': 'najafabad',
  'خمینی‌شهر': 'khomeyni-shahr',
  'شاهین‌شهر': 'shahin-shahr',
  'قدس': 'qods',
  'ملارد': 'malard',
  'نسیم‌شهر': 'nasimshahr',
  'گلستان': 'golestan',
  'بهارستان': 'baharestan',
  'شهرکرد': 'shahrekord',
  'بجنورد': 'bojnurd',
  'خوی': 'khoy',
  'زنجان': 'zanjan',
  'قائم‌شهر': 'qaem-shahr',
  'لاهیجان': 'lahijan',
  'آمل': 'amol',
  'بابل': 'babol',
  'بابلسر': 'babolsar',
  'تنکابن': 'tonekabon',
  'انزلی': 'bandar-anzali',
  'آبادان': 'abadan',
  'دزفول': 'dezful',
  'اندیمشک': 'andimeshk',
  'ایلام': 'ilam',
  'یاسوج': 'yasuj',
  'بندرلنگه': 'bandar-lengeh',
  'میناب': 'minab',
  'جهرم': 'jahrom',
  'فسا': 'fasa',
  'مرودشت': 'marvdasht',
  'کازرون': 'kazerun',
  'بروجرد': 'borujerd',
  'دورود': 'dorud',
  'ملایر': 'malayer',
  'ساوه': 'saveh',
  'tehran': 'tehran',
  'karaj': 'karaj',
  'mashhad': 'mashhad',
  'isfahan': 'isfahan',
  'shiraz': 'shiraz',
  'tabriz': 'tabriz',
  'ahvaz': 'ahvaz',
  'qom': 'qom',
  'rasht': 'rasht',
  'kish': 'kish',
  'kerman': 'kerman',
  'yazd': 'yazd',
  'ardabil': 'ardabil',
  'hamedan': 'hamedan',
  'kermanshah': 'kermanshah',
  'urmia': 'urmia',
  'zahedan': 'zahedan',
  'bandar abbas': 'bandar-abbas',
  'sari': 'sari',
  'gorgan': 'gorgan',
  'qazvin': 'qazvin',
  'sanandaj': 'sanandaj',
  'arak': 'arak',
  'bushehr': 'bushehr',
  'birjand': 'birjand',
  'nowshahr': 'nowshahr',
  'chalous': 'chalous',
  'ramsar': 'ramsar',
  'parand': 'parand-city',
  'pardis': 'pardis-city',
  'andisheh': 'andisheh-new-town',
  'shahriar': 'shahriar-city',
  'eslamshahr': 'eslamshahr',
  'varamin': 'varamin',
  'pakdasht': 'pakdasht-city',
  'robat karim': 'robat-karim',
  'qods': 'qods',
  'malard': 'malard',
  'shahrekord': 'shahrekord',
  'bojnurd': 'bojnurd',
  'zanjan': 'zanjan',
  'lahijan': 'lahijan',
  'amol': 'amol',
  'babol': 'babol',
  'babolsar': 'babolsar',
  'tonekabon': 'tonekabon',
  'anzali': 'bandar-anzali',
  'abadan': 'abadan',
  'dezful': 'dezful',
  'andimeshk': 'andimeshk',
  'ilam': 'ilam',
  'yasuj': 'yasuj',
  'borujerd': 'borujerd',
  'saveh': 'saveh',
};

final List<MapEntry<String, String>> _cityEntries = _buildCityEntries();

List<MapEntry<String, String>> _buildCityEntries() {
  final entries = <MapEntry<String, String>>[];
  for (final entry in _cityAliases.entries) {
    final key = _compact(entry.key);
    if (key.isEmpty) {
      continue;
    }
    entries.add(MapEntry(key, entry.value));
  }
  entries.sort((a, b) => b.key.length.compareTo(a.key.length));
  return entries;
}

String _compact(String text) {
  return normalizeText(text).replaceAll(RegExp(r'[\s\-_،,.;:()]+'), '');
}

final RegExp _sizePattern = RegExp(
  r'(\d+(?:\.\d+)?)\s*'
  r'(?:متر\s*مربع|مترمربع|متری|متر|m2|m²|sqm|square\s*met(?:er|re)s?|met(?:er|re)s?)',
);
final RegExp _roomsPattern = RegExp(
  r'(\d+)\s*(?:خواب(?:ه)?|اتاق|bed\s*rooms?|bedrooms?|beds?|rooms?)',
);
final RegExp _yearPattern = RegExp(
  r'(?:سال\s*(?:ساخت|سازه)?|ساخت|built(?:\s*in)?|year)\s*[:=]?\s*(\d{4})',
);
final RegExp _yearAfterPattern = RegExp(r'(\d{4})\s*(?:ساخت|built)');
final RegExp _floorPattern = RegExp(r'(?:طبقه|floor)\s*[:=]?\s*(-?\d+)');

String? _findCity(String text) {
  final compact = _compact(text);
  if (compact.isEmpty) {
    return null;
  }
  for (final entry in _cityEntries) {
    if (entry.key.length >= 3 && compact.contains(entry.key)) {
      return entry.value;
    }
  }
  for (final entry in _cityEntries) {
    if (entry.key == compact) {
      return entry.value;
    }
  }
  return null;
}

TriState? _amenity(String text, List<String> words) {
  const negations = ['بدون', 'no ', 'without', 'non-'];
  for (final word in words) {
    var start = text.indexOf(word);
    while (start >= 0) {
      final prefix = text.substring(start > 14 ? start - 14 : 0, start);
      if (negations.any(prefix.contains)) {
        return TriState.no;
      }
      return TriState.yes;
    }
  }
  return null;
}

/// Parses a Persian or English sentence such as
/// «خانه ۱۰۰ متری تهران با پارکینگ».
ListingDraft parseListingText(
  String input, {
  required String missingSizeMessage,
}) {
  final text = normalizeText(input);
  final sizeMatch = _sizePattern.firstMatch(text);
  final size = sizeMatch == null ? null : double.tryParse(sizeMatch.group(1)!);
  if (size == null || size <= 0) {
    throw ListingParseException(missingSizeMessage);
  }

  final roomsMatch = _roomsPattern.firstMatch(text);
  final yearMatch =
      _yearPattern.firstMatch(text) ?? _yearAfterPattern.firstMatch(text);
  var year = yearMatch == null ? null : int.tryParse(yearMatch.group(1)!);
  if (year != null && year >= 1900 && year <= 2100) {
    year -= 621;
  }
  if (year != null && (year < 1200 || year > 1500)) {
    year = null;
  }

  final floorMatch = _floorPattern.firstMatch(text);
  int? floor = floorMatch == null ? null : int.tryParse(floorMatch.group(1)!);
  if (floor == null &&
      (text.contains('همکف') || text.contains('ground floor'))) {
    floor = 0;
  }

  final isPresell = RegExp(r'پیش\s*فروش|presell|presale').hasMatch(text);
  final isVilla = RegExp(r'ویلا|villa|حیاط|yard').hasMatch(text);
  final kind = isPresell
      ? PropertyKind.presell
      : (isVilla ? PropertyKind.villa : PropertyKind.apartment);
  return ListingDraft(
    city: _findCity(text),
    size: size,
    rooms: roomsMatch == null ? null : int.tryParse(roomsMatch.group(1)!),
    year: year,
    floor: floor,
    propertyKind: kind,
    elevator: _amenity(text, const ['آسانسور', 'elevator', 'lift']),
    parking: _amenity(text, const ['پارکینگ', 'parking', 'garage']),
    storage: _amenity(text, const ['انباری', 'storage', 'warehouse']),
  );
}
