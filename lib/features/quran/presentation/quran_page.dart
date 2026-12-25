import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import '../domain/quran_audio_plan.dart';
import '../data/quran_dataset.dart';
import '../domain/surah_search.dart';

class QuranPage extends StatefulWidget {
  const QuranPage({super.key,required this.prefs,required this.arabic});
  final SharedPreferences prefs;final bool arabic;
  @override State<QuranPage> createState()=>_QuranPageState();
}
class _QuranPageState extends State<QuranPage>{
  List<dynamic> surahs=[],juzs=[];
  bool loading=true,failed=false,favoritesOnly=false;
  String query='';
  Map<int, List<String>> searchNames = {};
  String tr(String a,String e)=>widget.arabic?a:e;
  List<String> get favorites=>widget.prefs.getStringList('quran_favorites')??[];
  List<String> get completed=>widget.prefs.getStringList('quran_completed')??[];
  @override void initState(){super.initState();load();}
  Future<void> load()async{
    if(mounted)setState((){loading=true;failed=false;});
    try{
      final source = await rootBundle.loadString('assets/data/quran_uthmani.json');
      final data = await compute(decodeQuranDataset, source);
      final list = data['surahs'] as List<dynamic>;
      final names = <int, List<String>>{for (final s in list) s['number'] as int: [normalizeSurahSearch(s['name'].toString()), normalizeSurahSearch(s['englishName'].toString())]};
      if(mounted)setState((){surahs=list;juzs=data['juzs'] as List<dynamic>;searchNames=names;loading=false;});
    }catch(_){if(mounted)setState((){failed=true;loading=false;});}
  }
  Future<void> open(int number,{int ayah=1})async{
    if(number<1||number>surahs.length)return;
    final chapter=surahs[number-1] as Map<String,dynamic>;
    final before=surahs.take(number-1).fold<int>(0,(n,s)=>n+(s['numberOfAyahs'] as int));
    await Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>QuranReader(prefs:widget.prefs,arabic:widget.arabic,chapter:chapter,globalOffset:before,initialAyah:ayah)));
    if(mounted)setState((){});
  }
  Future<void> toggleFavorite(int number)async{
    final ids=favorites.toSet(),key=number.toString();
    if(!ids.add(key))ids.remove(key);
    await widget.prefs.setStringList('quran_favorites',ids.toList());if(mounted)setState((){});
  }
  @override Widget build(BuildContext context){
    final colors=Theme.of(context).colorScheme;
    final marked=widget.prefs.getInt('quran_surah')??1;
    final ayah=widget.prefs.getInt('quran_ayah')??1;
    final favoriteIds = favorites.toSet();
    final completedIds = completed.toSet();
    final q = normalizeSurahSearch(query);
    final progress=surahs.where((s)=>completedIds.contains(s['number'].toString())).fold<int>(0,(n,s)=>n+(s['numberOfAyahs'] as int))/6236;
    final list=surahs.where((s){
      final number = s['number'] as int;
      return (!favoritesOnly || favoriteIds.contains(number.toString())) &&
        (q.isEmpty || number.toString() == q || (searchNames[number]?.any((name)=>name.contains(q)) ?? false));
    }).toList();
    return Column(children:[
      Padding(padding:const EdgeInsets.fromLTRB(22,20,22,8),child:Row(children:[
        Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(tr('المصحف الشريف','Holy Quran'),style:Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight:FontWeight.w900)),Text(tr('١١٤ سورة • قراءة دون إنترنت','114 surahs • Offline reading'),style:Theme.of(context).textTheme.bodyMedium)])),
        IconButton(tooltip:tr('المفضلة','Favorites'),isSelected:favoritesOnly,onPressed:()=>setState(()=>favoritesOnly=!favoritesOnly),icon:const Icon(Icons.favorite_border),selectedIcon:const Icon(Icons.favorite)),
      ])),
      if(loading)const Expanded(child:Center(child:CircularProgressIndicator()))
      else if(failed)Expanded(child:Center(child:Column(mainAxisSize:MainAxisSize.min,children:[Text(tr('تعذر فتح بيانات المصحف','Could not open bundled Quran')),FilledButton(onPressed:load,child:Text(tr('إعادة المحاولة','Retry')))])))
      else...[
        Padding(padding:const EdgeInsets.symmetric(horizontal:18),child:Card(color:colors.primaryContainer,child:Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Row(children:[Expanded(child:Text(tr('متابعة القراءة','Continue reading'),style:const TextStyle(fontWeight:FontWeight.w800))),Text((progress*100).toStringAsFixed(1)+'%')]),
          const SizedBox(height:7),LinearProgressIndicator(value:progress),
          Row(children:[Expanded(child:Text(marked>=1&&marked<=114?surahs[marked-1]['name'].toString()+' • '+tr('آية ','Ayah ')+ayah.toString():tr('ابدأ القراءة','Start reading'))),IconButton.filled(onPressed:()=>open(marked,ayah:ayah),icon:const Icon(Icons.arrow_forward))]),
        ])))),
        Padding(padding:const EdgeInsets.fromLTRB(18,10,18,6),child:Row(children:[
          Expanded(child:TextField(onChanged:(v)=>setState(()=>query=v),decoration:InputDecoration(prefixIcon:const Icon(Icons.search),hintText:tr('اسم السورة أو رقمها','Surah name or number')))),
          const SizedBox(width:8),IconButton.filledTonal(tooltip:tr('الأجزاء','Juz index'),onPressed:()=>showModalBottomSheet<void>(context:context,showDragHandle:true,builder:(ctx)=>SafeArea(child:ListView(children:[for(final j in juzs) ListTile(title:Text(tr('الجزء ','Juz ')+j['number'].toString()),subtitle:Text(surahs[(j['surah'] as int)-1]['name'].toString()),onTap:(){Navigator.pop(ctx);open(j['surah'] as int,ayah:j['ayah'] as int);})]))),icon:const Icon(Icons.list_alt))
        ])),
        Expanded(child:list.isEmpty?Center(child:Text(tr('لا توجد نتائج','No results'))):ListView.separated(padding:const EdgeInsets.all(16),itemCount:list.length,separatorBuilder:(_,__)=>const SizedBox(height:7),itemBuilder:(ctx,i){
          final s=list[i],number=s['number'] as int;
          return Card(child:ListTile(leading:CircleAvatar(backgroundColor:colors.secondaryContainer,child:Text(number.toString())),title:Text(s['name'].toString(),style:const TextStyle(fontWeight:FontWeight.w800,fontSize:19)),subtitle:Text(s['englishName'].toString()+' • '+s['numberOfAyahs'].toString()+' '+tr('آية','verses')),
          trailing:IconButton(tooltip:tr('المفضلة','Favorite'),icon:Icon(favoriteIds.contains(number.toString())?Icons.favorite:Icons.favorite_border),onPressed:()=>toggleFavorite(number)),onTap:()=>open(number)));
        })),
      ],
      const Padding(padding:EdgeInsets.all(12),child:Text('نص المصحف: مشروع تنزيل • CC BY 3.0',textAlign:TextAlign.center,style:TextStyle(fontSize:11))),
    ]);
  }
}
class QuranReader extends StatefulWidget{
  const QuranReader({super.key,required this.prefs,required this.arabic,required this.chapter,required this.globalOffset,required this.initialAyah});
  final SharedPreferences prefs;final bool arabic;final Map<String,dynamic> chapter;final int globalOffset,initialAyah;
  @override State<QuranReader> createState()=>_QuranReaderState();
}
class _QuranReaderState extends State<QuranReader>{
  late int first;
  late double font;
  final player=AudioPlayer();
  final scroll=ScrollController();
  int? playing;
  bool audioLoading=false, wholeSurah=false;
  int audioRequest=0, playlistIndex=0;
  double? seekDraft;
  late StreamSubscription<PlayerState> playerSubscription;
  late StreamSubscription<int?> indexSubscription;
  late StreamSubscription<PlayerException> errorSubscription;
  bool get audioActive => playing != null || audioLoading;
  int? get currentAyah => playing == null || wholeSurah ? null : playing! + playlistIndex;
  int get number=>widget.chapter['number'] as int;
  List<dynamic> get verses=>widget.chapter['ayahs'] as List<dynamic>;
  int get last=>math.min(first+19,verses.length);
  String tr(String a,String e)=>widget.arabic?a:e;
  @override void initState(){
    super.initState();
    first=widget.initialAyah.clamp(1,verses.length).toInt();
    font=(widget.prefs.getDouble('quran_font')??27).clamp(20,40).toDouble();
    playerSubscription=player.playerStateStream.listen((state){
      if(!mounted || !audioActive)return;
      if(!audioLoading && state.processingState==ProcessingState.completed){
        audioRequest++;
        setState((){playing=null;wholeSurah=false;playlistIndex=0;});
      }else{
        setState((){});
      }
    });
    indexSubscription=player.currentIndexStream.listen((index){
      if(mounted && audioActive && !wholeSurah && index!=null){
        setState(()=>playlistIndex=index);
      }
    });
    errorSubscription=player.errorStream.listen((error){
      if(mounted && playing!=null && !audioLoading)unawaited(failAudio(audioRequest));
    });
  }
  @override void dispose(){
    audioRequest++;
    unawaited(playerSubscription.cancel());
    unawaited(indexSubscription.cancel());
    unawaited(errorSubscription.cancel());
    unawaited(player.dispose());
    scroll.dispose();
    super.dispose();
  }
  void go(int index){setState(()=>first=index.clamp(1,verses.length).toInt());if(scroll.hasClients)scroll.jumpTo(0);}
  Future<void> bookmark(int verse)async{
    await widget.prefs.setInt('quran_surah',number);await widget.prefs.setInt('quran_ayah',verse);
    if(mounted){setState((){});ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(tr('تم حفظ موضع القراءة','Reading position saved'))));}
  }
  bool isCurrent(int request)=>mounted && request==audioRequest;
  String formatDuration(Duration value) {
    final seconds = math.max(0, value.inSeconds);
    final hours = seconds ~/ 3600;
    final minutes = (seconds ~/ 60) % 60;
    final remainder = seconds % 60;
    String two(int n) => n.toString().padLeft(2, '0');
    return hours > 0 ? two(hours) + ':' + two(minutes) + ':' + two(remainder) : two(minutes) + ':' + two(remainder);
  }

  Future<void> failAudio(int request)async{
    if(!isCurrent(request))return;
    audioRequest++;
    setState((){playing=null;wholeSurah=false;audioLoading=false;playlistIndex=0;});
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(tr(
      'تعذر تشغيل التلاوة. تحقق من الإنترنت وحاول مرة أخرى.',
      'Could not play recitation. Check your connection and retry.'))));
    try{await player.stop().timeout(const Duration(seconds:3));}catch(_){}
  }
  void beginPlayback(int request){
    unawaited(player.play().catchError((Object _){
      return failAudio(request);
    }));
  }
  Future<void> togglePlayback()async{
    final request=audioRequest;
    try{
      if(player.playing){
        await player.pause().timeout(const Duration(seconds:3));
      }else{
        beginPlayback(request);
      }
    }catch(_){await failAudio(request);}
  }
  Future<void> startPlan(QuranAudioPlan plan)async{
    if(audioLoading)return;
    final request=++audioRequest;
    setState((){playing=null;wholeSurah=plan.wholeSurah;playlistIndex=0;audioLoading=true;});
    try{
      await player.stop().timeout(const Duration(seconds:3));
      if(!isCurrent(request))return;
      // Full-surah plan is a single CDN MP3, never a queue of hundreds of ayat.
      if(plan.urls.length==1){
        await player.setUrl(plan.urls.single).timeout(const Duration(seconds:15));
      }else{
        await player.setAudioSources(
          plan.urls.map((url)=>AudioSource.uri(Uri.parse(url))).toList(),
          initialIndex:0,preload:true,
        ).timeout(const Duration(seconds:15));
      }
      if(!isCurrent(request))return;
      setState((){playing=plan.firstAyah;playlistIndex=0;audioLoading=false;});
      beginPlayback(request);
    }catch(_){await failAudio(request);}
  }
  QuranAudioPlan plan(int start,int end,{bool continuous=false})=>QuranAudioPlan.create(
    surah:number,globalOffset:widget.globalOffset,verseCount:verses.length,
    start:start,end:end,continuousSurah:continuous,
  );
  Future<void> audio(int verse)async{
    if(audioLoading)return;
    if(currentAyah==verse){
      await togglePlayback();
    }else{
      await startPlan(plan(verse,verse));
    }
  }
  Future<void> playRange(int start,int end)=>startPlan(plan(start,end,
    continuous:start==1&&end==verses.length));
  Future<void> playWholeSurah()async{
    if(audioLoading)return;
    if(wholeSurah && playing!=null){
      await togglePlayback();
    }else{
      await startPlan(plan(1,verses.length,continuous:true));
    }
  }
  Future<void> chooseRange()async{
    final startController=TextEditingController(text:first.toString());
    final endController=TextEditingController(text:verses.length.toString());
    final range=await showDialog<List<int>>(context:context,builder:(ctx)=>AlertDialog(
      title:Text(tr('تشغيل جزء من السورة','Play part of this surah')),
      content:Column(mainAxisSize:MainAxisSize.min,children:[
        Text(tr('حدد رقم أول وآخر آية تريد الاستماع إليهما.','Choose the first and last ayah to play.')),
        const SizedBox(height:12),
        TextField(controller:startController,keyboardType:TextInputType.number,decoration:InputDecoration(labelText:tr('من الآية','From ayah'),hintText:'1–'+verses.length.toString())),
        TextField(controller:endController,keyboardType:TextInputType.number,decoration:InputDecoration(labelText:tr('إلى الآية','To ayah'),hintText:'1–'+verses.length.toString())),
      ]),
      actions:[
        TextButton(onPressed:()=>Navigator.pop(ctx),child:Text(tr('إلغاء','Cancel'))),
        FilledButton(onPressed:(){
          final start=int.tryParse(startController.text),end=int.tryParse(endController.text);
          if(start!=null&&end!=null&&start>=1&&end>=start&&end<=verses.length)Navigator.pop(ctx,[start,end]);
        },child:Text(tr('تشغيل','Play'))),
      ],
    ));
    startController.dispose();endController.dispose();
    if(range!=null&&mounted)await playRange(range[0],range[1]);
  }
  Future<void> stopAudio()async{
    audioRequest++;
    if(mounted)setState((){playing=null;wholeSurah=false;audioLoading=false;playlistIndex=0;});
    try{await player.stop().timeout(const Duration(seconds:3));}catch(_){}
  }
  Future<void> jump()async{
    final controller=TextEditingController(text:first.toString());
    final n=await showDialog<int>(context:context,builder:(ctx)=>AlertDialog(title:Text(tr('الانتقال إلى آية','Go to ayah')),content:TextField(controller:controller,keyboardType:TextInputType.number,decoration:InputDecoration(hintText:'1–'+verses.length.toString())),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:Text(tr('إلغاء','Cancel'))),FilledButton(onPressed:(){final v=int.tryParse(controller.text);if(v!=null&&v>=1&&v<=verses.length)Navigator.pop(ctx,v);},child:Text(tr('انتقال','Go')))]));
    controller.dispose();if(n!=null&&mounted)go(n);
  }
  Future<void> complete()async{
    final ids=(widget.prefs.getStringList('quran_completed')??[]).toSet();ids.add(number.toString());await widget.prefs.setStringList('quran_completed',ids.toList());
    if(mounted){ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(tr('تم تسجيل إتمام السورة','Surah marked complete'))));Navigator.pop(context);}
  }
  @override Widget build(BuildContext context){
    final colors=Theme.of(context).colorScheme;
    final saved=widget.prefs.getInt('quran_surah')==number?widget.prefs.getInt('quran_ayah'):null;
    return Scaffold(appBar:AppBar(title:Text(widget.chapter['name'].toString()),actions:[
      IconButton(tooltip:tr('الانتقال إلى آية','Go to ayah'),onPressed:jump,icon:const Icon(Icons.format_list_numbered)),
      IconButton(tooltip:tr('معلومات السورة والمصدر','Surah and source information'),onPressed:()=>showDialog<void>(context:context,builder:(ctx)=>AlertDialog(title:Text(widget.chapter['name'].toString()),content:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text(tr('النص العثماني الأصلي محفوظ داخل التطبيق دون تعديل، من مشروع تنزيل.','The original Uthmani text is bundled without modification, from Tanzil.')),
        const SizedBox(height:8),
        const SelectableText('Tanzil • CC BY 3.0\nhttps://tanzil.net'),
        const SizedBox(height:8),
        Text(tr('يمكنك القراءة والبحث دون إنترنت. التلاوة والموقع الخارجي يتطلبان اتصالاً.','Reading and search work offline. Recitation and external website access require connectivity.')),
      ]),actions:[
        TextButton(onPressed:()async{
          bool opened=false;
          try { opened=await launchUrl(Uri.parse('https://tanzil.net'),mode:LaunchMode.externalApplication); } catch (_) {}
          if(!opened&&ctx.mounted){ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content:Text(tr('تعذر فتح المصدر','Could not open source'))));}
        },child:Text(tr('فتح المصدر','Open source'))),
        TextButton(onPressed:()=>Navigator.pop(ctx),child:Text(tr('إغلاق','Close'))),
      ])),icon:const Icon(Icons.info_outline)),
    ]),body:SafeArea(child:Column(children:[
      Padding(padding:const EdgeInsets.symmetric(horizontal:12),child:Row(children:[
        Text(tr('حجم الخط','Text size')),Expanded(child:Slider(min:20,max:40,divisions:10,value:font,onChanged:(v)=>setState(()=>font=v),onChangeEnd:(v)=>widget.prefs.setDouble('quran_font',v))),Text(first.toString()+'–'+last.toString()+' / '+verses.length.toString()),
      ])),
      Padding(padding:const EdgeInsets.fromLTRB(12,0,12,8),child:Card(child:Padding(padding:const EdgeInsets.symmetric(horizontal:8,vertical:6),child:Wrap(alignment:WrapAlignment.spaceAround,crossAxisAlignment:WrapCrossAlignment.center,spacing:6,runSpacing:4,children:[
        Tooltip(message:tr('تشغيل السورة كاملة','Play the whole surah'),child:FilledButton.icon(
          style:FilledButton.styleFrom(backgroundColor:const Color(0xFF147D43),foregroundColor:Colors.white),
          onPressed:audioLoading?null:playWholeSurah,
          icon:Icon(wholeSurah&&playing!=null&&player.playing?Icons.pause_circle_filled:Icons.play_circle_fill),
          label:Text(audioLoading?tr('جارٍ التحميل','Loading'):
            wholeSurah&&playing!=null?(player.playing?tr('إيقاف مؤقت','Pause'):tr('متابعة','Resume')):tr('تشغيل','Play')),
        )),
        OutlinedButton.icon(onPressed:audioLoading?null:chooseRange,icon:const Icon(Icons.queue_music),label:Text(tr('اختيار آيات','Choose ayahs'))),
        IconButton(tooltip:tr('إيقاف أو إلغاء التحميل','Stop or cancel loading'),onPressed:audioActive?stopAudio:null,icon:const Icon(Icons.stop_circle_outlined)),
      ])))),
      if(audioActive)Padding(
        padding:const EdgeInsets.fromLTRB(16,0,16,8),
        child:Card(child:Padding(
          padding:const EdgeInsets.symmetric(horizontal:12,vertical:8),
          child:Column(children:[
            Row(children:[
              const Icon(Icons.graphic_eq,size:18),const SizedBox(width:6),
              Expanded(child:Text(wholeSurah?tr('تلاوة السورة كاملة','Whole surah recitation'):
                currentAyah==null?tr('تلاوة الآيات','Ayah recitation'):tr('الآية ','Ayah ')+currentAyah.toString(),
                maxLines:1,overflow:TextOverflow.ellipsis)),
              Text(audioLoading||player.processingState==ProcessingState.buffering||player.processingState==ProcessingState.loading
                ?tr('جارٍ التحميل','Buffering'):player.playing?tr('قيد التشغيل','Playing'):tr('متوقف مؤقتاً','Paused'),
                style:Theme.of(context).textTheme.bodySmall),
            ]),
            StreamBuilder<Duration?>(
              stream:player.durationStream,
              builder:(context,durationSnapshot){
                final duration=durationSnapshot.data??player.duration??Duration.zero;
                if(duration.inMilliseconds<=0)return const LinearProgressIndicator();
                return StreamBuilder<Duration>(
                  stream:player.positionStream,
                  builder:(context,positionSnapshot){
                    final position=positionSnapshot.data??player.position;
                    final rawValue=seekDraft??position.inMilliseconds.toDouble();
                    final value=rawValue.clamp(0,duration.inMilliseconds.toDouble()).toDouble();
                    final remaining=duration-Duration(milliseconds:value.round());
                    return Column(children:[
                      Slider(
                        min:0,
                        max:duration.inMilliseconds.toDouble(),
                        value:value,
                        onChanged:(next)=>setState(()=>seekDraft=next),
                        onChangeEnd:(next)async{
                          setState(()=>seekDraft=null);
                          await player.seek(Duration(milliseconds:next.round()));
                        },
                      ),
                      Row(children:[
                        Text(formatDuration(Duration(milliseconds:value.round())),style:Theme.of(context).textTheme.bodySmall),
                        const Spacer(),
                        Text(tr('متبقي ','Remaining ')+formatDuration(remaining),style:Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight:FontWeight.w700)),
                      ]),
                    ]);
                  },
                );
              },
            ),
          ]),
        )),
      ),
      Expanded(child:ListView.builder(controller:scroll,padding:const EdgeInsets.fromLTRB(14,4,14,20),itemCount:last-first+1,itemBuilder:(ctx,i){
        final v=verses[first+i-1] as Map<String,dynamic>,n=v['numberInSurah'] as int;
        return Card(color:saved==n?colors.primaryContainer:Theme.of(context).cardTheme.color,margin:const EdgeInsets.only(bottom:10),child:Padding(padding:const EdgeInsets.all(16),child:Column(children:[
          SelectableText(v['text'] as String,textDirection:TextDirection.rtl,textAlign:TextAlign.center,style:TextStyle(fontSize:font,height:2.05)),
          Row(children:[CircleAvatar(radius:15,backgroundColor:colors.secondaryContainer,child:Text(n.toString(),style:const TextStyle(fontSize:12))),const Spacer(),
          IconButton(tooltip:tr('تلاوة العفاسي','Alafasy recitation'),onPressed:audioLoading?null:()=>audio(n),icon:Icon(currentAyah==n&&player.playing?Icons.pause_circle_outline:Icons.play_circle_outline)),
          IconButton(tooltip:tr('حفظ الموضع','Bookmark'),onPressed:()=>bookmark(n),icon:Icon(saved==n?Icons.bookmark:Icons.bookmark_outline)),
          IconButton(tooltip:tr('نسخ الآية','Copy ayah'),onPressed:()=>Clipboard.setData(ClipboardData(text:v['text'] as String)),icon:const Icon(Icons.copy_outlined)),
          ]),
        ])));
      })),
      if(audioLoading)const LinearProgressIndicator(),
      Padding(padding:const EdgeInsets.fromLTRB(12,4,12,8),child:Row(children:[
        OutlinedButton(onPressed:first==1?null:()=>go(first-20),child:Text(tr('السابق','Previous'))),const Spacer(),
        FilledButton(onPressed:last==verses.length?complete:()=>go(last+1),child:Text(last==verses.length?tr('إتمام السورة','Complete'):tr('التالي','Next'))),
      ])),
    ])));
  }
}
