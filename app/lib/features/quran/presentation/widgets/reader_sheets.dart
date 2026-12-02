import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/arabic/arabic_text.dart';
import '../../../../core/domain/ayah_ref.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../notes/presentation/providers/note_photos_providers.dart';
import '../../../notes/presentation/widgets/notes_list.dart';
import '../../../settings/presentation/widgets/settings_view.dart';
import 'juz_list.dart';
import 'surah_list.dart';

/// Where the index sheet should take the reader, if anywhere. [openNote]: the
/// reader chose one of their notes, so its ayah opens with the note showing.
typedef IndexChoice = ({AyahRef ref, bool highlight, bool openNote});

/// The index over the mushaf: surahs, juz and the reader's notes in one sheet, so the
/// app stays on a single screen. Returns the chosen ayah, or null.
Future<IndexChoice?> showIndexSheet(BuildContext context) {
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
        child: Material(
          type: MaterialType.transparency,
          child: DefaultTabController(
            length: 3,
            child: Column(
              children: [
                const TabBar(
                  tabs: [
                    Tab(text: AppStrings.surahsTab),
                    Tab(text: AppStrings.juzTab),
                    Tab(child: _NotesTabLabel()),
                  ],
                ),
                Expanded(
                  child: TabBarView(
                    children: [
                      SurahList(onOpen: open),
                      JuzList(onOpen: open),
                      NotesList(onOpenNote: openNote),
                    ],
                  ),
                ),
              ],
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
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text(AppStrings.myNote),
        if (count > 0) ...[
          const SizedBox(width: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
            decoration: BoxDecoration(
              color: AppPalette.of(context).secondaryNeutral,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(toArabicDigits(count), style: const TextStyle(fontSize: 12)),
          ),
        ],
      ],
    );
  }
}

/// Settings in a sheet that leaves the top of the page visible, with a light
/// scrim, so a theme change shows on the mushaf at once.
Future<void> showSettingsSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    barrierColor: Colors.black26,
    builder: (sheetContext) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.62,
      minChildSize: 0.3,
      maxChildSize: 1,
      snap: true,
      snapSizes: const [0.62],
      builder: (context, controller) => Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
            child: Row(
              children: [
                Text(
                  AppStrings.settings,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(color: AppPalette.of(context).title),
                ),
              ],
            ),
          ),
          Expanded(child: SettingsView(controller: controller)),
        ],
      ),
    ),
  );
}
