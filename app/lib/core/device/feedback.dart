import 'package:url_launcher/url_launcher.dart';

import '../domain/ayah_ref.dart';
import '../l10n/app_language.dart';
import '../logging/app_log.dart';

/// Opens Basmah's feedback page in the browser. The app itself sends nothing
/// and needs no internet permission.
abstract final class AppFeedback {
  /// Told to the page with a report. A test keeps it equal to pubspec.yaml.
  static const version = '6.0.0';

  /// With [ayah], the page opens on a mistake in [tafsir] at that ayah.
  static Uri page({AyahRef? ayah, String? tafsir}) =>
      Uri.https('basmah-org.vercel.app', '/${AppLanguage.current.code}/feedback', {
        'app': 'tafaaseer',
        'v': version,
        if (ayah != null) ...{'kind': 'bug', 'area': 'tafsir-text', 'ref': '${ayah.key} ${tafsir ?? ''}'.trim()},
      });

  /// False when the phone has nothing to open it with.
  static Future<bool> open({AyahRef? ayah, String? tafsir}) async {
    try {
      return await launchUrl(
        page(ayah: ayah, tafsir: tafsir),
        mode: LaunchMode.externalApplication,
      );
    } catch (e) {
      AppLog.error('feedback', 'could not open the feedback page', e);
      return false;
    }
  }
}
