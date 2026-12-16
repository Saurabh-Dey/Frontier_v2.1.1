import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:geolocator/geolocator.dart';
import 'package:share_plus/share_plus.dart';
import 'dart:ui' as ui;
import 'dart:typed_data';
import 'package:flutter/rendering.dart';
import 'dart:io';
import 'dart:convert';
import 'package:path_provider/path_provider.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:syncfusion_flutter_charts/charts.dart'
    hide Position, CornerStyle;
import 'package:syncfusion_flutter_gauges/gauges.dart';
import 'package:shimmer/shimmer.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart' hide ServiceStatus;
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart' as path_helper;
import 'package:test/screens/Dashboard/dashboardDetailPart.dart';
import 'package:test/widgets/custom_drawer.dart';
import 'package:test/components/VisitSummary/customer_visit_summary.dart';
import 'package:test/components/VisitSummary/ihb_visit_summary.dart';
import 'package:test/components/VisitSummary/influencer_visit_summary.dart';
import 'package:test/components/VisitSummary/prospective_visit_summary.dart';
import 'package:test/helper/language_helper.dart';
import 'package:test/screens/Help/ai_chat_modal.dart';
import 'package:test/config/url.dart';
import 'package:url_launcher/url_launcher.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});
  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final _storage = const FlutterSecureStorage();
  final ImagePicker _picker = ImagePicker();
  bool isLoading = true;
  String errorMessage = '';

  // User profile data
  String userName = '';
  String designation = '';
  List<String> districts = [];

  // Profile image data
  Uint8List? _profileImageBytes;
  bool _isSavingImage = false;
  Database? _database;

  // Sales target data
  // double salesGoal = 0;
  // double salesAchievement = 0;
  // String salesMonthName = '';

  // Visit target data
  // double visitGoal = 0;
  // double visitAchievement = 0;
  // String visitMonthName = '';

  // Visit count data
  int customerVisits = 0;
  int influencerVisits = 0;
  int newCustomerVisits = 0;
  int ihbVisits = 0;
  String selectedVisitMonth = 'Monthly';

  // Chart data
  List<ChartData> chartData = [];
  List<String> chartMonths = [];

  // Achievement tab
  // int _selectedAchTab = 0;

  // Location service stream
  StreamSubscription<ServiceStatus>? _locationStatusSubscription;
  bool _locationDialogVisible = false;

  @override
  void initState() {
    super.initState();
    _initDatabase().then((_) => _fetchDashboardData());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkLocationEnabled();
      // Listen for real-time location on/off changes
      _locationStatusSubscription =
          Geolocator.getServiceStatusStream().listen((ServiceStatus status) {
        if (!mounted) return;
        if (status == ServiceStatus.disabled && !_locationDialogVisible) {
          _showEnableLocationDialog();
        } else if (status == ServiceStatus.enabled && _locationDialogVisible) {
          // Auto-close the dialog if the user turns location back on
          _locationDialogVisible = false;
          Navigator.of(context, rootNavigator: true).maybePop();
        }
      });
    });
  }

  @override
  void dispose() {
    _locationStatusSubscription?.cancel();
    super.dispose();
  }

  Future<void> _checkLocationEnabled() async {
    final bool enabled = await Geolocator.isLocationServiceEnabled();
    if (!enabled && mounted) {
      _showEnableLocationDialog();
    }
  }

  void _showEnableLocationDialog() {
    _locationDialogVisible = true;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext ctx) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16)),
          title: const Row(
            children: [
              Icon(Icons.location_off, color: Color(0xFFDD2026), size: 28),
              SizedBox(width: 8),
              Text(
                'Location Disabled',
                style: TextStyle(
                    fontWeight: FontWeight.bold, fontSize: 18),
              ),
            ],
          ),
          content: const Text(
            'Location must be enabled to use the app.',
            style: TextStyle(fontSize: 15, color: Colors.black87),
          ),
          actions: [
            TextButton(
              onPressed: () {
                _locationDialogVisible = false;
                Navigator.of(ctx).pop();
              },
              child: const Text(
                'Cancel',
                style: TextStyle(color: Colors.grey),
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFDD2026),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8)),
              ),
              onPressed: () async {
                _locationDialogVisible = false;
                Navigator.of(ctx).pop();
                await Geolocator.openLocationSettings();
              },
              child: const Text(
                'Enable Location',
                style: TextStyle(
                    color: Colors.white, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        );
      },
    );
  }

  // ── SQLite Database for Profile Image ──
  Future<void> _initDatabase() async {
    try {
      final databasePath = await getDatabasesPath();
      final dbPath = path_helper.join(databasePath, 'profile_database.db');
      _database =
          await openDatabase(dbPath, version: 1, onCreate: (db, version) async {
        await db.execute(
            'CREATE TABLE profile_images(id INTEGER PRIMARY KEY AUTOINCREMENT, user_id TEXT NOT NULL, image_data BLOB NOT NULL, created_at TEXT NOT NULL)');
      });
      await _loadStoredProfileImage();
    } catch (e) {
      print('Error initializing database: $e');
    }
  }

  Future<void> _loadStoredProfileImage() async {
    if (_database == null) return;
    try {
      final userId = await _storage.read(key: 'user_id');
      if (userId == null) return;
      final maps = await _database!.query('profile_images',
          where: 'user_id = ?',
          whereArgs: [userId],
          orderBy: 'created_at DESC',
          limit: 1);
      if (maps.isNotEmpty) {
        final imageData = maps.first['image_data'] as Uint8List?;
        if (imageData != null) setState(() => _profileImageBytes = imageData);
      }
    } catch (e) {
      print('Error loading profile image: $e');
    }
  }

  Future<void> _saveProfileImage(Uint8List imageBytes) async {
    if (_database == null) return;
    try {
      final userId = await _storage.read(key: 'user_id');
      if (userId == null) throw Exception('User ID not found');
      await _database!
          .delete('profile_images', where: 'user_id = ?', whereArgs: [userId]);
      await _database!.insert(
          'profile_images',
          {
            'user_id': userId,
            'image_data': imageBytes,
            'created_at': DateTime.now().toIso8601String()
          },
          conflictAlgorithm: ConflictAlgorithm.replace);
      _showSnackBar('Profile photo saved successfully', Colors.black87);
      await _loadStoredProfileImage();
    } catch (e) {
      _showSnackBar('Failed to save image: $e', Colors.redAccent);
    }
  }

  Future<void> _removeProfileImage() async {
    if (_database == null) return;
    try {
      final userId = await _storage.read(key: 'user_id');
      if (userId == null) return;
      await _database!
          .delete('profile_images', where: 'user_id = ?', whereArgs: [userId]);
      setState(() => _profileImageBytes = null);
      _showSnackBar('Profile photo removed', Colors.black87);
    } catch (e) {
      _showSnackBar('Failed to remove image: $e', Colors.redAccent);
    }
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      if (source == ImageSource.camera) {
        final status = await Permission.camera.request();
        if (!status.isGranted) {
          _showSnackBar('Camera permission is required', Colors.redAccent);
          return;
        }
      }
      final XFile? pickedFile = await _picker.pickImage(
          source: source, maxWidth: 800, maxHeight: 800, imageQuality: 85);
      if (pickedFile != null) {
        setState(() => _isSavingImage = true);
        final imageBytes = await File(pickedFile.path).readAsBytes();
        setState(() => _profileImageBytes = imageBytes);
        await _saveProfileImage(imageBytes);
        setState(() => _isSavingImage = false);
      }
    } catch (e) {
      setState(() => _isSavingImage = false);
      _showSnackBar('Failed to pick image: $e', Colors.redAccent);
    }
  }

  void _showSnackBar(String message, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(message),
      backgroundColor: color,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
    ));
  }

  void _showImageSourceBottomSheet() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (ctx) => Container(
        padding: const EdgeInsets.all(20),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                  color: Colors.grey[300],
                  borderRadius: BorderRadius.circular(2))),
          const SizedBox(height: 18),
          const Text('Profile Photo',
              style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.3)),
          const SizedBox(height: 20),
          Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
            _imageSourceOption(
                Icons.camera_alt_outlined, 'Camera', Colors.black87, () {
              Navigator.pop(ctx);
              _pickImage(ImageSource.camera);
            }),
            _imageSourceOption(
                Icons.photo_library_outlined, 'Gallery', Colors.black87, () {
              Navigator.pop(ctx);
              _pickImage(ImageSource.gallery);
            }),
            if (_profileImageBytes != null)
              _imageSourceOption(
                  Icons.delete_outline, 'Remove', Colors.redAccent, () {
                Navigator.pop(ctx);
                _removeProfileImage();
              }),
          ]),
          const SizedBox(height: 20),
        ]),
      ),
    );
  }

  List<String> _getPrevious6Months() {
    const List<String> monthNames = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    List<String> result = [];
    DateTime now = DateTime.now();
    for (int i = 0; i < 6; i++) {
      int monthIndex = now.month - 1 - i;
      int year = now.year;
      while (monthIndex < 0) {
        monthIndex += 12;
        year--;
      }
      result.add('${monthNames[monthIndex]} $year');
    }
    return result;
  }

  String? _getSelectedYrMo() {
    if (selectedVisitMonth == 'Monthly') return null;
    List<String> parts = selectedVisitMonth.split(' ');
    if (parts.length == 2) {
      const List<String> monthNames = [
        'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
      ];
      int monthNum = monthNames.indexOf(parts[0]) + 1;
      String formattedMonth = monthNum.toString().padLeft(2, '0');
      return '${parts[1]}-$formattedMonth';
    }
    return null;
  }

  Future<void> _fetchMonthlyVisitCount(String period) async {
    try {
      final token = await _storage.read(key: 'token');
      final userId = await _storage.read(key: 'user_id');
      if (token == null || userId == null) return;

      Map<String, dynamic> body = {'user_id': userId};
      if (period != 'Monthly') {
        List<String> parts = period.split(' ');
        if (parts.length == 2) {
          const List<String> monthNames = [
            'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
          ];
          int monthNum = monthNames.indexOf(parts[0]) + 1;
          String formattedMonth = monthNum.toString().padLeft(2, '0');
          body['yrMo'] = '${parts[1]}-$formattedMonth';
        }
      }

      final response = await http.post(
        Uri.parse('$baseUrl/monthly-count'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
          'X-App-Version': '2.1.1',
        },
        body: jsonEncode(body),
      );
      print('Monthly Count Response: ${response.body}');

      if (response.statusCode == 200) {
        final res = jsonDecode(response.body);
        if (res['success'] == true && res['data'] != null) {
          final vc = res['data']['visit-count'];
          if (vc != null) {
            setState(() {
              customerVisits = vc['customer'] ?? 0;
              influencerVisits = vc['influenser'] ?? 0;
              newCustomerVisits = vc['newCustomer'] ?? 0;
              ihbVisits = vc['ihb'] ?? 0;
            });
          }
        }
      }
    } catch (e) {
      print('Error fetching monthly count: $e');
    }
  }

  void _showMonthSelectionBottomSheet() {
    List<String> months = ['Monthly', ..._getPrevious6Months()];
    
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (ctx) => SafeArea(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                      color: Colors.grey[300],
                      borderRadius: BorderRadius.circular(2))),
              const SizedBox(height: 18),
              const Text('Select Period',
                  style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.3)),
              const SizedBox(height: 10),
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: months.length,
                  itemBuilder: (context, index) {
                    bool isSelected = selectedVisitMonth == months[index];
                    return ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 24),
                      title: Text(
                        months[index],
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                          color: isSelected ? const Color(0xffDD2026) : Colors.grey.shade800,
                        ),
                      ),
                      trailing: isSelected
                          ? const Icon(Icons.check_circle, color: Color(0xffDD2026))
                          : null,
                      onTap: () {
                        setState(() {
                          selectedVisitMonth = months[index];
                        });
                        Navigator.pop(ctx);
                        _fetchMonthlyVisitCount(months[index]);
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _imageSourceOption(
      IconData icon, String label, Color color, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Column(children: [
        Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
                color: Colors.grey.shade100,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.grey.shade200)),
            child: Icon(icon, color: color, size: 26)),
        const SizedBox(height: 6),
        Text(label,
            style: TextStyle(
                fontSize: 11,
                color: Colors.grey[600],
                fontWeight: FontWeight.w500)),
      ]),
    );
  }

  double _parseToDouble(dynamic value) {
    if (value == null) return 0.0;
    if (value is int) return value.toDouble();
    if (value is double) return value;
    if (value is String) {
      try {
        return double.parse(value);
      } catch (_) {
        return 0.0;
      }
    }
    return 0.0;
  }

  Future<void> _fetchDashboardData() async {
    try {
      final token = await _storage.read(key: 'token');
      final userId = await _storage.read(key: 'user_id');
      if (token == null || userId == null)
        throw Exception('Token/User ID not found');

      final response = await http.post(
        Uri.parse('$baseUrl/dashboard-data'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
          'X-App-Version': '2.1.1',
        },
        body: jsonEncode({'user_id': userId}),
      );

      if (response.statusCode == 200 || response.statusCode == 426) {
        final res = jsonDecode(response.body);

        if (res['success'] == true) {
          final data = res['data'];
          print('DASHBOARD RESPONSE $res');
          // User profile
          final userList = data['data'] as List;
          if (userList.isNotEmpty) {
            userName = userList[0]['name'] ?? '';
            districts = List<String>.from(userList[0]['district_name'] ?? []);
            designation = userList[0]['designation'] ?? '';
          }
          // Sales target
          // final st = data['target']?['sales-target'];
          // if (st != null) {
          //   salesGoal = _parseToDouble(st['goal']);
          //   salesAchievement = _parseToDouble(st['achivment']);
          //   salesMonthName = st['month_name'] ?? '';
          // }
          // Visit target
          // final vt = data['target']?['visit-target'];
          // if (vt != null) {
          //   visitGoal = _parseToDouble(vt['goal']);
          //   visitAchievement = _parseToDouble(vt['achivment']);
          //   visitMonthName = vt['month_name'] ?? '';
          // }
          // Visit count
          final vc = data['visit-count'];
          if (vc != null) {
            customerVisits = vc['customer'] ?? 0;
            influencerVisits = vc['influenser'] ?? 0;
            newCustomerVisits = vc['newCustomer'] ?? 0;
            ihbVisits = vc['ihb'] ?? 0;
          }
          // Visit analysis / chart
          final va = data['visit-analysis'] as List?;
          if (va != null && va.isNotEmpty) {
            List<String> extractedMonths = [];
            va[0].forEach((key, value) {
              if (key != 'type') extractedMonths.add(key);
            });
            chartMonths = extractedMonths;
            chartData = va
                .map((item) => ChartData(
                      type: item['type'],
                      monthData: Map.fromIterable(chartMonths,
                          key: (m) => m, value: (m) => item[m] ?? 0),
                    ))
                .toList();
          }
          setState(() {
            isLoading = false;
          });
        } else {
          setState(() {
            errorMessage = res['message'] ?? 'Failed';
            isLoading = false;
          });
          if (response.statusCode == 426 ||
              res['message'] ==
                  "Your app version is outdated. Please update to continue.") {
            _showUpdateDialog(res['message'] ??
                "Your app version is outdated. Please update to continue.");
          }
        }
      } else {
        setState(() {
          errorMessage = 'HTTP Error: ${response.statusCode}';
          isLoading = false;
        });
      }
    } catch (e) {
      print('Dashboard fetch error: $e');
      setState(() {
        errorMessage = 'Error: $e';
        isLoading = false;
      });
    }
  }

  Future<void> _handleRefresh() async {
    setState(() {
      isLoading = true;
    });
    await _fetchDashboardData();
  }

  Future<String?> _fetchAndLaunchAppUpdate() async {
    try {
      final token = await _storage.read(key: 'token');
      final response = await http.get(
        Uri.parse('$baseUrl/fetch-app-url'),
        headers: {
          if (token != null) 'Authorization': 'Bearer $token',
          'Accept': 'application/json',
        },
      );

      final res = jsonDecode(response.body);
      print("RESPONSE APP-URL $res");
      if (response.statusCode == 200 &&
          res is Map &&
          res['status'] == true &&
          res['data'] is Map &&
          res['data']['app_url'] != null) {
        final String appUrl = res['data']['app_url'].toString().trim();
        final Uri uri = Uri.parse(appUrl);
        final launched = await launchUrl(
          uri,
          mode: LaunchMode.externalApplication,
        );
        if (!launched) {
          return 'Unable to open update link.';
        }
        return null;
      } else {
        return (res is Map ? res['message']?.toString() : null) ??
            'Failed to fetch update URL.';
      }
    } catch (e) {
      return 'Error fetching update: $e';
    }
  }

  void _showUpdateDialog(String message) {
    bool isUpdatingApp = false;
    String? updateError;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
              title: const Row(
                children: [
                  Icon(Icons.system_update, color: Color(0xFFDD2026), size: 28),
                  SizedBox(width: 8),
                  Text('Update Required',
                      style:
                          TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
                ],
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(message, style: const TextStyle(fontSize: 15)),
                  if (updateError != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      updateError!,
                      style: const TextStyle(
                        color: Color(0xFFDD2026),
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ],
              ),
              actions: [
                TextButton(
                  onPressed: isUpdatingApp
                      ? null
                      : () => Navigator.of(dialogContext).pop(),
                  child: const Text(
                    'Cancel',
                    style: TextStyle(color: Colors.grey),
                  ),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFDD2026),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8)),
                  ),
                  onPressed: isUpdatingApp
                      ? null
                      : () async {
                          setDialogState(() {
                            isUpdatingApp = true;
                            updateError = null;
                          });
                          final err = await _fetchAndLaunchAppUpdate();
                          if (!dialogContext.mounted) return;
                          setDialogState(() {
                            isUpdatingApp = false;
                            updateError = err;
                          });
                        },
                  child: isUpdatingApp
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text('Update',
                          style: TextStyle(
                              color: Colors.white, fontWeight: FontWeight.bold)),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _showDashboardDetailModal() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => SlideTransitionModal(
        child: Container(
          decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
          child: const DashboardDetailPart(),
        ),
      ),
    );
  }

  void _showLocationModal() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => SlideTransitionModal(
        child: Container(
          decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
          child: const LocationCaptureModal(),
        ),
      ),
    );
  }

  void _showPlacesPopup() {
    if (districts.isEmpty) return;
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(14))),
      isScrollControlled: true,
      builder: (ctx) {
        final bottomPadding = MediaQuery.of(ctx).viewPadding.bottom;
        final h = districts.length <= 5
            ? districts.length * 64.0 + 160.0 + bottomPadding
            : MediaQuery.of(ctx).size.height * 0.75;
        return Container(
          height: h,
          padding: EdgeInsets.only(left: 16, right: 16, top: 16, bottom: 16 + bottomPadding),
          child: Column(children: [
            Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                    color: Colors.grey[300],
                    borderRadius: BorderRadius.circular(2))),
            const SizedBox(height: 14),
            const Text('Working Area',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
            const SizedBox(height: 10),
            Expanded(
                child: ListView(
                    children: districts
                        .map((p) => Padding(
                              padding: const EdgeInsets.symmetric(vertical: 6),
                              child: Row(children: [
                                const Icon(Icons.location_on_outlined,
                                    color: Color(0xffDD2026), size: 18),
                                const SizedBox(width: 8),
                                Expanded(
                                    child: Text(p,
                                        style: const TextStyle(
                                            fontSize: 14,
                                            color: Colors.black87))),
                              ]),
                            ))
                        .toList())),
            const SizedBox(height: 10),
            SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(ctx),
                  style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.black87,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8))),
                  child: const Text('Done',
                      style: TextStyle(
                          color: Colors.white, fontWeight: FontWeight.w500)),
                )),
          ]),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String>(
      valueListenable: LanguageHelper.currentLanguage,
      builder: (context, _, __) {
        return Scaffold(
          appBar: AppBar(
            title: Text(LanguageHelper.tr('Dashboard'),
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.3)),
            centerTitle: true,
            backgroundColor: const Color(0xFFDD2026),
            elevation: 0,
            iconTheme: const IconThemeData(color: Colors.white),
            actions: [
              IconButton(
                icon: const Icon(Icons.support_agent_rounded, size: 24),
                tooltip: 'Frontier AI Help',
                onPressed: () => AIChatModal.show(context),
              ),
              IconButton(
                  icon: const Icon(Icons.location_on_outlined, size: 22),
                  onPressed: _showLocationModal,
                  tooltip: 'Get Location')
            ],
          ),
          drawer: const CustomDrawer(),
          body: Container(
            color: Colors.grey.shade50,
            child: RefreshIndicator(
              onRefresh: _handleRefresh,
              color: const Color(0xFFDD2026),
              backgroundColor: Colors.white,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: [
                  _buildUserProfile(),
                  _buildAIHelpSection(),
                  _buildTotalVisitSection(),
                  _buildChartSection(),
                  // _buildAchievementSection(),
                  const SizedBox(height: 50),
                ],
              ),
            ),
          ),
          floatingActionButton: FloatingActionButton(
            onPressed: _showDashboardDetailModal,
            backgroundColor: Colors.black87,
            elevation: 3,
            shape: const CircleBorder(),
            child: SvgPicture.asset('assets/grid-dots.svg',
                color: Colors.white, height: 22, width: 22),
          ),
        );
      }
    );
  }

  // ── USER PROFILE SECTION ──
  Widget _buildUserProfile() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 0),
      child: Card(
        color: Colors.white,
        elevation: 2,
        shadowColor: Colors.black12,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: BorderSide(color: Colors.grey.shade200, width: 1)),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.grey.shade300)),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(7),
                    child: Container(
                      width: 70,
                      height: 70,
                      color: Colors.grey[100],
                      child: isLoading
                          ? _shimmerBox(70, 70)
                          : _isSavingImage
                              ? const Center(
                                  child: CircularProgressIndicator(
                                      color: Color(0xffDD2026), strokeWidth: 2))
                              : _profileImageBytes != null
                                  ? Image.memory(_profileImageBytes!,
                                      fit: BoxFit.cover, width: 70, height: 70)
                                  : Icon(Icons.person,
                                      size: 36, color: Colors.grey.shade400),
                    ),
                  ),
                ),
                if (!isLoading && !_isSavingImage)
                  Positioned(
                    bottom: -4,
                    right: -4,
                    child: GestureDetector(
                      onTap: _showImageSourceBottomSheet,
                      child: Container(
                        width: 22,
                        height: 22,
                        decoration: BoxDecoration(
                            color: Colors.black87,
                            borderRadius: BorderRadius.circular(11),
                            border:
                                Border.all(color: Colors.white, width: 1.5)),
                        child: const Icon(Icons.camera_alt,
                            color: Colors.white, size: 11),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(width: 14),
            Expanded(
                child: isLoading
                    ? _shimmerTextBlock()
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(LanguageHelper.tr('Welcome'),
                              style: TextStyle(
                                  color: Colors.grey.shade700,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w500,
                                  letterSpacing: 0.8)),
                          const SizedBox(height: 3),
                          Text(userName,
                              style: const TextStyle(
                                  color: Colors.black,
                                  fontSize: 17,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.2)),
                          const SizedBox(height: 3),
                          Text(designation,
                              style: TextStyle(
                                  color: Colors.grey.shade700,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w400)),
                        ],
                      )),
            GestureDetector(
              onTap: _showPlacesPopup,
              child: Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                    color: Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(8)),
                child: SvgPicture.string(
                  '<svg version="1.0" xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64"><g><circle fill="#231F20" cx="32" cy="14" r="3"/><path fill="#231F20" d="M4,25h56c1.794,0,3.368-1.194,3.852-2.922c0.484-1.728-0.242-3.566-1.775-4.497l-28-17C33.438,0.193,32.719,0,32,0s-1.438,0.193-2.076,0.581l-28,17c-1.533,0.931-2.26,2.77-1.775,4.497C0.632,23.806,2.206,25,4,25z M32,9c2.762,0,5,2.238,5,5s-2.238,5-5,5s-5-2.238-5-5S29.238,9,32,9z"/><rect x="34" y="27" fill="#231F20" width="8" height="25"/><rect x="46" y="27" fill="#231F20" width="8" height="25"/><rect x="22" y="27" fill="#231F20" width="8" height="25"/><rect x="10" y="27" fill="#231F20" width="8" height="25"/><path fill="#231F20" d="M4,58h56c0-2.209-1.791-4-4-4H8C5.791,54,4,55.791,4,58z"/><path fill="#231F20" d="M63.445,60H0.555C0.211,60.591,0,61.268,0,62v2h64v-2C64,61.268,63.789,60.591,63.445,60z"/></g></svg>',
                  color: const Color(0xFFDD2026),
                  height: 22,
                  width: 22,
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  // ── ACHIEVEMENT TAB SECTION (COMMENTED OUT) ──
  // Widget _buildAchievementSection() {
  //   return Container(
  //     margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
  //     decoration: BoxDecoration(
  //       color: Colors.white,
  //       borderRadius: BorderRadius.circular(16),
  //       boxShadow: [
  //         BoxShadow(
  //             color: Colors.grey.withOpacity(0.1),
  //             spreadRadius: 2,
  //             blurRadius: 10,
  //             offset: const Offset(0, 4))
  //       ],
  //     ),
  //     clipBehavior: Clip.antiAlias,
  //     child: Column(children: [
  //       // Tab header
  //       Container(
  //         width: double.infinity,
  //         padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
  //         decoration: BoxDecoration(
  //             color: Colors.white,
  //             borderRadius:
  //                 const BorderRadius.vertical(top: Radius.circular(16)),
  //             border: Border.all(color: Colors.grey.withOpacity(0.2))),
  //         child: Center(
  //             child: Container(
  //           constraints: const BoxConstraints(maxWidth: 400),
  //           child: Row(children: [
  //             _buildAchTab('Sales', 0),
  //             _buildAchTab('Visits', 1),
  //           ]),
  //         )),
  //       ),
  //       AnimatedSwitcher(
  //         duration: const Duration(milliseconds: 300),
  //         child: SizedBox(
  //           key: ValueKey<int>(_selectedAchTab),
  //           height: 272,
  //           child:
  //               _selectedAchTab == 0 ? _buildSalesGauge() : _buildVisitGauge(),
  //         ),
  //       ),
  //     ]),
  //   );
  // }

  // Widget _buildAchTab(String text, int index) {
  //   final selected = _selectedAchTab == index;
  //   const color = Color(0xffDD2026);
  //   return Expanded(
  //       child: InkWell(
  //     onTap: () => setState(() => _selectedAchTab = index),
  //     child: Container(
  //         padding: const EdgeInsets.symmetric(vertical: 12),
  //         child: Column(mainAxisSize: MainAxisSize.min, children: [
  //           Text(text,
  //               style: TextStyle(
  //                   color: selected ? color : Colors.grey[600],
  //                   fontWeight: FontWeight.w600,
  //                   fontSize: 14)),
  //           const SizedBox(height: 4),
  //           Container(
  //               height: 2,
  //               width: 24,
  //               decoration: BoxDecoration(
  //                   color: selected ? color : Colors.transparent,
  //                   borderRadius: BorderRadius.circular(1))),
  //         ])),
  //   ));
  // }

  // Widget _buildGaugeContent(
  //     {required double goal,
  //     required double achievement,
  //     required String monthName,
  //     required String title}) {
  //   if (isLoading) return _buildGaugeShimmer();
  //   double pct = goal > 0 ? (achievement / goal) * 100 : 0;
  //   String label = pct <= 30
  //       ? 'Bad'
  //       : pct <= 70
  //           ? 'Good'
  //           : 'Excellent';
  //   Color lc = pct <= 30
  //       ? Colors.red
  //       : pct <= 70
  //           ? Colors.orange
  //           : Colors.green;
  //   return Padding(
  //     padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
  //     child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
  //       Row(children: [
  //         Container(
  //             width: 3,
  //             height: 14,
  //             decoration: BoxDecoration(
  //                 color: const Color(0xffDD2026),
  //                 borderRadius: BorderRadius.circular(2))),
  //         const SizedBox(width: 8),
  //         Text(title,
  //             style: const TextStyle(
  //                 fontSize: 13,
  //                 fontWeight: FontWeight.w700,
  //                 color: Colors.black87)),
  //       ]),
  //       const SizedBox(height: 4),
  //       Padding(
  //           padding: const EdgeInsets.only(left: 11),
  //           child: Text(monthName.isNotEmpty ? monthName : 'Current Month',
  //               style: TextStyle(
  //                   fontSize: 11,
  //                   fontWeight: FontWeight.w500,
  //                   color: Colors.grey.shade500))),
  //       const SizedBox(height: 8),
  //       SizedBox(
  //           height: 200,
  //           child: Center(
  //               child: SfRadialGauge(axes: [
  //             RadialAxis(
  //               minimum: 0,
  //               maximum: 100,
  //               startAngle: 180,
  //               endAngle: 0,
  //               showLabels: false,
  //               showTicks: false,
  //               radiusFactor: 0.9,
  //               axisLineStyle: AxisLineStyle(
  //                   thickness: 35,
  //                   color: Colors.grey.shade300,
  //                   cornerStyle: CornerStyle.bothCurve),
  //               ranges: [
  //                 GaugeRange(
  //                     startValue: 0,
  //                     endValue: 30,
  //                     color: Colors.red,
  //                     startWidth: 25,
  //                     endWidth: 25),
  //                 GaugeRange(
  //                     startValue: 30,
  //                     endValue: 70,
  //                     color: Colors.orange,
  //                     startWidth: 25,
  //                     endWidth: 25),
  //                 GaugeRange(
  //                     startValue: 70,
  //                     endValue: 100,
  //                     color: Colors.green,
  //                     startWidth: 25,
  //                     endWidth: 25),
  //               ],
  //               pointers: [
  //                 NeedlePointer(
  //                     value: pct.clamp(0, 100).toDouble(),
  //                     needleLength: 0.9,
  //                     needleColor: Colors.black,
  //                     needleEndWidth: 6,
  //                     knobStyle: KnobStyle(
  //                         color: Colors.blue,
  //                         borderWidth: 4,
  //                         borderColor: Colors.white),
  //                     enableAnimation: true,
  //                     animationDuration: 2000)
  //               ],
  //               annotations: [
  //                 GaugeAnnotation(
  //                     widget: Column(mainAxisSize: MainAxisSize.min, children: [
  //                       Text('${achievement.toInt()}',
  //                           style: const TextStyle(
  //                               fontSize: 24,
  //                               fontWeight: FontWeight.bold,
  //                               color: Colors.black)),
  //                       Text(label,
  //                           style: TextStyle(
  //                               fontSize: 18,
  //                               fontWeight: FontWeight.bold,
  //                               color: lc)),
  //                       Text('Target: ${goal.toInt()}',
  //                           style: const TextStyle(
  //                               fontSize: 16, color: Colors.grey)),
  //                     ]),
  //                     angle: 270,
  //                     positionFactor: 0.1)
  //               ],
  //             ),
  //           ]))),
  //     ]),
  //   );
  // }

  // Widget _buildSalesGauge() => _buildGaugeContent(
  //     goal: salesGoal,
  //     achievement: salesAchievement,
  //     monthName: salesMonthName,
  //     title: 'Sales Achievement');
  // Widget _buildVisitGauge() => _buildGaugeContent(
  //     goal: visitGoal,
  //     achievement: visitAchievement,
  //     monthName: visitMonthName,
  //     title: 'Visits Achievement');

  // ── AI HELP SECTION ──
  Widget _buildAIHelpSection() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 0),
      child: Card(
        elevation: 2,
        shadowColor: Colors.black12,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: Colors.red.shade100, width: 1),
        ),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            gradient: const LinearGradient(
              colors: [
                Colors.white,
                Color(0xFFFFF7F7),
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              InkWell(
                onTap: () => AIChatModal.show(context),
                borderRadius: BorderRadius.circular(8),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: const Color(0xFFDD2026).withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Icons.support_agent_rounded,
                        color: Color(0xFFDD2026),
                        size: 24,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Text(
                                'Frontier AI Help Desk',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.black87,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFDD2026),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: const Text(
                                  'AI',
                                  style: TextStyle(
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Instant guidance for duty, orders, visits & meetings',
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.grey.shade600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.grey.shade200),
                      ),
                      child: const Icon(
                        Icons.arrow_forward_ios_rounded,
                        size: 13,
                        color: Color(0xFFDD2026),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _buildHelpChip('How to start duty?'),
                    const SizedBox(width: 6),
                    _buildHelpChip('How to order?'),
                    const SizedBox(width: 6),
                    _buildHelpChip('How to create meeting?'),
                    const SizedBox(width: 6),
                    _buildHelpChip('How to end duty?'),
                    const SizedBox(width: 6),
                    _buildHelpChip('How to apply leave?'),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHelpChip(String label) {
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () => AIChatModal.show(context, initialPrompt: label),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.red.shade200, width: 0.8),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.chat_bubble_outline_rounded,
                size: 11, color: Color(0xFFDD2026)),
            const SizedBox(width: 4),
            Text(
              label,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: Colors.black87,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── TOTAL VISIT SECTION ──
  Widget _buildTotalVisitSection() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 5, 10, 0),
      child: isLoading
          ? _buildVisitShimmer()
          : Card(
              color: Colors.white,
              elevation: 2,
              shadowColor: Colors.black12,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                  side: BorderSide(color: Colors.grey.shade200)),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(children: [
                              Container(
                                  width: 3,
                                  height: 14,
                                  decoration: BoxDecoration(
                                      color: const Color(0xffDD2026),
                                      borderRadius: BorderRadius.circular(2))),
                              const SizedBox(width: 8),
                              Text(LanguageHelper.tr('Visit Summary'),
                                  style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.black87)),
                            ]),
                            GestureDetector(
                              onTap: _showMonthSelectionBottomSheet,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                    color: Colors.grey.shade100,
                                    borderRadius: BorderRadius.circular(20),
                                    border:
                                        Border.all(color: Colors.grey.shade300)),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(selectedVisitMonth,
                                        style: TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.w500,
                                            color: Colors.grey.shade600)),
                                    const SizedBox(width: 4),
                                    Icon(Icons.keyboard_arrow_down, size: 12, color: Colors.grey.shade600),
                                  ],
                                ),
                              ),
                            ),
                          ]),
                      const SizedBox(height: 16),
                      Row(children: [
                        _buildVisitCard(
                            LanguageHelper.tr('Customer'),
                            customerVisits,
                            const Color(0xFF3B82F6),
                            Icons.people_alt_outlined,
                            () => CustomerVisitSummary(yrMo: _getSelectedYrMo())),
                        const SizedBox(width: 8),
                        _buildVisitCard(
                            LanguageHelper.tr('Influencer'),
                            influencerVisits,
                            const Color(0xFF10B981),
                            Icons.record_voice_over_outlined,
                            () => InfluencerVisitSummary(yrMo: _getSelectedYrMo())),
                        const SizedBox(width: 8),
                        _buildVisitCard(
                            LanguageHelper.tr('Prospects'),
                            newCustomerVisits,
                            const Color(0xFFDD2026),
                            Icons.person_add_alt_outlined,
                            () => ProspectiveVisitSummary(yrMo: _getSelectedYrMo())),
                        const SizedBox(width: 8),
                        _buildVisitCard(
                            LanguageHelper.tr('IHB'),
                            ihbVisits,
                            const Color(0xFFF59E0B),
                            Icons.home_work_outlined,
                            () => IHBVisitSummary(yrMo: _getSelectedYrMo())),
                      ]),
                    ]),
              ),
            ),
    );
  }

  Widget _buildVisitCard(
      String label, int count, Color color, IconData icon, Widget Function() screenBuilder) {
    return Expanded(
        child: GestureDetector(
      onTap: () =>
          Navigator.push(context, MaterialPageRoute(builder: (_) => screenBuilder())),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
        decoration: BoxDecoration(
            color: color.withOpacity(0.06),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: color.withOpacity(0.18))),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                  color: color.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(8)),
              child: Icon(icon, color: color, size: 18)),
          const SizedBox(height: 8),
          Text('$count',
              style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: color,
                  height: 1)),
          const SizedBox(height: 4),
          Text(label,
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w500,
                  color: Colors.grey.shade600)),
        ]),
      ),
    ));
  }

  // ── CHART SECTION ──
  Widget _buildChartSection() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 5, 10, 0),
      child: Card(
        color: Colors.white,
        elevation: 2,
        shadowColor: Colors.black12,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: BorderSide(color: Colors.grey.shade200)),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: isLoading
              ? _buildChartShimmer()
              : chartData.isNotEmpty
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                          Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Row(children: [
                                  Container(
                                      width: 3,
                                      height: 14,
                                      decoration: BoxDecoration(
                                          color: const Color(0xffDD2026),
                                          borderRadius:
                                              BorderRadius.circular(2))),
                                  const SizedBox(width: 8),
                                  Text(LanguageHelper.tr('Visit Analysis'),
                                      style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                          color: Colors.black87)),
                                ]),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                      color: Colors.grey.shade100,
                                      borderRadius: BorderRadius.circular(20),
                                      border: Border.all(
                                          color: Colors.grey.shade300)),
                                  child: Text(chartMonths.join(', '),
                                      style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w500,
                                          color: Colors.grey.shade600)),
                                ),
                              ]),
                          const SizedBox(height: 16),
                          SfCartesianChart(
                            legend: Legend(
                                isVisible: true,
                                position: LegendPosition.bottom,
                                textStyle: const TextStyle(
                                    fontSize: 11, fontWeight: FontWeight.w500),
                                overflowMode: LegendItemOverflowMode.wrap),
                            tooltipBehavior: TooltipBehavior(
                                enable: true,
                                color: Colors.black87,
                                textStyle: const TextStyle(
                                    color: Colors.white, fontSize: 11)),
                            series: chartMonths
                                .asMap()
                                .map<int, ColumnSeries<ChartData, String>>(
                                    (i, month) {
                                  const colors = [
                                    Color(0xFF3B82F6),
                                    Color(0xFF10B981),
                                    Color(0xFFF59E0B)
                                  ];
                                  return MapEntry(
                                      i,
                                      ColumnSeries<ChartData, String>(
                                        dataSource: chartData,
                                        xValueMapper: (d, _) => d.type,
                                        yValueMapper: (d, _) =>
                                            d.monthData[month] ?? 0,
                                        name: month,
                                        borderRadius: const BorderRadius.all(
                                            Radius.circular(4)),
                                        color: colors[i % colors.length],
                                        dataLabelSettings:
                                            const DataLabelSettings(
                                                isVisible: true,
                                                textStyle: TextStyle(
                                                    fontSize: 9,
                                                    fontWeight: FontWeight.w600,
                                                    color: Colors.black87)),
                                      ));
                                })
                                .values
                                .toList(),
                            primaryXAxis: CategoryAxis(
                                labelStyle: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w500,
                                    color: Colors.grey.shade700),
                                majorGridLines: const MajorGridLines(width: 0)),
                            primaryYAxis: NumericAxis(
                              labelFormat: '{value}',
                              labelStyle: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w500,
                                  color: Colors.grey.shade600),
                              title: AxisTitle(
                                  text: LanguageHelper.tr('Visit Count Analysis'),
                                  textStyle: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.grey.shade700)),
                              majorGridLines: MajorGridLines(
                                  width: 1,
                                  color: Colors.grey.shade200,
                                  dashArray: [5, 5]),
                            ),
                            plotAreaBorderWidth: 0,
                          ),
                        ])
                  : Center(
                      child: Padding(
                          padding: const EdgeInsets.all(20),
                          child:
                              Column(mainAxisSize: MainAxisSize.min, children: [
                            Icon(Icons.bar_chart_outlined,
                                size: 48, color: Colors.grey.shade400),
                            const SizedBox(height: 12),
                            Text(LanguageHelper.tr('No Data Available'),
                                style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500,
                                    color: Colors.grey.shade600)),
                          ]))),
        ),
      ),
    );
  }

  // ── SHIMMER HELPERS ──
  Widget _shimmerBox(double w, double h, {double radius = 8}) {
    return Shimmer.fromColors(
        baseColor: Colors.grey[300]!,
        highlightColor: Colors.grey[100]!,
        child: Container(
            width: w,
            height: h,
            decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(radius))));
  }

  Widget _shimmerTextBlock() {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _shimmerBox(60, 12, radius: 4),
      const SizedBox(height: 6),
      _shimmerBox(140, 16, radius: 4),
      const SizedBox(height: 6),
      _shimmerBox(100, 13, radius: 4),
    ]);
  }

  // Widget _buildGaugeShimmer() {
  //   return Padding(
  //       padding: const EdgeInsets.all(16),
  //       child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
  //         _shimmerBox(140, 13, radius: 4),
  //         const SizedBox(height: 6),
  //         _shimmerBox(90, 10, radius: 4),
  //         const SizedBox(height: 16),
  //         Center(child: _shimmerBox(180, 180, radius: 90)),
  //       ]));
  // }

  Widget _buildVisitShimmer() {
    return Card(
      color: Colors.white,
      elevation: 2,
      shadowColor: Colors.black12,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: Colors.grey.shade200)),
      child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              _shimmerBox(110, 13, radius: 4),
              _shimmerBox(56, 20, radius: 20)
            ]),
            const SizedBox(height: 16),
            Row(
                children: List.generate(
                    4,
                    (i) => Expanded(
                        child: Padding(
                            padding: EdgeInsets.only(right: i < 3 ? 8 : 0),
                            child: _shimmerBox(double.infinity, 100,
                                radius: 10))))),
          ])),
    );
  }

  Widget _buildChartShimmer() {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        _shimmerBox(100, 13, radius: 4),
        _shimmerBox(80, 20, radius: 20)
      ]),
      const SizedBox(height: 20),
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: List.generate(
            6,
            (i) => Column(mainAxisSize: MainAxisSize.min, children: [
                  _shimmerBox(28, (60 + i * 12).toDouble(), radius: 4),
                  const SizedBox(height: 6),
                  _shimmerBox(28, 8, radius: 4),
                ])),
      ),
    ]);
  }
}

