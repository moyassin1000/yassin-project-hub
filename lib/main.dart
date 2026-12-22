// Noor preview foundation: UI, prayer calculation and device compass.
import 'dart:async';
import 'dart:math' as math;
import 'package:adhan/adhan.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_compass/flutter_compass.dart';
import 'package:geolocator/geolocator.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'core/theme/noor_theme.dart';
import 'features/home_adhan/domain/qibla.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('ar');
  await initializeDateFormatting('en');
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
  int tab = 0;
  bool get arabic => widget.prefs.getBool('arabic') ?? true;
  String get appearance => widget.prefs.getString('appearance') ?? 'system';
  String tr(String ar, String en) => arabic ? ar : en;

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      HomePage(prefs: widget.prefs, arabic: arabic, onOpen: (i) => setState(() => tab = i), onPreferencesChanged: () => setState(() {})),
      QuranPage(prefs: widget.prefs, arabic: arabic),
      AdhkarPage(prefs: widget.prefs, arabic: arabic),
      QiblaPage(arabic: arabic),
      HadithPage(arabic: arabic),
    ];
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Noor | نور',
      locale: Locale(arabic ? 'ar' : 'en'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: noorTheme(Brightness.light, paper: appearance == 'paper'),
      darkTheme: noorTheme(Brightness.dark),
      themeMode: appearance == 'dark' ? ThemeMode.dark : appearance == 'system' ? ThemeMode.system : ThemeMode.light,
      home: Directionality(
        textDirection: arabic ? TextDirection.rtl : TextDirection.ltr,
        child: Scaffold(
          body: SafeArea(child: IndexedStack(index: tab, children: pages)),
          bottomNavigationBar: NavigationBar(
            selectedIndex: tab,
            onDestinationSelected: (i) => setState(() => tab = i),
            destinations: [
              NavigationDestination(icon: const Icon(Icons.grid_view_rounded), selectedIcon: const Icon(Icons.grid_view), label: tr('الرئيسية', 'Home')),
              NavigationDestination(icon: const Icon(Icons.menu_book_outlined), selectedIcon: const Icon(Icons.menu_book), label: tr('المصحف', 'Quran')),
              NavigationDestination(icon: const Icon(Icons.auto_awesome_outlined), selectedIcon: const Icon(Icons.auto_awesome), label: tr('الأذكار', 'Adhkar')),
              NavigationDestination(icon: const Icon(Icons.explore_outlined), selectedIcon: const Icon(Icons.explore), label: tr('القبلة', 'Qibla')),
              NavigationDestination(icon: const Icon(Icons.library_books_outlined), selectedIcon: const Icon(Icons.library_books), label: tr('الحديث', 'Hadith')),
            ],
          ),
        ),
      ),
    );
  }
}

class PageHeader extends StatelessWidget {
  const PageHeader({super.key, required this.title, required this.subtitle, this.trailing});
  final String title;
  final String subtitle;
  final Widget? trailing;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(22, 20, 22, 18),
    child: Row(children: [
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w900, color: noorEmerald)),
        const SizedBox(height: 5),
        Text(subtitle, style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Colors.grey.shade600)),
      ])),
      if (trailing != null) trailing!,
    ]),
  );
}

