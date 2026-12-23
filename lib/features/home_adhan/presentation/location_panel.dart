import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import '../data/noor_location.dart';

const cities = [
  ('القاهرة', 'Cairo', 30.0444, 31.2357),
  ('الجيزة', 'Giza', 30.0131, 31.2089),
  ('الإسكندرية', 'Alexandria', 31.2001, 29.9187),
  ('أسوان', 'Aswan', 24.0889, 32.8998),
  ('مكة المكرمة', 'Makkah', 21.3891, 39.8579),
  ('المدينة المنورة', 'Madinah', 24.5247, 39.5692),
  ('لندن', 'London', 51.5074, -0.1278),
  ('دبي', 'Dubai', 25.2048, 55.2708),
  ('الرياض', 'Riyadh', 24.7136, 46.6753),
  ('نيويورك', 'New York', 40.7128, -74.0060),
];
Future<void> chooseLocation(BuildContext context, NoorLocation location, bool ar) async {
  await showModalBottomSheet<void>(context: context, isScrollControlled: true, showDragHandle: true,
    builder: (ctx) => SafeArea(child: SizedBox(height: MediaQuery.sizeOf(ctx).height * .72,
      child: ListView(padding: const EdgeInsets.all(18), children: [
        Text(ar ? 'اختر موقعك' : 'Choose your location', style: Theme.of(ctx).textTheme.headlineSmall),
        const SizedBox(height: 8),
        ListTile(leading: const Icon(Icons.my_location), title: Text(ar ? 'استخدم GPS' : 'Use GPS'),
          subtitle: Text(ar ? 'الموقع الحالي للهاتف' : 'Current device location'),
          onTap: () { Navigator.pop(ctx); location.refresh(); }),
        if (location.state == LocationState.deniedForever)
          ListTile(leading: const Icon(Icons.settings), title: Text(ar ? 'أذونات التطبيق' : 'App permissions'),
            onTap: () { Navigator.pop(ctx); Geolocator.openAppSettings(); }),
        if (location.state == LocationState.disabled)
          ListTile(leading: const Icon(Icons.gps_off), title: Text(ar ? 'تشغيل خدمة الموقع' : 'Enable location service'),
            onTap: () { Navigator.pop(ctx); Geolocator.openLocationSettings(); }),
        const Divider(),
        Text(ar ? 'اختيار مدينة يدوياً (التوقيت حسب منطقة الهاتف الزمنية)' : 'Manual city (times use the phone time zone)'),
        for (final c in cities)
          ListTile(leading: const Icon(Icons.location_city_outlined), title: Text(ar ? c.$1 : c.$2),
            onTap: () { Navigator.pop(ctx); location.selectCity(c.$2, c.$3, c.$4); }),
        ListTile(leading: const Icon(Icons.edit_location_alt_outlined), title: Text(ar ? 'إحداثيات يدوية' : 'Manual coordinates'),
          onTap: () async {
            Navigator.pop(ctx);
            if (!context.mounted) return;
            final result = await showDialog<(double,double)>(context: context, builder: (_) => _CoordinateDialog(ar: ar));
            if (result != null) await location.selectCity('Manual', result.$1, result.$2);
          }),
      ]),
    )));
}
class _CoordinateDialog extends StatefulWidget {
  const _CoordinateDialog({required this.ar});
  final bool ar;
  @override State<_CoordinateDialog> createState() => _CoordinateDialogState();
}
class _CoordinateDialogState extends State<_CoordinateDialog> {
  final lat = TextEditingController(), lon = TextEditingController();
  final form = GlobalKey<FormState>();
  @override void dispose() { lat.dispose(); lon.dispose(); super.dispose(); }
  String? validate(String? v, double max) {
    final n = double.tryParse(v ?? '');
    return n == null || !n.isFinite || n.abs() > max ? (widget.ar ? 'قيمة غير صالحة' : 'Invalid value') : null;
  }
  @override Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.ar ? 'إحداثيات الموقع' : 'Location coordinates'),
    content: Form(key: form, child: Column(mainAxisSize: MainAxisSize.min, children: [
      TextFormField(controller: lat, decoration: InputDecoration(labelText: widget.ar ? 'خط العرض' : 'Latitude'),
        keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true), validator: (v) => validate(v, 90)),
      TextFormField(controller: lon, decoration: InputDecoration(labelText: widget.ar ? 'خط الطول' : 'Longitude'),
        keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true), validator: (v) => validate(v, 180)),
    ])), actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: Text(widget.ar ? 'إلغاء' : 'Cancel')),
      FilledButton(onPressed: () { if (form.currentState!.validate()) Navigator.pop(context, (double.parse(lat.text), double.parse(lon.text))); },
        child: Text(widget.ar ? 'حفظ' : 'Save'))
    ]);
}
String locationLabel(NoorLocation loc, bool ar) {
  if (loc.manual) {
    for (final c in cities) { if (loc.city == c.$2) return ar ? c.$1 : c.$2; }
    return ar ? 'موقع يدوي' : 'Manual location';
  }
  if (loc.hasCoordinates) return loc.cached ? (ar ? 'آخر موقع معروف' : 'Last known location') : (ar ? 'موقع GPS' : 'GPS location');
  return ar ? 'الموقع غير محدد' : 'Location not set';
}
String? locationIssue(NoorLocation loc, bool ar) {
  switch (loc.state) {
    case LocationState.disabled: return ar ? 'خدمة الموقع متوقفة. يمكنك تحديد مدينة يدوياً.' : 'Location services are off. Choose a city manually.';
    case LocationState.denied:
    case LocationState.deniedForever: return ar ? 'لم يُمنح إذن الموقع. اختر مدينة أو عدّل الأذونات.' : 'Location permission not granted. Choose a city or change permissions.';
    case LocationState.unavailable: return ar ? 'تعذر الحصول على موقع جديد. جرّب GPS أو اختر مدينة.' : 'Could not obtain a new location. Retry GPS or choose a city.';
    default: return null;
  }
}