class ChartData {
  final String type;
  final Map<String, int> monthData;
  ChartData({required this.type, required this.monthData});
}

class LocationCaptureModal extends StatefulWidget {
  const LocationCaptureModal({super.key});

  @override
  State<LocationCaptureModal> createState() => _LocationCaptureModalState();
}

class _LocationCaptureModalState extends State<LocationCaptureModal> {
  Position? _currentPosition;
  bool _isLoading = false;
  String? _errorMessage;
  final GlobalKey _cardKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _getCurrentLocation();
  }

  Future<void> _getCurrentLocation() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        setState(() {
          _errorMessage = 'Location services are disabled. Please enable them.';
          _isLoading = false;
        });
        return;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          setState(() {
            _errorMessage = 'Location permission denied.';
            _isLoading = false;
          });
          return;
        }
      }

      if (permission == LocationPermission.deniedForever) {
        setState(() {
          _errorMessage = 'Location permissions are permanently denied.';
          _isLoading = false;
        });
        return;
      }

      Position position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );

      setState(() {
        _currentPosition = position;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _errorMessage = 'Error getting location: $e';
        _isLoading = false;
      });
    }
  }

  Future<void> _shareLocationAsImage() async {
    try {
      RenderRepaintBoundary boundary =
          _cardKey.currentContext!.findRenderObject() as RenderRepaintBoundary;

      ui.Image image = await boundary.toImage(pixelRatio: 3.0);
      ByteData? byteData =
          await image.toByteData(format: ui.ImageByteFormat.png);
      Uint8List pngBytes = byteData!.buffer.asUint8List();

      final tempDir = await getTemporaryDirectory();
      final file = await File(
              '${tempDir.path}/location_${DateTime.now().millisecondsSinceEpoch}.png')
          .create();
      await file.writeAsBytes(pngBytes);

      await Share.shareXFiles(
        [XFile(file.path)],
        text:
            'My Current Location\nLat: ${_currentPosition!.latitude.toStringAsFixed(6)}, Long: ${_currentPosition!.longitude.toStringAsFixed(6)}',
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error sharing location: $e'),
          backgroundColor: Colors.redAccent,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.of(context).size.height;

    final bottomPadding = MediaQuery.of(context).viewPadding.bottom;

    return Container(
      height: screenHeight * 0.65,
      padding: EdgeInsets.only(left: 20, right: 20, top: 16, bottom: 16 + bottomPadding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          // Handle bar
          Center(
            child: Container(
              width: 36,
              height: 4,
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(
                color: Colors.grey[300],
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),

          // Title
          Row(
            children: [
              Container(
                width: 3,
                height: 18,
                decoration: BoxDecoration(
                  color: const Color(0xffDD2026),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(width: 8),
              const Text(
                'Current Location',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: Colors.black87,
                  letterSpacing: 0.3,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Location Card
          Expanded(
            child: SingleChildScrollView(
              child: RepaintBoundary(
                key: _cardKey,
                child: Container(
                  color: Colors.white,
                  padding: const EdgeInsets.all(8),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade50,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: Colors.grey.shade200,
                        width: 1,
                      ),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 56,
                          height: 56,
                          decoration: BoxDecoration(
                            color: const Color(0xffDD2026).withOpacity(0.1),
                            borderRadius: BorderRadius.circular(28),
                          ),
                          child: const Icon(
                            Icons.location_on,
                            size: 28,
                            color: Color(0xffDD2026),
                          ),
                        ),
                        const SizedBox(height: 20),
                        if (_isLoading)
                          Column(
                            children: [
                              const CircularProgressIndicator(
                                color: Color(0xffDD2026),
                                strokeWidth: 2.5,
                              ),
                              const SizedBox(height: 12),
                              Text(
                                'Fetching location...',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                  color: Colors.grey.shade600,
                                ),
                              ),
                            ],
                          )
                        else if (_errorMessage != null)
                          Column(
                            children: [
                              Container(
                                width: 48,
                                height: 48,
                                decoration: BoxDecoration(
                                  color: Colors.redAccent.withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(24),
                                ),
                                child: const Icon(
                                  Icons.error_outline,
                                  size: 26,
                                  color: Colors.redAccent,
                                ),
                              ),
                              const SizedBox(height: 12),
                              Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 16),
                                child: Text(
                                  _errorMessage!,
                                  style: TextStyle(
                                    color: Colors.grey.shade700,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                              ),
                            ],
                          )
                        else if (_currentPosition != null)
                          Column(
                            children: [
                              _buildLocationInfo(
                                icon: Icons.my_location,
                                label: 'Latitude',
                                value: _currentPosition!.latitude
                                    .toStringAsFixed(6),
                              ),
                              const SizedBox(height: 10),
                              _buildLocationInfo(
                                icon: Icons.explore,
                                label: 'Longitude',
                                value: _currentPosition!.longitude
                                    .toStringAsFixed(6),
                              ),
                              const SizedBox(height: 10),
                              _buildLocationInfo(
                                icon: Icons.gps_fixed,
                                label: 'Accuracy',
                                value:
                                    '${_currentPosition!.accuracy.toStringAsFixed(2)}m',
                              ),
                              const SizedBox(height: 14),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.grey.shade100,
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: Colors.grey.shade300,
                                    width: 1,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.access_time,
                                      size: 12,
                                      color: Colors.grey.shade600,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      DateTime.now()
                                          .toString()
                                          .substring(0, 19),
                                      style: TextStyle(
                                        fontSize: 10,
                                        color: Colors.grey.shade600,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),

          const SizedBox(height: 16),

          // Action Buttons
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _isLoading ? null : _getCurrentLocation,
                  icon: const Icon(Icons.refresh, size: 18),
                  label: const Text(
                    'Refresh',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.3,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xffDD2026),
                    side: BorderSide(
                      color: _isLoading
                          ? Colors.grey.shade300
                          : const Color(0xffDD2026),
                      width: 1.5,
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: (_currentPosition != null && !_isLoading)
                      ? _shareLocationAsImage
                      : null,
                  icon: const Icon(Icons.share, size: 18),
                  label: const Text(
                    'Share',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.3,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    backgroundColor: const Color(0xffDD2026),
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: Colors.grey.shade300,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  Widget _buildLocationInfo({
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: Colors.grey.shade200,
          width: 1,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: const Color(0xffDD2026).withOpacity(0.1),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Icon(
              icon,
              color: const Color(0xffDD2026),
              size: 16,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 10,
                    color: Colors.grey.shade500,
                    fontWeight: FontWeight.w500,
                    letterSpacing: 0.2,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: Colors.black87,
                    letterSpacing: 0.2,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class SlideTransitionModal extends StatefulWidget {
  final Widget child;

  const SlideTransitionModal({required this.child, super.key});

  @override
  State<SlideTransitionModal> createState() => _SlideTransitionModalState();
}

class _SlideTransitionModalState extends State<SlideTransitionModal>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<Offset> _offsetAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );
    _offsetAnimation = Tween<Offset>(
      begin: const Offset(0.0, 1.0),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _controller,
      curve: Curves.easeInOut,
    ));
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SlideTransition(
      position: _offsetAnimation,
      child: widget.child,
    );
  }
}