class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.prefs, required this.arabic, required this.onOpen, required this.onPreferencesChanged});
  final SharedPreferences prefs;
  final bool arabic;
  final ValueChanged<int> onOpen;
  final VoidCallback onPreferencesChanged;
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  Position? position;
  Map<Prayer, DateTime>? times;
  String? locationMessage;
  bool loading = false;
  String tr(String ar, String en) => widget.arabic ? ar : en;

  Future<void> loadPrayerTimes() async {
    setState(() { loading = true; locationMessage = null; });
    try {
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
        throw Exception(tr('يلزم السماح بالموقع لحساب المواقيت بدقة.', 'Location permission is needed for accurate prayer times.'));
      }
      position = await Geolocator.getCurrentPosition(locationSettings: const LocationSettings(accuracy: LocationAccuracy.medium));
      final coordinates = Coordinates(position!.latitude, position!.longitude);
      final params = CalculationMethod.north_america.getParameters();
      params.madhab = Madhab.shafi;
      final now = DateTime.now();
      final prayerTimes = PrayerTimes(coordinates, DateComponents.from(now), params);
      times = {
        Prayer.fajr: prayerTimes.fajr,
        Prayer.sunrise: prayerTimes.sunrise,
        Prayer.dhuhr: prayerTimes.dhuhr,
        Prayer.asr: prayerTimes.asr,
        Prayer.maghrib: prayerTimes.maghrib,
        Prayer.isha: prayerTimes.isha,
      };
      await widget.prefs.setDouble('latitude', position!.latitude);
      await widget.prefs.setDouble('longitude', position!.longitude);
    } catch (e) {
      locationMessage = e.toString().replaceFirst('Exception: ', '');
    } finally {
      if (mounted) setState(() { loading = false; });
    }
  }

  String prayerName(Prayer p) {
    const ar = {Prayer.fajr:'الفجر', Prayer.sunrise:'الشروق', Prayer.dhuhr:'الظهر', Prayer.asr:'العصر', Prayer.maghrib:'المغرب', Prayer.isha:'العشاء'};
    const en = {Prayer.fajr:'Fajr', Prayer.sunrise:'Sunrise', Prayer.dhuhr:'Dhuhr', Prayer.asr:'Asr', Prayer.maghrib:'Maghrib', Prayer.isha:'Isha'};
    return (widget.arabic ? ar : en)[p]!;
  }

  @override
  void initState() { super.initState(); loadPrayerTimes(); }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final prayerEntries = times?.entries.toList() ?? [];
    final upcoming = prayerEntries.where((e) => e.value.isAfter(now)).toList();
    final next = upcoming.isEmpty ? null : upcoming.first;
    return RefreshIndicator(
      onRefresh: loadPrayerTimes,
      child: CustomScrollView(slivers: [
        SliverToBoxAdapter(child: PageHeader(
          title: tr('نور', 'Noor'),
          subtitle: DateFormat(widget.arabic ? 'EEEE، d MMMM yyyy' : 'EEEE, d MMMM yyyy', widget.arabic ? 'ar' : 'en').format(now),
          trailing: IconButton(onPressed: () => _showSettings(context), icon: const Icon(Icons.tune_rounded)),
        )),
        SliverToBoxAdapter(child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(30),
              gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF174A40), Color(0xFF0D302B), Color(0xFF235F50)]),
              boxShadow: [BoxShadow(color: noorEmerald.withValues(alpha: .20), blurRadius: 24, offset: const Offset(0, 12))],
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                const Icon(Icons.nights_stay_outlined, color: noorGold),
                const SizedBox(width: 8),
                Text(tr('رفيق يومك', 'Your daily companion'), style: const TextStyle(color: Colors.white70, fontWeight: FontWeight.w600)),
                const Spacer(),
                const Icon(Icons.auto_awesome, color: noorGold, size: 20),
              ]),
              const SizedBox(height: 24),
              Text(next == null ? tr('مواقيت الصلاة', 'Prayer times') : prayerName(next.key), style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w900)),
              const SizedBox(height: 6),
              Text(next == null ? tr('حدّث الموقع لعرض الصلاة القادمة', 'Refresh location to see the next prayer') : DateFormat.jm(widget.arabic ? 'ar' : 'en').format(next.value), style: const TextStyle(color: Colors.white70, fontSize: 16)),
              const SizedBox(height: 20),
              Row(children: [
                Expanded(child: Text(tr('مواقيت اليوم محسوبة حسب موقعك وطريقة أمريكا الشمالية', 'Today’s times use your location and North America calculation method'), style: const TextStyle(color: Colors.white60, fontSize: 11))),
                if (loading) const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: noorGold))
                else IconButton(onPressed: loadPrayerTimes, icon: const Icon(Icons.refresh, color: Colors.white)),
              ]),
            ]),
          ),
        )),
        if (locationMessage != null)
          SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.all(18), child: Text(locationMessage!, style: TextStyle(color: Theme.of(context).colorScheme.error)))),
        SliverToBoxAdapter(child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 26, 22, 12),
          child: Row(children: [
            Text(tr('مواقيت الصلاة', 'Prayer schedule'), style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900)),
            const Spacer(),
            Text(tr('اليوم', 'Today'), style: TextStyle(color: noorGreen, fontWeight: FontWeight.w700)),
          ]),
        )),
        SliverToBoxAdapter(child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: Card(child: Column(children: [
            for (final prayer in [Prayer.fajr, Prayer.sunrise, Prayer.dhuhr, Prayer.asr, Prayer.maghrib, Prayer.isha])
              ListTile(
                dense: true,
                leading: Icon(prayer == Prayer.sunrise ? Icons.wb_sunny_outlined : Icons.mosque_outlined, color: noorGreen),
                title: Text(prayerName(prayer), style: const TextStyle(fontWeight: FontWeight.w700)),
                trailing: Text(times == null ? '--:--' : DateFormat.jm(widget.arabic ? 'ar' : 'en').format(times![prayer]!), style: const TextStyle(fontWeight: FontWeight.w800)),
              ),
          ])),
        )),
        SliverToBoxAdapter(child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 28, 22, 14),
          child: Text(tr('مساحتك الروحانية', 'Your spiritual space'), style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900)),
        )),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 30),
          sliver: SliverGrid.count(
            crossAxisCount: 2,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 1.45,
            children: [
              _Shortcut(icon: Icons.menu_book_rounded, title: tr('المصحف الشريف', 'Holy Quran'), subtitle: tr('تابع وردك اليومي', 'Continue your reading'), onTap: () => widget.onOpen(1)),
              _Shortcut(icon: Icons.auto_awesome, title: tr('الأذكار', 'Daily adhkar'), subtitle: tr('أذكارك وأدعيتك', 'Remembrance and duas'), onTap: () => widget.onOpen(2)),
              _Shortcut(icon: Icons.explore_rounded, title: tr('اتجاه القبلة', 'Qibla direction'), subtitle: tr('بوصلة الحساسات', 'Sensor compass'), onTap: () => widget.onOpen(3)),
              _Shortcut(icon: Icons.menu_book_outlined, title: tr('الأحاديث', 'Hadith library'), subtitle: tr('المصادر والتخريج', 'Sources and grading'), onTap: () => widget.onOpen(4)),
            ],
          ),
        ),
      ]),
    );
  }

  void _showSettings(BuildContext context) {
    showModalBottomSheet(context: context, showDragHandle: true, builder: (context) => Padding(
      padding: const EdgeInsets.all(22),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(widget.arabic ? 'الإعدادات السريعة' : 'Quick settings', style: Theme.of(context).textTheme.titleLarge),
        SwitchListTile(
          title: Text(widget.arabic ? 'اللغة العربية' : 'Arabic language'),
          value: widget.prefs.getBool('arabic') ?? true,
          onChanged: (v) async { await widget.prefs.setBool('arabic', v); if (context.mounted) { widget.onPreferencesChanged(); Navigator.pop(context); } },
        ),
        ListTile(
          leading: const Icon(Icons.palette_outlined),
          title: Text(widget.arabic ? 'المظهر' : 'Appearance'),
          subtitle: Text(widget.prefs.getString('appearance') ?? 'system'),
          onTap: () async { final v = await showModalBottomSheet<String>(context: context, builder: (ctx) => Column(mainAxisSize: MainAxisSize.min, children: ['system','light','dark','paper'].map((e) => ListTile(title: Text(e), onTap: () => Navigator.pop(ctx,e))).toList())); if (v != null) await widget.prefs.setString('appearance',v); if (context.mounted) { Navigator.pop(context); widget.onPreferencesChanged(); } },
        ),
      ]),
    ));
  }
}

