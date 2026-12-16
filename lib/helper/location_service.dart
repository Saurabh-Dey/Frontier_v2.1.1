// location_service.dart
import 'package:geolocator/geolocator.dart';

Future<Position> getLocation() async {
  // Check if location services are enabled
  bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
  if (!serviceEnabled) {
    throw 'Location services are disabled.';
  }

  // Request location permission
  LocationPermission permission = await Geolocator.requestPermission();
  if (permission == LocationPermission.denied) {
    throw 'Location permission denied.';
  }

  if (permission == LocationPermission.deniedForever) {
    throw 'Location permission permanently denied.';
  }

  // Get the current position
  Position position = await Geolocator.getCurrentPosition(
    desiredAccuracy: LocationAccuracy.high,
  );

  return position;
}
