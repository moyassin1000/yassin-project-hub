import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'core/theme/noor_theme.dart';
import 'features/home_adhan/domain/qibla.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  runApp(NoorApp(prefs: prefs));
}

class NoorApp extends StatefulWidget {
  const NoorApp({super.key, required this.prefs});
  final SharedPreferences prefs;
  @override
  State<NoorApp> createState() => _NoorAppState();
}

class _NoorAppState extends State<NoorApp> {
  int index = 0;
  bool get arabic => widget.prefs.getBool('arabic') ?? true;
  String get appearance => widget.prefs.getString('appearance') ?? 'system';
  String tr(String ar, String en) => arabic ? ar : en;

  Future<void> setPreference(String key, String value) async {
    await widget.prefs.setString(key, value);
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final labels = [tr('الرئيسية', 'Home'), tr('القرآن', 'Quran'), tr('الأذكار', 'Dhikr'), tr('الأحاديث', 'Hadith'), tr('الإعدادات', 'Settings')];
    final pages = <Widget>[
      PrayerPage(prefs: widget.prefs, arabic: arabic),
      ReadingPage(prefs: widget.prefs, arabic: arabic, quran: true),
      DhikrPage(prefs: widget.prefs, arabic: arabic),
      ReadingPage(prefs: widget.prefs, arabic: arabic, quran: false),
      ListView(padding: const EdgeInsets.all(20), children: [
        Text(tr('اللغة', 'Language'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        SwitchListTile(title: Text(tr('العربية', 'Arabic')), value: arabic, onChanged: (v) async {
          await widget.prefs.setBool('arabic', v);
          if (mounted) setState(() {});
        }),
        const SizedBox(height: 24),
        Text(tr('المظهر', 'Appearance'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        DropdownButtonFormField<String>(
          initialValue: appearance,
          items: [
            DropdownMenuItem(value: 'system', child: Text(tr('النظام', 'System'))),
            DropdownMenuItem(value: 'light', child: Text(tr('فاتح', 'Light'))),
            DropdownMenuItem(value: 'dark', child: Text(tr('داكن', 'Dark'))),
            DropdownMenuItem(value: 'paper', child: Text(tr('ورقي', 'Paper'))),
          ],
          onChanged: (v) { if (v != null) setPreference('appearance', v); },
        ),
        const SizedBox(height: 24),
        Text(tr('تُحفظ التفضيلات والسجلات على جهازك. لا يجمع التطبيق بيانات الموقع تلقائياً.', 'Preferences and records stay on your device. The app does not collect your location automatically.')),
      ]),
    ];
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Noor',
      locale: Locale(arabic ? 'ar' : 'en'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: noorTheme(Brightness.light, paper: appearance == 'paper'),
      darkTheme: noorTheme(Brightness.dark),
      themeMode: appearance == 'dark' ? ThemeMode.dark : appearance == 'system' ? ThemeMode.system : ThemeMode.light,
      home: Scaffold(
        appBar: AppBar(title: Text(tr('نور', 'Noor'))),
        body: SafeArea(child: IndexedStack(index: index, children: pages)),
        bottomNavigationBar: NavigationBar(
          selectedIndex: index,
          onDestinationSelected: (v) => setState(() => index = v),
          destinations: [
            NavigationDestination(icon: const Icon(Icons.home_outlined), label: labels[0]),
            NavigationDestination(icon: const Icon(Icons.menu_book_outlined), label: labels[1]),
            NavigationDestination(icon: const Icon(Icons.favorite_outline), label: labels[2]),
            NavigationDestination(icon: const Icon(Icons.library_books_outlined), label: labels[3]),
            NavigationDestination(icon: const Icon(Icons.settings_outlined), label: labels[4]),
          ],
        ),
      ),
    );
  }
}

class PrayerPage extends StatefulWidget {
  const PrayerPage({super.key, required this.prefs, required this.arabic});
  final SharedPreferences prefs;
  final bool arabic;
  @override
  State<PrayerPage> createState() => _PrayerPageState();
}
class _PrayerPageState extends State<PrayerPage> {
  final lat = TextEditingController();
  final lon = TextEditingController();
  double? bearing;
  String? error;
  String tr(String ar, String en) => widget.arabic ? ar : en;
  final ids = ['fajr', 'dhuhr', 'asr', 'maghrib', 'isha'];
  @override
  void dispose() { lat.dispose(); lon.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    final names = widget.arabic ? ['الفجر','الظهر','العصر','المغرب','العشاء'] : ['Fajr','Dhuhr','Asr','Maghrib','Isha'];
    return ListView(padding: const EdgeInsets.all(20), children: [
      Text(tr('السلام عليكم', 'Peace be upon you'), style: Theme.of(context).textTheme.headlineMedium),
      const SizedBox(height: 16),
      Card(color: Theme.of(context).colorScheme.primaryContainer, child: Padding(padding: const EdgeInsets.all(18), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(tr('مواقيت الصلاة', 'Prayer times'), style: Theme.of(context).textTheme.titleLarge),
        Text(tr('أدخل المواقيت من مصدر محلي موثوق؛ لا يتم حسابها تلقائياً بعد.', 'Enter prayer times from a trusted local source; automatic calculation is not yet available.')),
        for (int i=0;i<ids.length;i++) ListTile(
          title: Text(names[i]),
          trailing: Text(widget.prefs.getString('prayer_${ids[i]}') ?? '—'),
          onTap: () async {
            final selected = await showTimePicker(context: context, initialTime: TimeOfDay.now());
            if (selected != null) {
              final time = '${selected.hour.toString().padLeft(2, '0')}:${selected.minute.toString().padLeft(2, '0')}';
              await widget.prefs.setString('prayer_${ids[i]}', time);
              if (mounted) setState(() {});
            }
          },
        ),
      ]))),
      const SizedBox(height: 8),
      Text(tr('اتجاه القبلة', 'Qibla direction'), style: Theme.of(context).textTheme.titleLarge),
      Text(tr('أدخل إحداثياتك لحساب الاتجاه من الشمال الحقيقي.', 'Enter your coordinates for a bearing from true north.')),
      const SizedBox(height: 12),
      TextField(controller: lat, keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true), decoration: InputDecoration(labelText: tr('خط العرض', 'Latitude'))),
      const SizedBox(height: 10),
      TextField(controller: lon, keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true), decoration: InputDecoration(labelText: tr('خط الطول', 'Longitude'))),
      const SizedBox(height: 10),
      FilledButton(onPressed: () {
        final a = double.tryParse(lat.text.trim()); final b = double.tryParse(lon.text.trim());
        setState(() { try { if (a == null || b == null) throw const FormatException(); bearing = qiblaBearing(a,b); error = null; } catch (_) { bearing = null; error = tr('تحقق من الإحداثيات', 'Check coordinates'); } });
      }, child: Text(tr('حساب الاتجاه', 'Calculate bearing'))),
      if (error != null) Text(error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
      if (bearing != null) Card(child: Padding(padding: const EdgeInsets.all(24), child: Center(child: Text('${bearing!.toStringAsFixed(1)}°', style: Theme.of(context).textTheme.displayMedium)))),
    ]);
  }
}
class DhikrPage extends StatefulWidget {
  const DhikrPage({super.key, required this.prefs, required this.arabic});
  final SharedPreferences prefs;
  final bool arabic;
  @override
  State<DhikrPage> createState() => _DhikrPageState();
}
class _DhikrPageState extends State<DhikrPage> {
  int selected = 0;
  int get count => widget.prefs.getInt('dhikr_$selected') ?? 0;
  Future<void> change(int value) async {
    await widget.prefs.setInt('dhikr_$selected', value);
    if (mounted) setState(() {});
  }
  @override
  Widget build(BuildContext context) {
    final names = widget.arabic ? ['سبحان الله', 'الحمد لله', 'الله أكبر'] : ['Subhan Allah', 'Alhamdulillah', 'Allahu Akbar'];
    return ListView(padding: const EdgeInsets.all(20), children: [
      Text(widget.arabic ? 'المسبحة' : 'Dhikr counter', style: Theme.of(context).textTheme.headlineMedium),
      const SizedBox(height: 20),
      Wrap(spacing: 8, children: List.generate(names.length, (i) => ChoiceChip(label: Text(names[i]), selected: i == selected, onSelected: (_) => setState(() => selected = i)))),
      const SizedBox(height: 36),
      Center(child: Text('$count', style: Theme.of(context).textTheme.displayLarge)),
      const SizedBox(height: 24),
      FilledButton(onPressed: () => change(count+1), child: Padding(padding: const EdgeInsets.all(20), child: Text(names[selected]))),
      TextButton(onPressed: () => change(count > 0 ? count-1 : 0), child: Text(widget.arabic ? 'تراجع' : 'Undo')),
      TextButton(onPressed: () => change(0), child: Text(widget.arabic ? 'إعادة التعيين' : 'Reset')),
    ]);
  }
}
class ReadingPage extends StatefulWidget {
  const ReadingPage({super.key, required this.prefs, required this.arabic, required this.quran});
  final SharedPreferences prefs;
  final bool arabic, quran;
  @override
  State<ReadingPage> createState() => _ReadingPageState();
}
class _ReadingPageState extends State<ReadingPage> {
  late final TextEditingController note;
  String get key => widget.quran ? 'quran_progress' : 'hadith_notes';
  @override
  void initState() { super.initState(); note = TextEditingController(text: widget.prefs.getString(key) ?? ''); }
  @override
  void dispose() { note.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) {
    return ListView(padding: const EdgeInsets.all(20), children: [
      Text(widget.quran ? (widget.arabic ? 'ورد القرآن' : 'Quran journal') : (widget.arabic ? 'مذكرات الحديث' : 'Hadith journal'), style: Theme.of(context).textTheme.headlineMedium),
      const SizedBox(height: 16),
      Text(widget.arabic ? 'سجّل تقدم القراءة أو ملاحظاتك. لم تُضمّن مكتبة النصوص المعتمدة بعد.' : 'Record your reading progress or notes. A verified text library is not included yet.'),
      const SizedBox(height: 16),
      TextField(controller: note, maxLines: 6, decoration: InputDecoration(hintText: widget.arabic ? 'ملاحظاتك الخاصة' : 'Your private notes')),
      const SizedBox(height: 12),
      FilledButton(onPressed: () async {
        await widget.prefs.setString(key,note.text);
        if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(widget.arabic ? 'تم الحفظ' : 'Saved')));
      }, child: Text(widget.arabic ? 'حفظ' : 'Save')),
    ]);
  }
}
