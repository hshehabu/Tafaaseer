import 'dart:async';
import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

import '../../../../core/device/screen_awake.dart';
import '../../../../core/domain/ayah_ref.dart';
import '../../../../core/logging/app_log.dart';
import 'note_photos_providers.dart';

// Nothing here exists until it is used: the recorder is made when recording
// starts and released when it ends, the player lives while a note that has
// been played is open. Reading the mushaf never touches any of it.

/// Voice quality: clear speech at about 0.4 MB a minute.
const _recording = RecordConfig(bitRate: 48000, sampleRate: 44100, numChannels: 1, noiseSuppress: true);

/// The largest audio file that can be added to a note. Files are stored apart
/// from the notes and streamed when played, so this only guards the phone's storage.
const maxAudioMegabytes = 50;

enum AudioAddResult { added, cancelled, tooLarge, failed }

typedef NoteRecording = ({AyahRef ayah, DateTime startedAt});

/// The recording in progress, or null.
final noteRecorderProvider = NotifierProvider<NoteRecorder, NoteRecording?>(NoteRecorder.new);

class NoteRecorder extends Notifier<NoteRecording?> {
  AudioRecorder? _recorder;
  StreamSubscription<RecordState>? _states;
  bool _busy = false;

  @override
  NoteRecording? build() {
    ref.onDispose(_release);
    return null;
  }

  /// Returns false when the microphone isn't allowed. Throws if it can't start.
  Future<bool> start(AyahRef ayah) async {
    if (state != null || _busy) return true;
    _busy = true;
    final recorder = _recorder = AudioRecorder();
    try {
      if (!await recorder.hasPermission()) {
        await _release();
        return false;
      }
      final dir = await getTemporaryDirectory();
      await recorder.start(_recording, path: p.join(dir.path, 'note_recording.m4a'));
      // A phone call takes the microphone: keep what was said so far.
      _states = recorder.onStateChanged().listen((s) {
        if (s == RecordState.pause) finish().ignore();
      });
      // The screen must not turn off mid-sentence.
      await ScreenAwake.recording(true);
      state = (ayah: ayah, startedAt: DateTime.now());
      return true;
    } catch (_) {
      await _release();
      rethrow;
    } finally {
      _busy = false;
    }
  }

  /// Stops and puts the recording in its note. Returns false if it was lost.
  Future<bool> finish() async {
    final current = state;
    final recorder = _recorder;
    if (current == null || recorder == null) return true;
    state = null;
    final length = DateTime.now().difference(current.startedAt);
    try {
      final path = await recorder.stop();
      if (path == null) return false;
      await ref.read(notePhotosProvider.notifier).attachAudio(current.ayah, File(path), length: length);
      return true;
    } catch (e) {
      AppLog.error('notes', 'saving a recording failed', e);
      return false;
    } finally {
      await _release(recorder);
    }
  }

  Future<void> discard() async {
    final recorder = _recorder;
    if (state == null || recorder == null) return;
    state = null;
    try {
      await recorder.cancel();
    } finally {
      await _release(recorder);
    }
  }

  Future<void> _release([AudioRecorder? which]) async {
    final recorder = which ?? _recorder;
    if (recorder == null) return;
    if (identical(recorder, _recorder)) _recorder = null;
    _states?.cancel().ignore();
    _states = null;
    try {
      await ScreenAwake.recording(false);
      await recorder.dispose();
    } catch (e) {
      AppLog.error('notes', 'releasing the recorder failed', e);
    }
  }
}

/// Lets the reader choose an audio file and adds it to [ayah]'s note.
Future<AudioAddResult> addAudioFile(NotePhotosController notes, AyahRef ayah) async {
  File? file;
  try {
    final picked = await FilePicker.pickFile(type: FileType.audio);
    final path = picked?.path;
    if (path == null) return AudioAddResult.cancelled;
    file = File(path);
    if (await file.length() > maxAudioMegabytes * 1024 * 1024) return AudioAddResult.tooLarge;
    // Opening it once tells its length, and that the phone can play it.
    final player = AudioPlayer();
    final Duration? length;
    try {
      await player.setSourceDeviceFile(path).timeout(const Duration(seconds: 10));
      length = await player.getDuration();
    } finally {
      await player.dispose();
    }
    await notes.attachAudio(ayah, file, length: length);
    return AudioAddResult.added;
  } catch (e) {
    AppLog.error('notes', 'adding an audio file failed', e);
    return AudioAddResult.failed;
  } finally {
    // The picker's copy of a file that wasn't added (an added one was moved).
    try {
      if (file != null && await isTemporaryFile(file) && await file.exists()) await file.delete();
    } on FileSystemException catch (e) {
      AppLog.error('notes', 'a temporary audio file was left behind', e);
    }
  }
}

/// What the note's player is doing. [name] is the file loaded in it.
typedef NotePlayback = ({String? name, bool playing, Duration position, Duration? length});

const _idle = (name: null, playing: false, position: Duration.zero, length: null);

/// One player for all audio in notes: starting one stops the other.
final notePlayerProvider = NotifierProvider.autoDispose<NotePlayer, NotePlayback>(NotePlayer.new);

class NotePlayer extends Notifier<NotePlayback> {
  AudioPlayer? _player;
  final _events = <StreamSubscription<Object?>>[];

  @override
  NotePlayback build() {
    ref.onDispose(() {
      for (final e in _events) {
        e.cancel().ignore();
      }
      _player?.dispose().ignore();
      _player = null;
    });
    // Recording and playing don't mix.
    ref.listen(noteRecorderProvider, (_, recording) {
      if (recording != null) stop();
    });
    return _idle;
  }

  AudioPlayer _open() {
    final player = AudioPlayer();
    // Five updates a second move the slider; the default is one per frame.
    player.positionUpdater = TimerPositionUpdater(
      interval: const Duration(milliseconds: 200),
      getPosition: player.getCurrentPosition,
    );
    void on<T>(Stream<T> stream, void Function(T) handle) =>
        _events.add(stream.listen((e) => ref.mounted ? handle(e) : null, onError: (_) {}));
    on(player.onPositionChanged, (at) {
      if (state.playing) state = (name: state.name, playing: true, position: at, length: state.length);
    });
    on(player.onDurationChanged, (d) {
      state = (name: state.name, playing: state.playing, position: state.position, length: d);
    });
    on(player.onPlayerComplete, (_) {
      state = (name: state.name, playing: false, position: Duration.zero, length: state.length);
    });
    return _player = player;
  }

  /// Plays [name] from where it was, or pauses it. Throws if it can't be played.
  Future<void> toggle(String name, File file) async {
    final player = _player ?? _open();
    if (state.name == name && state.playing) {
      state = (name: name, playing: false, position: state.position, length: state.length);
      return player.pause();
    }
    final resumeAt = state.name == name ? state.position : Duration.zero;
    state = (name: name, playing: true, position: resumeAt, length: state.name == name ? state.length : null);
    try {
      if (!await file.exists()) throw FileSystemException('missing', file.path);
      await player.play(DeviceFileSource(file.path), position: resumeAt == Duration.zero ? null : resumeAt);
    } catch (_) {
      if (ref.mounted) state = _idle;
      rethrow;
    }
  }

  Future<void> seek(String name, Duration position) async {
    if (state.name != name) return;
    state = (name: name, playing: state.playing, position: position, length: state.length);
    await _player?.seek(position);
  }

  void stop() {
    if (state.name == null) return;
    state = _idle;
    _player?.stop().ignore();
  }
}
