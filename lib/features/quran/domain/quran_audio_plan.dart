/// The whole surah uses the provider's single continuous MP3 stream.
class QuranAudioPlan {
  const QuranAudioPlan._(this.urls, this.firstAyah, this.lastAyah, this.wholeSurah);
  final List<String> urls;
  final int firstAyah, lastAyah;
  final bool wholeSurah;

  static QuranAudioPlan create({
    required int surah,
    required int globalOffset,
    required int verseCount,
    required int start,
    required int end,
    bool continuousSurah = false,
  }) {
    if (surah < 1 || surah > 114 || globalOffset < 0 ||
        verseCount < 1 || globalOffset + verseCount > 6236 ||
        start < 1 || end < start || end > verseCount ||
        (continuousSurah && (start != 1 || end != verseCount))) {
      throw ArgumentError('Invalid Quran audio reference');
    }
    const base = 'https://cdn.islamic.network/quran';
    if (continuousSurah) {
      return QuranAudioPlan._(
        List.unmodifiable(['$base/audio-surah/128/ar.alafasy/$surah.mp3']),
        start, end, true,
      );
    }
    return QuranAudioPlan._(
      List.unmodifiable([
        for (var ayah = start; ayah <= end; ayah++)
          '$base/audio/128/ar.alafasy/${globalOffset + ayah}.mp3',
      ]),
      start, end, false,
    );
  }
}
