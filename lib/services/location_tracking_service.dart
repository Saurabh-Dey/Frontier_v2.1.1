import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter/widgets.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:vibration/vibration.dart';
import 'package:flutter_background_service/flutter_background_service.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:test/config/url.dart';

class LocationTrackingService {
  static final LocationTrackingService _instance = LocationTrackingService._internal();
  factory LocationTrackingService() => _instance;
  LocationTrackingService._internal();

  final FlutterSecureStorage _storage = const FlutterSecureStorage();
  final String _offlineKey = 'offline_locations';
  final String _apiUrl = '$baseUrl/save-activities';

  // Tracks whether repeating vibration is currently active
  bool _isVibrating = false;
  bool _isDutyActiveCached = false;

  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;
  StreamSubscription<ServiceStatus>? _serviceStatusSubscription;

  /// Check whether duty is currently started and active
  Future<bool> isDutyActive() async {
    try {
      final value = await _storage.read(key: 'isDutyStarted');
      if (value != null) {
        _isDutyActiveCached = value == 'true';
      }
      return _isDutyActiveCached;
    } catch (e) {
      print('[LocationService] Error checking duty status: $e');
      return _isDutyActiveCached;
    }
  }

  /// Cancels any active repeating vibration
  Future<void> cancelVibration() async {
    _isVibrating = false;
    try {
      await Vibration.cancel();
    } catch (_) {}
  }

  /// Call this whenever duty starts or ends to keep storage, background service,
  /// and vibration in sync across the app.
  static Future<void> updateDutyStatus(bool isDutyStarted) async {
    const storage = FlutterSecureStorage();
    await storage.write(key: 'isDutyStarted', value: isDutyStarted.toString());

    if (!isDutyStarted) {
      try {
        await Vibration.cancel();
      } catch (_) {}
    }

    final service = FlutterBackgroundService();
    try {
      if (await service.isRunning()) {
        service.invoke('updateDutyStatus', {'isDutyStarted': isDutyStarted});
        if (!isDutyStarted) {
          service.invoke('stopVibration');
        }
      } else if (isDutyStarted) {
        String? userId = await storage.read(key: 'user_id');
        if (userId != null && userId.isNotEmpty) {
          await initializeBackgroundService(userId);
        }
      }
    } catch (e) {
      print('[LocationService] Error updating background service duty status: $e');
    }
  }

  void initialize(String userId, ServiceInstance service) async {
    _isDutyActiveCached = await isDutyActive();

    // Listen for duty status updates sent from the UI isolate
    service.on('updateDutyStatus').listen((Map<String, dynamic>? event) async {
      final bool? isDutyStarted = event?['isDutyStarted'];
      print('[LocationService] Received updateDutyStatus event: $isDutyStarted');
      if (isDutyStarted != null) {
        _isDutyActiveCached = isDutyStarted;
        if (!isDutyStarted) {
          await cancelVibration();
          if (service is AndroidServiceInstance) {
            service.setForegroundNotificationInfo(
              title: 'Location Service',
              content: 'Duty is currently inactive.',
            );
          }
        } else {
          if (service is AndroidServiceInstance) {
            service.setForegroundNotificationInfo(
              title: 'Location Service',
              content: 'Tracking your location in the background.',
            );
          }
          String latestUserId = await _storage.read(key: 'current_user_id') ?? userId;
          await checkPermissionsAndGetLocation(latestUserId, service);
        }
      }
    });

    service.on('stopVibration').listen((_) async {
      await cancelVibration();
    });

    _connectivitySubscription = Connectivity().onConnectivityChanged.listen((List<ConnectivityResult> results) {
      if (!results.contains(ConnectivityResult.none)) {
        _syncOfflineLocations();
      }
    });

    // Stream listener — fires when user toggles location on/off
    _serviceStatusSubscription = Geolocator.getServiceStatusStream().listen((ServiceStatus status) async {
      final bool dutyOn = await isDutyActive();
      if (!dutyOn) {
        // Duty is ended — do NOT alert or vibrate
        await cancelVibration();
        return;
      }

      if (status == ServiceStatus.disabled) {
        await _alertUserLocationOff(service);
      } else if (status == ServiceStatus.enabled) {
        await _alertUserLocationOn(service);
      }
    });
  }

  void dispose() {
    _connectivitySubscription?.cancel();
    _serviceStatusSubscription?.cancel();
    cancelVibration();
  }

