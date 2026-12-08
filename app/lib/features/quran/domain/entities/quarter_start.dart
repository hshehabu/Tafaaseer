import 'package:flutter/foundation.dart';

import 'ayah.dart';

/// Where one of the 240 quarters (أرباع) begins. Four make a hizb, eight a juz.
@immutable
class QuarterStart {
  const QuarterStart({required this.number, required this.ayah, required this.surahName});

  /// 1..240.
  final int number;
  final Ayah ayah;
  final String surahName;

  int get juz => (number - 1) ~/ 8 + 1;
  int get hizb => (number - 1) ~/ 4 + 1;

  /// How far into its hizb: 0 for the start, then 1, 2 and 3 quarters.
  int get inHizb => (number - 1) % 4;
}
