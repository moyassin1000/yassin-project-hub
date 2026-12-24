// Noor preview foundation: UI, prayer calculation and device compass.
import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:adhan/adhan.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_compass/flutter_compass.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:intl/date_symbol_data_local.dart';
import 'package:just_audio/just_audio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'core/theme/noor_theme.dart';
import 'features/home_adhan/domain/qibla.dart';
import 'features/home_adhan/data/noor_location.dart';
import 'features/home_adhan/data/adhan_scheduler.dart';
import 'features/home_adhan/domain/prayer_schedule.dart';
import 'features/home_adhan/presentation/location_panel.dart';
import 'features/quran/presentation/quran_page.dart';
import 'features/search/presentation/noor_search_page.dart';

const noorBuild = String.fromEnvironment('NOOR_BUILD', defaultValue: 'local');
const noorVersion = String.fromEnvironment('NOOR_VERSION', defaultValue: '0.3.2');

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
  late final NoorLocation location;
  String? _lastAdhanSyncKey;

  void _syncAdhan() {
    final coordinates = location.hasCoordinates
        ? location.latitude!.toStringAsFixed(4) + ',' + location.longitude!.toStringAsFixed(4)
        : 'no-location';
    final settings = [
      coordinates,
      widget.prefs.getString('calculation_method') ?? 'egyptian',
      (widget.prefs.getBool('hanafi') ?? false).toString(),
      (widget.prefs.getBool('adhan_enabled') ?? false).toString(),
      widget.prefs.getString('adhan_voice') ?? 'mishary',
      for (final prayer in ['fajr', 'dhuhr', 'asr', 'maghrib', 'isha'])
        (widget.prefs.getBool('adhan_prayer_' + prayer) ?? true).toString(),
    ];
    final key = settings.join('|');
    if (key == _lastAdhanSyncKey) return;
    _lastAdhanSyncKey = key;
    unawaited(AdhanScheduler.sync(prefs: widget.prefs, location: location));
  }

  @override void initState() {
    super.initState();
    location = NoorLocation(widget.prefs);
    location.addListener(_syncAdhan);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      await location.refresh(requestPermission: !location.manual);
      if (mounted) _syncAdhan();
    });
  }
  @override void dispose() {
    location.removeListener(_syncAdhan);
    location.dispose();
    super.dispose();
  }
  bool get arabic => widget.prefs.getBool('arabic') ?? true;
  String get appearance => widget.prefs.getString('appearance') ?? 'system';
  String tr(String ar, String en) => arabic ? ar : en;

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      HomePage(location: location, prefs: widget.prefs, arabic: arabic, onOpen: (i) => setState(() => tab = i), onPreferencesChanged: () => setState(() {})),
      QuranPage(prefs: widget.prefs, arabic: arabic),
      AdhkarPage(prefs: widget.prefs, arabic: arabic),
      QiblaPage(location: location, arabic: arabic, active: tab == 3),
      HadithPage(arabic: arabic, prefs: widget.prefs),
    ];
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Sakina | سكينة',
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
      home: SakinaSplashGate(child: Directionality(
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
      )),
    );
  }
}

class SakinaSplashGate extends StatefulWidget {
  const SakinaSplashGate({super.key, required this.child});
  final Widget child;
  @override State<SakinaSplashGate> createState() => _SakinaSplashGateState();
}

class _SakinaSplashGateState extends State<SakinaSplashGate> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _fade;
  late final Animation<double> _scale;
  Timer? _timer;
  bool _finished = false;
  @override void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 1350));
    _fade = CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic);
    _scale = Tween<double>(begin: .82, end: 1).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutBack));
    _controller.forward();
    _timer = Timer(const Duration(milliseconds: 2350), () { if (mounted) setState(() => _finished = true); });
  }
  @override void dispose() { _timer?.cancel(); _controller.dispose(); super.dispose(); }
  @override Widget build(BuildContext context) {
    if (_finished) return widget.child;
    const gold = Color(0xFFE8C987), ivory = Color(0xFFFFF8E9);
    return Scaffold(
      backgroundColor: const Color(0xFF0B2925),
      body: Stack(fit: StackFit.expand, children: [
        const DecoratedBox(decoration: BoxDecoration(gradient: RadialGradient(center: Alignment(.05,-.2),radius:1.2,colors:[Color(0xFF24594D),Color(0xFF123B34),Color(0xFF071F1C)]))),
        CustomPaint(painter: _SakinaPatternPainter()),
        Positioned(top:-90,right:-75,child:Container(width:260,height:260,decoration:BoxDecoration(shape:BoxShape.circle,border:Border.all(color:gold.withValues(alpha:.12)),gradient:RadialGradient(colors:[gold.withValues(alpha:.12),Colors.transparent])))),
        Positioned(bottom:-115,left:-80,child:Container(width:300,height:300,decoration:BoxDecoration(shape:BoxShape.circle,border:Border.all(color:ivory.withValues(alpha:.09)),gradient:RadialGradient(colors:[const Color(0xFF2C6959).withValues(alpha:.30),Colors.transparent])))),
        Center(child:FadeTransition(opacity:_fade,child:ScaleTransition(scale:_scale,child:Column(mainAxisSize:MainAxisSize.min,children:[
          Container(width:148,height:148,decoration:BoxDecoration(shape:BoxShape.circle,color:const Color(0xFF17483E).withValues(alpha:.92),border:Border.all(color:gold.withValues(alpha:.75),width:1.4),boxShadow:[BoxShadow(color:gold.withValues(alpha:.16),blurRadius:42,spreadRadius:5),BoxShadow(color:Colors.black.withValues(alpha:.25),blurRadius:28,offset:const Offset(0,15))]),child:Stack(alignment:Alignment.center,children:[Container(width:122,height:122,decoration:BoxDecoration(shape:BoxShape.circle,border:Border.all(color:ivory.withValues(alpha:.18)))),const Icon(Icons.nightlight_round,size:72,color:gold),const Positioned(top:28,right:34,child:Icon(Icons.auto_awesome,size:20,color:ivory))])),
          const SizedBox(height:30),
          const Text('SAKINA',style:TextStyle(color:ivory,fontSize:31,fontWeight:FontWeight.w800,letterSpacing:7)),
          const SizedBox(height:8),
          const Text('سَكِينَة',textDirection:TextDirection.rtl,style:TextStyle(color:gold,fontSize:25,fontWeight:FontWeight.w700)),
          const SizedBox(height:18),
          Text('YOUR DAILY SPIRITUAL COMPANION',textAlign:TextAlign.center,style:TextStyle(color:ivory.withValues(alpha:.76),fontSize:10,letterSpacing:2.1,fontWeight:FontWeight.w600)),
          const SizedBox(height:8),
          Text('السكينة تبدأ بذكر الله',textDirection:TextDirection.rtl,style:TextStyle(color:ivory.withValues(alpha:.68),fontSize:13)),
        ])))),
        Positioned(left:54,right:54,bottom:54,child:Column(children:[ClipRRect(borderRadius:BorderRadius.circular(20),child:LinearProgressIndicator(value:_fade.value,minHeight:2,backgroundColor:ivory.withValues(alpha:.12),valueColor:const AlwaysStoppedAnimation<Color>(gold))),const SizedBox(height:13),Text('A MOMENT OF PEACE',style:TextStyle(color:ivory.withValues(alpha:.45),fontSize:9,letterSpacing:2.2))])),
      ]),
    );
  }
}

