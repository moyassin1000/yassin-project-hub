import 'package:adhan/adhan.dart';

const prayerOrder = [Prayer.fajr, Prayer.sunrise, Prayer.dhuhr, Prayer.asr, Prayer.maghrib, Prayer.isha];
const obligatoryPrayers = [Prayer.fajr, Prayer.dhuhr, Prayer.asr, Prayer.maghrib, Prayer.isha];

CalculationMethod prayerMethod(String key) {
  switch (key) {
    case 'mwl': return CalculationMethod.muslim_world_league;
    case 'karachi': return CalculationMethod.karachi;
    case 'northAmerica': return CalculationMethod.north_america;
    case 'makkah': return CalculationMethod.umm_al_qura;
    default: return CalculationMethod.egyptian;
  }
}
Map<Prayer, DateTime> prayerSchedule(double lat, double lon, DateTime date, String method, bool hanafi) {
  final params = prayerMethod(method).getParameters();
  params.madhab = hanafi ? Madhab.hanafi : Madhab.shafi;
  final p = PrayerTimes(Coordinates(lat, lon), DateComponents.from(date), params);
  return {Prayer.fajr:p.fajr, Prayer.sunrise:p.sunrise, Prayer.dhuhr:p.dhuhr, Prayer.asr:p.asr, Prayer.maghrib:p.maghrib, Prayer.isha:p.isha};
}
MapEntry<Prayer, DateTime> nextPrayer(Map<Prayer, DateTime> today, Map<Prayer, DateTime> tomorrow, DateTime now) {
  for (final p in obligatoryPrayers) {
    final value = today[p]!;
    if (value.isAfter(now)) return MapEntry(p, value);
  }
  return MapEntry(Prayer.fajr, tomorrow[Prayer.fajr]!);
}
double compassDelta(double bearing, double heading, {double declination = 0}) =>
    ((bearing - heading - declination + 540) % 360) - 180;
