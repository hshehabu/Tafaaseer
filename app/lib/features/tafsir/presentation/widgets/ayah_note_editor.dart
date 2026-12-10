import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart' show ImageSource;
import 'package:path/path.dart' as p;

import '../../../../core/arabic/arabic_text.dart';
import '../../../../core/config/app_config.dart';
import '../../../../core/domain/ayah_ref.dart';
import '../../../../core/l10n/app_language.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../notes/domain/note_attachments.dart';
import '../../../notes/domain/note_body.dart';
import '../../../notes/presentation/providers/note_audio_providers.dart';
import '../../../notes/presentation/providers/note_photos_providers.dart';
import '../../../notes/presentation/providers/notes_providers.dart';
import '../../../notes/presentation/widgets/note_audio.dart';
import '../../../notes/presentation/widgets/note_photos.dart';

/// What can be added to [ayah]'s note, in a small sheet behind the one "+".
Future<void> showNoteAdders(BuildContext context, WidgetRef ref, AyahRef ayah) async {
  // The keyboard goes first: the sheet's recording bar is hidden behind it.
  FocusManager.instance.primaryFocus?.unfocus();
  final adders = <(IconData, String, VoidCallback)>[
    (Icons.photo_camera_outlined, AppStrings.camera, () => addNotePhoto(context, ref, ayah, ImageSource.camera)),
    (Icons.photo_library_outlined, AppStrings.gallery, () => addNotePhoto(context, ref, ayah, ImageSource.gallery)),
    (Icons.mic_none_rounded, AppStrings.record, () => startNoteRecording(context, ref, ayah)),
    (Icons.audio_file_outlined, AppStrings.audioFile, () => addNoteAudioFile(context, ref, ayah)),
  ];
  final add = await showModalBottomSheet<VoidCallback>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (context) => SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (icon, label, onTap) in adders)
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 24),
                leading: Icon(icon, color: AppPalette.of(context).primary),
                title: Text(label),
                onTap: () => Navigator.of(context).pop(onTap),
              ),
          ],
        ),
      ),
    ),
  );
  if (context.mounted) add?.call();
}

/// One piece of the note being edited: a run of text (with its own field) or
/// an attachment ([photo] is its file name: a photo, or audio). The key keeps each piece's widget when others move around it, and
/// finds its place on screen while a photo is dragged.
class _Block {
  _Block.text(String text, {this.joiner = '\n'})
    : photo = null,
      controller = TextEditingController(text: text),
      focus = FocusNode();
  _Block.photo(String this.photo) : controller = null, focus = null, joiner = '';

  final String? photo;
  final TextEditingController? controller;
  final FocusNode? focus;
  final key = GlobalKey();

  /// What stood between this text and the one before it when a photo split
  /// them (a line break, a space, or nothing in the middle of a word), so the
  /// sentence comes back exactly as it was when the photo moves away.
  String joiner;

  bool get isText => photo == null;
  String get text => controller?.text ?? '';

  NoteBlock toNote() => isText ? NoteText(text) : NotePhoto(photo!);

  void dispose() {
    controller?.dispose();
    focus?.dispose();
  }
}

/// Where a dragged photo would land: before block [index], or inside that
/// text at [offset]. [y] is the guide line's place in the note card.
typedef _Drop = ({int index, int? offset, double y});

/// The reader's own note on one ayah, as slivers inside the tafsir sheet:
/// text with photos placed in it. A new photo goes where the reader was
/// typing; a long press on a photo picks it up to drop it between any two
/// lines of the note. Saves as they type (after a short pause) and when the sheet closes.
class AyahNoteEditor extends ConsumerStatefulWidget {
  const AyahNoteEditor({super.key, required this.ayah, this.bottomPadding = 24});

  final AyahRef ayah;

  /// Room under the note, so the sheet's action bar never covers the end of it.
  final double bottomPadding;

  @override
  ConsumerState<AyahNoteEditor> createState() => _AyahNoteEditorState();
}

class _AyahNoteEditorState extends ConsumerState<AyahNoteEditor> {
  List<_Block> _blocks = [];

