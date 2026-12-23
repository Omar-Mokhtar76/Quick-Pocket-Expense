import 'model.dart';

String normalize(String value) => value
    .toLowerCase()
    .replaceAll(RegExp('[أإآ]'), 'ا')
    .replaceAll('ة', 'ه')
    .replaceAll(RegExp('[ً-ْـ]'), '')
    .replaceAll(RegExp(r'[^a-z0-9ء-ي٠-٩]+'), ' ')
    .trim();

const _words = {
  'Food': 'coffee cafe restaurant lunch dinner tea food pizza groceries starbucks قهوه شاي مطعم اكل غداء فطار سوبرماركت',
  'Transport': 'uber taxi bus metro transport careem fuel petrol اوبر تاكسي مواصلات مترو بنزين اتوبيس',
  'Shopping': 'shopping amazon clothes shoes mall تسوق ملابس امازون مول',
  'Entertainment': 'netflix cinema movie movies spotify games youtube نتفليكس نتفلكس سينما ترفيه العاب',
  'Bills': 'electricity internet water rent gas bills wifi كهرباء كهربا انترنت نت مياه غاز ايجار فواتير',
  'Health': 'pharmacy doctor medicine hospital clinic صيدليه دواء دكتور مستشفي مستشفى صحه',
  'Education': 'university school tuition books course college جامعه مدرسه كتب تعليم كورس',
};

String suggest(String title, List<String> options) {
  final text = normalize(title);
  if (text.isEmpty) return 'Other';
  for (final c in options) {
    if (!defaults.contains(c) && normalize(c) == text) return c;
  }
  final words = text
      .split(' ')
      .expand((w) => [w, if (w.startsWith('ال')) w.substring(2)])
      .toSet();
  final hits = _words.entries
      .where((e) => e.value.split(' ').any(words.contains))
      .toList();
  return hits.length == 1 ? hits.single.key : 'Other';
}

typedef Draft = ({String title, int? amount, DateTime? date});

String digits(String s) {
  for (var i = 0; i < 10; i++) {
    s = s.replaceAll('٠١٢٣٤٥٦٧٨٩'[i], '$i');
  }
  return s;
}

const _arabicMoney = {
  'واحد': 1,
  'اتنين': 2,
  'اثنين': 2,
  'تلاته': 3,
  'ثلاثه': 3,
  'اربعه': 4,
  'خمسه': 5,
  'سته': 6,
  'سبعه': 7,
  'تمانيه': 8,
  'ثمانيه': 8,
  'تسعه': 9,
  'عشره': 10,
  'عشرين': 20,
  'تلاتين': 30,
  'ثلاثين': 30,
  'اربعين': 40,
  'خمسين': 50,
  'ستين': 60,
  'سبعين': 70,
  'تمانين': 80,
  'ثمانين': 80,
  'تسعين': 90,
  'ميه': 100,
  'مئه': 100,
  'مائه': 100,
  'ميتين': 200,
  'مئتين': 200,
  'الف': 1000,
};

int? _spokenAmount(String text) {
  final numeric = parseMoney(text);
  if (numeric != null) return numeric;
  final word = normalize(text);
  final english = const {
    'ten': 10,
    'twenty': 20,
    'fifty': 50,
    'one hundred': 100,
    'a hundred': 100,
    'hundred': 100,
  }[word];
  if (english != null) return english * 100;
  final parts = word.split(RegExp(r' و\s*'));
  final first = _arabicMoney[parts.first];
  if (first == null) return null;
  if (parts.length == 1) return first * 100;
  if (parts.length != 2) return null;
  if (parts.last == 'نص' || parts.last == 'نصف') return first * 100 + 50;
  final second = _arabicMoney[parts.last];
  if (second == null) return null;
  if ((first >= 100 && second < first) ||
      (first < 10 && second >= 20 && second < 100)) {
    return (first + second) * 100;
  }
  return null;
}

Draft spoken(String input) {
  final text = input
      .trim()
      .replaceFirst(
        RegExp(
          r'\s*(?:egyptian pounds?|egp|pounds?|جنيهات|جنيه|جنية)\s*[.!]?$',
          caseSensitive: false,
        ),
        '',
      )
      .trim();
  final only = _spokenAmount(digits(text));
  if (only != null) return (title: '', amount: only, date: null);
  final separators = RegExp(
    r'(?:^ب\s*|^for\s+|[\s,،]+)(?:for\s+|ب\s*)?',
    caseSensitive: false,
  );
  for (final match in separators.allMatches(text)) {
    final amount = _spokenAmount(digits(text.substring(match.end)));
    if (amount != null) {
      return (
        title: text.substring(0, match.start).trim(),
        amount: amount,
        date: null,
      );
    }
  }
  return (title: input, amount: null, date: null);
}

// Only accept a single, deliberately selected merchant / EGP amount / ISO date.
Draft? transactionDraft(String input, DateTime now) {
  if (input.length > 140) return null;
  final m = RegExp(
    r'^([a-zA-Zء-يً-ْ &.\-]{1,70})\s*\|\s*(?:EGP\s*)?(\d{1,7}(?:[.,٫]\d{1,2})?)\s*(?:EGP|جنيه)?\s*\|\s*(\d{4}-\d\d-\d\d)$',
    caseSensitive: false,
  ).firstMatch(digits(input.trim()));
  if (m == null) return null;
  final name = m[1]!.trim();
  if (!RegExp('[a-zA-Zء-ي]').hasMatch(name) ||
      RegExp(
        r'\b(otp|password|pin|cvv|iban|code|card|account)\b|رمز|مرور|حساب|بطاقة|تحقق',
        caseSensitive: false,
      ).hasMatch(name)) {
    return null;
  }
  final date = DateTime.tryParse(m[3]!);
  final amount = parseMoney(m[2]!);
  if (date == null ||
      date.year < 1900 ||
      date.isAfter(now) ||
      date.toIso8601String().split('T').first != m[3] ||
      amount == null ||
      amount <= 0) {
    return null;
  }
  return (title: name, amount: amount, date: date);
}

String importId(String name, int amount, DateTime date) =>
    'import-${day(date).toIso8601String().split("T").first}-$amount-${Uri.encodeComponent(name.trim().toLowerCase().replaceAll(RegExp(r"\s+"), " "))}';

class DuplicateImport implements Exception {
  const DuplicateImport();
}
