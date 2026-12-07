import '../arabic/arabic_text.dart';
import 'app_language.dart';
import 'surah_names_en.dart';

/// All user-facing text, Arabic and English side by side. Which one is given
/// follows [AppLanguage.current].
abstract final class AppStrings {
  static String _t(String ar, String en) => AppLanguage.isEnglish ? en : ar;

  /// A number in the interface's digits: ٢٥٥ or 255.
  static String n(int value) => AppLanguage.isEnglish ? '$value' : toArabicDigits(value);

  static String decimal(double value, int fractionDigits) =>
      AppLanguage.isEnglish ? value.toStringAsFixed(fractionDigits) : toArabicDecimal(value, fractionDigits);

  /// The surah's name in the interface's language.
  static String surahName(int id, String arabic) =>
      AppLanguage.isEnglish && id >= 1 && id <= surahNamesEn.length ? surahNamesEn[id - 1] : arabic;

  /// A tafsir's pill label ("ابن كثير", "Ibn Kathir").
  static String tafsirName(String slug, String arabic) => AppLanguage.isEnglish
      ? switch (slug) {
          'muyassar' => 'Al-Muyassar',
          'mukhtasar' => 'Al-Mukhtasar',
          'saadi' => 'As-Saadi',
          'baghawi' => 'Al-Baghawi',
          'ibn-kathir' => 'Ibn Kathir',
          'qurtubi' => 'Al-Qurtubi',
          'tabari' => 'At-Tabari',
          _ => arabic,
        }
      : arabic;

  static String get appName => _t('تفاسير', 'Tafaseer');

  // Startup
  static String get preparing => _t('جارٍ تجهيز المصحف والتفاسير…', 'Preparing the mushaf and tafsirs…');
  static String get preparingFirstRun => _t('يحدث هذا مرة واحدة فقط', 'This happens only once');
  static String get startupFailed => _t('تعذّر فتح بيانات التطبيق', 'Could not open the app’s data');
  static String get retry => _t('إعادة المحاولة', 'Try again');

  // Onboarding
  static String get otherLanguage => _t('English', 'العربية');
  static String get welcomeTagline =>
      _t('اقرأ المصحف، وافهم كل آية بضغطة واحدة', 'Read the mushaf, and understand any ayah with one press');
  static String get welcomePoint1 =>
      _t('سبعة تفاسير معتمدة، من الميسر إلى الطبري', 'Seven trusted Arabic tafsirs, from Al-Muyassar to At-Tabari');
  static String get welcomePoint2 =>
      _t('ملاحظاتك على كل آية: كتابة وصور وصوت', 'Your own notes on any ayah: text, photos and voice');
  static String get welcomePoint3 => _t('يعمل كاملاً دون إنترنت ودون إعلانات', 'Works fully offline, with no ads');
  static String get start => _t('لنبدأ', 'Get started');
  static String get next => _t('التالي', 'Next');
  static String get back => _t('رجوع', 'Back');
  static String get tryTitle => _t('جرّب: اضغط مطولاً على الآية', 'Press and hold the ayah');
  static String get tryBody =>
      _t('هكذا تفتح تفسير أي آية وأنت تقرأ.', 'This is how you open the tafsir of any ayah while reading.');
  static String get tryDone => _t('أحسنت! هذا كل ما تحتاجه.', 'Well done! That is it.');
  static String get tryMore =>
      _t('وانقر على الصفحة لإظهار الأزرار أو إخفائها.', 'Tap the page to show or hide the buttons.');
  static String get slideTitle => _t('اضغط على رقم الصفحة ومرّر', 'Hold the page number');
  static String get slideBody =>
      _t('دون أن ترفع إصبعك، ثم اتركه عند السورة التي تريدها.', 'Then slide, and let go at any surah.');
  static String get slideDone => _t('وصلت!', 'You are there!');
  static String get slideMore => _t('هكذا تنتقل إلى أي مكان في المصحف.', 'This takes you anywhere in the mushaf.');
  static String get notesTitle => _t('ظلّل ودوّن ما يلامس قلبك', 'Highlight and take notes');
  static String get notesBody => _t(
    'اضغط مطولاً على كلمات التفسير لتظليلها، وأضف كتابة أو صورة أو صوتاً في «$myNote».',
    'Hold words in a tafsir to highlight them. Add text, photos or your voice in “$myNote”.',
  );
  static String get notesSample =>
      _t('أعود إلى هذه الآية كلما ضاق بي أمر.', 'I come back to this ayah when things get hard.');
  static String get lookTitle => _t('اختر ما يريح عينيك', 'Easy on your eyes');
  static String get lookBody => _t('يمكنك تغييره لاحقاً من الضبط.', 'You can change it later in Settings.');
  static String get openMushaf => _t('افتح المصحف', 'Open the mushaf');
  static String get showIntro => _t('عرض المقدمة', 'Show the introduction');

