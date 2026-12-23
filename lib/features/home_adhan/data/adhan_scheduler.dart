import 'package:adhan/adhan.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../domain/prayer_schedule.dart';
import 'noor_location.dart';

class AdhanVoice {
  const AdhanVoice({
    required this.id,
    required this.nameAr,
    required this.nameEn,
    required this.origin,
    required this.soundResource,
    required this.audioUrl,
  });

  final String id;
  final String nameAr;
  final String nameEn;
  final String origin;
  final String soundResource;
  final String audioUrl;
}

class AdhanScheduler {
  AdhanScheduler._();

  static const String _assetCommit = 'b9180a2bb769f74cff8e378ef2cc7aaf8db5cd5b';
  static const List<AdhanVoice> voices = [
    AdhanVoice(
      id: 'mishary',
      nameAr: 'مشاري راشد العفاسي',
      nameEn: 'Mishary Rashid Alafasy',
      origin: 'الكويت',
      soundResource: 'adhan_mishary',
      audioUrl: 'https://raw.githubusercontent.com/Kiwifu/adhan-mp3/$_assetCommit/Mishary_Al_Afasy_-_HQ_(%D9%85%D8%B4%D8%A7%D8%B1%D9%8A_%D8%A7%D9%84%D8%B9%D9%81%D8%A7%D8%B3%D9%8A).mp3',
    ),
    AdhanVoice(
      id: 'haram',
      nameAr: 'علي بن أحمد ملا',
      nameEn: 'Ali Ibn Ahmad Mala',
      origin: 'المسجد الحرام – مكة',
      soundResource: 'adhan_haram',
      audioUrl: 'https://raw.githubusercontent.com/Kiwifu/adhan-mp3/$_assetCommit/Ali_Ibn_Ahmad_Mala_1_-_Al_Haram_Al_Maki_(%D8%B9%D9%84%D9%8A_%D8%A8%D9%86_%D8%A3%D8%AD%D9%85%D8%AF_%D9%85%D9%84%D8%A7_-_%D8%A7%D9%84%D8%AD%D8%B1%D9%85_%D8%A7%D9%84%D9%85%D9%83%D9%8A).mp3',
    ),
    AdhanVoice(
      id: 'nasser',
      nameAr: 'ناصر القطامي',
      nameEn: 'Nasser Al Qatami',
      origin: 'السعودية',
      soundResource: 'adhan_nasser',
      audioUrl: 'https://raw.githubusercontent.com/Kiwifu/adhan-mp3/$_assetCommit/Nasser_Al_Qatami_-_HQ_(%D9%86%D8%A7%D8%B5%D8%B1_%D8%A7%D9%84%D9%82%D8%B7%D8%A7%D9%85%D9%8A).mp3',
    ),
    AdhanVoice(
      id: 'yasser',
      nameAr: 'ياسر الدوسري',
      nameEn: 'Yasser Al-Dosari',
      origin: 'السعودية',
      soundResource: 'adhan_yasser',
      audioUrl: 'https://raw.githubusercontent.com/Kiwifu/adhan-mp3/$_assetCommit/Yasser_Al-Dosari_-_Saudi_Arabia_(%D9%8A%D8%A7%D8%B3%D8%B1_%D8%A7%D9%84%D8%AF%D9%88%D8%B3%D8%B1%D9%8A_-_%D8%A7%D9%84%D9%85%D9%85%D9%84%D9%83%D8%A9_%D8%A7%D9%84%D8%B9%D8%B1%D8%A8%D9%8A%D8%A9_%D8%A7%D9%84%D8%B3%D8%B9%D9%88%D8%AF%D9%8A%D8%A9).mp3',
    ),
  ];

  static const List<Prayer> _prayers = [
    Prayer.fajr,
    Prayer.dhuhr,
    Prayer.asr,
    Prayer.maghrib,
    Prayer.isha,
  ];

  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  static bool _initialized = false;

