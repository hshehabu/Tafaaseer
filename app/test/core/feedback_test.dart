import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:tafaseer/core/device/feedback.dart';
import 'package:tafaseer/core/domain/ayah_ref.dart';

void main() {
  test('a report names the app version, the ayah and the tafsir', () {
    final query = AppFeedback.page(ayah: const AyahRef(2, 255), tafsir: 'ابن كثير').queryParameters;
    expect(query, {
      'app': 'tafaaseer',
      'v': AppFeedback.version,
      'kind': 'bug',
      'area': 'tafsir-text',
      'ref': '2:255 ابن كثير',
    });
    expect(AppFeedback.page().queryParameters.keys, ['app', 'v']);
  });

  test('the version matches pubspec.yaml', () {
    expect(File('pubspec.yaml').readAsStringSync(), contains('version: ${AppFeedback.version}+'));
  });
}
