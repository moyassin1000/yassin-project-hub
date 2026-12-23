import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../quran/presentation/quran_page.dart';

enum NoorContentKind { quran, adhkar, hadith }

String _digits(String input) {
  const arabic = '٠١٢٣٤٥٦٧٨٩';
  const persian = '۰۱۲۳۴۵۶۷۸۹';
  var value = input;
  for (var i = 0; i < 10; i++) {
    value = value.replaceAll(arabic[i], '$i').replaceAll(persian[i], '$i');
  }
  return value;
}

/// Search keys only: the original religious texts are never modified.
String normalizeNoorSearch(String input) => _digits(input)
    .toLowerCase()
    .replaceAll(RegExp(r'[\u0610-\u061a\u064b-\u065f\u0670\u06d6-\u06ed\u08d3-\u08ff\u0640]'), '')
    .replaceAll(RegExp('[أإآٱ]'), 'ا')
    .replaceAll('ى', 'ي')
    .replaceAll(RegExp(r'[^a-z0-9\u0621-\u063a\u0641-\u064a\u066e-\u06d3]+'), ' ')
    .trim();

class NoorContentEntry {
  NoorContentEntry({
    required this.kind, required this.id, required this.title,
    required this.text, required this.reference, required this.source,
    this.details = const {}, this.chapter, this.globalOffset = 0,
    this.ayah, String additionalSearch = '',
  }) : searchKey = normalizeNoorSearch('$title $text $reference $source $additionalSearch');

  final NoorContentKind kind;
  final String id, title, text, reference, source, searchKey;
  final Map<String, String> details;
  final Map<String, dynamic>? chapter;
  final int globalOffset;
  final int? ayah;
}

class NoorContentIndex {
  NoorContentIndex._(this.entries);
  final List<NoorContentEntry> entries;

  static Future<NoorContentIndex> load() async {
    final data = await Future.wait([
      rootBundle.loadString('assets/data/quran_uthmani.json'),
      rootBundle.loadString('assets/data/adhkar_ar.json'),
      rootBundle.loadString('assets/data/hadith_selected.json'),
    ]);
    return NoorContentIndex.fromData(
      jsonDecode(data[0]) as Map<String, dynamic>,
      jsonDecode(data[1]) as List<dynamic>,
      jsonDecode(data[2]) as List<dynamic>,
    );
  }

  factory NoorContentIndex.fromData(Map<String, dynamic> quran,
      List<dynamic> adhkar, List<dynamic> hadith) {
    final results = <NoorContentEntry>[];
    final surahs = quran['surahs'] as List<dynamic>;
    var offset = 0;
    if (surahs.length != 114) throw const FormatException('Incomplete Quran');
    for (var j = 0; j < surahs.length; j++) {
      final chapter = surahs[j] as Map<String, dynamic>;
      final number = chapter['number'] as int;
      final verses = chapter['ayahs'] as List<dynamic>;
      if (verses.length != chapter['numberOfAyahs'] || number != j + 1) {
        throw const FormatException('Invalid Quran chapter order/count');
      }
      for (var i = 0; i < verses.length; i++) {
        final row = verses[i] as Map<String, dynamic>;
        final ayah = row['numberInSurah'] as int;
        if (ayah != i + 1 || (row['text'] as String).isEmpty) {
          throw const FormatException('Invalid Quran verse');
        }
        results.add(NoorContentEntry(
          kind: NoorContentKind.quran, id: 'quran:$number:$ayah',
          title: chapter['name'] as String, text: row['text'] as String,
          reference: '$number:$ayah', source: 'تنزيل • Tanzil',
          chapter: chapter, globalOffset: offset, ayah: ayah,
          additionalSearch: chapter['englishName'].toString(),
        ));
      }
      offset += verses.length;
    }
    if (offset != 6236) throw const FormatException('Incomplete Quran');
    for (final raw in adhkar) {
      final group = raw as Map<String, dynamic>;
      for (final rawRow in group['array'] as List<dynamic>) {
        final row = rawRow as Map<String, dynamic>;
        results.add(NoorContentEntry(
          kind: NoorContentKind.adhkar,
          id: 'adhkar:${group['id']}_${row['id']}',
          title: group['category'] as String, text: row['text'] as String,
          reference: '${group['id']}/${row['id']}',
          source: 'حصن المسلم • Hisn al-Muslim dataset',
          details: {'count': row['count'].toString()},
        ));
      }
    }
    for (final raw in hadith) {
      final row = raw as Map<String, dynamic>;
      results.add(NoorContentEntry(
        kind: NoorContentKind.hadith, id: 'hadith:${row['id']}',
        title: row['collection'] as String, text: row['text'] as String,
        reference: row['reference'] as String, source: row['book'] as String,
        additionalSearch: '${row['category']} ${row['narrator']} ${row['grade']}',
        details: {
          'narrator': row['narrator'] as String, 'grade': row['grade'] as String,
          'attribution': row['gradeAttribution'] as String, 'note': row['sourceNote'] as String,
        },
      ));
    }
    if (results.map((e) => e.id).toSet().length != results.length) {
      throw const FormatException('Duplicate content identifiers');
    }
    return NoorContentIndex._(List.unmodifiable(results));
  }