  // Index
  static String get surahsTab => _t('السور', 'Surahs');
  static String get juzTab => _t('الأجزاء', 'Juz');
  static String get cancel => _t('إلغاء', 'Cancel');
  static String get settings => _t('الإعدادات', 'Settings');

  /// The reader's bottom bar.
  static String get indexShort => _t('الفهرس', 'Index');
  static String get searchShort => _t('بحث', 'Search');
  static String get settingsShort => _t('الضبط', 'Settings');
  static String get openIndex => _t('فهرس السور والأجزاء وملاحظاتي', 'Index of surahs, juz and my notes');
  static String get meccan => _t('مكية', 'Meccan');
  static String get medinan => _t('مدنية', 'Medinan');
  static String get surahSearchHint =>
      _t('ابحث باسم السورة أو رقمها أو مكية/مدنية', 'Surah name, number, Meccan or Medinan');
  static String get clear => _t('مسح', 'Clear');
  static String get noSurahFound => _t('لا توجد سورة بهذا الاسم أو الرقم', 'No surah with this name or number');
  static String get undo => _t('تراجع', 'Undo');
  static String pageShort(int page) => _t('ص ${n(page)}', 'p. $page');

  /// "٧ آيات", "٢٨٦ آية": Arabic uses the plural for 3-10.
  static String ayahCount(int count) =>
      _t(count >= 3 && count <= 10 ? '${n(count)} آيات' : '${n(count)} آية', '$count ayahs');

  /// Joins short facts. A comma, never "·", which reads like the digit zero ٠.
  static String joinFacts(Iterable<String> parts) => parts.join(_t('، ', ', '));
  static String juz(int number) => _t('الجزء ${n(number)}', 'Juz $number');
  static String hizb(int number) => _t('الحزب ${n(number)}', 'Hizb $number');
  static String page(int number) => _t('الصفحة ${n(number)}', 'Page $number');
  static String get slideToPage => _t('التنقل بين الصفحات', 'Slide to a page');
  static String backToPage(int number) => _t('العودة إلى الصفحة ${n(number)}', 'Back to page $number');
  static String surahPrefix(String name) => _t('سورة $name', 'Surah $name');

  // Search
  static String get searchHint => _t('كلمة، سورة، صفحة، جزء، أو ٢:٢٥٥', 'A word, surah, page, juz, or 2:255');
  static String get searchTryTitle => _t('جرّب البحث عن', 'Try searching for');
  static List<String> get searchExamples => AppLanguage.isEnglish
      ? const ['الصراط المستقيم', 'Al-Kahf', '2:255', 'Page 300', 'Juz 30']
      : const ['الصراط المستقيم', 'الكهف', '٢:٢٥٥', 'صفحة ٣٠٠', 'جزء ٣٠'];
  static String get searchNothing => _t('لا توجد نتائج', 'No results');
  static String get searchNothingHint => _t(
    'جرّب كلمة أقصر، أو اكتبها دون تشكيل.',
    'Ayahs are searched in Arabic. Try a shorter word, a surah name or a number.',
  );
  static String get searchPlaces => _t('انتقال إلى', 'Go to');
  static String get searchSurahs => _t('السور', 'Surahs');

  /// "آية واحدة", "آيتان", "٣ آيات", "١١ آية" / "1 ayah".
  static String searchAyahs(int count) =>
      AppLanguage.isEnglish ? _plural(count, 'ayah', 'ayahs') : _counted(count, 'آية واحدة', 'آيتان', 'آيات', 'آية');
  static String searchFirst(int shown) =>
      _t('تظهر أول ${n(shown)} آية. أضف كلمة لتضييق البحث.', 'Showing the first $shown. Add a word to narrow it down.');

  // Reader
  static String get longPressHint => _t(
    'اضغط مطولاً على آية لعرض تفسيرها، وانقر على الصفحة لإظهار الأزرار',
    'Press and hold an ayah for its tafsir. Tap the page to show the buttons.',
  );
  static String get gotIt => _t('حسناً', 'Got it');
  static String get swipeHint =>
      _t('اسحب النص يميناً أو يساراً للتنقل بين التفاسير', 'Swipe the text left or right to move between tafsirs');

