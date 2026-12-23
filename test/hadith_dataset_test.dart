import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('selected hadith entries have traceable source and grading attribution', () async {
    final raw = await rootBundle.loadString('assets/data/hadith_selected.json');
    final entries = jsonDecode(raw) as List<dynamic>;
    expect(entries, isNotEmpty);

    final ids = <String>{};
    for (final value in entries) {
      final item = value as Map<String, dynamic>;
      for (final field in [
        'id', 'text', 'collection', 'book', 'reference',
        'grade', 'gradeAttribution', 'narrator', 'sourceNote'
      ]) {
        expect(item[field], isA<String>());
        expect((item[field] as String).trim(), isNotEmpty);
      }
      expect(ids.add(item['id'] as String), isTrue,
          reason: 'Hadith IDs must be unique');
      expect(item['collection'], 'صحيح البخاري');
      expect(item['gradeAttribution'], 'إدراج الحديث في صحيح البخاري');
    }
  });
}
