/// All user-facing text. The app is Arabic only (A3), so one file is enough;
/// moving to ARB files later only touches this class.
abstract final class AppStrings {
  static const appName = 'تفاسير';

  // Startup
  static const preparing = 'جارٍ تجهيز المصحف والتفاسير…';
  static const preparingFirstRun = 'يحدث هذا مرة واحدة فقط';
  static const startupFailed = 'تعذّر فتح بيانات التطبيق';
  static const retry = 'إعادة المحاولة';

  // Home
  static const surahsTab = 'السور';
  static const juzTab = 'الأجزاء';
  static const continueReading = 'متابعة القراءة';
  static const jumpToAyah = 'الانتقال إلى آية';
  static const jumpSurah = 'رقم السورة';
  static const jumpAyah = 'رقم الآية';
  static const jumpHint = 'مثال: السورة ٢، الآية ٢٥٥';
  static const jumpInvalid = 'لا توجد آية بهذا الرقم في هذه السورة';
  static const go = 'انتقال';
  static const cancel = 'إلغاء';
  static const settings = 'الإعدادات';
  static const openIndex = 'فهرس السور والأجزاء وملاحظاتي';
  static const meccan = 'مكية';
  static const medinan = 'مدنية';

  /// "٧ آيات", "٢٨٦ آية": Arabic uses the plural for 3-10.
  static const surahSearchHint = 'ابحث باسم السورة أو رقمها أو مكية/مدنية';
  static const clear = 'مسح';
  static const noSurahFound = 'لا توجد سورة بهذا الاسم أو الرقم';
  static const undo = 'تراجع';
  static String pageShort(String n) => 'ص $n';
  static String ayahCount(int n, String digits) => n >= 3 && n <= 10 ? '$digits آيات' : '$digits آية';

  /// Joins short facts. The Arabic comma, never "·", which reads like the digit zero ٠.
  static String joinFacts(Iterable<String> parts) => parts.join('، ');
  static String juz(String n) => 'الجزء $n';
  static String hizb(String n) => 'الحزب $n';
  static String surahPrefix(String name) => 'سورة $name';

  // Reader
  static String pageInfo({required String page, required String juz, required String hizb}) =>
      joinFacts(['الصفحة $page', 'الجزء $juz', 'الحزب $hizb']);
  static String pageNumber(String n) => 'الصفحة $n';
  static const longPressHint = 'اضغط مطولاً على الآية لعرض تفسيرها';
  static const gotIt = 'حسناً';

  // Tafsir sheet
  static const copy = 'نسخ';
  static const share = 'مشاركة';
  static const copied = 'تم النسخ';
  static const nextAyah = 'الآية التالية';
  static const myNote = 'ملاحظاتي';
  static const noteHint = 'اكتب ملاحظتك على هذه الآية…';
  static const addPhoto = 'إضافة صورة';
  static const takePhoto = 'التقاط صورة';
  static const fromGallery = 'اختيار من المعرض';
  static const removePhoto = 'إزالة الصورة';
  static const photoRemoved = 'أُزيلت الصورة';
  static const photoFailed = 'تعذّرت إضافة الصورة';
  static String photoLabel(String n) => 'صورة $n';

  /// "صورة واحدة", "صورتان", "٣ صور", "١١ صورة".
  static String photoCount(int n) => _counted(n, 'صورة واحدة', 'صورتان', 'صور', 'صورة');
  static const previousAyah = 'الآية السابقة';
  static const isnad = 'السند';
  static const footnote = 'حاشية';
  static const editorNote = 'ملاحظة المحقق';
  static const noTafsir = 'لا يوجد تفسير لهذه الآية';
  static const tafsirLoadFailed = 'تعذّر تحميل التفسير';
  static String minutes(String n) => '$n د';
  static String surahAyah(String surahName, String ayah) => '${surahPrefix(surahName)}، الآية $ayah';

  /// Short form for tight headers: "الأنعام ١".
  static String ayahShort(String surahName, String ayah) => '$surahName $ayah';
  static String commentaryRange(String range) => 'تفسير الآيات $range';

  // Notes list (index sheet)
  static const notesSearchHint = 'ابحث في ملاحظاتك أو باسم السورة';
  static const noNotesTitle = 'لا توجد ملاحظات بعد';
  static const noNotesBody =
      'اضغط مطولاً على أي آية، ثم على أيقونة القلم، واكتب ما يفتح الله به عليك.\nتجتمع ملاحظاتك هنا مرتبة حسب السور.';
  static const noNoteFound = 'لا توجد ملاحظة تطابق البحث';
  static String ayahLabel(String n) => 'الآية $n';

  /// "ملاحظة واحدة في سورة واحدة", "٥ ملاحظات في سورتين", "١٢ ملاحظة في ٤ سور".
  static String notesSummary(int notes, int surahs) =>
      '${_counted(notes, 'ملاحظة واحدة', 'ملاحظتان', 'ملاحظات', 'ملاحظة')} في '
      '${_counted(surahs, 'سورة واحدة', 'سورتين', 'سور', 'سورة')}';

  /// Arabic number agreement: 1 and 2 have their own words, 3–10 take the
  /// plural, 11 and above the singular.
  static String _counted(int n, String one, String two, String plural, String singular) {
    if (n == 1) return one;
    if (n == 2) return two;
    final digits = String.fromCharCodes(n.toString().codeUnits.map((c) => 0x0660 + c - 0x30));
    return n <= 10 ? '$digits $plural' : '$digits $singular';
  }

  // Settings
  static const theme = 'المظهر';
  static const themeSystem = 'تلقائي';
  static const themeLight = 'فاتح';
  static const themeDark = 'داكن';
  static const themeSepia = 'بني';
  static const tafsirFontSize = 'حجم خط التفسير';
  static const tafsirLineHeight = 'تباعد أسطر التفسير';
  static const showTashkeel = 'إظهار التشكيل في التفسير';
  static const hideIsnad = 'إخفاء الأسانيد';
  static const hideIsnadHint = 'تظهر الأسانيد كزر صغير يمكن فتحه';
  static const sources = 'المصادر';
  static const sourcesBody =
      'نص المصحف وخطه: مجمع الملك فهد لطباعة المصحف الشريف.\n'
      'ترتيب صفحات المصحف وأسطره: مصحف المدينة النبوية، عبر quran.com.\n'
      'المختصر في التفسير، وتفاسير السعدي والبغوي وابن كثير والطبري: '
      'مركز تفسير للدراسات القرآنية (tafsir.net)، برخصة CC BY 4.0.\n'
      'التفسير الميسر وتفسير القرطبي: المكتبة القرآنية الشاملة (QUL) من Tarteel.\n'
      'التفسير الميسر: مجمع الملك فهد لطباعة المصحف الشريف.\n'
      'بيانات الأجزاء والأحزاب: Tanzil.net (CC BY 3.0).';
}
