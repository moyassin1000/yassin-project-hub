import 'package:flutter_test/flutter_test.dart';
import 'package:noor/features/home_adhan/data/adhan_scheduler.dart';

void main() {
  test('Sakina offers four distinct adhan recordings', () {
    final voices = AdhanScheduler.voices;
    expect(voices, hasLength(4));
    expect(voices.map((voice) => voice.id).toSet(), hasLength(4));
    expect(voices.map((voice) => voice.soundResource).toSet(), hasLength(4));
    expect(voices.map((voice) => voice.audioUrl).every((url) => url.startsWith('https://')), isTrue);
    expect(voices.map((voice) => voice.id), containsAll(['mishary', 'haram', 'nasser', 'yasser']));
  });

  test('the Haram recording is identified as Ali Ibn Ahmad Mala', () {
    final voice = AdhanScheduler.voices.firstWhere((item) => item.id == 'haram');
    expect(voice.nameAr, 'علي بن أحمد ملا');
    expect(voice.origin, contains('مكة'));
  });
}