class _Shortcut extends StatelessWidget {
  const _Shortcut({required this.icon, required this.title, required this.subtitle, required this.onTap});
  final IconData icon; final String title; final String subtitle; final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Material(
    color: Theme.of(context).cardTheme.color,
    borderRadius: BorderRadius.circular(24),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(24),
      child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        Container(width: 42, height: 42, decoration: BoxDecoration(color: noorGold.withValues(alpha: .17), borderRadius: BorderRadius.circular(14)), child: Icon(icon, color: noorGreen)),
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.w900)),
          const SizedBox(height: 3),
          Text(subtitle, style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
        ]),
      ])),
    ),
  );
}

class QuranPage extends StatefulWidget {
  const QuranPage({super.key, required this.prefs, required this.arabic});
  final SharedPreferences prefs; final bool arabic;
  @override
  State<QuranPage> createState() => _QuranPageState();
}
class _QuranPageState extends State<QuranPage> {
  final controller = TextEditingController();
  @override
  void initState() { super.initState(); controller.text = widget.prefs.getString('quran_bookmark') ?? ''; }
  @override
  void dispose() { controller.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(20), children: [
    PageHeader(title: widget.arabic ? 'المصحف الشريف' : 'The Holy Quran', subtitle: widget.arabic ? 'رحلة تدبّر وطمأنينة' : 'A journey of reflection and peace'),
    Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(28), gradient: const LinearGradient(colors: [Color(0xFF174A40), Color(0xFF286D5B)])),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Icon(Icons.menu_book_rounded, color: noorGold, size: 34),
        const SizedBox(height: 14),
        Text(widget.arabic ? 'وَرَتِّلِ الْقُرْآنَ تَرْتِيلًا' : 'Recite the Quran with measured recitation', style: const TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        Text(widget.arabic ? 'احفظ موضع قراءتك للعودة إليه بسهولة.' : 'Save your reading position and return any time.', style: const TextStyle(color: Colors.white70)),
      ]),
    ),
    const SizedBox(height: 22),
    Text(widget.arabic ? 'موضع القراءة' : 'Reading position', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
    const SizedBox(height: 10),
    TextField(controller: controller, decoration: InputDecoration(hintText: widget.arabic ? 'مثال: سورة البقرة، الآية 25' : 'e.g. Al-Baqarah, verse 25', prefixIcon: const Icon(Icons.bookmark_outline))),
    const SizedBox(height: 10),
    FilledButton(onPressed: () async { await widget.prefs.setString('quran_bookmark',controller.text); if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(widget.arabic ? 'تم حفظ موضع القراءة' : 'Reading position saved'))); }, child: Text(widget.arabic ? 'حفظ الموضع' : 'Save position')),
    const SizedBox(height: 20),
    const _NoticeCard(arabic: 'لم تُدمج قاعدة نص المصحف بعد. لن نعرض نصاً قرآنياً غير موثّق. هذه الواجهة جاهزة لربط مصدر مصحف موثوق ومرخّص مع الفهرس والتفسير والصوت.', english: 'The verified Quran text dataset has not been integrated yet. No unverified Quran text is displayed. This screen is ready for a licensed source, surah index, tafsir and audio.'),
  ]);
}