  /// Starts a REPEATING vibration when location is OFF.
  /// Uses _isVibrating flag to prevent multiple concurrent vibrations.
  /// If duty has ended, it will NOT vibrate and cancels any ongoing vibration.
  Future<void> _alertUserLocationOff(ServiceInstance service) async {
    final bool dutyOn = await isDutyActive();
    if (!dutyOn) {
      await cancelVibration();
      return;
    }

    if (!_isVibrating) {
      _isVibrating = true;
      try {
        if (await Vibration.hasVibrator()) {
          // Pattern: vibrate 800ms → pause 1000ms, repeat indefinitely
          Vibration.vibrate(
            pattern: [0, 800, 1000],
            repeat: 0,
          );
        }
      } catch (_) {}
    }

    // Update the persistent foreground notification
    if (service is AndroidServiceInstance) {
      service.setForegroundNotificationInfo(
        title: '⚠️ Location Disabled',
        content: 'Please enable your location to continue tracking.',
      );
    }
  }

  /// Cancels the repeating vibration when location is turned back ON.
  Future<void> _alertUserLocationOn(ServiceInstance service) async {
    await cancelVibration();

    // Restore normal notification text
    if (service is AndroidServiceInstance) {
      final bool dutyOn = await isDutyActive();
      service.setForegroundNotificationInfo(
        title: 'Location Service',
        content: dutyOn
            ? 'Tracking your location in the background.'
            : 'Duty is currently inactive.',
      );
    }
  }

  Future<bool> checkPermissionsAndGetLocation(String userId, ServiceInstance service) async {
    final bool dutyOn = await isDutyActive();
    if (!dutyOn) {
      print('[LocationService] Duty is ended/inactive. Skipping location check.');
      await cancelVibration();
      if (service is AndroidServiceInstance) {
        service.setForegroundNotificationInfo(
          title: 'Location Service',
          content: 'Duty is currently inactive.',
        );
      }
      return false;
    }

    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      await _alertUserLocationOff(service);
      return false;
    }

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) return false;
    }

    if (permission == LocationPermission.deniedForever) return false;

    // Location is ON — cancel any active vibration
    await _alertUserLocationOn(service);

    Position position = await Geolocator.getCurrentPosition();
    await _handleLocationUpdate(position, userId);
    return true;
  }

  Future<void> _handleLocationUpdate(Position position, String userId) async {
    // Format datetime as "YYYY-MM-DD HH:MM:SS" to match API expectation
    final now = DateTime.now();
    final formattedDate =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')} '
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}:${now.second.toString().padLeft(2, '0')}';

    Map<String, dynamic> payload = {
      'user_id': int.tryParse(userId) ?? userId,
      'lati': position.latitude.toString(),
      'longi': position.longitude.toString(),
      'created_at': formattedDate,
    };

    print('[LocationService] 📦 Payload: ${jsonEncode(payload)}');

    var connectivityResult = await Connectivity().checkConnectivity();
    if (!connectivityResult.contains(ConnectivityResult.none)) {
      try {
        String? token = await _storage.read(key: 'token');
        final response = await http.post(
          Uri.parse(_apiUrl),
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $token',
            'X-App-Version': '2.1.1',
          },
          body: jsonEncode(payload),
        );
        print('[LocationService] ✅ Response status: ${response.statusCode}');
        print('[LocationService] ✅ Response body: ${response.body}');
        if (response.statusCode != 200 && response.statusCode != 201) {
          print('[LocationService] ⚠️ Non-success status, saving offline.');
          await _saveOffline(payload);
        }
      } catch (e) {
        print('[LocationService] ❌ Exception: $e — saving offline.');
        await _saveOffline(payload);
      }
    } else {
      print('[LocationService] 📵 No internet — saving offline.');
      await _saveOffline(payload);
    }
  }

  Future<void> _saveOffline(Map<String, dynamic> payload) async {
    String? storedData = await _storage.read(key: _offlineKey);
    List<dynamic> locations = storedData != null ? jsonDecode(storedData) : [];
    locations.add(payload);
    await _storage.write(key: _offlineKey, value: jsonEncode(locations));
  }

  Future<void> _syncOfflineLocations() async {
    String? storedData = await _storage.read(key: _offlineKey);
    if (storedData == null) return;

    List<dynamic> locations = jsonDecode(storedData);
    if (locations.isEmpty) return;

    print('[LocationService] 🔄 Syncing ${locations.length} offline location(s)...');

    String? token = await _storage.read(key: 'token');
    List<dynamic> failedLocations = [];

    for (var payload in locations) {
      try {
        final response = await http.post(
          Uri.parse(_apiUrl),
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $token',
            'X-App-Version': '2.1.1',
          },
          body: jsonEncode(payload),
        );
        print('[LocationService] 🔄 Sync response status: ${response.statusCode}');
        print('[LocationService] 🔄 Sync response body: ${response.body}');
        if (response.statusCode != 200 && response.statusCode != 201) {
          print('[LocationService] ⚠️ Sync failed for payload: ${jsonEncode(payload)}');
          failedLocations.add(payload);
        }
      } catch (e) {
        print('[LocationService] ❌ Sync exception: $e');
        failedLocations.add(payload);
      }
    }

    if (failedLocations.isEmpty) {
      print('[LocationService] ✅ All offline locations synced successfully.');
      await _storage.delete(key: _offlineKey);
    } else {
      print('[LocationService] ⚠️ ${failedLocations.length} location(s) failed to sync, keeping offline.');
      await _storage.write(key: _offlineKey, value: jsonEncode(failedLocations));
    }
  }

  Future<int> getOfflineLocationCount() async {
    String? storedData = await _storage.read(key: _offlineKey);
    if (storedData == null) return 0;
    List<dynamic> locations = jsonDecode(storedData);
    return locations.length;
  }

  Future<bool> syncOfflineLocationsManually() async {
    var connectivityResult = await Connectivity().checkConnectivity();
    if (connectivityResult.contains(ConnectivityResult.none)) {
      return false; // No internet
    }
    await _syncOfflineLocations();
    return true;
  }
}