  // Read once up front: the final save follows dispose(), where reading providers isn't allowed.
  late final NotesController _notes;
  late final NotePhotosController _photos;
  Timer? _saveTimer;

  /// Changed since the last save. Only opening a note never rewrites it.
  bool _dirty = false;

  /// The last change is on the phone: "Saved" shows under the note.
  bool _saved = false;

  late final AppLifecycleListener _lifecycle;

  /// The text the reader was last in: a new photo goes at its cursor.
  _Block? _lastText;

  /// Before and after the last photo removal: "undo" puts the note back as it
  /// was, unless it was edited since.
  ({List<(NoteBlock, String)> before, String after})? _removal;
  bool _undoing = false;

  final _card = GlobalKey();
  _Drop? _drop;
  Offset _finger = Offset.zero;
  EdgeDraggingAutoScroller? _autoScroll;

  @override
  void initState() {
    super.initState();
    _notes = ref.read(notesProvider.notifier);
    // Leaving the app right after typing: the phone may close it before the pause is over.
    _lifecycle = AppLifecycleListener(
      onInactive: () {
        if (!_dirty) return;
        _saveTimer?.cancel();
        _save();
      },
    );
    _photos = ref.read(notePhotosProvider.notifier);
    final parsed = parseNote(ref.read(noteProvider(widget.ayah)), ref.read(notePhotosOfProvider(widget.ayah)));
    _blocks = [for (final b in parsed) _make(b)];
  }

  _Block _make(NoteBlock b) => switch (b) {
    NoteText(:final text) => _textBlock(text),
    NotePhoto(:final name) => _Block.photo(name),
  };

  _Block _textBlock(String text, {String joiner = '\n'}) {
    final block = _Block.text(text, joiner: joiner);
    block.focus!.addListener(() {
      if (block.focus!.hasFocus) _lastText = block;
    });
    return block;
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _saveTimer?.cancel();
    _autoScroll?.stopAutoScroll();
    // Right after this frame's teardown: providers can't change during it.
    if (_dirty) scheduleMicrotask(_saver());
    for (final b in _blocks) {
      b.dispose();
    }
    super.dispose();
  }

  String get _serialized => serializeNote([for (final b in _blocks) b.toNote()]);

  /// Saves the note as it is now, whenever the result is called.
  Future<bool> Function() _saver() {
    final ayah = widget.ayah;
    final order = [for (final b in _blocks) ?b.photo];
    final text = _serialized;
    return () {
      _photos.setOrder(ayah, order);
      return _notes.write(ayah, text);
    };
  }

  Future<void> _save() async {
    _dirty = false;
    final saved = await _saver()();
    // Typed on meanwhile: that is not saved yet.
    if (mounted && !_dirty) setState(() => _saved = saved);
  }

