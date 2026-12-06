/// A note's attachments are known by file name alone: photos are `.jpg`,
/// anything else is audio. An audio name ends with its length in seconds,
/// "2_255_1733140000000000_32s.m4a", so lists show it without opening the file.
library;

bool isAudioAttachment(String name) => !name.endsWith('.jpg');

final _length = RegExp(r'_(\d+)s\.\w+$');

/// The length in the file name; null when it was unknown.
Duration? audioLength(String name) {
  final seconds = int.tryParse(_length.firstMatch(name)?[1] ?? '') ?? 0;
  return seconds == 0 ? null : Duration(seconds: seconds);
}

String audioFileName(String prefix, Duration? length, String extension) {
  final ext = extension.toLowerCase().replaceAll(RegExp('[^a-z0-9]'), '');
  // A recording under a second still has a length.
  final seconds = length == null ? 0 : (length.inMilliseconds / 1000).round().clamp(1, 1 << 30);
  return '${prefix}_${seconds}s.${ext.isEmpty || ext == 'jpg' ? 'm4a' : ext}';
}