class _SakinaPatternPainter extends CustomPainter {
  @override void paint(Canvas canvas, Size size) {
    final paint = Paint()..color=const Color(0x18E8C987)..style=PaintingStyle.stroke..strokeWidth=1;
    for(double x=16;x<size.width;x+=54){for(double y=16;y<size.height;y+=54){canvas.drawCircle(Offset(x,y),8,paint);final p=Path()..moveTo(x,y-13)..lineTo(x+13,y)..lineTo(x,y+13)..lineTo(x-13,y)..close();canvas.drawPath(p,paint);}}
  }
  @override bool shouldRepaint(covariant _SakinaPatternPainter oldDelegate)=>false;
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
        Text(title, style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w900, color: Theme.of(context).colorScheme.onSurface)),
        const SizedBox(height: 5),
        Text(subtitle, style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
      ])),
      if (trailing != null) trailing!,
    ]),
  );
}

class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.location, required this.prefs, required this.arabic, required this.onOpen, required this.onPreferencesChanged});
  final NoorLocation location;
  final SharedPreferences prefs;
  final bool arabic;
  final ValueChanged<int> onOpen;
  final VoidCallback onPreferencesChanged;
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  Timer? clock;
  String? _prayerCacheKey;
  Map<Prayer, DateTime>? _todayPrayerTimes;
  Map<Prayer, DateTime>? _tomorrowPrayerTimes;

  void _refreshPrayerCache(DateTime now) {
    final loc = widget.location;
    if (!loc.hasCoordinates) {
      _prayerCacheKey = null;
      _todayPrayerTimes = null;
      _tomorrowPrayerTimes = null;
      return;
    }
    final day = DateTime(now.year, now.month, now.day);
    final key = [
      day.year, day.month, day.day,
      loc.latitude, loc.longitude, method, hanafi,
    ].join('|');
    if (key == _prayerCacheKey) return;
    try {
      _todayPrayerTimes = prayerSchedule(
        loc.latitude!, loc.longitude!, day, method, hanafi,
      );
      _tomorrowPrayerTimes = prayerSchedule(
        loc.latitude!, loc.longitude!, day.add(const Duration(days: 1)),
        method, hanafi,
      );
      _prayerCacheKey = key;
    } catch (_) {
      _todayPrayerTimes = null;
      _tomorrowPrayerTimes = null;
      _prayerCacheKey = key;
    }
  }
  String tr(String ar, String en) => widget.arabic ? ar : en;
  String get method => widget.prefs.getString('calculation_method') ?? 'egyptian';
  bool get hanafi => widget.prefs.getBool('hanafi') ?? false;
  String methodName(String m) => switch(m) {
    'mwl' => tr('رابطة العالم الإسلامي','Muslim World League'),
    'karachi' => tr('جامعة كراتشي','Karachi'),
    'northAmerica' => tr('أمريكا الشمالية','North America'),
    'makkah' => tr('أم القرى','Umm al-Qura'),
    _ => tr('الهيئة المصرية العامة للمساحة','Egyptian Survey Authority'),
  };
  Future<void> loadPrayerTimes() => widget.location.refresh();
  String remaining(Duration d) { final seconds=math.max(0,d.inSeconds); String two(int n)=>n.toString().padLeft(2,'0'); return [two(seconds~/3600),two(seconds~/60%60),two(seconds%60)].join(':'); }
  void locationChanged(){if(mounted)setState((){});}
  String prayerName(Prayer p) {
    const ar = {Prayer.fajr:'الفجر', Prayer.sunrise:'الشروق', Prayer.dhuhr:'الظهر', Prayer.asr:'العصر', Prayer.maghrib:'المغرب', Prayer.isha:'العشاء'};
    const en = {Prayer.fajr:'Fajr', Prayer.sunrise:'Sunrise', Prayer.dhuhr:'Dhuhr', Prayer.asr:'Asr', Prayer.maghrib:'Maghrib', Prayer.isha:'Isha'};
    return (widget.arabic ? ar : en)[p]!;
  }

  @override
  void initState() { super.initState(); widget.location.addListener(locationChanged); clock=Timer.periodic(const Duration(seconds:1), (_) {if(mounted)setState((){});}); }
  @override void dispose(){clock?.cancel();widget.location.removeListener(locationChanged);super.dispose();}

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final loc=widget.location;
    final loading=loc.loading;
    final locationMessage=locationIssue(loc,widget.arabic);
    final day=DateTime(now.year,now.month,now.day);
    _refreshPrayerCache(now);
    final times = _todayPrayerTimes;
    final next = times == null || _tomorrowPrayerTimes == null
        ? null
        : nextPrayer(times, _tomorrowPrayerTimes!, now);
    final dayKey=DateFormat('yyyy-MM-dd').format(day);
    final prayed=widget.prefs.getStringList('prayed_$dayKey')??[];
    return RefreshIndicator(
      onRefresh: loadPrayerTimes,
      child: CustomScrollView(slivers: [
        SliverToBoxAdapter(child: PageHeader(
          title: tr('سكينة', 'Sakina'),
          subtitle: DateFormat(widget.arabic ? 'EEEE، d MMMM yyyy' : 'EEEE, d MMMM yyyy', widget.arabic ? 'ar' : 'en').format(now) + '\n' + tr('رفيقك اليومي للسكينة والعبادة', 'Your daily spiritual companion'),
          trailing: IconButton(onPressed: () => _showSettings(context), icon: const Icon(Icons.tune_rounded)),
        )),
        SliverToBoxAdapter(child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 14),
          child: Card(child: ListTile(
            leading: Icon(Icons.search_rounded, color: Theme.of(context).colorScheme.primary),
            title: Text(tr('البحث في سكينة', 'Search Sakina'), style: const TextStyle(fontWeight: FontWeight.w800)),
            subtitle: Text(tr('الآيات والأذكار والأحاديث • بدون إنترنت', 'Verses, adhkar and hadith • offline')),
            trailing: const Icon(Icons.arrow_forward),
            onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => NoorSearchPage(prefs: widget.prefs, arabic: widget.arabic),
            )),
          )),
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
                Expanded(child:Text(locationLabel(loc,widget.arabic),style:const TextStyle(color:Colors.white70,fontWeight:FontWeight.w600))),
                TextButton(onPressed:()=>chooseLocation(context,loc,widget.arabic),style:TextButton.styleFrom(foregroundColor:noorGold),child:Text(tr('تغيير','Change'))),
              ]),
              const SizedBox(height: 24),
              Text(next == null ? tr('مواقيت الصلاة', 'Prayer times') : prayerName(next.key), style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w900)),
              const SizedBox(height: 6),
              Text(next == null ? tr('حدد موقعك أو اختر مدينة', 'Choose your location or city') : DateFormat.jm(widget.arabic ? 'ar' : 'en').format(next.value), style: const TextStyle(color: Colors.white70, fontSize: 16)),
              if(next!=null)Padding(padding:const EdgeInsets.only(top:10),child:Text(tr('متبقي ','Remaining ')+remaining(next.value.difference(now)),style:const TextStyle(color:noorGold,fontSize:19,fontWeight:FontWeight.w700))),
              if(!loc.hasCoordinates&&!loading)FilledButton.icon(onPressed:()=>chooseLocation(context,loc,widget.arabic),style:FilledButton.styleFrom(backgroundColor:noorGold,foregroundColor:noorEmerald),icon:const Icon(Icons.my_location),label:Text(tr('تحديد الموقع','Set location'))),
              const SizedBox(height: 20),
              Row(children: [
                Expanded(child: Text(methodName(method),style:const TextStyle(color:Colors.white70,fontSize:12))),
                if (loading) const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: noorGold))
                else IconButton(onPressed: loadPrayerTimes, icon: const Icon(Icons.refresh, color: Colors.white)),
              ]),
            ]),
          ),
        )),
        if (locationMessage != null)
          SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.all(18), child: Text(locationMessage, style: TextStyle(color: Theme.of(context).colorScheme.error)))),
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
                trailing: Text(times == null ? '--:--' : DateFormat.jm(widget.arabic ? 'ar' : 'en').format(times[prayer]!), style: const TextStyle(fontWeight: FontWeight.w800)),
              ),
          ])),
        )),
        SliverToBoxAdapter(child: Padding(padding:const EdgeInsets.fromLTRB(18,16,18,0),child:Card(child:Padding(padding:const EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Text(tr('متابعة الصلوات اليوم','Daily prayer tracker'),style:Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight:FontWeight.w800)),
          const SizedBox(height:10),LinearProgressIndicator(value:obligatoryPrayers.where((p)=>prayed.contains(p.name)).length/5),
          Wrap(spacing:6,children:[for(final p in obligatoryPrayers)FilterChip(label:Text(prayerName(p)),selected:prayed.contains(p.name),onSelected:(v)async{final set=(widget.prefs.getStringList('prayed_$dayKey')??[]).toSet();if(v){set.add(p.name);}else{set.remove(p.name);}await widget.prefs.setStringList('prayed_$dayKey',set.toList());if(mounted)setState((){});})])
        ]))))),
        SliverToBoxAdapter(child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 28, 22, 14),
          child: Text(tr('مساحتك الروحانية', 'Your spiritual space'), style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900)),
        )),
        SliverToBoxAdapter(child:Padding(padding:const EdgeInsets.symmetric(horizontal:18),child:Text(tr('المواقيت حسابية وفق المنطقة الزمنية للهاتف وقد تختلف عن مسجدك.','Calculated times follow the phone timezone; compare with your local mosque.'),style:Theme.of(context).textTheme.bodySmall))),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 30),
          sliver: SliverGrid.count(
            crossAxisCount: 2,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 1.2,
            children: [
              _Shortcut(icon: Icons.menu_book_rounded, title: tr('المصحف الشريف', 'Holy Quran'), subtitle: tr('تابع وردك اليومي', 'Continue your reading'), onTap: () => widget.onOpen(1)),
              _Shortcut(icon: Icons.auto_awesome, title: tr('الأذكار', 'Daily adhkar'), subtitle: tr('أذكارك وأدعيتك', 'Remembrance and duas'), onTap: () => widget.onOpen(2)),
              _Shortcut(icon: Icons.explore_rounded, title: tr('اتجاه القبلة', 'Qibla direction'), subtitle: tr('بوصلة الحساسات', 'Sensor compass'), onTap: () => widget.onOpen(3)),
              _Shortcut(icon: Icons.touch_app_outlined, title: tr('التسبيح', 'Tasbih'), subtitle: tr('عداد شخصي', 'Personal counter'), onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>TasbihPage(prefs:widget.prefs,arabic:widget.arabic)))),
            ],
          ),
        ),
      ]),
    );
  }

  void _showSettings(BuildContext context) {
    showModalBottomSheet(context: context, isScrollControlled:true, showDragHandle: true, builder: (context) => SafeArea(child:SingleChildScrollView(child:Padding(
      padding: const EdgeInsets.all(22),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(widget.arabic ? 'الإعدادات السريعة' : 'Quick settings', style: Theme.of(context).textTheme.titleLarge),
        ListTile(leading: const Icon(Icons.info_outline), title: Text(tr('إصدار التطبيق', 'App version')), subtitle: Text(noorVersion + ' • ' + tr('البناء ', 'Build ') + noorBuild)),
        SwitchListTile(
          title: Text(widget.arabic ? 'اللغة العربية' : 'Arabic language'),
          value: widget.prefs.getBool('arabic') ?? true,
          onChanged: (v) async { await widget.prefs.setBool('arabic', v); if (context.mounted) { widget.onPreferencesChanged(); Navigator.pop(context); } },
        ),
        ListTile(leading:const Icon(Icons.place),title:Text(tr('الموقع','Location')),subtitle:Text(locationLabel(widget.location,widget.arabic)),onTap:(){Navigator.pop(context);chooseLocation(this.context,widget.location,widget.arabic);}),
        ListTile(leading:const Icon(Icons.access_time),title:Text(tr('طريقة حساب الصلاة','Calculation method')),subtitle:Text(methodName(method)),onTap:()async{
          final value=await showModalBottomSheet<String>(context:context,builder:(ctx)=>SafeArea(child:ListView(shrinkWrap:true,children:[for(final m in ['egyptian','mwl','karachi','northAmerica','makkah'])ListTile(title:Text(methodName(m)),onTap:()=>Navigator.pop(ctx,m))])));
          if(value!=null){await widget.prefs.setString('calculation_method',value);if(mounted)setState((){});await AdhanScheduler.sync(prefs:widget.prefs,location:widget.location);}if(context.mounted)Navigator.pop(context);
        }),
        SwitchListTile(title:Text(tr('حساب العصر الحنفي','Hanafi Asr')),value:hanafi,onChanged:(v)async{await widget.prefs.setBool('hanafi',v);if(mounted)setState((){});await AdhanScheduler.sync(prefs:widget.prefs,location:widget.location);if(context.mounted)Navigator.pop(context);}),
        ListTile(
          leading: const Icon(Icons.notifications_active_outlined),
          title: Text(tr('إعدادات الأذان', 'Adhan settings')),
          subtitle: Text(tr('اختيار المؤذن والتنبيهات لكل صلاة', 'Choose a voice and prayer alerts')),
          onTap: () {
            Navigator.pop(context);
            Navigator.of(this.context).push(MaterialPageRoute<void>(
              builder: (_) => AdhanSettingsPage(prefs: widget.prefs, location: widget.location, arabic: widget.arabic),
            ));
          },
        ),
        ListTile(
          leading: const Icon(Icons.palette_outlined),
          title: Text(widget.arabic ? 'المظهر' : 'Appearance'),
          subtitle: Text(widget.prefs.getString('appearance') ?? 'system'),
          onTap: () async { final v = await showModalBottomSheet<String>(context: context, builder: (ctx) => Column(mainAxisSize: MainAxisSize.min, children: ['system','light','dark','paper'].map((e) => ListTile(title: Text(e), onTap: () => Navigator.pop(ctx,e))).toList())); if (v != null) await widget.prefs.setString('appearance',v); if (context.mounted) { Navigator.pop(context); widget.onPreferencesChanged(); } },
        ),
      ]),
    ))));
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
          Text(subtitle, style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurfaceVariant)),
        ]),
      ])),
    ),
  );
}

