import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/arabic/arabic_text.dart';
import '../../../../core/config/app_config.dart';
import '../../../../core/domain/ayah_ref.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../notes/presentation/providers/note_photos_providers.dart';
import '../../../notes/presentation/providers/notes_providers.dart';
import '../../../notes/presentation/widgets/note_photos.dart';

/// The reader's own note on one ayah. Saves as they type (after a short
/// pause) and when the sheet closes. Clearing the text removes the note's
/// text; photos of a page of notes sit under it as small pills.
class AyahNoteEditor extends ConsumerStatefulWidget {
  const AyahNoteEditor({super.key, required this.ayah});

  final AyahRef ayah;

  @override
  ConsumerState<AyahNoteEditor> createState() => _AyahNoteEditorState();
}

class _AyahNoteEditorState extends ConsumerState<AyahNoteEditor> {
  late final TextEditingController _text;

  // Read once up front: the final save happens in dispose(), where reading providers isn't allowed.
  late final NotesController _notes;
  Timer? _saveTimer;
  // Lazy: read after initState has filled the text.
  late bool _rtl = isRightToLeft(_text.text);

  @override
  void initState() {
    super.initState();
    _text = TextEditingController(text: ref.read(noteProvider(widget.ayah)));
    _notes = ref.read(notesProvider.notifier);
  }

  void _save() => _notes.write(widget.ayah, _text.text);

  @override
  void dispose() {
    _saveTimer?.cancel();
    _save();
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _text,
            // A note in a left-to-right script is laid out left to right.
            textDirection: _rtl ? TextDirection.rtl : TextDirection.ltr,
            // An empty note opens ready to type; one with only photos does not.
            autofocus: _text.text.isEmpty && ref.read(notePhotosOfProvider(widget.ayah)).isEmpty,
            minLines: 6,
            maxLines: null,
            keyboardType: TextInputType.multiline,
            textCapitalization: TextCapitalization.sentences,
            style: TextStyle(
              fontFamily: UiFonts.reading,
              fontWeight: UiFonts.readingWeight,
              fontSize: 17,
              height: 1.8,
              color: palette.title,
            ),
            decoration: const InputDecoration(hintText: AppStrings.noteHint),
            onChanged: (value) {
              // The first letter decides the direction, so redraw when it may change.
              if (isRightToLeft(value) != _rtl) setState(() => _rtl = isRightToLeft(value));
              _saveTimer?.cancel();
              _saveTimer = Timer(const Duration(milliseconds: 400), _save);
            },
          ),
          const SizedBox(height: 12),
          NotePhotoStrip(ayah: widget.ayah),
        ],
      ),
    );
  }
}
