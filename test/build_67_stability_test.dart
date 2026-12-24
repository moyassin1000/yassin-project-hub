import 'package:adhan/adhan.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noor/features/home_adhan/data/adhan_scheduler.dart';
import 'package:noor/features/quran/domain/quran_audio_plan.dart';

void main() {
  group('Build 67 stability regressions', () {
    test('all five daily prayers map to stable preference keys', () {
      expect(AdhanScheduler.prayerKey(Prayer.fajr), 'fajr');
      expect(AdhanScheduler.prayerKey(Prayer.dhuhr), 'dhuhr');
      expect(AdhanScheduler.prayerKey(Prayer.asr), 'asr');
      expect(AdhanScheduler.prayerKey(Prayer.maghrib), 'maghrib');
      expect(AdhanScheduler.prayerKey(Prayer.isha), 'isha');
    });

    test('all four bundled adhan resources have unique Android-safe names', () {
      final resources = AdhanScheduler.voices.map((voice) => voice.soundResource);
      expect(resources, hasLength(4));
      expect(resources.toSet(), hasLength(4));
      for (final resource in resources) {
        expect(resource, matches(RegExp(r'^[a-z][a-z0-9_]*$')));
      }
    });

    test('each adhan voice has a valid identity and HTTPS preview URL', () {
      for (final voice in AdhanScheduler.voices) {
        expect(voice.id, isNotEmpty);
        expect(voice.nameAr, isNotEmpty);
        expect(voice.nameEn, isNotEmpty);
        expect(voice.audioUrl, startsWith('https://'));
      }
    });

    test('whole-surah playback remains one immutable continuous stream', () {
      final plan = QuranAudioPlan.create(
        surah: 2,
        globalOffset: 7,
        verseCount: 286,
        start: 1,
        end: 286,
        continuousSurah: true,
      );
      expect(plan.urls, hasLength(1));
      expect(plan.wholeSurah, isTrue);
      expect(
        () => plan.urls.add('https://example.invalid/audio.mp3'),
        throwsUnsupportedError,
      );
    });

    test('Quran audio rejects offsets beyond the Quran verse count', () {
      expect(
        () => QuranAudioPlan.create(
          surah: 114,
          globalOffset: 6230,
          verseCount: 7,
          start: 1,
          end: 7,
        ),
        throwsArgumentError,
      );
    });
  });
}