class AdhkarItem{const AdhkarItem({required this.id,required this.category,required this.text,required this.count});final String id,category,text;final int count;}
class AdhkarPage extends StatefulWidget{
  const AdhkarPage({super.key,required this.prefs,required this.arabic});
  final SharedPreferences prefs;final bool arabic;
  @override State<AdhkarPage> createState()=>_AdhkarPageState();
}
class _AdhkarPageState extends State<AdhkarPage>{
  List<AdhkarItem> all=[];List<String> categories=[];String category='',query='';bool loading=true,favoritesOnly=false;String? error;
  List<String> get favorites=>widget.prefs.getStringList('adhkar_favorites')??[];
  String normalize(String value)=>value.replaceAll(RegExp(r'[\u064B-\u065F\u0670\u06D6-\u06ED]'),'').replaceAll(RegExp('[أإآٱ]'),'ا').replaceAll('ى','ي').trim();
  String tr(String a,String e)=>widget.arabic?a:e;
  @override void initState(){super.initState();_load();}
  Future<void> _load() async{
    setState((){loading=true;error=null;});
    try{
      final raw=await rootBundle.loadString('assets/data/adhkar_ar.json');
      final decoded=jsonDecode(raw) as List<dynamic>;final items=<AdhkarItem>[];
      for(final group in decoded){if(group is! Map)continue;final cat=group['category']?.toString()??'أذكار';final entries=group['array'];if(entries is! List)continue;for(final row in entries){if(row is! Map)continue;items.add(AdhkarItem(id:group['id'].toString()+'_'+row['id'].toString(),category:cat,text:row['text']?.toString()??'',count:math.max(1,int.tryParse(row['count'].toString())??1)));}}
      if(!mounted)return;setState(() {all=items;categories=items.map((e)=>e.category).toSet().toList();category='';loading=false;});
    }catch(e){if(mounted)setState(() {loading=false;error=e.toString();});}
  }
  @override Widget build(BuildContext context){
    final q=normalize(query);final visible=all.where((e)=>(!favoritesOnly||favorites.contains(e.id))&&(category.isEmpty||e.category==category)&&(q.isEmpty||normalize(e.text).contains(q)||normalize(e.category).contains(q))).toList();
    return Column(children:[
      PageHeader(title:tr('الأذكار والأدعية','Adhkar & Duas'),subtitle:tr('حصن المسلم – أبواب الأذكار اليومية','Hisn al-Muslim – daily remembrance'),trailing:Row(mainAxisSize:MainAxisSize.min,children:[IconButton(tooltip:tr('السبحة','Tasbih'),onPressed:()=>Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>TasbihPage(prefs:widget.prefs,arabic:widget.arabic))),icon:const Icon(Icons.brightness_7_outlined)),IconButton(isSelected:favoritesOnly,onPressed:()=>setState(()=>favoritesOnly=!favoritesOnly),icon:const Icon(Icons.favorite_border),selectedIcon:const Icon(Icons.favorite))])),
      Padding(padding:const EdgeInsets.symmetric(horizontal:16),child:TextField(onChanged:(v)=>setState(()=>query=v),decoration:InputDecoration(prefixIcon:const Icon(Icons.search),hintText:tr('ابحث في جميع الأذكار والأبواب','Search all adhkar and categories')))),
      if(!loading)Padding(padding:const EdgeInsets.all(14),child:Row(children:[Expanded(child:OutlinedButton.icon(onPressed:()=>showModalBottomSheet<void>(context:context,showDragHandle:true,builder:(ctx)=>SafeArea(child:ListView(children:[ListTile(title:Text(tr('كل الأبواب','All categories')),onTap:(){setState(()=>category='');Navigator.pop(ctx);}),for(final c in categories)ListTile(title:Text(c),selected:category==c,onTap:(){setState(()=>category=c);Navigator.pop(ctx);})]))),icon:const Icon(Icons.category_outlined),label:Text(category.isEmpty?tr('كل الأبواب','All categories'):category,maxLines:1,overflow:TextOverflow.ellipsis))),const SizedBox(width:8),Text(visible.length.toString())])),
      Expanded(child:loading?const Center(child:CircularProgressIndicator()):error!=null?Center(child:Column(mainAxisSize:MainAxisSize.min,children:[Text(tr('تعذر تحميل الأذكار','Could not load adhkar')),FilledButton(onPressed:_load,child:Text(tr('إعادة المحاولة','Retry')))])):visible.isEmpty?Center(child:Text(tr('لا توجد نتائج','No results'))):ListView.builder(padding:const EdgeInsets.all(14),itemCount:visible.length,itemBuilder:(c,i){
        final item=visible[i];final key='adhkar_count_'+item.id;final count=(widget.prefs.getInt(key)??0).clamp(0,item.count).toInt();
        return Card(child:Padding(padding:const EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          Row(children:[Expanded(child:Text(item.category,style:TextStyle(color:Theme.of(context).colorScheme.primary,fontWeight:FontWeight.w800))),IconButton(icon:Icon(favorites.contains(item.id)?Icons.favorite:Icons.favorite_border),onPressed:()async{final set=favorites.toSet();if(!set.add(item.id))set.remove(item.id);await widget.prefs.setStringList('adhkar_favorites',set.toList());if(mounted)setState((){});})]),const SizedBox(height:12),
          SelectableText(item.text,textDirection:TextDirection.rtl,textAlign:TextAlign.center,style:const TextStyle(fontFamily:'serif',fontSize:21,height:2)),
          Row(children:[Expanded(child:Text(tr('التكرار','Repeat')+': '+item.count.toString())),Text(count.toString()+'/'+item.count.toString(),style:TextStyle(color:Theme.of(context).colorScheme.primary,fontWeight:FontWeight.w900)),IconButton.filled(onPressed:count>=item.count?null:()async{await widget.prefs.setInt(key,math.min((widget.prefs.getInt(key)??0)+1,item.count));HapticFeedback.selectionClick();if(mounted)setState((){});},icon:Icon(count>=item.count?Icons.check:Icons.add)),IconButton(onPressed:()async{await widget.prefs.setInt(key,0);if(mounted)setState((){});},icon:const Icon(Icons.refresh))])
        ])));
      })),
      Padding(padding:const EdgeInsets.all(8),child:Text(tr('المصدر: حصن المسلم للشيخ سعيد بن علي القحطاني. يلزم مراجعة تخريج كل رواية منفردة؛ لا يعني المصدر وحده أن كل رواية صحيحة.','Source: Hisn al-Muslim by Saeed al-Qahtani. Individual narrations still require grading review.'),style:TextStyle(fontSize:10,color:Theme.of(context).colorScheme.onSurfaceVariant),textAlign:TextAlign.center)),
    ]);
  }
}

