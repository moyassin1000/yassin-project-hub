import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noor/features/search/presentation/noor_search_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late NoorContentIndex index;
  setUpAll(() async { index = await NoorContentIndex.load(); });

  test('offline search covers all content and preserves Quran text exactly', () async {
    expect(index.entries.where((e) => e.kind == NoorContentKind.quran).length, 6236);
    expect(index.entries.where((e) => e.kind == NoorContentKind.adhkar).length, 267);
    expect(index.entries.where((e) => e.kind == NoorContentKind.hadith).length, 2);
    expect(normalizeNoorSearch('إِنَّـمَا الأَعْمَالُ'), 'انما الاعمال');
    final hit = index.search('٢:٢٥٥').single;
    expect(hit.kind, NoorContentKind.quran);
    expect(hit.ayah, 255);
    expect(hit.globalOffset, 7);
    expect(hit.chapter!['number'], 2);
    final raw = jsonDecode(await rootBundle.loadString('assets/data/quran_uthmani.json')) as Map;
    expect(hit.text, raw['surahs'][1]['ayahs'][254]['text']);
    expect(index.search('2:999'), isEmpty);
    expect(index.search('انما الاعمال بالنيات').any((e) => e.id == 'hadith:bukhari-1'), isTrue);
    expect(index.search('اذكار الصباح').any((e) => e.kind == NoorContentKind.adhkar), isTrue);
    expect(index.search('x'), isEmpty);
  });

  testWidgets('unified search shows counts, finds hadith and opens source details', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(MaterialApp(home: NoorSearchPage(prefs: prefs, arabic: false, loadIndex: () async => index)));
    await tester.pumpAndSettle();
    expect(find.text('Discover Sakina'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '٢:٢٥٥');
    await tester.pumpAndSettle();
    expect(find.text('Results: 1'), findsOneWidget);
    expect(find.textContaining('Tanzil • 2:255'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'انما الاعمال بالنيات');
    await tester.pumpAndSettle();
    expect(find.text('Results: 1'), findsOneWidget);
    await tester.tap(find.textContaining('Hadith •'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Narrator:'), findsOneWidget);
    expect(find.text('Copy with source'), findsOneWidget);
  });
}
