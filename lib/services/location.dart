import 'package:geolocator/geolocator.dart';

/// 휴대폰의 대략적인 위치 (소수점 둘째 자리, 약 1km 단위). 권한이 없거나 꺼져 있으면 null.
Future<({double lat, double lng})?> coarseLocation() async {
  if (!await Geolocator.isLocationServiceEnabled()) return null;
  var perm = await Geolocator.checkPermission();
  if (perm == LocationPermission.denied) perm = await Geolocator.requestPermission();
  if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) return null;
  final p = await Geolocator.getCurrentPosition(
    locationSettings: const LocationSettings(accuracy: LocationAccuracy.low, timeLimit: Duration(seconds: 15)),
  );
  double round(double v) => (v * 100).roundToDouble() / 100;
  return (lat: round(p.latitude), lng: round(p.longitude));
}