  List<NoorContentEntry> search(String query) {
    final address = RegExp(r'^(\d{1,3})\s*[:/]\s*(\d{1,3})$')
        .firstMatch(_digits(query).trim());
    if (address != null) {
      final chapter = int.parse(address.group(1)!);
      final ayah = int.parse(address.group(2)!);
      return entries.where((e) => e.id == 'quran:$chapter:$ayah').toList(growable: false);
    }
    final normalized = normalizeNoorSearch(query);
    if (normalized.replaceAll(' ', '').length < 2) return const [];
    final tokens = normalized.split(' ');
    return entries.where((e) => tokens.every(e.searchKey.contains)).toList(growable: false);
  }
}

class NoorSearchPage extends StatefulWidget {
  const NoorSearchPage({super.key, required this.prefs, required this.arabic, this.loadIndex});
  final Future<NoorContentIndex> Function()? loadIndex;
  final SharedPreferences prefs;
  final bool arabic;
  @override
  State<NoorSearchPage> createState() => _NoorSearchPageState();
}

class _NoorSearchPageState extends State<NoorSearchPage> {
  final controller = TextEditingController();
  NoorContentIndex? index;
  NoorContentKind? kind;
  List<NoorContentEntry> matches = const [];
  int limit = 40;
  bool loading = true, failed = false;

  String tr(String ar, String en) => widget.arabic ? ar : en;

  @override
  void initState() { super.initState(); load(); }
  @override
  void dispose() { controller.dispose(); super.dispose(); }

  Future<void> load() async {
    setState(() { loading = true; failed = false; });
    try {
      final value = await (widget.loadIndex ?? NoorContentIndex.load)();
      if (!mounted) return;
      setState(() {
        index = value;
        matches = value.search(controller.text);
        loading = false;
      });
    } catch (_) {
      if (mounted) setState(() { loading = false; failed = true; });
    }
  }

  void updateQuery(String query) => setState(() {
    matches = index?.search(query) ?? const [];
    limit = 40;
  });

  String label(NoorContentKind type) => switch (type) {
    NoorContentKind.quran => tr('المصحف', 'Quran'),
    NoorContentKind.adhkar => tr('الأذكار', 'Adhkar'),
    NoorContentKind.hadith => tr('الحديث', 'Hadith'),
  };

  IconData kindIcon(NoorContentKind type) => switch (type) {
    NoorContentKind.quran => Icons.menu_book_rounded,
    NoorContentKind.adhkar => Icons.auto_awesome_outlined,
    NoorContentKind.hadith => Icons.library_books_outlined,
  };