class QiblaPage extends StatefulWidget {
  const QiblaPage({super.key,required this.location,required this.arabic,required this.active});
  final NoorLocation location; final bool arabic,active;
  @override State<QiblaPage> createState()=>_QiblaPageState();
}
class _QiblaPageState extends State<QiblaPage>{
  Stream<CompassEvent>? compass;
  String tr(String a,String e)=>widget.arabic?a:e;
  @override void initState(){super.initState();compass=FlutterCompass.events;}
  @override Widget build(BuildContext context)=>ListenableBuilder(listenable:widget.location,builder:(context,_){
    final loc=widget.location, colors=Theme.of(context).colorScheme;
    final bearing=loc.hasCoordinates?qiblaBearing(loc.latitude!,loc.longitude!):null;
    final issue=locationIssue(loc,widget.arabic);
    return ListView(padding:const EdgeInsets.all(20),children:[
      PageHeader(title:tr('اتجاه القبلة','Qibla compass'),subtitle:tr('حرّك الهاتف حتى يصبح السهم للأمام','Turn your phone until the arrow points forward')),
      Card(child:Padding(padding:const EdgeInsets.all(18),child:Column(children:[
        Row(children:[const Icon(Icons.location_on_outlined),const SizedBox(width:8),Expanded(child:Text(locationLabel(loc,widget.arabic))),TextButton(onPressed:()=>chooseLocation(context,loc,widget.arabic),child:Text(tr('تغيير','Change')))]),
        if(loc.loading)const LinearProgressIndicator(),
        if(bearing==null)Padding(padding:const EdgeInsets.all(24),child:Column(children:[const Icon(Icons.explore_outlined,size:72,color:noorGold),const SizedBox(height:12),Text(tr('اختر موقعاً لحساب القبلة','Set a location to calculate Qibla')),FilledButton(onPressed:()=>chooseLocation(context,loc,widget.arabic),child:Text(tr('تحديد الموقع','Set location')))]))
        else if(widget.active)StreamBuilder<CompassEvent>(stream:compass,builder:(context,snapshot){
          final reading=snapshot.data?.heading;
          final heading=reading??0.0;
          final valid=reading!=null&&heading.isFinite;
          final delta=valid?compassDelta(bearing,heading):0.0;
          final aligned=valid&&delta.abs()<5;
          return Column(children:[
            AspectRatio(aspectRatio:1,child:Stack(alignment:Alignment.center,children:[
              if(valid)Transform.rotate(angle:-heading*math.pi/180,child:SizedBox.expand(child:CustomPaint(painter:_CompassPainter(color:colors.primary))))
              else SizedBox.expand(child:CustomPaint(painter:_CompassPainter(color:colors.primary))),
              if(valid)Transform.rotate(angle:delta*math.pi/180,child:Icon(Icons.navigation_rounded,size:100,color:aligned?Colors.green:colors.primary))
              else const Icon(Icons.explore_outlined,color:noorGold,size:76),
            ])),
            Text(valid?(aligned?tr('أنت قريب من اتجاه القبلة','Near Qibla direction'):tr('اتبع السهم','Follow the arrow')):tr('لا توجد قراءة من حساس البوصلة','No compass reading available'),textAlign:TextAlign.center,style:Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight:FontWeight.w800)),
            if(valid)Text(tr('اتجاه الهاتف: ','Phone heading: ')+heading.toStringAsFixed(0)+'°',style:Theme.of(context).textTheme.bodySmall),
            if(snapshot.hasError||compass==null)Text(tr('جهازك قد لا يدعم حساس البوصلة. استخدم الزاوية أدناه.','Your device may not support a compass; use the bearing below.')),
          ]);
        }),
        if(bearing!=null)...[const SizedBox(height:10),Text(tr('زاوية القبلة من الشمال الحقيقي: ','Qibla bearing from true north: ')+bearing.toStringAsFixed(1)+'°',textAlign:TextAlign.center,style:const TextStyle(fontWeight:FontWeight.w800))],
        const SizedBox(height:12),
        Text(tr('ضع الهاتف أفقياً بعيداً عن المعادن. المؤشر تقريبي لأن البوصلة المغناطيسية قد تختلف عن الشمال الحقيقي.','Hold your phone flat and away from metal. Magnetic heading can differ from true north; the arrow is approximate.'),textAlign:TextAlign.center,style:Theme.of(context).textTheme.bodySmall),
        const SizedBox(height:12),OutlinedButton.icon(onPressed:loc.loading?null:()=>loc.refresh(),icon:const Icon(Icons.my_location),label:Text(tr('تحديث GPS','Refresh GPS'))),
        if(issue!=null)Text(issue,textAlign:TextAlign.center),
      ]))),
    ]);
  });
}
class _CompassPainter extends CustomPainter{
  const _CompassPainter({required this.color});
  final Color color;
  @override void paint(Canvas canvas,Size size){
    final center=Offset(size.width/2,size.height/2),radius=math.min(size.width,size.height)/2-16;
    final ring=Paint()..style=PaintingStyle.stroke..strokeWidth=2..color=noorGold;
    canvas.drawCircle(center,radius,ring);
    final tick=Paint()..color=color..strokeWidth=2;
    for(var i=0;i<60;i++){
      final a=i*math.pi/30,inner=radius-(i%5==0?13:6);
      canvas.drawLine(Offset(center.dx+inner*math.sin(a),center.dy-inner*math.cos(a)),Offset(center.dx+radius*math.sin(a),center.dy-radius*math.cos(a)),tick);
    }
    final labelRadius=radius-28;
    for(final entry in [('N',0.0),('E',math.pi/2),('S',math.pi),('W',math.pi*1.5)]){
      final tp=TextPainter(textDirection:TextDirection.ltr,text:TextSpan(text:entry.$1,style:TextStyle(color:color,fontSize:16,fontWeight:FontWeight.bold)))..layout();
      tp.paint(canvas,Offset(center.dx+labelRadius*math.sin(entry.$2)-tp.width/2,center.dy-labelRadius*math.cos(entry.$2)-tp.height/2));
    }
  }
  @override bool shouldRepaint(covariant _CompassPainter oldDelegate)=>oldDelegate.color!=color;
}

