import 'dart:math' as math;

/// Initial great-circle bearing from the supplied coordinates to the Kaaba.
/// This is a geographical bearing, not a compass sensor reading.
double qiblaBearing(double latitude, double longitude) {
  if (!latitude.isFinite || !longitude.isFinite || latitude.abs() > 90 || longitude.abs() > 180) {
    throw ArgumentError('Invalid coordinates');
  }
  const rad = math.pi / 180;
  final lat = latitude * rad;
  final kaabaLat = 21.4225 * rad;
  final delta = (39.8262 - longitude) * rad;
  final y = math.sin(delta);
  final x = math.cos(lat) * math.tan(kaabaLat) - math.sin(lat) * math.cos(delta);
  return (math.atan2(y, x) / rad + 360) % 360;
}
