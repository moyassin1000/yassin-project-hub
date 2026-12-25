import 'package:flutter_test/flutter_test.dart';
import 'package:noor/features/quran/domain/surah_search.dart';
void main() {
  test('Arabic and Persian digits match ASCII digits', () {
    expect(normalizeSurahSearch('١١٤'), '114');
    expect(normalizeSurahSearch('۱۲'), '12');
  });
  test('Arabic marks and alef variants are normalized', () {
    expect(normalizeSurahSearch('  إِخْلَاص  '), 'اخلاص');
    expect(normalizeSurahSearch('الـبقرة'), 'البقرة');
  });
  test('English names are case insensitive', () {
    expect(normalizeSurahSearch(' Al-Baqara '), 'al-baqara');
  });
}
