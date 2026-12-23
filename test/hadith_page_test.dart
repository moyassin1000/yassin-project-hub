import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noor/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('daily hadith, search, references and favorites remain accessible',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: HadithPage(arabic: false, prefs: prefs)),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Daily hadith'), findsOneWidget);
    expect(find.text('Results: 2'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '13');
    await tester.pumpAndSettle();
    expect(find.text('Daily hadith'), findsNothing);
    expect(find.text('Results: 1'), findsOneWidget);
    await tester.tap(find.byTooltip('Add favorite'));
    await tester.pumpAndSettle();
    expect(prefs.getStringList('hadith_favorites'), ['bukhari-13']);

    await tester.tap(find.text('Details and reference'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Narrator:'), findsOneWidget);
    expect(find.textContaining('Attribution:'), findsOneWidget);
    expect(find.text('Copy hadith and reference'), findsOneWidget);
  });
}
