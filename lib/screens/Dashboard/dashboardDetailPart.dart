import 'package:flutter/cupertino.dart' show CupertinoActivityIndicator;
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:test/helper/card_helper_with_url.dart';
import 'package:test/screens/Dashboard/dashboard.dart';
import 'dart:convert';
import '../../config/url.dart';
import '../../services/location_tracking_service.dart';

class DashboardDetailPart extends StatefulWidget {
  const DashboardDetailPart({super.key});

  @override
  _DashboardDetailPartState createState() => _DashboardDetailPartState();
}

class _DashboardDetailPartState extends State<DashboardDetailPart>
    with SingleTickerProviderStateMixin {
  final _secureStorage = const FlutterSecureStorage();
  String vehicleMode = 'public';
  bool dutyStatus = false;
  bool isDutyStarted = false;
  bool isVisited = false;
  bool isLoading = false;
  bool isInitialLoading = true;
  String dutyModeFromApi = '';

  late AnimationController _modalAnimationController;
  late Animation<double> _modalFadeAnimation;
  late Animation<Offset> _modalSlideAnimation;

  @override
  void initState() {
    super.initState();

    _modalAnimationController = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );

    _modalFadeAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(
      CurvedAnimation(
        parent: _modalAnimationController,
        curve: Curves.easeInOut,
      ),
    );

    _modalSlideAnimation = Tween<Offset>(
      begin: const Offset(0.0, 0.3),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _modalAnimationController,
        curve: Curves.easeInOut,
      ),
    );

    _initializeData();
  }

  @override
  void dispose() {
    _modalAnimationController.dispose();
    super.dispose();
  }

  Future<void> _initializeData() async {
    await _loadDataFromStorage();
    await _fetchDutyActivity();
    setState(() {
      isInitialLoading = false;
    });
  }

  Future<void> _fetchDutyActivity() async {
    try {
      String? userId = await _secureStorage.read(key: 'user_id');
      String? token = await _secureStorage.read(key: 'token');

      if (userId == null || token == null) {
        print("User ID or Token not found");
        return;
      }

      String url = '$baseUrl/duty-activity';

      final response = await http.post(
        Uri.parse(url),
        headers: {
          'X-App-Version': '2.1.1',
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'user_id': userId,
        }),
      );

      print("Duty activity response: ${response.body}");

      if (response.statusCode == 200) {
        final responseBody = jsonDecode(response.body);

        if (responseBody['success'] == true) {
          bool apiIsDutyStarted =
              responseBody['data']['isDutyStarted'] ?? false;
          bool apiStatus = responseBody['data']['status'] ?? false;
          String apiDutyMode = responseBody['data']['duty_status'] ?? '';

          // ✅ Read isVisitStarted directly from API response
          bool apiIsVisitStarted =
              responseBody['data']['isVisitStarted'] ?? false;

          await _secureStorage.write(
            key: 'isDutyStarted',
            value: apiIsDutyStarted.toString(),
          );
          await LocationTrackingService.updateDutyStatus(apiIsDutyStarted);

          setState(() {
            isDutyStarted = apiIsDutyStarted;
            dutyStatus = apiStatus;
            dutyModeFromApi = apiDutyMode;
            isVisited = apiIsVisitStarted; // ✅ Set from API, not secure storage
          });

          print("Duty started from API: $apiIsDutyStarted");
          print("Duty mode from API: $apiDutyMode");
          print("Is visit started from API: $apiIsVisitStarted"); // ✅
        }
      } else {
        print('Error fetching duty activity: ${response.statusCode}');
      }
    } catch (e) {
      print('Error in _fetchDutyActivity: $e');
    }
  }

  Future<void> _printAllSecureStorageData() async {
    try {
      final allData = await _secureStorage.readAll();
      print('=== Secure Storage Data ===');
      allData.forEach((key, value) {
        print('$key: $value');
      });
      print('==========================');
    } catch (e) {
      print('Error reading secure storage: $e');
    }
  }

  Future<void> _loadDataFromStorage() async {
    String? storedVehicleMode = await _secureStorage.read(key: 'vehicle_mode');
    String? storedDutyStatus = await _secureStorage.read(key: 'duty_status');
    String? storedIsDutyStarted =
        await _secureStorage.read(key: 'isDutyStarted');

    // ✅ Removed isVisited from secure storage — now API-driven only

    setState(() {
      vehicleMode = storedVehicleMode ?? 'public';
      dutyStatus = storedDutyStatus == 'true';
      isDutyStarted = storedIsDutyStarted == 'true';
    });
  }

  void _showDutyModeDialog() {
    if (isDutyStarted) {
      _showDashboardDetailModal(
        title: 'End Duty',
        content: 'Do you want to stop your duty?',
        actions: [
          _buildModalActionButton(
            text: 'Cancel',
            color: const Color.fromARGB(255, 197, 76, 67),
            onPressed: () {
              Navigator.pop(context);
              print('Duty canceled');
            },
          ),
          _buildModalActionButton(
            text: 'End Duty',
            color: const Color.fromARGB(255, 22, 126, 26),
            onPressed: () {
              Navigator.pop(context);
              endDutyDialoge();
            },
          ),
        ],
      );
    } else {
      _showDashboardDetailModal(
        title: 'Start Duty',
        content: 'Start duty in Private or Public vehicle?',
        actions: [
          _buildModalActionButton(
            text: 'Private',
            color: Colors.blue,
            onPressed: () {
              Navigator.pop(context);
              handlePrivateDuty();
            },
          ),
          _buildModalActionButton(
            text: 'Public',
            color: Colors.green,
            onPressed: () {
              Navigator.pop(context);
              _checkLocationForPublicDuty();
            },
          ),
        ],
      );
    }
  }

  void openDutyStartDialoge() {
    _showDashboardDetailModal(
      title: 'Start Duty',
      content: 'Start duty in Private or Public vehicle?',
      actions: [
        _buildModalActionButton(
          text: 'Private',
          color: Colors.blue,
          onPressed: () {
            Navigator.pop(context);
            handlePrivateDuty();
          },
        ),
        _buildModalActionButton(
          text: 'Public',
          color: Colors.green,
          onPressed: () {
            Navigator.pop(context);
            _checkLocationForPublicDuty();
          },
        ),
      ],
    );
  }

  Future<void> _checkLocationForPublicDuty() async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      _showLocationDisabledDialog();
      return;
    }
    _showPublicDutyConfirmationDialog();
  }

  void _showLocationDisabledDialog() {
    _showDashboardDetailModal(
      title: 'Location Disabled',
      titleIcon: Icons.location_off,
      titleIconColor: Colors.redAccent,
      content:
          'Please enable your location services to start duty in public mode.',
      actions: [
        _buildModalActionButton(
          text: 'Open Settings',
          icon: Icons.settings,
          color: Colors.red,
          onPressed: () {
            Navigator.pop(context);
            Geolocator.openLocationSettings();
          },
        ),
        _buildModalActionButton(
          text: 'Cancel',
          icon: Icons.cancel,
          color: Colors.redAccent,
          textColor: Colors.redAccent,
          isOutlined: true,
          onPressed: () => Navigator.pop(context),
        ),
      ],
    );
  }

  void handlePrivateDuty() {
    print('Private Duty Started');
    Navigator.pushNamed(context, 'DutyStart');
  }

  void handlePublicDuty() {
    print('Public Duty Started');
    if (vehicleMode == 'public' && !isDutyStarted) {
      _checkLocationForPublicDuty();
    } else {
      print('Duty cannot be started as Public or dutyStatus is true');
    }
  }

  void endDutyDialoge() {
    final String mode = dutyModeFromApi.toLowerCase();

    if (mode == 'public') {
      dutyEndInPublicMode();
    } else if (mode == 'private') {
      dutyEndInPrivateMode();
    } else {
      print("Error in end duty: unknown mode '$dutyModeFromApi'");
    }
  }

  void dutyEndInPublicMode() {
    _showDashboardDetailModal(
      title: 'End Public Duty',
      content: 'Do you want to stop your duty in Public vehicle?',
      actions: [
        _buildModalActionButton(
          text: 'Cancel',
          color: const Color.fromARGB(255, 197, 76, 67),
          onPressed: () {
            Navigator.pop(context);
            print('Public Duty canceled');
          },
        ),
        _buildModalActionButton(
          text: 'End Duty',
          color: const Color.fromARGB(255, 22, 126, 26),
          onPressed: () {
            Navigator.pop(context);
            _endPublicDuty();
          },
        ),
      ],
    );
  }

  void dutyEndInPrivateMode() {
    _showDashboardDetailModal(
      title: 'End Private Duty',
      content: 'Do you want to stop your duty in Private vehicle?',
      actions: [
        _buildModalActionButton(
          text: 'Cancel',
          color: const Color.fromARGB(255, 197, 76, 67),
          onPressed: () {
            Navigator.pop(context);
            print('Private Duty canceled');
          },
        ),
        _buildModalActionButton(
          text: 'End Duty',
          color: const Color.fromARGB(255, 22, 126, 26),
          onPressed: () {
            Navigator.pop(context);
            endPrivateDuty();
          },
        ),
      ],
    );
  }

  void _showPublicDutyConfirmationDialog() {
    _showDashboardDetailModal(
      title: 'Start Public Duty',
      content: 'Do you want to start your duty in Public vehicle?',
      actions: [
        _buildModalActionButton(
          text: 'Cancel',
          color: Colors.red,
          onPressed: () {
            Navigator.pop(context);
            print('Public Duty canceled');
          },
        ),
        _buildModalActionButton(
          text: 'Start Duty',
          color: Colors.green,
          onPressed: () {
            Navigator.pop(context);
            _startPublicDuty();
          },
        ),
      ],
    );
  }

  Future<Position> _getLocation() async {
    bool serviceEnabled;
    LocationPermission permission;

    serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      return Future.error('Location services are disabled');
    }

    permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission != LocationPermission.whileInUse &&
          permission != LocationPermission.always) {
        return Future.error('Location permissions are denied');
      }
    }

    return await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high);
  }

  Future<void> _startPublicDuty() async {
    setState(() {
      isLoading = true;
    });
    try {
      String? token = await _secureStorage.read(key: 'token');

      if (token == null) {
        print("Token not found");
        return;
      }

      Position position = await _getLocation();

      String url = '$baseUrl/duty-starts';
      Map<String, String> data = {
        'duty_mode': 'public',
        'lati': position.latitude.toString(),
        'longi': position.longitude.toString(),
      };

      Map<String, String> headers = {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
        'X-App-Version': '2.1.1',
      };
      final response = await http.post(
        Uri.parse(url),
        headers: headers,
        body: jsonEncode(data),
      );

      final responseBody = jsonDecode(response.body);
      print("Public duty start response $responseBody");

      if (response.statusCode == 200) {
        await _secureStorage.write(key: 'isDutyStarted', value: 'true');
        await _secureStorage.write(key: 'vehicle_mode', value: 'public');
        await LocationTrackingService.updateDutyStatus(true);

        await _fetchDutyActivity();

        setState(() {
          vehicleMode = 'public';
          isDutyStarted = true;
        });
        _showStatusDialog(
          title: 'Success',
          message: responseBody['message'],
          isSuccess: true,
          onOk: () {
            Navigator.pushAndRemoveUntil(
              context,
              MaterialPageRoute(builder: (context) => const DashboardScreen()),
              (route) => false,
            );
          },
        );
      } else {
        _showStatusDialog(
          title: 'Error',
          message: responseBody['message'],
          isSuccess: false,
        );
      }
    } catch (e) {
      print("Error occurred: $e");
      if (e.toString().contains('Location services are disabled')) {
        _showLocationDisabledDialog();
      } else {
        _showStatusDialog(
          title: 'Error',
          message: 'An error occurred while starting duty',
          isSuccess: false,
        );
      }
    } finally {
      setState(() {
        isLoading = false;
      });
      _printAllSecureStorageData();
    }
  }

  Future<void> _endPublicDuty() async {
    setState(() {
      isLoading = true;
    });

    try {
      String? token = await _secureStorage.read(key: 'token');

      Position position = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.high);

      String url = '$baseUrl/duty-end';

      Map<String, dynamic> requestBody = {
        'lati': position.latitude,
        'longi': position.longitude,
        'duty_mode': dutyModeFromApi.toLowerCase(),
      };

      final response = await http.post(
        Uri.parse(url),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
          'X-App-Version': '2.1.1',
        },
        body: json.encode(requestBody),
      );

      final responseBody = jsonDecode(response.body);

      if (response.statusCode == 200) {
        print('Duty ended successfully!');
        _showStatusDialog(
          title: 'Success',
          message: responseBody['message'],
          isSuccess: true,
        );

        await _secureStorage.delete(key: 'vehicle_mode');
        await _secureStorage.write(key: 'isDutyStarted', value: 'false');
        await LocationTrackingService.updateDutyStatus(false);

        await _fetchDutyActivity();

        setState(() {
          vehicleMode = '';
          isDutyStarted = false;
          dutyModeFromApi = '';
        });
      } else {
        print('Error ending duty: ${response.body}');
        _showStatusDialog(
          title: 'Error',
          message: 'Error ending duty',
          isSuccess: false,
        );
      }
    } catch (e) {
      print('Error: $e');
      _showStatusDialog(
        title: 'Error',
        message: 'An error occurred',
        isSuccess: false,
      );
    } finally {
      setState(() {
        isLoading = false;
      });
      _printAllSecureStorageData();
    }
  }

  void endPrivateDuty() {
    print('Navigating to PrivateModeScreen for private duty end');
    Navigator.pushNamed(context, 'PrivateModeScreen');
  }

  void showAlreadyVisitedDialog() {
    _showDashboardDetailModal(
      title: 'Alert',
      titleColor: Colors.red,
      content: 'You are not allowed to go off duty during a visit!',
      contentColor: Colors.red,
      actions: [
        _buildModalActionButton(
          text: 'OK',
          color: Colors.blue,
          onPressed: () => Navigator.pop(context),
        ),
      ],
    );
  }

  void _showDashboardDetailModal({
    required String title,
    required String content,
    required List<Widget> actions,
    IconData? titleIcon,
    Color? titleIconColor,
    Color? titleColor,
    Color? contentColor,
  }) {
    _modalAnimationController.reset();

    showDialog(
      context: context,
      barrierColor: Colors.black54,
      barrierDismissible: true,
      builder: (BuildContext context) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _modalAnimationController.forward();
        });

        return SlideTransition(
          position: _modalSlideAnimation,
          child: FadeTransition(
            opacity: _modalFadeAnimation,
            child: Dialog(
              backgroundColor: Colors.transparent,
              elevation: 0,
              insetPadding: const EdgeInsets.all(24),
              child: Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.grey.shade200),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.grey.withOpacity(0.1),
                      blurRadius: 10,
                      spreadRadius: 2,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 3,
                          height: 16,
                          decoration: BoxDecoration(
                            color: titleColor ?? const Color(0xffDD2026),
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                        const SizedBox(width: 8),
                        if (titleIcon != null) ...[
                          Icon(
                            titleIcon,
                            color: titleIconColor ?? Colors.black87,
                            size: 22,
                          ),
                          const SizedBox(width: 8),
                        ],
                        Expanded(
                          child: Text(
                            title,
                            style: TextStyle(
                              color: titleColor ?? Colors.black87,
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.3,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: Text(
                        content,
                        style: TextStyle(
                          color: contentColor ?? Colors.grey.shade700,
                          fontSize: 13,
                          fontWeight: FontWeight.w400,
                          height: 1.5,
                        ),
                        textAlign: TextAlign.left,
                      ),
                    ),
                    const SizedBox(height: 20),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: actions,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  void _showStatusDialog({
    required String title,
    required String message,
    required bool isSuccess,
    VoidCallback? onOk,
  }) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(
            children: [
              Icon(
                isSuccess ? Icons.check_circle : Icons.error,
                color: isSuccess ? Colors.green : const Color(0xFFDD2026),
                size: 28,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                      fontWeight: FontWeight.bold, fontSize: 18),
                ),
              ),
            ],
          ),
          content: Text(message, style: const TextStyle(fontSize: 15)),
          actions: [
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor:
                    isSuccess ? Colors.green : const Color(0xFFDD2026),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8)),
              ),
              onPressed: () {
                Navigator.of(context).pop();
                if (onOk != null) onOk();
              },
              child: const Text('OK',
                  style: TextStyle(
                      color: Colors.white, fontWeight: FontWeight.bold)),
            ),
          ],
        );
      },
    );
  }

  Widget _buildModalActionButton({
    required String text,
    required Color color,
    required VoidCallback onPressed,
    IconData? icon,
    Color? textColor,
    bool isOutlined = false,
  }) {
    if (isOutlined) {
      return Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: OutlinedButton(
            onPressed: onPressed,
            style: OutlinedButton.styleFrom(
              side: BorderSide(color: color, width: 1.5),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 20, color: textColor ?? color),
                  const SizedBox(width: 8),
                ],
                Text(
                  text,
                  style: TextStyle(
                    color: textColor ?? color,
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: ElevatedButton(
          onPressed: onPressed,
          style: ElevatedButton.styleFrom(
            backgroundColor: color,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            elevation: 0,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 20, color: Colors.white),
                const SizedBox(width: 8),
              ],
              Text(
                text,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildShimmerCard() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.1),
            blurRadius: 8,
            spreadRadius: 2,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              color: Colors.grey[200],
              borderRadius: BorderRadius.circular(25),
            ),
          ),
          const SizedBox(height: 12),
          Container(
            width: 80,
            height: 16,
            decoration: BoxDecoration(
              color: Colors.grey[200],
              borderRadius: BorderRadius.circular(8),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (isInitialLoading) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                margin: const EdgeInsets.only(bottom: 18),
                decoration: BoxDecoration(
                  color: Colors.grey[300],
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Row(
              children: [
                Container(
                  width: 3,
                  height: 14,
                  decoration: BoxDecoration(
                    color: const Color(0xffDD2026),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(width: 8),
                const Text(
                  'Quick Actions',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: Colors.black87,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                crossAxisSpacing: 10.0,
                mainAxisSpacing: 10.0,
                childAspectRatio: 1.0,
              ),
              itemCount: 3,
              itemBuilder: (context, index) => _buildShimmerCard(),
            ),
          ],
        ),
      );
    }

    List<Map<String, dynamic>> cardData = [
      {
        'icon': Icons.work,
        'title': isDutyStarted ? 'Duty Off' : 'Duty On',
        'color': isDutyStarted ? Colors.red : Colors.green,
        'destination': '',
      },
      {
        'icon': Icons.people,
        'title': 'Team',
        'color': Colors.blue,
        'destination': 'MyTeam',
      },
    ];

    if (isDutyStarted) {
      cardData.add({
        'icon': Icons.directions_walk_outlined,
        'title': 'Visit',
        'color': Colors.orange,
        'destination': 'Visit',
      });
    }

    Widget buildGridItem(int index, Map<String, dynamic> item) {
      if (item['title'] == 'Duty On') {
        return GestureDetector(
          onTap: isLoading ? null : openDutyStartDialoge,
          child: buildCardWithUrl(
            context,
            item['icon'],
            item['title'],
            item['color'],
            item['destination'],
            () => isLoading ? null : openDutyStartDialoge(),
          ),
        );
      } else if (item['title'] == 'Duty Off') {
        // ✅ isVisited is now set from API's isVisitStarted field
        if (isVisited) {
          return buildCardWithUrl(
            context,
            item['icon'],
            item['title'],
            Colors.grey,
            item['destination'],
            () => showAlreadyVisitedDialog(),
          );
        } else {
          return GestureDetector(
            onTap: isLoading ? null : endDutyDialoge,
            child: buildCardWithUrl(
              context,
              item['icon'],
              item['title'],
              item['color'],
              item['destination'],
              () => isLoading ? null : endDutyDialoge(),
            ),
          );
        }
      } else {
        return buildCardWithUrl(
          context,
          item['icon'],
          item['title'],
          item['color'],
          item['destination'],
        );
      }
    }

    return Stack(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 18),
                  decoration: BoxDecoration(
                    color: Colors.grey[300],
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Row(
                children: [
                  Container(
                    width: 3,
                    height: 14,
                    decoration: BoxDecoration(
                      color: const Color(0xffDD2026),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Text(
                    'Quick Actions',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: Colors.black87,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  crossAxisSpacing: 10.0,
                  mainAxisSpacing: 10.0,
                  childAspectRatio: 1.0,
                ),
                itemCount: cardData.length,
                itemBuilder: (context, index) =>
                    buildGridItem(index, cardData[index]),
              ),
            ],
          ),
        ),
        if (isLoading)
          Positioned.fill(
            child: ClipRRect(
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(16)),
              child: Container(
                color: Colors.white,
                child: Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const CupertinoActivityIndicator(
                        radius: 18,
                        color: Color(0xffDD2026),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        'Please wait...',
                        style: TextStyle(
                          fontSize: 13,
                          color: Colors.grey.shade700,
                          fontWeight: FontWeight.w500,
                          letterSpacing: 0.3,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
