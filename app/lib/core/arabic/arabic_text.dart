/// Arabic display helpers. Pure functions, no Flutter imports.
library;

// Harakat, Quranic annotation marks and superscript alef (not tatweel, not letters).
final _tashkeel = RegExp('[ؐ-ًؚ-ٰٟۖ-ۜ۟-۪ۨ-ۭ]');

/// Removes diacritics, for the "hide tashkeel" setting. Never applied to Quran text.
String stripTashkeel(String text) => text.replaceAll(_tashkeel, '');

const _arabicDigits = '٠١٢٣٤٥٦٧٨٩';

/// 255 -> "٢٥٥".
String toArabicDigits(int number) => number.toString().split('').map((c) => _arabicDigits[c.codeUnitAt(0) - 48]).join();

/// 1.9 -> "١٫٩", with the Arabic decimal separator.
String toArabicDecimal(double value, int fractionDigits) => value
    .toStringAsFixed(fractionDigits)
    .split('')
    .map((c) => c == '.' ? '٫' : _arabicDigits[c.codeUnitAt(0) - 48])
    .join();

/// The KFGQPC text ends each ayah with its number ("... ٱلرَّحِيمِ ١"). Removes it.
String withoutAyahNumber(String ayahText) => ayahText.replaceFirst(RegExp(r'\s*[٠-٩]+\s*$'), '');

/// Folds Arabic for forgiving search: no diacritics, one alef, ة = ه, ى = ي,
/// Arabic-Indic digits as Western ones. "الأنعام" and "الانعام" match.
String foldForSearch(String text) {
  final buffer = StringBuffer();
  for (final rune in stripTashkeel(text).runes) {
    final c = String.fromCharCode(rune);
    final digit = _arabicDigits.indexOf(c);
    buffer.write(switch (c) {
      'أ' || 'إ' || 'آ' || 'ٱ' => 'ا',
      'ة' => 'ه',
      'ى' => 'ي',
      _ when digit >= 0 => '$digit',
      _ => c,
    });
  }
  return buffer.toString().trim();
}

final _searchMarks = RegExp(r'[\u0610-\u061A\u064B-\u065F\u0670\u06D6-\u06ED\u0640]');

/// Folds Arabic the way ayahs are stored for search (ayahs.text_search): as
/// [foldForSearch], and hamza and its seats don't matter either, so "شيء",
/// "شئ" and "شي" all match. Must give the same result as `fold` in
/// pipeline/tafaseer_pipeline/search.py.
String foldAyahText(String text) => foldForSearch(text.replaceAll(_searchMarks, ''))
    .replaceAll('ؤ', 'و')
    .replaceAll('ئ', 'ي')
    .replaceAll('ء', '')
    .split(RegExp(r'\s+'))
    .where((w) => w.isNotEmpty)
    .join(' ');

/// Whether [text] reads right to left, judged by the script most of its letters
/// are in: notes may be written in Arabic or in a left-to-right script (Latin,
/// Ethiopic...), and often quote a word of the ayah first ("فألقي - they fell
/// down"), which must not turn the whole note around. Diacritics don't count.
/// Text with no letters counts as Arabic.
bool isRightToLeft(String text) {
  var rtl = 0;
  var ltr = 0;
  for (final c in text.runes) {
    // Digits (Arabic-Indic included) do not decide the direction.
    final digit = (c >= 0x0660 && c <= 0x0669) || (c >= 0x06F0 && c <= 0x06F9);
    final arabic =
        !digit && ((c >= 0x0590 && c <= 0x08FF) || (c >= 0xFB1D && c <= 0xFDFF) || (c >= 0xFE70 && c <= 0xFEFF));
    final mark =
        (c >= 0x0610 && c <= 0x061A) || (c >= 0x064B && c <= 0x065F) || c == 0x0670 || (c >= 0x06D6 && c <= 0x06ED);
    if (arabic && !mark) rtl++;
    final ltrLetter =
        (c >= 0x41 && c <= 0x5A) ||
        (c >= 0x61 && c <= 0x7A) ||
        (c >= 0xC0 && c <= 0x24F) ||
        (c >= 0x0370 && c <= 0x052F) ||
        (c >= 0x1200 && c <= 0x139F);
    if (ltrLetter) ltr++;
  }
  return rtl >= ltr;
}
