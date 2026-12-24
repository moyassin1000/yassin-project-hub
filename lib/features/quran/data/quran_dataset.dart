import 'dart:convert';

/// Decodes and validates the bundled Quran dataset off the UI isolate.
Map<String, dynamic> decodeQuranDataset(String source) {
  final decoded = jsonDecode(source);
  if (decoded is! Map<String, dynamic>) {
    throw const FormatException('Quran dataset root must be an object');
  }
  final rawSurahs = decoded['surahs'];
  final rawJuzs = decoded['juzs'];
  if (rawSurahs is! List || rawJuzs is! List || rawSurahs.length != 114) {
    throw const FormatException('Quran dataset is missing surahs or juz index');
  }
  var totalAyahs = 0;
  for (final item in rawSurahs) {
    if (item is! Map || item['ayahs'] is! List ||
        item['numberOfAyahs'] is! int ||
        (item['ayahs'] as List).length != item['numberOfAyahs']) {
      throw const FormatException('Quran dataset contains an invalid surah');
    }
    totalAyahs += (item['ayahs'] as List).length;
  }
  if (totalAyahs != 6236) {
    throw const FormatException('Quran dataset must contain 6236 ayahs');
  }
  return decoded;
}