class AdhkarItem {
  const AdhkarItem(this.category, this.ar, this.en, this.count, this.source);
  final String category, ar, en, source; final int count;
}
const adhkarItems = <AdhkarItem>[
  AdhkarItem('morning', 'أَصْبَحْنَا وَأَصْبَحَ الْمُلْكُ لِلَّهِ، وَالْحَمْدُ لِلَّهِ، لَا إِلَهَ إِلَّا اللَّهُ وَحْدَهُ لَا شَرِيكَ لَهُ', 'We have entered the morning and the dominion belongs to Allah. Praise is for Allah; none is worthy of worship but Allah alone.', 1, 'Sahih Muslim 2723'),
  AdhkarItem('morning', 'اللَّهُمَّ بِكَ أَصْبَحْنَا وَبِكَ أَمْسَيْنَا وَبِكَ نَحْيَا وَبِكَ نَمُوتُ وَإِلَيْكَ النُّشُورُ', 'O Allah, by You we enter the morning and evening, by You we live and die, and to You is the resurrection.', 1, 'Sunan Abi Dawud 5068'),
  AdhkarItem('evening', 'أَمْسَيْنَا وَأَمْسَى الْمُلْكُ لِلَّهِ، وَالْحَمْدُ لِلَّهِ، لَا إِلَهَ إِلَّا اللَّهُ وَحْدَهُ لَا شَرِيكَ لَهُ', 'We have entered the evening and the dominion belongs to Allah. Praise is for Allah; none is worthy of worship but Allah alone.', 1, 'Sahih Muslim 2723'),
  AdhkarItem('after_prayer', 'أَسْتَغْفِرُ اللَّهَ', 'I seek the forgiveness of Allah.', 3, 'Sahih Muslim 591'),
  AdhkarItem('after_prayer', 'اللَّهُمَّ أَنْتَ السَّلَامُ وَمِنْكَ السَّلَامُ تَبَارَكْتَ يَا ذَا الْجَلَالِ وَالْإِكْرَامِ', 'O Allah, You are Peace and from You is peace. Blessed are You, Owner of majesty and honour.', 1, 'Sahih Muslim 591'),
  AdhkarItem('sleep', 'بِاسْمِكَ اللَّهُمَّ أَمُوتُ وَأَحْيَا', 'In Your name, O Allah, I die and I live.', 1, 'Sahih al-Bukhari 6324'),
  AdhkarItem('wakeup', 'الْحَمْدُ لِلَّهِ الَّذِي أَحْيَانَا بَعْدَ مَا أَمَاتَنَا وَإِلَيْهِ النُّشُورُ', 'Praise is for Allah who gave us life after causing us to die, and to Him is the resurrection.', 1, 'Sahih al-Bukhari 6312'),
  AdhkarItem('tasbih', 'سُبْحَانَ اللَّهِ وَبِحَمْدِهِ', 'Glory and praise be to Allah.', 100, 'Sahih al-Bukhari 6405'),
];

