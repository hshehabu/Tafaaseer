import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/domain/ayah_ref.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../../../core/logging/app_log.dart';
import '../../../../core/theme/app_palette.dart';
import '../../domain/note_attachments.dart';
import '../providers/note_audio_providers.dart';
import '../providers/note_photos_providers.dart';
import 'note_attachment_tile.dart';

void _say(ScaffoldMessengerState? messenger, String text) => messenger
  ?..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(text), margin: const EdgeInsets.fromLTRB(16, 0, 16, 84)));

/// Starts recording for [ayah]'s note. The sheet's bar turns into a [RecordingBar].
Future<void> startNoteRecording(BuildContext context, WidgetRef ref, AyahRef ayah) async {
  final messenger = ScaffoldMessenger.maybeOf(context);
  FocusManager.instance.primaryFocus?.unfocus();
  try {
    if (!await ref.read(noteRecorderProvider.notifier).start(ayah)) _say(messenger, AppStrings.micDenied);
  } catch (e) {
    AppLog.error('notes', 'recording could not start', e);
    _say(messenger, AppStrings.audioFailed);
  }
}

/// Adds an audio file of the reader's choice to [ayah]'s note.
Future<void> addNoteAudioFile(BuildContext context, WidgetRef ref, AyahRef ayah) async {
  final messenger = ScaffoldMessenger.maybeOf(context);
  switch (await addAudioFile(ref.read(notePhotosProvider.notifier), ayah)) {
    case AudioAddResult.tooLarge:
      _say(messenger, AppStrings.audioTooLarge(maxAudioMegabytes));
    case AudioAddResult.failed:
      _say(messenger, AppStrings.audioFailed);
    case AudioAddResult.added || AudioAddResult.cancelled:
      break;
  }
}

/// Audio inside a note: play or pause, a slider to move through it, and ✕.
class NoteAudioTile extends ConsumerWidget {
  const NoteAudioTile({
    super.key,
    required this.name,
    required this.file,
    required this.onRemove,
    required this.onDragStart,
    required this.onDragUpdate,
    required this.onDragEnd,
  });

  final String name;
  final File file;
  final VoidCallback onRemove;
  final VoidCallback onDragStart;
  final ValueChanged<Offset> onDragUpdate;
  final VoidCallback onDragEnd;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = AppPalette.of(context);
    // Keeps the player alive while the note is open; only the tile being played rebuilds.
    final playback = ref.watch(notePlayerProvider.select((s) => s.name == name ? s : null));
    final player = ref.read(notePlayerProvider.notifier);
    final length = playback?.length ?? audioLength(name) ?? Duration.zero;
    final playing = playback?.playing ?? false;
    final position = playback?.position ?? Duration.zero;
    final total = length.inMilliseconds.toDouble();

    Future<void> toggle() async {
      final messenger = ScaffoldMessenger.maybeOf(context);
      try {
        await player.toggle(name, file);
      } catch (e) {
        AppLog.error('notes', 'playing audio failed', e);
        _say(messenger, AppStrings.audioPlayFailed);
      }
    }

    return NoteAttachmentTile(
      liftedSize: const Size(148, 52),
      lifted: ColoredBox(
        color: palette.secondaryNeutral,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.graphic_eq_rounded, color: palette.primary),
            const SizedBox(width: 8),
            Text(
              AppStrings.duration(length),
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: palette.title),
            ),
          ],
        ),
      ),
      onDragStart: onDragStart,
      onDragUpdate: onDragUpdate,
      onDragEnd: onDragEnd,
      child: Semantics(
        label: AppStrings.audioInNote,
        child: Container(
          height: 56,
          padding: const EdgeInsetsDirectional.only(start: 8, end: 4),
          decoration: BoxDecoration(color: palette.secondaryNeutral, borderRadius: BorderRadius.circular(18)),
          child: Row(
            children: [
              IconButton.filled(
                tooltip: playing ? AppStrings.pause : AppStrings.play,
                constraints: const BoxConstraints.tightFor(width: 40, height: 40),
                padding: EdgeInsets.zero,
                icon: Icon(
                  playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                  size: 24,
                  color: palette.onPrimary,
                ),
                onPressed: toggle,
              ),
              Expanded(
                child: SliderTheme(
                  data: SliderThemeData(
                    trackHeight: 3,
                    thumbShape: RoundSliderThumbShape(enabledThumbRadius: playback == null ? 0 : 6, elevation: 0),
                    overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
                    activeTrackColor: palette.primary,
                    inactiveTrackColor: palette.secondaryBorder,
                    disabledInactiveTrackColor: palette.secondaryBorder,
                    thumbColor: palette.primary,
                    disabledThumbColor: Colors.transparent,
                  ),
                  child: Slider(
                    max: total <= 0 ? 1 : total,
                    value: position.inMilliseconds.toDouble().clamp(0, total <= 0 ? 1 : total),
                    onChanged: playback == null || total <= 0
                        ? null
                        : (v) => player.seek(name, Duration(milliseconds: v.round())).ignore(),
                  ),
                ),
              ),
              Text(
                AppStrings.duration(playback == null || position == Duration.zero ? length : position),
                style: TextStyle(
                  fontSize: 13,
                  color: palette.muted,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              IconButton(
                tooltip: AppStrings.removeAudio,
                visualDensity: VisualDensity.compact,
                icon: Icon(Icons.close_rounded, size: 19, color: palette.muted),
                onPressed: onRemove,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Shown in place of the sheet's buttons while recording: discard, the time
/// so far, and save.
class RecordingBar extends ConsumerStatefulWidget {
  const RecordingBar({super.key, required this.startedAt});

  final DateTime startedAt;

  @override
  ConsumerState<RecordingBar> createState() => _RecordingBarState();
}

class _RecordingBarState extends ConsumerState<RecordingBar> {
  late final Timer _tick = Timer.periodic(const Duration(milliseconds: 500), (_) => setState(() {}));

  @override
  void initState() {
    super.initState();
    _tick;
  }

  @override
  void dispose() {
    _tick.cancel();
    super.dispose();
  }

  Future<void> _save() async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (!await ref.read(noteRecorderProvider.notifier).finish()) _say(messenger, AppStrings.audioFailed);
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final seconds = DateTime.now().difference(widget.startedAt);
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: 12),
      child: Center(
        heightFactor: 1,
        child: Material(
          color: palette.brightness == Brightness.dark ? palette.secondaryNeutral : palette.canvas,
          elevation: 8,
          shadowColor: Colors.black26,
          shape: StadiumBorder(side: BorderSide(color: palette.border.withValues(alpha: 0.7))),
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: AppStrings.discardRecording,
                  icon: Icon(Icons.delete_outline_rounded, color: palette.muted),
                  onPressed: () => ref.read(noteRecorderProvider.notifier).discard().ignore(),
                ),
                const SizedBox(width: 6),
                AnimatedOpacity(
                  opacity: seconds.inSeconds.isEven ? 1 : 0.35,
                  duration: const Duration(milliseconds: 450),
                  child: Icon(Icons.circle, size: 11, color: palette.destructive),
                ),
                const SizedBox(width: 10),
                Semantics(
                  label: AppStrings.recording,
                  child: SizedBox(
                    width: 62,
                    child: Text(
                      AppStrings.duration(seconds),
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                        color: palette.title,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                FilledButton.icon(
                  onPressed: _save,
                  style: FilledButton.styleFrom(shape: const StadiumBorder(), minimumSize: const Size(0, 44)),
                  icon: const Icon(Icons.check_rounded, size: 20),
                  label: Text(AppStrings.saveRecording),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