class TasbihPage extends StatefulWidget {
  const TasbihPage({super.key, required this.prefs, required this.arabic});
  final SharedPreferences prefs;
  final bool arabic;
  @override State<TasbihPage> createState() => _TasbihPageState();
}
class _TasbihPageState extends State<TasbihPage> {
  int get count => widget.prefs.getInt('tasbih_count') ?? 0;
  int get total => widget.prefs.getInt('tasbih_total') ?? 0;
  int get target => widget.prefs.getInt('tasbih_target') ?? 33;
  String get selectedDhikr => widget.prefs.getString('tasbih_dhikr') ?? 'سبحان الله';
  static const dhikrOptions = ['سبحان الله', 'الحمد لله', 'الله أكبر', 'لا إله إلا الله', 'أستغفر الله', 'اللهم صل على محمد'];
  String tr(String ar, String en) => widget.arabic ? ar : en;
  Future<void> increment() async {
    await widget.prefs.setInt('tasbih_count', count + 1);
    await widget.prefs.setInt('tasbih_total', total + 1);
    HapticFeedback.selectionClick();
    if (mounted) setState(() {});
  }
  Future<void> reset() async {
    final confirmed = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: Text(tr('إعادة العداد إلى الصفر؟', 'Reset this session?')),
      content: Text(tr('سيتم تصفير عداد الجلسة الحالية مع الاحتفاظ بإجمالي التسبيحات.', 'The current session will reset; your lifetime total will be kept.')),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('إلغاء', 'Cancel'))),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tr('إعادة', 'Reset'))),
      ],
    ));
    if (confirmed == true) { await widget.prefs.setInt('tasbih_count', 0); if (mounted) setState(() {}); }
  }
  @override Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(tr('المسبحة الرقمية', 'Digital tasbih'))),
    body: SafeArea(child: ListView(padding: const EdgeInsets.all(24), children: [
      Wrap(alignment: WrapAlignment.center, spacing: 8, children: [
        for (final n in [33, 99, 100]) ChoiceChip(
          label: Text(n.toString()), selected: n == target,
          onSelected: (_) async { await widget.prefs.setInt('tasbih_target', n); if (mounted) setState(() {}); },
        ),
      ]),
      const SizedBox(height: 18),
      Card(child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        child: DropdownButtonFormField<String>(
          value: selectedDhikr,
          decoration: InputDecoration(labelText: tr('اختر الذكر', 'Choose dhikr')),
          items: [for (final phrase in dhikrOptions) DropdownMenuItem(value: phrase, child: Text(phrase, textDirection: TextDirection.rtl))],
          onChanged: (value) async {
            if (value == null) return;
            await widget.prefs.setString('tasbih_dhikr', value);
            if (mounted) setState(() {});
          },
        ),
      )),
      const SizedBox(height: 35),
      Center(child: SizedBox(width:210,height:210,child:Stack(alignment:Alignment.center,children:[
        SizedBox.expand(child:CircularProgressIndicator(value:math.min(count/target,1.0),strokeWidth:10)),
        Column(mainAxisSize:MainAxisSize.min,children:[
          Text(count.toString(),style:Theme.of(context).textTheme.displayLarge?.copyWith(fontWeight:FontWeight.bold)),
          Text('/ '+target.toString()),
        ]),
      ]))),
      const SizedBox(height:18),
      Center(child:Text(tr('إجمالي تسبيحاتك: ','Lifetime total: ')+total.toString(),style:Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight:FontWeight.w700))),
      const SizedBox(height:30),
      FilledButton.icon(onPressed:increment,icon:const Icon(Icons.add),label:Text(tr('سبّح','Count'))),
      OutlinedButton.icon(onPressed:reset,icon:const Icon(Icons.refresh),label:Text(tr('تصفير الجلسة الحالية','Reset current session'))),
    ])),
  );
}