class AdhkarPage extends StatefulWidget {
  const AdhkarPage({super.key, required this.prefs, required this.arabic});
  final SharedPreferences prefs; final bool arabic;
  @override
  State<AdhkarPage> createState() => _AdhkarPageState();
}
class _AdhkarPageState extends State<AdhkarPage> {
  String category = 'morning';
  String tr(String ar, String en) => widget.arabic ? ar : en;
  String categoryName(String c) => ({
    'morning':tr('الصباح','Morning'),'evening':tr('المساء','Evening'),'after_prayer':tr('بعد الصلاة','After prayer'),
    'sleep':tr('النوم','Before sleep'),'wakeup':tr('الاستيقاظ','On waking'),'tasbih':tr('التسبيح','Tasbih'),
  })[c]!;
  @override
  Widget build(BuildContext context) {
    final visible = adhkarItems.where((e) => e.category == category).toList();
    return ListView(padding: const EdgeInsets.fromLTRB(18, 10, 18, 28), children: [
      PageHeader(title: tr('الأذكار والأدعية','Adhkar & Duas'), subtitle: tr('طمأنينة القلب في كل وقت','Remembrance for every moment')),
      Wrap(spacing: 8, runSpacing: 8, children: ['morning','evening','after_prayer','sleep','wakeup','tasbih'].map((c) => ChoiceChip(label: Text(categoryName(c)), selected: category == c, onSelected: (_) => setState(() => category = c))).toList()),
      const SizedBox(height: 16),
      for (var i=0;i<visible.length;i++) _DhikrCard(item: visible[i], index: adhkarItems.indexOf(visible[i]), prefs: widget.prefs, arabic: widget.arabic),
      const _NoticeCard(arabic: 'هذه مجموعة بداية محدودة وليست جميع الأذكار. ستُستكمل المكتبة بعد إدخال مصدر موثّق مع مراجعة النصوص والتخريج.', english: 'This is an initial sample, not the complete adhkar collection. Expand it only from verified sources with reviewed wording and references.'),
    ]);
  }
}