  static Future<void> initialize() async {
    if (_initialized) return;
    tz_data.initializeTimeZones();
    final info = await FlutterTimezone.getLocalTimezone();
    tz.setLocalLocation(tz.getLocation(info.identifier));
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('sakina_notification'),
      ),
    );
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    for (final voice in voices) {
      await android?.createNotificationChannel(
        AndroidNotificationChannel(
          'adhan_' + voice.id,
          'أذان – ' + voice.nameAr,
          description: 'صوت الأذان عند دخول وقت الصلاة',
          importance: Importance.max,
          playSound: true,
          sound: RawResourceAndroidNotificationSound(voice.soundResource),
          enableVibration: true,
        ),
      );
    }
    _initialized = true;
  }

  static String prayerKey(Prayer prayer) => switch (prayer) {
        Prayer.fajr => 'fajr',
        Prayer.dhuhr => 'dhuhr',
        Prayer.asr => 'asr',
        Prayer.maghrib => 'maghrib',
        Prayer.isha => 'isha',
        _ => 'sunrise',
      };

  static String prayerName(Prayer prayer, bool arabic) {
    const ar = {
      Prayer.fajr: 'الفجر',
      Prayer.dhuhr: 'الظهر',
      Prayer.asr: 'العصر',
      Prayer.maghrib: 'المغرب',
      Prayer.isha: 'العشاء',
    };
    const en = {
      Prayer.fajr: 'Fajr',
      Prayer.dhuhr: 'Dhuhr',
      Prayer.asr: 'Asr',
      Prayer.maghrib: 'Maghrib',
      Prayer.isha: 'Isha',
    };
    return (arabic ? ar : en)[prayer] ?? '';
  }

  static Future<bool> sync({
    required SharedPreferences prefs,
    required NoorLocation location,
    bool askPermissions = false,
  }) async {
    try {
      await initialize();
      final enabled = prefs.getBool('adhan_enabled') ?? false;
      if (!enabled) {
        await _plugin.cancelAll();
        return true;
      }
      if (!location.hasCoordinates) {
        await _plugin.cancelAll();
        return false;
      }

      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      if (askPermissions) {
        final notificationsAllowed =
            await android?.requestNotificationsPermission();
        final exactAlarmsAllowed =
            await android?.requestExactAlarmsPermission();
        if (notificationsAllowed == false || exactAlarmsAllowed == false) {
          return false;
        }
      }

      final voiceId = prefs.getString('adhan_voice') ?? 'mishary';
      final voice = voices.firstWhere(
        (item) => item.id == voiceId,
        orElse: () => voices.first,
      );
      await _plugin.cancelAll();

      final now = DateTime.now();
      final method = prefs.getString('calculation_method') ?? 'egyptian';
      final hanafi = prefs.getBool('hanafi') ?? false;

      // A rolling 60-day window keeps 300 exact alarms, below Android's
      // commonly documented 500-alarm limit. Opening the app refreshes it.
      for (var dayOffset = 0; dayOffset < 60; dayOffset++) {
        final date = DateTime(now.year, now.month, now.day + dayOffset);
        final times = prayerSchedule(
          location.latitude!,
          location.longitude!,
          date,
          method,
          hanafi,
        );
        for (var prayerIndex = 0; prayerIndex < _prayers.length; prayerIndex++) {
          final prayer = _prayers[prayerIndex];
          final key = prayerKey(prayer);
          if (!(prefs.getBool('adhan_prayer_' + key) ?? true)) continue;
          final prayerTime = times[prayer]!;
          if (!prayerTime.isAfter(now)) continue;

          final scheduledDate = tz.TZDateTime.from(prayerTime, tz.local);
          final channelId = 'adhan_' + voice.id;
          final details = NotificationDetails(
            android: AndroidNotificationDetails(
              channelId,
              'أذان – ' + voice.nameAr,
              channelDescription: 'تنبيه صوتي عند دخول وقت الصلاة',
              importance: Importance.max,
              priority: Priority.max,
              playSound: true,
              sound: RawResourceAndroidNotificationSound(voice.soundResource),
              audioAttributesUsage: AudioAttributesUsage.alarm,
              category: AndroidNotificationCategory.alarm,
              visibility: NotificationVisibility.public,
              enableVibration: true,
            ),
          );
          await _plugin.zonedSchedule(
            id: 50000 + dayOffset * 10 + prayerIndex,
            title: 'حان الآن وقت صلاة ' + prayerName(prayer, true),
            body: 'حيّ على الصلاة',
            scheduledDate: scheduledDate,
            notificationDetails: details,
            androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
            payload: 'prayer:' + key,
          );
        }
      }
      return true;
    } catch (_) {
      return false;
    }
  }
}