  // Tafsir sheet
  static String get copy => _t('نسخ', 'Copy');
  static String get share => _t('مشاركة', 'Share');
  static String get highlight => _t('تظليل', 'Highlight');
  static String get removeHighlight => _t('إزالة التظليل', 'Remove highlight');

  /// The marker pens, in the theme's order.
  static String markerColor(int index) => _t(
    const ['أصفر', 'أخضر', 'أزرق', 'وردي', 'بنفسجي'][index],
    const ['Yellow', 'Green', 'Blue', 'Pink', 'Purple'][index],
  );
  static String get addToNotes => _t('إلى ملاحظاتي', 'Add to notes');
  static String get addedToNotes => _t('أُضيف إلى ملاحظاتك', 'Added to your notes');
  static String get open => _t('فتح', 'Open');
  static String get nextAyah => _t('الآية التالية', 'Next ayah');
  static String get previousAyah => _t('الآية السابقة', 'Previous ayah');
  static String get backToTafsir => _t('التفسير', 'Tafsir');
  static String get isnad => _t('السند', 'Isnad');
  static String get footnote => _t('حاشية', 'Footnote');
  static String get editorNote => _t('ملاحظة المحقق', 'Editor’s note');
  static String get noTafsir => _t('لا يوجد تفسير لهذه الآية', 'There is no tafsir for this ayah');
  static String get tafsirLoadFailed => _t('تعذّر تحميل التفسير', 'Could not load the tafsir');
  static String minutes(int count) => _t('${n(count)} د', '$count min');
  static String commentaryRange(int first, int last) =>
      _t('تفسير الآيات ${n(first)}–${n(last)}', 'Covers ayahs $first–$last');

  // The reader's note
  static String get myNote => _t('ملاحظاتي', 'My notes');
  static String get noteHint => _t('اكتب ملاحظتك على هذه الآية…', 'Write your note on this ayah…');
  static String get camera => _t('الكاميرا', 'Camera');
  static String get gallery => _t('المعرض', 'Gallery');
  static String get record => _t('تسجيل', 'Record');
  static String get audioFile => _t('ملف صوتي', 'Audio file');
  static String get photoInNote => _t('صورة في الملاحظة', 'Photo in the note');
  static String get audioInNote => _t('مقطع صوتي في الملاحظة', 'Audio in the note');
  static String get dragHint =>
      _t('اضغط مطولاً ثم اسحب للنقل داخل الملاحظة', 'Press and hold, then drag to move it in the note');
  static String get removePhoto => _t('إزالة الصورة', 'Remove photo');
  static String get photoRemoved => _t('أُزيلت الصورة', 'Photo removed');
  static String get photoFailed => _t('تعذّرت إضافة الصورة', 'Could not add the photo');
  static String get removeAudio => _t('إزالة المقطع الصوتي', 'Remove audio');
  static String get audioRemoved => _t('أُزيل المقطع الصوتي', 'Audio removed');
  static String get audioFailed => _t('تعذّرت إضافة المقطع الصوتي', 'Could not add the audio');
  static String get audioPlayFailed => _t('تعذّر تشغيل المقطع الصوتي', 'Could not play this audio');
  static String audioTooLarge(int megabytes) =>
      _t('الملف أكبر من ${n(megabytes)} ميغابايت', 'The file is larger than $megabytes MB');
  static String get micDenied => _t(
    'اسمح للتطبيق باستخدام الميكروفون من إعدادات الهاتف',
    'Allow the microphone for this app in the phone’s settings',
  );
  static String get recording => _t('جارٍ التسجيل', 'Recording');
  static String get discardRecording => _t('حذف التسجيل', 'Discard recording');
  static String get saveRecording => _t('حفظ', 'Save');
  static String get play => _t('تشغيل', 'Play');
  static String get pause => _t('إيقاف مؤقت', 'Pause');

  /// "٠:٣٢" / "0:32".
  static String duration(Duration d) {
    String two(int v) => v < 10 ? '${n(0)}${n(v)}' : n(v);
    final hours = d.inHours;
    final minutes = d.inMinutes % 60;
    return hours > 0
        ? '${n(hours)}:${two(minutes)}:${two(d.inSeconds % 60)}'
        : '${n(minutes)}:${two(d.inSeconds % 60)}';
  }

  /// "صورة واحدة", "صورتان", "٣ صور", "١١ صورة".
  static String photoCount(int count) => AppLanguage.isEnglish
      ? _plural(count, 'photo', 'photos')
      : _counted(count, 'صورة واحدة', 'صورتان', 'صور', 'صورة');
  static String audioCount(int count) => AppLanguage.isEnglish
      ? _plural(count, 'recording', 'recordings')
      : _counted(count, 'مقطع صوتي', 'مقطعان صوتيان', 'مقاطع صوتية', 'مقطعاً صوتياً');

