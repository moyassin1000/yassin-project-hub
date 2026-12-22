// Noor preview foundation: UI, prayer calculation and device compass.
import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:adhan/adhan.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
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
    if (loading) return;
    setState(() { loading = true; locationMessage = null; });
    try {
      if (!await Geolocator.isLocationServiceEnabled().timeout(const Duration(seconds: 5))) throw Exception(tr('فعّل خدمة الموقع GPS ثم اضغط تحديث.', 'Turn on device location services, then tap refresh.'));
      var permission = await Geolocator.checkPermission().timeout(const Duration(seconds: 5));
      if (permission == LocationPermission.denied) permission = await Geolocator.requestPermission().timeout(const Duration(seconds: 20));
      if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) throw Exception(tr('اسمح للتطبيق باستخدام الموقع من إعدادات الهاتف.', 'Allow location access in Android settings.'));
      Position? resolved = await Geolocator.getLastKnownPosition();
      if (resolved == null) {
        final lat = widget.prefs.getDouble('latitude'), lon = widget.prefs.getDouble('longitude');
        if (lat != null && lon != null) resolved = Position(latitude:lat,longitude:lon,timestamp:DateTime.now(),accuracy:1000,altitude:0,altitudeAccuracy:0,heading:0,headingAccuracy:0,speed:0,speedAccuracy:0);
      }
      try {
        resolved = await Geolocator.getCurrentPosition(locationSettings: const LocationSettings(accuracy:LocationAccuracy.medium,timeLimit:Duration(seconds:12))).timeout(const Duration(seconds:15));
      } on TimeoutException {
        if (resolved == null) rethrow;
        locationMessage = tr('تعذّر تحديث GPS؛ نعرض المواقيت حسب آخر موقع محفوظ.', 'GPS timed out; showing the last saved location.');
      }
      if (resolved == null) throw Exception(tr('لم يصل الهاتف إلى موقعك بعد. افتح GPS وحاول مجدداً.', 'No location fix yet. Enable GPS and retry.'));
      position = resolved;
      final params = CalculationMethod.egyptian.getParameters();
      params.madhab = Madhhab.shafi;
      final pt = PrayerTimes(Coordinates(resolved.latitude,resolved.longitude),DateComponents.from(DateTime.now()),params);
      times = {Prayer.fajr:pt.fajr,Prayer.sunrise:pt.sunrise,Prayer.dhuhr:pt.dhuhr,Prayer.asr:pt.asr,Prayer.maghrib:pt.maghrib,Prayer.isha:pt.isha};
      await widget.prefs.setDouble('latitude',resolved.latitude);
      await widget.prefs.setDouble('longitude',resolved.longitude);
    } catch(e) { locationMessage=e.toString().replaceFirst('Exception: ',''); }
    finally { if(mounted) setState(()=>loading=false); }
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
  const QuranPage({super.key,required this.prefs,required this.arabic});
  final SharedPreferences prefs; final bool arabic;
  @override State<QuranPage> createState()=>_QuranPageState();
}
class _QuranPageState extends State<QuranPage>{
  List<dynamic> surahs=[],verses=[]; bool loading=true; String? error; int? selected;
  final search=TextEditingController();
  String tr(String a,String e)=>widget.arabic?a:e;
  @override void initState(){super.initState();_index();}
  @override void dispose(){search.dispose();super.dispose();}
  Future<void> _index() async{
    setState(() {loading=true;error=null;});
    try{
      final r=await http.get(Uri.parse('https://api.alquran.cloud/v1/surah')).timeout(const Duration(seconds:18));
      if(r.statusCode!=200)throw Exception('HTTP '+r.statusCode.toString());
      final j=jsonDecode(r.body) as Map<String,dynamic>;
      if(j['code']!=200||j['data'] is! List)throw Exception('Invalid Quran index');
      surahs=j['data'] as List<dynamic>;
    }catch(_){error=tr('تعذر تحميل فهرس المصحف. تحقق من الإنترنت.','Could not load Quran index. Check your internet.');}
    finally{if(mounted)setState(()=>loading=false);}
  }
  Future<void> _surah(int n) async{
    setState(() {loading=true;error=null;});
    try{
      final key='quran_surah_cache_'+n.toString();final cached=widget.prefs.getString(key);Map<String,dynamic> data;
      if(cached!=null){data=jsonDecode(cached) as Map<String,dynamic>;}
      else{
        final r=await http.get(Uri.parse('https://api.alquran.cloud/v1/surah/'+n.toString()+'/quran-uthmani')).timeout(const Duration(seconds:25));
        if(r.statusCode!=200)throw Exception('HTTP '+r.statusCode.toString());
        final j=jsonDecode(r.body) as Map<String,dynamic>;
        if(j['code']!=200||j['data'] is! Map)throw Exception('Invalid surah');
        data=Map<String,dynamic>.from(j['data'] as Map);
        await widget.prefs.setString(key,jsonEncode(data));
      }
      if(!mounted)return;
      setState(() {selected=n;verses=data['ayahs'] as List<dynamic>? ?? [];});
      await widget.prefs.setInt('quran_surah',n);
    }catch(_){if(mounted)setState(()=>error=tr('تعذر تحميل السورة. تحقق من الاتصال وحاول مجدداً.','Could not load this surah. Check connection and retry.'));}
    finally{if(mounted)setState(()=>loading=false);}
  }
  @override Widget build(BuildContext context){
    final list=surahs.where((s){final q=search.text.trim().toLowerCase();return q.isEmpty||(s['name']?.toString().contains(q)??false)||(s['englishName']?.toString().toLowerCase().contains(q)??false)||(s['number']?.toString()==q);}).toList();
    return Column(children:[
      PageHeader(title:tr('المصحف الشريف','The Holy Quran'),subtitle:tr('القرآن الكريم كاملاً – النص العثماني','Complete Quran – Uthmani text')),
      if(selected==null)...[
        Padding(padding:const EdgeInsets.symmetric(horizontal:18),child:TextField(controller:search,onChanged:(_)=>setState((){}),decoration:InputDecoration(prefixIcon:const Icon(Icons.search),hintText:tr('ابحث باسم السورة أو رقمها','Search surah name or number')))),
        Expanded(child:loading?const Center(child:CircularProgressIndicator()):error!=null?Center(child:Column(mainAxisSize:MainAxisSize.min,children:[Text(error!,textAlign:TextAlign.center),FilledButton(onPressed:_index,child:Text(tr('إعادة المحاولة','Retry')))])):ListView.builder(itemCount:list.length,itemBuilder:(c,i){final s=list[i];return ListTile(leading:CircleAvatar(child:Text(s['number'].toString())),title:Text(s['name']??''),subtitle:Text([s['englishName']??'',s['numberOfAyahs'].toString(),tr('آية','verses')].join(' • ')),onTap:()=>_surah(s['number'] as int));})),
      ]else...[
        Row(children:[IconButton(onPressed:()=>setState(() {selected=null;verses=[];}),icon:const Icon(Icons.arrow_back)),Expanded(child:Text(surahs.firstWhere((s)=>s['number']==selected,orElse:()=>{'name':'القرآن'})['name'].toString(),textAlign:TextAlign.center,style:Theme.of(context).textTheme.titleLarge)),IconButton(onPressed:()=>_surah(selected!),icon:const Icon(Icons.refresh))]),
        Expanded(child:loading?const Center(child:CircularProgressIndicator()):error!=null?Center(child:Text(error!)):ListView.builder(itemCount:verses.length,itemBuilder:(c,i){final v=verses[i] as Map<String,dynamic>;return Padding(padding:const EdgeInsets.all(18),child:Column(children:[Text(v['text']?.toString()??'',textDirection:TextDirection.rtl,textAlign:TextAlign.justify,style:const TextStyle(fontFamily:'serif',fontSize:25,height:2)),Row(children:[Text(v['numberInSurah'].toString(),style:const TextStyle(color:noorGreen)),const Spacer(),IconButton(onPressed:()async{await widget.prefs.setInt('quran_surah',selected!);await widget.prefs.setInt('quran_ayah',v['numberInSurah'] as int);if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(tr('تم حفظ موضع القراءة','Bookmark saved'))));},icon:const Icon(Icons.bookmark_add_outlined))]),const Divider()]));})),
      ],
      Padding(padding:const EdgeInsets.all(8),child:Text(tr('المصدر: AlQuran Cloud – نص عثماني. تُحفظ السورة التي تفتحها للقراءة دون اتصال لاحقاً.','Source: AlQuran Cloud – Uthmani text. Opened surahs are cached for offline reading.'),style:TextStyle(fontSize:10,color:Colors.grey.shade600),textAlign:TextAlign.center)),
    ]);
  }
}

