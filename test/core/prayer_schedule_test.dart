import 'package:adhan/adhan.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noor/features/home_adhan/domain/prayer_schedule.dart';

void main(){
  test('Cairo schedule has all daily events in order',(){
    final times=prayerSchedule(30.0444,31.2357,DateTime(2026,12,22),'egyptian',false);
    expect(times.keys,orderedEquals(prayerOrder));
    for(var i=1;i<prayerOrder.length;i++){expect(times[prayerOrder[i]]!.isAfter(times[prayerOrder[i-1]]!),isTrue);}
  });
  test('next prayer after Isha is next day Fajr',(){
    final today=prayerSchedule(30.0444,31.2357,DateTime(2026,12,22),'egyptian',false);
    final tomorrow=prayerSchedule(30.0444,31.2357,DateTime(2026,12,23),'egyptian',false);
    final next=nextPrayer(today,tomorrow,today[Prayer.isha]!.add(const Duration(minutes:1)));
    expect(next.key,Prayer.fajr);expect(next.value,tomorrow[Prayer.fajr]);
  });
  test('compass compensates for phone rotation and wraps north',(){
    expect(compassDelta(130,130),0);
    expect(compassDelta(130,100),30);
    expect(compassDelta(10,350),20);
    expect(compassDelta(350,10),-20);
    expect(compassDelta(130,125,declination:5),0);
  });
}