class AdhanSettingsPage extends StatefulWidget {
  const AdhanSettingsPage({super.key, required this.prefs, required this.location, required this.arabic});
  final SharedPreferences prefs;
  final NoorLocation location;
  final bool arabic;
  @override State<AdhanSettingsPage> createState() => _AdhanSettingsPageState();
}
class _AdhanSettingsPageState extends State<AdhanSettingsPage> {
  late String selectedVoice;
  late bool enabled;
  final AudioPlayer previewPlayer = AudioPlayer();
  StreamSubscription<PlayerState>? previewSubscription;
  String? previewing;
  String tr(String ar, String en) => widget.arabic ? ar : en;
  @override void initState() {
    super.initState();
    selectedVoice = widget.prefs.getString('adhan_voice') ?? 'mishary';
    enabled = widget.prefs.getBool('adhan_enabled') ?? false;
    previewSubscription = previewPlayer.playerStateStream.listen((state) {
      if (state.processingState == ProcessingState.completed && mounted) setState(() => previewing = null);
    });
  }
  @override void dispose() { previewSubscription?.cancel(); previewPlayer.dispose(); super.dispose(); }
  Future<bool> applySettings({bool askPermissions = false}) async {
    final ok = await AdhanScheduler.sync(prefs: widget.prefs, location: widget.location, askPermissions: askPermissions);
    if (!mounted) return ok;
    if (!ok) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(tr(
      'لم يتم تفعيل الأذان. تحقق من الموقع وأذونات الإشعارات والمنبهات الدقيقة.',
      'Adhan could not be enabled. Check location, notification and exact-alarm permissions.',
    ))));
    return ok;
  }
  Future<void> setEnabled(bool value) async {
    await widget.prefs.setBool('adhan_enabled', value);
    if (mounted) setState(() => enabled = value);
    final ok = await applySettings(askPermissions: value);
    if (value && !ok) { await widget.prefs.setBool('adhan_enabled', false); if (mounted) setState(() => enabled = false); }
  }
  Future<void> chooseVoice(String value) async {
    await widget.prefs.setString('adhan_voice', value);
    if (mounted) setState(() => selectedVoice = value);
    await applySettings();
  }
  Future<void> previewVoice(AdhanVoice voice) async {
    if (previewing == voice.id) { await previewPlayer.stop(); if (mounted) setState(() => previewing = null); return; }
    try {
      await previewPlayer.stop();
      await previewPlayer.setUrl(voice.audioUrl);
      if (!mounted) return;
      setState(() => previewing = voice.id);
      unawaited(previewPlayer.play());
    } catch (_) {
      if (mounted) { setState(() => previewing = null); ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(tr('تعذر تشغيل المعاينة. تحقق من الإنترنت.','Preview unavailable. Check your internet connection.')))); }
    }
  }
  @override Widget build(BuildContext context) {
    const prayers = [Prayer.fajr,Prayer.dhuhr,Prayer.asr,Prayer.maghrib,Prayer.isha];
    return Scaffold(
      appBar: AppBar(title:Text(tr('إعدادات الأذان','Adhan settings'))),
      body: SafeArea(child:ListView(padding:const EdgeInsets.fromLTRB(16,8,16,28),children:[
        Card(child:SwitchListTile(
          secondary:const Icon(Icons.notifications_active_outlined),
          title:Text(tr('تفعيل الأذان التلقائي','Automatic adhan')),
          subtitle:Text(tr('تشغيل الصوت عند دخول وقت كل صلاة','Play the adhan when each prayer time begins')),
          value:enabled,onChanged:setEnabled,
        )),
        if (!widget.location.hasCoordinates) Card(child:ListTile(
          leading:const Icon(Icons.location_on_outlined),
          title:Text(tr('حدد موقعك أولاً','Set your location first')),
          subtitle:Text(tr('يُستخدم الموقع لحساب مواقيت الصلاة بدقة.','Your location is used to calculate prayer times.')),
          trailing:const Icon(Icons.arrow_forward),
          onTap:()=>chooseLocation(context,widget.location,widget.arabic),
        )),
        const SizedBox(height:12),
        PageHeader(title:tr('اختر صوت المؤذن','Choose the muezzin'),subtitle:tr('أربعة أصوات مع إمكانية الاستماع قبل الاختيار','Four voices with a preview before selection')),
        for (final voice in AdhanScheduler.voices) Card(
          margin:const EdgeInsets.only(bottom:8),
          child:ListTile(
            leading:Radio<String>(value:voice.id,groupValue:selectedVoice,onChanged:(value){if(value!=null)chooseVoice(value);}),
            title:Text(voice.nameAr,style:const TextStyle(fontWeight:FontWeight.w800)),
            subtitle:Text(voice.nameEn+' • '+voice.origin),
            trailing:IconButton(tooltip:tr('استمع للمعاينة','Preview adhan'),onPressed:()=>previewVoice(voice),icon:Icon(previewing==voice.id?Icons.stop_circle_outlined:Icons.play_circle_outline)),
            onTap:()=>chooseVoice(voice.id),
          ),
        ),
        const SizedBox(height:12),
        PageHeader(title:tr('الصلاة التي تريد سماع أذانها','Choose prayer alerts'),subtitle:tr('يمكنك تشغيل الأذان أو إيقافه لكل صلاة بشكل مستقل','Enable or disable the adhan separately for each prayer')),
        Card(child:Column(children:[
          for (final prayer in prayers) SwitchListTile(
            title:Text(AdhanScheduler.prayerName(prayer,widget.arabic)),
            value:widget.prefs.getBool('adhan_prayer_'+AdhanScheduler.prayerKey(prayer))??true,
            onChanged:(value)async{
              await widget.prefs.setBool('adhan_prayer_'+AdhanScheduler.prayerKey(prayer),value);
              if(mounted)setState((){});
              await applySettings();
            },
          ),
        ])),
        const SizedBox(height:10),
        Text(tr(
          'تُحفظ ملفات الأذان داخل التطبيق لتعمل التنبيهات دون إنترنت بعد تثبيت النسخة. قد تحتاج بعض هواتف Android إلى السماح للتطبيق بالعمل في الخلفية.',
          'Adhan audio is bundled with the app for offline alerts. Some Android devices may need background activity enabled.',
        ),textAlign:TextAlign.center,style:Theme.of(context).textTheme.bodySmall),
      ])),
    );
  }
}

