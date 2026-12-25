final _marks = RegExp(r'[\u064B-\u065F\u0670\u06D6-\u06ED\u0640]');
final _alef = RegExp('[أإآٱ]');
String normalizeSurahSearch(String input) {
  final normalized = input.toLowerCase().replaceAll(_marks, '').replaceAll(_alef, 'ا').replaceAll('ى', 'ي').trim();
  return String.fromCharCodes(normalized.runes.map((c) {
    if (c >= 0x660 && c <= 0x669) return c - 0x660 + 48;
    if (c >= 0x6f0 && c <= 0x6f9) return c - 0x6f0 + 48;
    return c;
  }));
}
