import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum LocationState { idle, loading, ready, disabled, denied, deniedForever, unavailable }

class NoorLocation extends ChangeNotifier {
  NoorLocation(this.prefs) {
    latitude = prefs.getDouble('latitude');
    longitude = prefs.getDouble('longitude');
    manual = prefs.getBool('manual_location') ?? false;
    city = prefs.getString('location_city');
    if (!hasCoordinates) { latitude = null; longitude = null; }
  }
  final SharedPreferences prefs;
  double? latitude, longitude;
  String? city;
  bool manual = false, cached = true;
  LocationState state = LocationState.idle;
  bool _disposed = false;
  int _generation = 0;
  bool get hasCoordinates => latitude != null && longitude != null &&
      latitude!.isFinite && longitude!.isFinite &&
      latitude!.abs() <= 90 && longitude!.abs() <= 180;
  bool get loading => state == LocationState.loading;
  void _notify() { if (!_disposed) notifyListeners(); }
  bool _current(int generation) => !_disposed && generation == _generation;

  Future<void> refresh({bool requestPermission = true}) async {
    if (loading || _disposed) return;
    if (manual && !requestPermission) { state = LocationState.ready; _notify(); return; }
    final generation = ++_generation;
    state = LocationState.loading;
    _notify();
    try {
      if (!await Geolocator.isLocationServiceEnabled().timeout(const Duration(seconds: 4))) {
        if (_current(generation)) state = LocationState.disabled;
        return;
      }
      var permission = await Geolocator.checkPermission().timeout(const Duration(seconds: 4));
      if (permission == LocationPermission.denied && requestPermission) {
        permission = await Geolocator.requestPermission().timeout(const Duration(seconds: 18));
      }
      if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever ||
          permission == LocationPermission.unableToDetermine) {
        if (_current(generation)) state = permission == LocationPermission.deniedForever ? LocationState.deniedForever : LocationState.denied;
        return;
      }
      if (!_current(generation)) return;
      try {
        final last = await Geolocator.getLastKnownPosition().timeout(const Duration(seconds: 3));
        if (_current(generation) && last != null && !hasCoordinates) {
          latitude = last.latitude; longitude = last.longitude; cached = true; city = null; _notify();
        }
      } catch (_) { /* A fresh fix may still be available. */ }
      final position = await Geolocator.getCurrentPosition(locationSettings:
        const LocationSettings(accuracy: LocationAccuracy.medium, timeLimit: Duration(seconds: 10)))
        .timeout(const Duration(seconds: 12));
      if (!_current(generation)) return;
      latitude = position.latitude; longitude = position.longitude;
      manual = false; cached = false; city = null;
      state = LocationState.ready;
      await _persist();
    } catch (_) {
      if (_current(generation)) state = LocationState.unavailable;
    } finally {
      if (_current(generation)) _notify();
    }
  }

  Future<void> selectCity(String name, double lat, double lon) async {
    if (!lat.isFinite || !lon.isFinite || lat.abs() > 90 || lon.abs() > 180) {
      throw ArgumentError('Invalid location');
    }
    ++_generation;
    latitude = lat; longitude = lon; city = name; manual = true; cached = false;
    state = LocationState.ready; _notify();
    await _persist();
  }
  Future<void> _persist() async {
    await prefs.setDouble('latitude', latitude!);
    await prefs.setDouble('longitude', longitude!);
    await prefs.setBool('manual_location', manual);
    if (city == null) { await prefs.remove('location_city'); } else { await prefs.setString('location_city', city!); }
  }
  @override
  void dispose() { _disposed = true; ++_generation; super.dispose(); }
}