  Future<void> open(NoorContentEntry entry) async {
    FocusScope.of(context).unfocus();
    if (entry.kind == NoorContentKind.quran) {
      await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => QuranReader(
          prefs: widget.prefs, arabic: widget.arabic,
          chapter: entry.chapter!, globalOffset: entry.globalOffset,
          initialAyah: entry.ayah!,
        ),
      ));
      return;
    }
    await showModalBottomSheet<void>(
      context: context, isScrollControlled: true, showDragHandle: true,
      builder: (ctx) => SafeArea(child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(22, 6, 22, 28),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(entry.title, style: Theme.of(ctx).textTheme.titleLarge),
          const SizedBox(height: 16),
          SelectableText(entry.text, textDirection: TextDirection.rtl,
            textAlign: TextAlign.center, style: const TextStyle(fontSize: 23, height: 1.9)),
          const Divider(height: 28),
          Text('${entry.source} • ${entry.reference}'),
          if (entry.kind == NoorContentKind.hadith) ...[
            Text(tr('الراوي: ', 'Narrator: ') + entry.details['narrator']!),
            Text(tr('الحكم: ', 'Grade: ') + entry.details['grade']!),
            Text(tr('جهة العزو: ', 'Attribution: ') + entry.details['attribution']!),
            Text(entry.details['note']!),
          ] else ...[
            Text(tr('التكرار في المصدر: ', 'Count in source: ') + entry.details['count']!),
            const SizedBox(height: 8),
            Text(tr('بيانات من مجموعة حصن المسلم؛ لم تُراجع درجة كل رواية مراجعة مستقلة.',
                 'Hisn al-Muslim dataset; individual narrations have not been independently graded.'),
              style: Theme.of(ctx).textTheme.bodySmall),
          ],
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: () async {
              final attribution = entry.kind == NoorContentKind.hadith
                ? '\n${entry.details['grade']} (${entry.details['attribution']})'
                : '\n' + tr('درجة الرواية لم تُراجع مستقلاً', 'Narration grade not independently reviewed');
              await Clipboard.setData(ClipboardData(
                text: '${entry.text}\n${entry.title}\n${entry.source} • ${entry.reference}$attribution',
              ));
              if (ctx.mounted) ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(
                content: Text(tr('تم النسخ مع المصدر', 'Copied with source')),
              ));
            },
            icon: const Icon(Icons.copy_outlined),
            label: Text(tr('نسخ مع المصدر', 'Copy with source')),
          ),
        ]),
      )),
    );
  }

  @override
  Widget build(BuildContext context) {
    final visible = matches.where((e) => kind == null || kind == e.kind).toList();
    final count = index?.entries.length ?? 0;
    final ready = normalizeNoorSearch(controller.text).replaceAll(' ', '').length >= 2;
    final shown = visible.take(limit).toList();
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text(tr('البحث في سكينة', 'Search Sakina'))),
      body: SafeArea(child: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 4),
          child: TextField(
            controller: controller, onChanged: updateQuery,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: controller.text.isEmpty ? null : IconButton(
                tooltip: tr('مسح البحث', 'Clear search'),
                onPressed: () { controller.clear(); updateQuery(''); },
                icon: const Icon(Icons.close_rounded),
              ),
              hintText: tr('ابحث عن كلمة أو آية (2:255)', 'Search words or verse (2:255)'),
            ),
          ),
        ),
        if (loading) const Expanded(child: Center(child: CircularProgressIndicator()))
        else if (failed) Expanded(child: Center(child: Column(
          mainAxisSize: MainAxisSize.min, children: [
            Text(tr('تعذر تحميل فهرس المحتوى', 'Could not load the content index')),
            FilledButton(onPressed: load, child: Text(tr('إعادة المحاولة', 'Retry'))),
          ],
        )))
        else ...[
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
            child: Row(children: [
              ChoiceChip(
                label: Text(tr('الكل', 'All') + (ready ? ' (${matches.length})' : '')),
                selected: kind == null,
                onSelected: (_) => setState(() { kind = null; limit = 40; }),
              ),
              for (final type in NoorContentKind.values) ...[
                const SizedBox(width: 8),
                ChoiceChip(
                  label: Text(label(type) + (ready ? ' (${matches.where((e) => e.kind == type).length})' : '')),
                  selected: kind == type,
                  onSelected: (_) => setState(() { kind = type; limit = 40; }),
                ),
              ],
            ]),
          ),
          if (!ready)
            Expanded(child: Center(child: Padding(
              padding: const EdgeInsets.all(28),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.search_rounded, size: 54, color: colors.primary),
                const SizedBox(height: 15),
                Text(tr('اكتشف محتوى سكينة', 'Discover Sakina'), style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 8),
                Text(tr('ابحث دون إنترنت في $count نصًا. اكتب حرفين على الأقل، أو أدخل رقم السورة والآية مثل 2:255.',
                  'Search $count texts offline. Enter at least two characters, or a surah and verse like 2:255.'),
                  textAlign: TextAlign.center),
                const SizedBox(height: 12),
                Text(tr('يتجاوز البحث التشكيل وبعض اختلافات الألف، ويعرض النص الأصلي.',
                    'Search ignores diacritics and some alif variations, while displaying the original text.'),
                  textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodySmall),
              ]),
            )))
          else if (visible.isEmpty)
            Expanded(child: Center(child: Text(tr('لا توجد نتائج مطابقة', 'No matching results'))))
          else ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 2, 20, 5),
              child: Align(alignment: AlignmentDirectional.centerStart,
                child: Text(tr('النتائج: ', 'Results: ') + '${visible.length}')),
            ),
            Expanded(child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
              itemCount: shown.length + (shown.length < visible.length ? 1 : 0),
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (ctx, i) {
                if (i == shown.length) return OutlinedButton(
                  onPressed: () => setState(() => limit += 40),
                  child: Text(tr('عرض المزيد', 'Show more')),
                );
                final entry = shown[i];
                return Card(child: InkWell(
                  borderRadius: BorderRadius.circular(24), onTap: () => open(entry),
                  child: Padding(padding: const EdgeInsets.all(16),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Row(children: [
                        Icon(kindIcon(entry.kind), color: colors.primary, size: 18),
                        const SizedBox(width: 7),
                        Expanded(child: Text('${label(entry.kind)} • ${entry.title}',
                          style: Theme.of(ctx).textTheme.labelLarge?.copyWith(color: colors.primary))),
                        const Icon(Icons.chevron_right_rounded, size: 18),
                      ]),
                      const SizedBox(height: 8),
                      Text(entry.text, textDirection: TextDirection.rtl, textAlign: TextAlign.start,
                        maxLines: 3, overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 19, height: 1.65)),
                      const SizedBox(height: 8),
                      Text('${entry.source} • ${entry.reference}', style: Theme.of(ctx).textTheme.bodySmall),
                    ]),
                  ),
                ));
              },
            )),
          ],
        ],
      ])),
    );
  }
}
