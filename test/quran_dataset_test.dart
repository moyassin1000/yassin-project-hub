import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:noor/features/quran/data/quran_dataset.dart';

void main() {
  test('rejects malformed Quran dataset roots', () {
    expect(() => decodeQuranDataset('[]'), throwsFormatException);
    expect(() => decodeQuranDataset('{'), throwsFormatException);
  });

  test('rejects incomplete surah and juz indexes', () {
    expect(
      () => decodeQuranDataset(jsonEncode({'surahs': [], 'juzs': []})),
      throwsFormatException,
    );
  });

  test('rejects surah ayah counts that do not match the verse list', () {
    final data = {
      'surahs': [
        {'numberOfAyahs': 2, 'ayahs': [{}]},
      ],
      'juzs': [],
    };
    expect(() => decodeQuranDataset(jsonEncode(data)), throwsFormatException);
  });
}