Future<void> initializeBackgroundService(String userId) async {
  final service = FlutterBackgroundService();

  const AndroidNotificationChannel channel = AndroidNotificationChannel(
    'location_tracking_channel',
    'Location Tracking Service',
    description: 'Tracks your location in the background.',
    importance: Importance.low,
  );

  final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
      FlutterLocalNotificationsPlugin();

  await flutterLocalNotificationsPlugin
      .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
      ?.createNotificationChannel(channel);

  await service.configure(
    androidConfiguration: AndroidConfiguration(
      onStart: onStart,
      autoStart: true,
      isForegroundMode: true,
      notificationChannelId: 'location_tracking_channel',
      initialNotificationTitle: 'Location Service',
      initialNotificationContent: 'Tracking your location in the background.',
      foregroundServiceNotificationId: 888,
      foregroundServiceTypes: [
        AndroidForegroundType.location,
        AndroidForegroundType.dataSync,
      ],
    ),
    iosConfiguration: IosConfiguration(
      autoStart: true,
      onForeground: onStart,
      onBackground: onIosBackground,
    ),
  );

  const FlutterSecureStorage().write(key: 'current_user_id', value: userId);
  service.startService();
}

Future<void> _loadTrustedCertificate() async {
  try {
    final ByteData certData =
        await rootBundle.load('assets/certs/RapidSSLG5.pem');
    SecurityContext.defaultContext.setTrustedCertificatesBytes(
      certData.buffer.asUint8List(),
    );
  } catch (e) {
    print('[LocationService] Failed to load RapidSSLG5 certificate: $e');
  }
}

@pragma('vm:entry-point')
Future<bool> onIosBackground(ServiceInstance service) async {
  WidgetsFlutterBinding.ensureInitialized();
  await _loadTrustedCertificate();
  return true;
}

@pragma('vm:entry-point')
void onStart(ServiceInstance service) async {
  WidgetsFlutterBinding.ensureInitialized();
  await _loadTrustedCertificate();

  final locationService = LocationTrackingService();
  const storage = FlutterSecureStorage();

  String userId = await storage.read(key: 'current_user_id') ?? '';
  locationService.initialize(userId, service);

  // Check duty status initially
  bool dutyOn = await locationService.isDutyActive();
  if (dutyOn) {
    // Fetch immediately on start only if duty is active
    await locationService.checkPermissionsAndGetLocation(userId, service);
  } else {
    print('[LocationService] onStart: Duty is not active. Initial location tracking skipped.');
    if (service is AndroidServiceInstance) {
      service.setForegroundNotificationInfo(
        title: 'Location Service',
        content: 'Duty is currently inactive.',
      );
    }
  }

  // Then fetch every 5 minutes
  Timer.periodic(const Duration(minutes: 5), (timer) async {
    bool isDutyOn = await locationService.isDutyActive();
    if (!isDutyOn) {
      print('[LocationService] 5-min interval: Duty is ended/inactive. Skipping location API call.');
      await locationService.cancelVibration();
      return;
    }

    String latestUserId = await storage.read(key: 'current_user_id') ?? userId;
    await locationService.checkPermissionsAndGetLocation(latestUserId, service);
  });
}
