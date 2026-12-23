import 'package:flutter_test/flutter_test.dart';
import 'package:noor/features/home_adhan/domain/qibla.dart';

void main() {
  test('London bearing is southeast', () {
    expect(qiblaBearing(51.5074, -0.1278), closeTo(119, 2));
  });
  test('rejects invalid coordinates', () {
    expect(() => qiblaBearing(91, 0), throwsArgumentError);
  });
  test('normalizes bearing', () {
    final bearing = qiblaBearing(-33.8688, 151.2093);
    expect(bearing, inInclusiveRange(0, 360));
  });
}