class _DhikrCard extends StatefulWidget {
  const _DhikrCard({required this.item, required this.index, required this.prefs, required this.arabic});
  final AdhkarItem item; final int index; final SharedPreferences prefs; final bool arabic;
  @override
  State<_DhikrCard> createState() => _DhikrCardState();
}
class _DhikrCardState extends State<_DhikrCard> {
  int get count => widget.prefs.getInt('adhkar_count_' + widget.index.toString()) ?? 0;
  Future<void> increment() async { await widget.prefs.setInt('adhkar_count_' + widget.index.toString(), count + 1); if (mounted) setState(() {}); }
  @override
  Widget build(BuildContext context) => Card(
    child: Padding(padding: const EdgeInsets.all(18), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Align(alignment: AlignmentDirectional.centerStart, child: Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5), decoration: BoxDecoration(color: noorGold.withValues(alpha: .18), borderRadius: BorderRadius.circular(20)), child: Text(widget.item.source, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)))),
      const SizedBox(height: 14),
      Text(widget.item.ar, textAlign: TextAlign.center, style: const TextStyle(fontSize: 21, height: 2, fontWeight: FontWeight.w600)),
      if (!widget.arabic) ...[const SizedBox(height: 10), Text(widget.item.en, textAlign: TextAlign.center, style: TextStyle(color: Colors.grey.shade700, height: 1.5))],
      const SizedBox(height: 14),
      Row(children: [
        Text((widget.arabic ? 'التكرار: ' : 'Repeat: ') + widget.item.count.toString(), style: const TextStyle(fontWeight: FontWeight.w700)),
        const Spacer(),
        Text(count.toString() + '/' + widget.item.count.toString(), style: const TextStyle(fontWeight: FontWeight.w900, color: noorGreen)),
        const SizedBox(width: 8),
        IconButton.filled(onPressed: increment, icon: const Icon(Icons.add)),
        IconButton(onPressed: () async { await widget.prefs.setInt('adhkar_count_' + widget.index.toString(), 0); if (mounted) setState(() {}); }, icon: const Icon(Icons.refresh)),
      ]),
    ])),
  );
}

class QiblaPage extends StatefulWidget {
  const QiblaPage({super.key, required this.arabic});
  final bool arabic;
  @override
  State<QiblaPage> createState() => _QiblaPageState();
}
class _QiblaPageState extends State<QiblaPage> {
  double? bearing;
  String? message;
  bool loading = false;
  String tr(String ar, String en) => widget.arabic ? ar : en;
  @override
  void initState() { super.initState(); _loadBearing(); }
  Future<void> _loadBearing() async {
    setState(() { loading = true; message = null; });
    try {
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) throw Exception(tr('اسمح بالوصول للموقع لحساب القبلة.', 'Allow location access to calculate Qibla.'));
      final pos = await Geolocator.getCurrentPosition(locationSettings: const LocationSettings(accuracy: LocationAccuracy.medium));
      bearing = qiblaBearing(pos.latitude, pos.longitude);
    } catch (e) { message = e.toString().replaceFirst('Exception: ', ''); }
    finally { if (mounted) setState(() { loading = false; }); }
  }
  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(20), children: [
    PageHeader(title: tr('اتجاه القبلة','Qibla compass'), subtitle: tr('اتبع المؤشر للوصول إلى اتجاه الكعبة','Align the indicator with the Qibla')),
    Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(30), color: Theme.of(context).cardTheme.color),
      child: Column(children: [
        SizedBox(height: 280, child: StreamBuilder<CompassEvent?>(
          stream: FlutterCompass.events,
          builder: (context, snapshot) {
            final heading = snapshot.data?.heading;
            if (heading == null || bearing == null) return Center(child: Column(mainAxisSize: MainAxisSize.min, children: [const Icon(Icons.explore_outlined, size: 76, color: noorGold), const SizedBox(height: 12), Text(tr('بانتظار بيانات البوصلة','Waiting for compass sensor'))]));
            final relative = (bearing! - heading + 360) % 360;
            return Stack(alignment: Alignment.center, children: [
              Transform.rotate(angle: -heading * math.pi / 180, child: CustomPaint(size: const Size(250,250), painter: _CompassPainter())),
              Transform.rotate(angle: relative * math.pi / 180, child: const Icon(Icons.navigation_rounded, size: 92, color: noorGreen)),
              Positioned(bottom: 18, child: Text(tr('الشمال المغناطيسي','Magnetic north'), style: TextStyle(color: Colors.grey.shade600, fontSize: 11))),
            ]);
          },
        )),
        if (bearing != null) Text(tr('زاوية القبلة من الشمال الحقيقي: ','Qibla bearing from true north: ') + bearing!.toStringAsFixed(1) + '°', style: const TextStyle(fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        Text(tr('تعتمد قراءة الاتجاه على حساس البوصلة المغناطيسي. الجيروسكوب يساعد على تتبع الحركة لكنه لا يحدد الشمال بمفرده. ابتعد عن المعادن ومصادر التداخل.', 'Heading uses the magnetic compass sensor. The gyroscope can stabilize motion but cannot determine north by itself. Move away from metal and magnetic interference.'), textAlign: TextAlign.center, style: TextStyle(color: Colors.grey.shade600, fontSize: 12, height: 1.5)),
        const SizedBox(height: 14),
        OutlinedButton.icon(onPressed: _loadBearing, icon: const Icon(Icons.my_location), label: Text(tr('تحديث الموقع','Refresh location'))),
        if (loading) const Padding(padding: EdgeInsets.all(8), child: CircularProgressIndicator()),
        if (message != null) Text(message!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
      ]),
    ),
  ]);
}

