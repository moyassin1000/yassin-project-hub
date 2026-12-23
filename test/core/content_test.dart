import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
void main(){
  TestWidgetsFlutterBinding.ensureInitialized();
  test('offline Quran asset contains all 114 surahs and 6236 ordered verses',()async{
    final data=jsonDecode(await rootBundle.loadString('assets/data/quran_uthmani.json')) as Map<String,dynamic>;
    final chapters=data['surahs'] as List;
    expect(chapters.length,114);
    expect(data['juzs'],hasLength(30));
    var count=0;
    for(var i=0;i<chapters.length;i++){
      final chapter=chapters[i],verses=chapter['ayahs'] as List;
      expect(chapter['number'],i+1);expect(verses.length,chapter['numberOfAyahs']);
      for(var j=0;j<verses.length;j++){expect(verses[j]['numberInSurah'],j+1);expect((verses[j]['text'] as String).isNotEmpty,isTrue);}
      count+=verses.length;
    }
    expect(count,6236);
  });
  test('adhkar asset contains populated chapters and entries',()async{
    final groups=jsonDecode(await rootBundle.loadString('assets/data/adhkar_ar.json')) as List;
    expect(groups.length,greaterThanOrEqualTo(100));
    expect(groups.expand((g)=>g['array'] as List).where((v)=>(v['text'] as String).isNotEmpty).length,greaterThan(200));
  });
}
