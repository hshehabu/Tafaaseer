import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/domain/ayah_ref.dart';
import '../../../../core/l10n/app_language.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../../core/widgets/pull_down_to_close.dart';
import '../../../notes/presentation/providers/note_photos_providers.dart';
import '../../../notes/presentation/widgets/notes_list.dart';
import '../../../onboarding/presentation/onboarding_page.dart';
import '../../../settings/presentation/pages/settings_page.dart';
import 'juz_list.dart';
import 'surah_list.dart';

/// Where the index sheet should take the reader, if anywhere. [openNote]: the
/// reader chose one of their notes, so its ayah opens with the note showing.
typedef IndexChoice = ({AyahRef ref, bool highlight, bool openNote});

/// The index over the mushaf: surahs, juz and the reader's notes in one sheet, so the
/// app stays on a single screen. Returns the chosen ayah, or null.
/// [initialTab]: 0 surahs, 1 juz, 2 the reader's notes.
Future<IndexChoice?> showIndexSheet(BuildContext context, {int initialTab = 0}) {
  return showModalBottomSheet<IndexChoice>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (sheetContext) {
      void open(AyahRef ref, {bool highlight = false}) =>
          Navigator.of(sheetContext).pop((ref: ref, highlight: highlight, openNote: false));
      void openNote(AyahRef ref) => Navigator.of(sheetContext).pop((ref: ref, highlight: true, openNote: true));
      return FractionallySizedBox(
        heightFactor: 0.92,
        child: PullDownToClose(
          child: Material(
            type: MaterialType.transparency,
            child: DefaultTabController(
              length: 3,
              initialIndex: initialTab,
              child: Column(
                children: [
                  // A soft segmented control, as in the Khatmah app.
                  Container(
                    height: 46,
                    margin: const EdgeInsets.fromLTRB(16, 0, 16, 4),
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: AppPalette.of(sheetContext).controlSurface,
                      borderRadius: BorderRadius.circular(AppPalette.controlRadius + 2),
                    ),
                    // The tabs keep their order when the language changes.
                    child: Directionality(
                      textDirection: TextDirection.rtl,
                      child: TabBar(
                        tabs: [
                          Tab(text: AppStrings.surahsTab),
                          Tab(text: AppStrings.juzTab),
                          const Tab(child: _NotesTabLabel()),
                        ],
                      ),
                    ),
                  ),
                  Expanded(
                    child: Directionality(
                      textDirection: TextDirection.rtl,
                      child: TabBarView(
                        children: [
                          for (final list in [
                            SurahList(onOpen: open),
                            JuzList(onOpen: open),
                            NotesList(onOpenNote: openNote),
                          ])
                            Directionality(textDirection: AppLanguage.current.textDirection, child: list),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}

/// "ملاحظاتي ٥": the tab says how many notes there are.
class _NotesTabLabel extends ConsumerWidget {
  const _NotesTabLabel();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final count = ref.watch(notedAyahsProvider.select((n) => n.length));
    return Row(
      textDirection: AppLanguage.current.textDirection,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(AppStrings.myNote),
        if (count > 0) ...[
          const SizedBox(width: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
            decoration: BoxDecoration(
              color: AppPalette.of(context).secondaryNeutral,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(AppStrings.n(count), style: const TextStyle(fontSize: 12)),
          ),
        ],
      ],
    );
  }
}

/// Settings, on a screen that slides in from the side.
Future<void> openSettings(BuildContext context) => Navigator.of(context).push(
  SettingsPage.route(
    onShowIntro: (context) {
      final navigator = Navigator.of(context);
      // Done with the introduction, the reader is back at the mushaf.
      navigator
          .pushReplacement(MaterialPageRoute<void>(builder: (_) => OnboardingPage(onDone: navigator.pop)))
          .ignore();
    },
  ),
);