class HadithPage extends StatefulWidget {
  const HadithPage({super.key, required this.arabic, required this.prefs});
  final bool arabic;
  final SharedPreferences prefs;
  @override
  State<HadithPage> createState() => _HadithPageState();
}
class _HadithPageState extends State<HadithPage> {
  List<Map<String, dynamic>> items = [];
  bool loading = true, favoritesOnly = false;
  String query = '';
  String? error;
  String tr(String ar, String en) => widget.arabic ? ar : en;
  Set<String> get favorites => (widget.prefs.getStringList('hadith_favorites') ?? []).toSet();

  @override
  void initState() { super.initState(); loadHadith(); }

  Future<void> loadHadith() async {
    if (mounted) setState(() { loading = true; error = null; });
    try {
      final raw = await rootBundle.loadString('assets/data/hadith_selected.json');
      final decoded = jsonDecode(raw) as List<dynamic>;
      final parsed = decoded.map((e) => Map<String, dynamic>.from(e as Map)).toList();
      for (final item in parsed) {
        for (final key in ['id','text','collection','book','reference','grade','gradeAttribution','narrator','category','sourceNote']) {
          if ((item[key] as String?)?.isNotEmpty != true) {
            throw FormatException('Missing hadith metadata: ' + key);
          }
        }
      }
      if (parsed.isEmpty) throw const FormatException('No hadith selections');
      if (mounted) setState(() { items = parsed; loading = false; });
    } catch (e) {
      if (mounted) setState(() { error = e.toString(); loading = false; });
    }
  }

  Future<void> toggleFavorite(String id) async {
    final next = favorites;
    if (!next.add(id)) next.remove(id);
    await widget.prefs.setStringList('hadith_favorites', next.toList()..sort());
    if (mounted) setState(() {});
  }

  String normalize(String value) => value
      .replaceAll(RegExp(r'[\u064B-\u065F\u0670\u06D6-\u06ED]'), '')
      .replaceAll(RegExp('[أإآٱ]'), 'ا').replaceAll('ى', 'ي').toLowerCase().trim();