class _CompassPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width/2, size.height/2);
    final radius = math.min(size.width,size.height)/2 - 8;
    final p = Paint()..style = PaintingStyle.stroke..strokeWidth = 2..color = noorGold;
    canvas.drawCircle(center, radius, p);
    final tick = Paint()..color = noorGreen..strokeWidth = 2;
    for (var i=0;i<60;i++) {
      final a = i * math.pi / 30;
      final inner = radius - (i % 5 == 0 ? 14 : 7);
      canvas.drawLine(Offset(center.dx + inner*math.sin(a), center.dy - inner*math.cos(a)), Offset(center.dx + radius*math.sin(a), center.dy - radius*math.cos(a)), tick);
    }
    final tp = TextPainter(textDirection: TextDirection.ltr, text: const TextSpan(text: 'N', style: TextStyle(color: noorEmerald, fontSize: 16, fontWeight: FontWeight.w900)));
    tp.layout(); tp.paint(canvas, Offset(center.dx-tp.width/2, center.dy-radius+16));
  }
  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class HadithPage extends StatelessWidget {
  const HadithPage({super.key, required this.arabic});
  final bool arabic;
  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(20), children: [
    PageHeader(title: arabic ? 'مكتبة الحديث' : 'Hadith library', subtitle: arabic ? 'السنة النبوية بمصادرها وتخريجها' : 'Prophetic traditions with source references'),
    Container(padding: const EdgeInsets.all(22), decoration: BoxDecoration(color: noorEmerald, borderRadius: BorderRadius.circular(26)), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Icon(Icons.menu_book_rounded, color: noorGold, size: 34),
      const SizedBox(height: 14),
      Text(arabic ? 'مصادر موثوقة، ونقل أمين' : 'Trusted sources, careful attribution', style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w900)),
      const SizedBox(height: 8),
      Text(arabic ? 'سيُعرض كل حديث مع الكتاب والراوي ورقم الحديث ودرجة الصحة بعد التحقق من قاعدة البيانات.' : 'Each narration will include its collection, narrator, reference number and grading after dataset verification.', style: const TextStyle(color: Colors.white70, height: 1.5)),
    ])),
    const SizedBox(height: 18),
    const _NoticeCard(arabic: 'لم تُدمج قاعدة أحاديث كاملة بعد. لا تُصنّف جميع أحاديث السنن أو المسانيد على أنها صحيحة؛ يجب عرض درجة كل رواية ومصدرها على حدة.', english: 'A complete hadith dataset has not been integrated. Do not label every narration in Sunan or Musnad collections as authentic; show each grading and source individually.'),
  ]);
}

class _NoticeCard extends StatelessWidget {
  const _NoticeCard({required this.arabic, required this.english});
  final String arabic, english;
  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(top: 18),
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(color: noorGold.withValues(alpha: .13), borderRadius: BorderRadius.circular(18), border: Border.all(color: noorGold.withValues(alpha: .35))),
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Icon(Icons.info_outline, color: noorGreen),
      const SizedBox(width: 10),
      Expanded(child: Text(Directionality.of(context) == TextDirection.rtl ? arabic : english, style: const TextStyle(fontSize: 12, height: 1.6))),
    ]),
  );
}