  // Notes list (index sheet)
  static String get notesSearchHint => _t('ابحث في ملاحظاتك أو باسم السورة', 'Search your notes, or a surah name');
  static String get noNotesTitle => _t('لا توجد ملاحظات بعد', 'No notes yet');
  static String get noNotesBody => _t(
    'اضغط مطولاً على أي آية، ثم على «ملاحظاتي»، واكتب ما يفتح الله به عليك.\nتجتمع ملاحظاتك هنا مرتبة حسب السور.',
    'Press and hold any ayah, tap “My notes”, and write.\nYour notes gather here, ordered by surah.',
  );
  static String get noNoteFound => _t('لا توجد ملاحظة تطابق البحث', 'No note matches your search');
  static String ayahLabel(int number) => _t('الآية ${n(number)}', 'Ayah $number');

  /// "ملاحظة واحدة في سورة واحدة", "٥ ملاحظات في سورتين", "١٢ ملاحظة في ٤ سور".
  static String notesSummary(int notes, int surahs) => AppLanguage.isEnglish
      ? '${_plural(notes, 'note', 'notes')} in ${_plural(surahs, 'surah', 'surahs')}'
      : '${_counted(notes, 'ملاحظة واحدة', 'ملاحظتان', 'ملاحظات', 'ملاحظة')} في '
            '${_counted(surahs, 'سورة واحدة', 'سورتين', 'سور', 'سورة')}';

  static String _plural(int count, String one, String many) => '$count ${count == 1 ? one : many}';

  /// Arabic number agreement: 1 and 2 have their own words, 3–10 take the
  /// plural, 11 and above the singular.
  static String _counted(int count, String one, String two, String plural, String singular) {
    if (count == 1) return one;
    if (count == 2) return two;
    // 103 to 110 take the plural again, as 3 to 10 do.
    final tail = count % 100;
    return '${toArabicDigits(count)} ${tail >= 3 && tail <= 10 ? plural : singular}';
  }

  // Settings
  static String get language => _t('اللغة', 'Language');
  static String get theme => _t('المظهر', 'Theme');
  static String get themeSystem => _t('تلقائي', 'Auto');
  static String get themeLight => _t('فاتح', 'Light');
  static String get themeDark => _t('داكن', 'Dark');
  static String get themeSepia => _t('بني', 'Sepia');
  static String get tafsirFontSize => _t('حجم خط التفسير', 'Tafsir text size');
  static String get tafsirLineHeight => _t('تباعد أسطر التفسير', 'Tafsir line spacing');
  static String get showTashkeel => _t('إظهار التشكيل في التفسير', 'Show diacritics in the tafsir');
  static String get hideIsnad => _t('إخفاء الأسانيد', 'Hide chains of narration');
  static String get hideIsnadHint =>
      _t('تظهر الأسانيد كزر صغير يمكن فتحه', 'Each chain becomes a small button you can open');
  static String get sources => _t('المصادر', 'Sources');
  static String get sourcesBody => _t(
    'نص المصحف وخطه: مجمع الملك فهد لطباعة المصحف الشريف.\n'
        'ترتيب صفحات المصحف وأسطره: مصحف المدينة النبوية، عبر quran.com.\n'
        'المختصر في التفسير، وتفاسير السعدي والبغوي وابن كثير والطبري، ونص البحث: '
        'مركز تفسير للدراسات القرآنية (tafsir.net)، برخصة CC BY 4.0.\n'
        'التفسير الميسر وتفسير القرطبي: المكتبة القرآنية الشاملة (QUL) من Tarteel.\n'
        'التفسير الميسر: مجمع الملك فهد لطباعة المصحف الشريف.\n'
        'بيانات الأجزاء والأحزاب: Tanzil.net (CC BY 3.0).',
    'Mushaf text and font: King Fahd Glorious Quran Printing Complex.\n'
        'Page and line layout: the Madinah mushaf, via quran.com.\n'
        'Al-Mukhtasar, As-Saadi, Al-Baghawi, Ibn Kathir, At-Tabari and the search text: '
        'Tafsir Center for Quranic Studies (tafsir.net), CC BY 4.0.\n'
        'Al-Muyassar and Al-Qurtubi: Quranic Universal Library (QUL) by Tarteel.\n'
        'Al-Muyassar: King Fahd Glorious Quran Printing Complex.\n'
        'Juz and hizb data: Tanzil.net (CC BY 3.0).',
  );
}