  void _scheduleSave() {
    _dirty = true;
    if (_saved) setState(() => _saved = false);
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 400), _save);
  }

  /// Neighbouring texts become one, empty texts between photos go (except
  /// the one being typed in), and the note always ends with a text.
  void _normalize() {
    final out = <_Block>[];
    final retired = <_Block>[];
    for (final b in _blocks) {
      if (b.isText && out.isNotEmpty && out.last.isText) {
        final prev = out.last;
        if (prev.text.isEmpty && !prev.focus!.hasFocus) {
          out.last = b;
          b.joiner = prev.joiner;
          retired.add(prev);
        } else {
          if (b.text.isNotEmpty) {
            final cursor = prev.controller!.selection;
            final joined = prev.text.isEmpty ? b.text : '${prev.text}${b.joiner}${b.text}';
            prev.controller!.value = TextEditingValue(text: joined, selection: cursor);
          }
          retired.add(b);
        }
      } else {
        out.add(b);
      }
    }
    for (var i = out.length - 2; i >= 0; i--) {
      final b = out[i];
      if (b.isText && b.text.isEmpty && !(b.focus?.hasFocus ?? false)) retired.add(out.removeAt(i));
    }
    if (out.isEmpty || !out.last.isText) out.add(_textBlock(''));
    _blocks = out;
    _retire(retired);
  }

  /// The photo list changed (added, removed, undone): show the same photos.
  void _reconcile(List<String> names) {
    final shown = {for (final b in _blocks) ?b.photo};
    if (shown.length == names.length && shown.containsAll(names)) return;
    setState(() {
      _blocks = [
        for (final b in _blocks)
          if (b.isText || names.contains(b.photo)) b,
      ];
      for (final name in names) {
        if (!shown.contains(name)) _insertPhoto(name);
      }
      _normalize();
    });
    _scheduleSave();
  }

  /// Puts a new photo at the cursor of the text the reader was in, or at the
  /// end of the note.
  void _insertPhoto(String name) {
    final removal = _removal;
    if (_undoing && removal != null && removal.after == _serialized) {
      final old = _blocks;
      _blocks = [for (final (b, joiner) in removal.before) _make(b)..joiner = joiner];
      _retire(old);
      return;
    }
    final target = _blocks.contains(_lastText) ? _lastText! : _blocks.lastWhere((b) => b.isText);
    final selection = target.controller!.selection;
    final at = selection.isValid ? selection.baseOffset.clamp(0, target.text.length) : target.text.length;
    _lastText = _splitWith(target, at, _Block.photo(name));
  }

  /// Splits [target] at [at] with [photo] in between; returns the text after it.
  _Block _splitWith(_Block target, int at, _Block photo) {
    var before = target.text.substring(0, at);
    var after = target.text.substring(at);
    // One separator goes with the split: the photo takes its place.
    var joiner = '';
    if (before.endsWith('\n') || before.endsWith(' ')) {
      joiner = before.substring(before.length - 1);
      before = before.substring(0, before.length - 1);
    } else if (after.startsWith('\n') || after.startsWith(' ')) {
      joiner = after.substring(0, 1);
      after = after.substring(1);
    }
    target.controller!.text = before;
    final rest = _textBlock(after, joiner: after.isEmpty ? '\n' : joiner)
      ..controller!.selection = const TextSelection.collapsed(offset: 0);
    _blocks.insertAll(_blocks.indexOf(target) + 1, [photo, rest]);
    return rest;
  }

  /// Disposes of [blocks] once their fields have left the screen.
  void _retire(List<_Block> blocks) {
    if (blocks.contains(_lastText)) _lastText = null;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final b in blocks) {
        b.dispose();
      }
    });
  }

  void _removePhoto(String name) {
    if (isAudioAttachment(name)) ref.read(notePlayerProvider.notifier).stop();
    final photoIndex = [for (final b in _blocks) ?b.photo].indexOf(name);
    final before = [for (final b in _blocks) (b.toNote(), b.joiner)];
    _photos.remove(widget.ayah, name);
    // Now, not when the listener runs: "undo" needs the note as it is without the photo.
    _reconcile(ref.read(notePhotosOfProvider(widget.ayah)));
    _removal = (before: before, after: _serialized);
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) {
      _photos.discard(name).ignore();
      return;
    }
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(isAudioAttachment(name) ? AppStrings.audioRemoved : AppStrings.photoRemoved),
          // Above the tafsir sheet's action bar.
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 84),
          // Otherwise a message with a button stays until it is pressed.
          persist: false,
          action: SnackBarAction(
            label: AppStrings.undo,
            onPressed: () {
              _photos.restore(widget.ayah, name, photoIndex);
              if (!mounted) return; // the note puts it at its end next time
              _undoing = true;
              _reconcile(ref.read(notePhotosOfProvider(widget.ayah)));
              _undoing = false;
            },
          ),
        ),
      ).closed.then((reason) {
        // The file goes only once the chance to undo has passed.
        if (reason != SnackBarClosedReason.action) _photos.discard(name).ignore();
      });
  }

  // Dragging a photo -------------------------------------------------------

  void _onDragStart() {
    FocusManager.instance.primaryFocus?.unfocus();
    // Near the top or bottom edge the note scrolls under the finger.
    _autoScroll = EdgeDraggingAutoScroller(
      Scrollable.of(context),
      velocityScalar: 20,
      onScrollViewScrolled: () => _trackDrag(_finger),
    );
  }

  void _trackDrag(Offset finger) {
    if (!mounted) return;
    _finger = finger;
    final next = _dropAt(finger);
    if (next != _drop) {
      if (next != null && (next.index, next.offset) != (_drop?.index, _drop?.offset)) {
        HapticFeedback.selectionClick().ignore();
      }
      setState(() => _drop = next);
    }
    _autoScroll?.startAutoScrollIfNecessary(Rect.fromCenter(center: finger, width: 1, height: 120));
  }

  /// The gap between lines, or beside a photo, nearest to [finger]. Null when
  /// the finger is well away from the note: letting go there changes nothing.
  _Drop? _dropAt(Offset finger) {
    final card = _card.currentContext?.findRenderObject() as RenderBox?;
    if (card == null) return null;
    final y = card.globalToLocal(finger).dy;
    if (y < -48 || y > card.size.height + 48) return null;
    for (var i = 0; i < _blocks.length; i++) {
      final box = _blocks[i].key.currentContext?.findRenderObject() as RenderBox?;
      if (box == null) continue;
      final top = box.localToGlobal(Offset.zero, ancestor: card).dy;
      final bottom = top + box.size.height;
      if (y > bottom && i < _blocks.length - 1) continue;
      final editable = _blocks[i].isText && _blocks[i].text.isNotEmpty ? _editableIn(box) : null;
      if (editable == null) {
        // A photo, or an empty text (only its start makes sense).
        final after = !_blocks[i].isText && y > (top + bottom) / 2;
        return (index: after ? i + 1 : i, offset: null, y: after ? bottom : top);
      }
      final middle = editable.localToGlobal(editable.size.center(Offset.zero)).dx;
      final line = editable.getLineAtOffset(editable.getPositionForPoint(Offset(middle, finger.dy)));
      final caret = editable.getLocalRectForCaret(TextPosition(offset: line.start));
      final center = editable.localToGlobal(caret.center, ancestor: card).dy;
      final below = y > center;
      final offset = below ? line.end : line.start;
      final edge = center + editable.preferredLineHeight / 2 * (below ? 1 : -1);
      if (offset <= 0) return (index: i, offset: null, y: edge);
      if (offset >= _blocks[i].text.length) return (index: i + 1, offset: null, y: edge);
      return (index: i, offset: offset, y: edge);
    }
    return null;
  }

  static RenderEditable? _editableIn(RenderObject root) {
    if (root is RenderEditable) return root;
    RenderEditable? found;
    root.visitChildren((child) => found ??= _editableIn(child));
    return found;
  }

  void _onDragEnd(_Block photo) {
    _autoScroll?.stopAutoScroll();
    _autoScroll = null;
    if (!mounted) return;
    final drop = _drop;
    setState(() {
      _drop = null;
      // The photo may have been removed, or the note changed, under the finger.
      final from = _blocks.indexOf(photo);
      if (drop == null || from < 0 || drop.index > _blocks.length) return;
      final offset = drop.offset;
      if (offset != null) {
        final target = _blocks[drop.index];
        if (!target.isText || offset > target.text.length) return;
        _blocks.removeAt(from);
        _splitWith(target, offset, photo);
      } else {
        _blocks.removeAt(from);
        _blocks.insert(drop.index > from ? drop.index - 1 : drop.index, photo);
      }
      _normalize();
    });
    _scheduleSave();
  }

  /// A tap below the note: carry on typing at its end.
  void _focusEnd() {
    final last = _blocks.lastWhere((b) => b.isText);
    last.controller!.selection = TextSelection.collapsed(offset: last.text.length);
    last.focus!.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(notePhotosOfProvider(widget.ayah), (_, names) => _reconcile(names));
    final palette = AppPalette.of(context);
    final empty = _blocks.length == 1 && _blocks.single.text.isEmpty;
    final wholeText = [for (final b in _blocks) b.text].join(' ');
    final drop = _drop;

    return SliverMainAxisGroup(
      slivers: [
        SliverToBoxAdapter(
          child: Container(
            margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
            decoration: BoxDecoration(
              color: palette.controlSurface,
              borderRadius: BorderRadius.circular(AppPalette.cardRadius),
            ),
            child: Stack(
              key: _card,
              clipBehavior: Clip.none,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final (index, block) in _blocks.indexed)
                      KeyedSubtree(
                        key: block.key,
                        child: block.isText
                            ? _buildText(block, palette, wholeText, empty: empty, last: index == _blocks.length - 1)
                            : _buildAttachment(block),
                      ),
                  ],
                ),
                // Where the photo will land.
                if (drop != null)
                  Positioned(
                    left: 0,
                    right: 0,
                    top: drop.y - 1.5,
                    child: IgnorePointer(
                      child: Container(
                        key: const ValueKey('photo_drop_line'),
                        height: 3,
                        decoration: BoxDecoration(color: palette.primary, borderRadius: BorderRadius.circular(2)),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Row(
              textDirection: TextDirection.rtl,
              children: [
                // While typing, the sheet's action bar (which has this button) is hidden.
                if (MediaQuery.viewInsetsOf(context).bottom > 0)
                  IconButton.filledTonal(
                    tooltip: AppStrings.addToNote,
                    icon: const Icon(Icons.add_rounded, size: 22),
                    onPressed: () => showNoteAdders(context, ref, widget.ayah),
                  ),
                const Spacer(),
                AnimatedOpacity(
                  opacity: _saved ? 1 : 0,
                  duration: const Duration(milliseconds: 200),
                  child: Row(
                    key: const ValueKey('note_saved'),
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.check_rounded, size: 16, color: palette.muted),
                      const SizedBox(width: 4),
                      Text(AppStrings.saved, style: TextStyle(fontSize: 12.5, color: palette.muted)),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
              ],
            ),
          ),
        ),
        SliverFillRemaining(
          hasScrollBody: false,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _focusEnd,
            child: SizedBox(height: widget.bottomPadding),
          ),
        ),
      ],
    );
  }

  Widget _buildAttachment(_Block block) {
    final name = block.photo!;
    final audio = isAudioAttachment(name);
    final dir = ref.watch(audio ? noteAudioDirectoryProvider : notePhotosDirectoryProvider).value;
    if (dir == null) return SizedBox(height: audio ? 72 : 120);
    final file = File(p.join(dir.path, name));
    return audio
        ? NoteAudioTile(
            name: name,
            file: file,
            onRemove: () => _removePhoto(name),
            onDragStart: _onDragStart,
            onDragUpdate: _trackDrag,
            onDragEnd: () => _onDragEnd(block),
          )
        : NotePhotoTile(
            file: file,
            onRemove: () => _removePhoto(name),
            onDragStart: _onDragStart,
            onDragUpdate: _trackDrag,
            onDragEnd: () => _onDragEnd(block),
          );
  }

  Widget _buildText(_Block block, AppPalette palette, String wholeText, {required bool empty, required bool last}) {
    // Laid out by its own script; an empty piece follows the rest of the note.
    final rtl = wholeText.trim().isEmpty
        ? !AppLanguage.isEnglish
        : isRightToLeft(block.text.trim().isEmpty ? wholeText : block.text);
    return TextField(
      controller: block.controller,
      focusNode: block.focus,
      textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
      // An empty note opens ready to type; one with photos or text does not.
      autofocus: empty,
      minLines: empty ? 6 : (last ? 2 : 1),
      maxLines: null,
      keyboardType: TextInputType.multiline,
      textCapitalization: TextCapitalization.sentences,
      style: UiFonts.note(rtl: rtl, fontSize: 17, color: palette.title),
      decoration: InputDecoration(
        filled: false,
        border: InputBorder.none,
        enabledBorder: InputBorder.none,
        focusedBorder: InputBorder.none,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(vertical: 6),
        hintText: empty ? AppStrings.noteHint : null,
      ),
      onChanged: (_) {
        setState(() {}); // the direction may change
        _scheduleSave();
      },
    );
  }
}