class AdhkarItem{const AdhkarItem({required this.id,required this.category,required this.text,required this.count});final String id,category,text;final int count;}
class AdhkarPage extends StatefulWidget{
  const AdhkarPage({super.key,required this.prefs,required this.arabic});
  final SharedPreferences prefs;final bool arabic;
  @override State<AdhkarPage> createState()=>_AdhkarPageState();
}
class _AdhkarPageState extends State<AdhkarPage>{
  List<AdhkarItem> all=[];List<String> categories=[];String category='',query='';bool loading=true;String? error;
  String tr(String a,String e)=>widget.arabic?a:e;
  @override void initState(){super.initState();_load();}
  Future<void> _load() async{
    try{
      final raw=await rootBundle.loadString('assets/data/adhkar_ar.json');
      final decoded=jsonDecode(raw) as List<dynamic>;final items=<AdhkarItem>[];
      for(final group in decoded){if(group is! Map)continue;final cat=group['category']?.toString()??'أذكار';final entries=group['array'];if(entries is! List)continue;for(final row in entries){if(row is! Map)continue;items.add(AdhkarItem(id:group['id'].toString()+'_'+row['id'].toString(),category:cat,text:row['text']?.toString()??'',count:(row['count'] as num?)?.toInt()??1));}}
      if(!mounted)return;setState(() {all=items;categories=decoded.whereType<Map>().map((g)=>g['category'].toString()).toList();category='';loading=false;});
    }catch(e){if(mounted)setState(() {loading=false;error=e.toString();});}
  }
  @override Widget build(BuildContext context){
    final visible=all.where((e)=>(category.isEmpty||e.category==category)&&(query.trim().isEmpty||e.text.contains(query.trim())||e.category.contains(query.trim()))).toList();
    return Column(children:[
      PageHeader(title:tr('الأذكار والأدعية','Adhkar & Duas'),subtitle:tr('حصن المسلم – أبواب الأذكار اليومية','Hisn al-Muslim – daily remembrance')),
      Padding(padding:const EdgeInsets.symmetric(horizontal:16),child:TextField(onChanged:(v)=>setState(()=>query=v),decoration:InputDecoration(prefixIcon:const Icon(Icons.search),hintText:tr('ابحث في جميع الأذكار والأبواب','Search all adhkar and categories')))),
      if(!loading)SizedBox(height:58,child:ListView(scrollDirection:Axis.horizontal,padding:const EdgeInsets.all(8),children:[ChoiceChip(label:Text(tr('الكل','All')),selected:category.isEmpty,onSelected:(_)=>setState(()=>category='')),for(final c in categories)Padding(padding:const EdgeInsetsDirectional.only(end:6),child:ChoiceChip(label:Text(c),selected:category==c,onSelected:(_)=>setState(()=>category=c)))])),
      Expanded(child:loading?const Center(child:CircularProgressIndicator()):error!=null?Center(child:Text(tr('تعذر تحميل الأذكار','Could not load adhkar'))):visible.isEmpty?Center(child:Text(tr('لا توجد نتائج','No results'))):ListView.builder(padding:const EdgeInsets.all(14),itemCount:visible.length,itemBuilder:(c,i){
        final item=visible[i];final key='adhkar_count_'+item.id;final count=widget.prefs.getInt(key)??0;
        return Card(child:Padding(padding:const EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          Text(item.category,style:const TextStyle(color:noorGreen,fontWeight:FontWeight.w800)),const SizedBox(height:12),
          SelectableText(item.text,textDirection:TextDirection.rtl,textAlign:TextAlign.center,style:const TextStyle(fontFamily:'serif',fontSize:21,height:2)),
          Row(children:[Text(tr('التكرار','Repeat')+': '+item.count.toString()),const Spacer(),Text(count.toString()+'/'+item.count.toString(),style:const TextStyle(color:noorGreen,fontWeight:FontWeight.w900)),IconButton.filled(onPressed:()async{await widget.prefs.setInt(key,count+1);if(mounted)setState((){});},icon:const Icon(Icons.add)),IconButton(onPressed:()async{await widget.prefs.setInt(key,0);if(mounted)setState((){});},icon:const Icon(Icons.refresh))])
        ])));
      })),
      Padding(padding:const EdgeInsets.all(8),child:Text(tr('المصدر: حصن المسلم للشيخ سعيد بن علي القحطاني. يلزم مراجعة تخريج كل رواية منفردة؛ لا يعني المصدر وحده أن كل رواية صحيحة.','Source: Hisn al-Muslim by Saeed al-Qahtani. Individual narrations still require grading review.'),style:TextStyle(fontSize:10,color:Colors.grey.shade600),textAlign:TextAlign.center)),
    ]);
  }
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
              CustomPaint(size: const Size(250,250), painter: _CompassPainter()),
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