  void showHadith(BuildContext context, Map<String, dynamic> item) {
    final source = item['collection'].toString() + '، ' +
        item['book'].toString() + '، حديث رقم ' + item['reference'].toString();
    showModalBottomSheet<void>(
      context: context, isScrollControlled: true, showDragHandle: true,
      builder: (ctx) => SafeArea(child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(22, 8, 22, 28),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(tr('نص الحديث والتخريج', 'Hadith and reference'),
              style: Theme.of(ctx).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900)),
          const SizedBox(height: 18),
          SelectableText(item['text'].toString(), textDirection: TextDirection.rtl,
              textAlign: TextAlign.center, style: const TextStyle(fontSize: 23, height: 2)),
          const SizedBox(height: 16),
          Text(tr('الراوي: ', 'Narrator: ') + item['narrator'].toString()),
          const SizedBox(height: 8),
          Text(source, style: const TextStyle(fontWeight: FontWeight.w800)),
          Text(tr('الحكم: ', 'Grade: ') + item['grade'].toString()),
          Text(tr('جهة العزو: ', 'Attribution: ') + item['gradeAttribution'].toString()),
          const SizedBox(height: 8),
          Text(item['sourceNote'].toString(), style: Theme.of(ctx).textTheme.bodySmall),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: () => Clipboard.setData(ClipboardData(
              text: item['text'].toString() + '\n' + source + '\n' +
                  item['grade'].toString() + ' (' + item['gradeAttribution'].toString() + ')')),
            icon: const Icon(Icons.copy),
            label: Text(tr('نسخ الحديث والتخريج', 'Copy hadith and reference')),
          ),
        ]),
      )),
    );
  }

  @override
  Widget build(BuildContext context) {
    final q = normalize(query);
    final visible = items.where((item) {
      final text = normalize([item['text'], item['collection'], item['book'],
        item['reference'], item['narrator'], item['category']].join(' '));
      return (!favoritesOnly || favorites.contains(item['id'])) &&
          (q.isEmpty || text.contains(q));
    }).toList();
    final showDaily = !favoritesOnly && q.isEmpty && items.isNotEmpty;
    final daily = showDaily
        ? items[DateTime.now().difference(DateTime(2020)).inDays % items.length]
        : null;
    return Column(children: [
      PageHeader(title: tr('مكتبة الحديث', 'Hadith library'),
        subtitle: tr('مختارات من صحيح البخاري', 'Selections from Sahih al-Bukhari'),
        trailing: IconButton(tooltip: tr('المفضلة فقط', 'Show favorites only'), isSelected: favoritesOnly,
          onPressed: () => setState(() => favoritesOnly = !favoritesOnly),
          icon: const Icon(Icons.favorite_border), selectedIcon: const Icon(Icons.favorite))),
      Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: TextField(
        onChanged: (v) => setState(() => query = v),
        decoration: InputDecoration(prefixIcon: const Icon(Icons.search),
          hintText: tr('ابحث في الحديث أو الراوي أو المصدر', 'Search text, narrator or source')))),
      if (!loading && error == null)
        Padding(padding: const EdgeInsets.fromLTRB(18, 10, 18, 0),
          child: Align(alignment: AlignmentDirectional.centerStart,
            child: Text(tr('النتائج: ', 'Results: ') + visible.length.toString(),
              style: Theme.of(context).textTheme.labelMedium))),
      Expanded(child: loading ? const Center(child: CircularProgressIndicator())
        : error != null ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(tr('تعذر تحميل مكتبة الحديث', 'Could not load hadith library')),
            FilledButton(onPressed: loadHadith, child: Text(tr('إعادة المحاولة', 'Retry'))),
          ]))
        : visible.isEmpty ? Center(child: Text(tr('لا توجد نتائج', 'No results')))
        : ListView.separated(padding: const EdgeInsets.all(16),
          itemCount: visible.length + (showDaily ? 1 : 0),
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            if (daily != null && index == 0) {
              return Card(
                color: Theme.of(context).colorScheme.primaryContainer,
                child: Padding(padding: const EdgeInsets.all(18), child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(children: [
                      const Icon(Icons.auto_awesome_outlined),
                      const SizedBox(width: 8),
                      Expanded(child: Text(tr('حديث اليوم', 'Daily hadith'),
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800))),
                    ]),
                    const SizedBox(height: 12),
                    SelectableText(daily['text'].toString(), textDirection: TextDirection.rtl,
                      textAlign: TextAlign.center, style: const TextStyle(fontSize: 23, height: 1.9)),
                    const SizedBox(height: 8),
                    Text(daily['collection'].toString() + ' • ' + daily['reference'].toString(),
                      textAlign: TextAlign.center),
                    const SizedBox(height: 8),
                    FilledButton.icon(onPressed: () => showHadith(context, daily),
                      icon: const Icon(Icons.menu_book_outlined),
                      label: Text(tr('عرض الحديث والتخريج', 'Read hadith and reference'))),
                  ],
                )),
              );
            }
            final item = visible[index - (showDaily ? 1 : 0)];
            final id = item['id'].toString();
            return Card(child: Padding(padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  Expanded(child: Text(item['collection'].toString(),
                    style: TextStyle(color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.w800))),
                  IconButton(tooltip: favorites.contains(id) ? tr('إزالة من المفضلة', 'Remove favorite') : tr('إضافة للمفضلة', 'Add favorite'), onPressed: () => toggleFavorite(id),
                    icon: Icon(favorites.contains(id) ? Icons.favorite : Icons.favorite_border)),
                ]),
                SelectableText(item['text'].toString(), textDirection: TextDirection.rtl,
                  textAlign: TextAlign.center, style: const TextStyle(fontSize: 21, height: 1.9)),
                const SizedBox(height: 8),
                Text(item['book'].toString() + ' • ' + tr('حديث رقم ', 'Hadith ') + item['reference'].toString()),
                Text(tr('الحكم: ', 'Grade: ') + item['grade'].toString(),
                  style: const TextStyle(fontWeight: FontWeight.w700)),
                Align(alignment: AlignmentDirectional.centerEnd, child: TextButton.icon(
                  onPressed: () => showHadith(context, item),
                  icon: const Icon(Icons.menu_book_outlined),
                  label: Text(tr('التفاصيل والتخريج', 'Details and reference')))),
              ])));
          })),
      Padding(padding: const EdgeInsets.all(10), child: Text(
        tr('هذه مختارات محدودة وليست جامعاً شاملاً. نُسب الحكم إلى إدراج الحديث في صحيح البخاري، ولا يُدّعى تحقيق مستقل جديد.',
           'Limited selections, not a complete corpus. Grading is attributed to inclusion in Sahih al-Bukhari; no new independent grading is claimed.'),
        textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodySmall)),
    ]);
  }
}
