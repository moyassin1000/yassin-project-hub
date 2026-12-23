import 'package:flutter_test/flutter_test.dart';
import 'package:noor/features/quran/domain/quran_audio_plan.dart';

void main(){
  test('longest surah streams one continuous file, not 286 requests',(){
    final plan=QuranAudioPlan.create(surah:2,globalOffset:7,verseCount:286,start:1,end:286,continuousSurah:true);
    expect(plan.wholeSurah,isTrue);
    expect(plan.urls, ['https://cdn.islamic.network/quran/audio-surah/128/ar.alafasy/2.mp3']);
    expect(plan.lastAyah,286);
  });
  test('last surah uses its surah number, independent of global offset',(){
    final plan=QuranAudioPlan.create(surah:114,globalOffset:6230,verseCount:6,start:1,end:6,continuousSurah:true);
    expect(plan.urls.single,endsWith('/audio-surah/128/ar.alafasy/114.mp3'));
  });
  test('individual and selected ayat keep correct global indices',(){
    final single=QuranAudioPlan.create(surah:2,globalOffset:7,verseCount:286,start:255,end:255);
    expect(single.urls.single,endsWith('/audio/128/ar.alafasy/262.mp3'));
    expect(single.wholeSurah,isFalse);
    final range=QuranAudioPlan.create(surah:2,globalOffset:7,verseCount:286,start:3,end:5);
    expect(range.urls.map((url)=>url.split('/').last),['10.mp3','11.mp3','12.mp3']);
  });
  test('invalid references and partial continuous streams are rejected',(){
    expect(()=>QuranAudioPlan.create(surah:0,globalOffset:0,verseCount:7,start:1,end:7,continuousSurah:true),throwsArgumentError);
    expect(()=>QuranAudioPlan.create(surah:2,globalOffset:7,verseCount:286,start:2,end:286,continuousSurah:true),throwsArgumentError);
    expect(()=>QuranAudioPlan.create(surah:2,globalOffset:7,verseCount:286,start:1,end:287),throwsArgumentError);
  });
}
