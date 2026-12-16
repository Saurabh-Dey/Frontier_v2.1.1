import 'dart:convert';
import 'dart:math';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:geolocator/geolocator.dart';
import 'package:test/components/VisitTasks/VisitTasksTabview.dart';
import 'package:test/components/update_gps.dart';
import 'package:test/helper/appbar_helper.dart';
import 'package:test/widgets/custom_drawer.dart';
import '../../../config/url.dart';

class VisitForm extends StatefulWidget {
  final String custId;

  const VisitForm({Key? key, this.custId = ""}) : super(key: key);

  @override
  _VisitFormState createState() => _VisitFormState();
}

class _VisitFormState extends State<VisitForm> with TickerProviderStateMixin {
  final FlutterSecureStorage storage = FlutterSecureStorage();
  final String visitActivityKey = "visit_activity";
  final TextEditingController _notesController = TextEditingController();
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  bool isLoading = true;
  bool isEndingVisit = false;
  String? errorMessage;
  Map<String, dynamic>? visitData;
  List<String> visitActivities = [];
  bool _remarksError = false;
  final String _remarksErrorMessage = 'Remarks are required to end the visit.';
  bool _isExpanded = false;

  // Geofencing
  final double GEOFENCE_RADIUS = 150.0;
  String? geofenceMessage;
  bool isWithinGeofence = false;
  Timer? _geofenceTimer;
  bool _autoEndInProgress = false;

  // Animations
  late AnimationController _fadeController;
  late AnimationController _pulseController;
  late AnimationController _cardController;
  late Animation<double> _fadeAnimation;
  late Animation<double> _pulseAnimation;
  late Animation<Offset> _cardSlideAnimation;

  @override
  void initState() {
    super.initState();

    _fadeController = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 700));
    _pulseController = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 1400))
      ..repeat(reverse: true);
    _cardController = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 500));

    _fadeAnimation =
        CurvedAnimation(parent: _fadeController, curve: Curves.easeOut);
    _pulseAnimation = Tween<double>(begin: 0.8, end: 1.0).animate(
        CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut));
    _cardSlideAnimation =
        Tween<Offset>(begin: const Offset(0, 0.06), end: Offset.zero).animate(
            CurvedAnimation(parent: _cardController, curve: Curves.easeOut));

    fetchVisitData();
    _loadVisitActivities();
    _startGeofenceMonitoring();
  }

  @override
  void dispose() {
    _notesController.dispose();
    _fadeController.dispose();
    _pulseController.dispose();
    _cardController.dispose();
    _geofenceTimer?.cancel();
    super.dispose();
  }

  void _startGeofenceMonitoring() {
    _geofenceTimer = Timer.periodic(const Duration(seconds: 5), (_) async {
      if (!_autoEndInProgress && mounted) {
        await _monitorGeofence();
      }
    });
  }

  Future<void> _monitorGeofence() async {
    try {
      Position position = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.high);

      double? customerLati =
          double.tryParse(visitData?['customer_lati'].toString() ?? '0');
      double? customerLongi =
          double.tryParse(visitData?['customer_longi'].toString() ?? '0');

      if (customerLati == null || customerLongi == null) return;

      double distance = _calculateDistance(
        position.latitude,
        position.longitude,
        customerLati,
        customerLongi,
      );

      if (distance >= GEOFENCE_RADIUS && !_autoEndInProgress) {
        setState(() {
          isWithinGeofence = true;
          geofenceMessage =
              "Within ${GEOFENCE_RADIUS}m of customer. Auto-ending visit...";
        });
        await _autoEndVisit(distance);
      } else {
        setState(() {
          isWithinGeofence = false;
          geofenceMessage =
              "${distance.toStringAsFixed(0)}m away · Required: ${GEOFENCE_RADIUS.toInt()}m";
        });
      }
    } catch (e) {
      debugPrint("Geofence monitoring error: $e");
    }
  }

  Future<void> _autoEndVisit(double distance) async {
    if (_autoEndInProgress) return;
    setState(() {
      _autoEndInProgress = true;
      isEndingVisit = true;
    });

    try {
      _geofenceTimer?.cancel();

      String? token = await storage.read(key: "token");
      String? userId = await storage.read(key: "user_id");

      if (token == null || userId == null ) {
        _showSnackBar("Authentication data missing.", isError: true);
        setState(() {
          _autoEndInProgress = false;
          isEndingVisit = false;
        });
        return;
      }

      Position position = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.high);

      final response = await http.post(
        Uri.parse("$baseUrl/visit-end"),
        headers: {
          'X-App-Version': '2.1.1',
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'user_id': userId,
          'lati': position.latitude,
          'longi': position.longitude,
          'remarks': "Auto End",
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['success'] == true && data['data']['status'] == true) {
          await storage.delete(key: visitActivityKey);
          await storage.delete(key: "visit_id");
          await storage.delete(key: "isCustomerVisited");
          await storage.delete(key: "isVisited");

          if (mounted) {
            _showSnackBar("Visit automatically ended!", isError: false);
            Navigator.pushReplacementNamed(context, 'Dashboard');
          }
        } else {
          if (mounted) {
            _showSnackBar(data['message'] ?? "Failed to end visit.",
                isError: true);
          }
          setState(() {
            _autoEndInProgress = false;
            isEndingVisit = false;
          });
          _startGeofenceMonitoring();
        }
      } else {
        if (mounted) _showSnackBar("Failed to end visit.", isError: true);
        setState(() {
          _autoEndInProgress = false;
          isEndingVisit = false;
        });
        _startGeofenceMonitoring();
      }
    } catch (e) {
      if (mounted) _showSnackBar("Error auto-ending visit.", isError: true);
      setState(() {
        _autoEndInProgress = false;
        isEndingVisit = false;
      });
      _startGeofenceMonitoring();
    }
  }

  double _calculateDistance(
      double lat1, double lon1, double lat2, double lon2) {
    const double r = 6371000;
    double dLat = _toRad(lat2 - lat1);
    double dLon = _toRad(lon2 - lon1);
    double a = sin(dLat / 2) * sin(dLat / 2) +
        cos(_toRad(lat1)) * cos(_toRad(lat2)) * sin(dLon / 2) * sin(dLon / 2);
    return r * 2 * atan2(sqrt(a), sqrt(1 - a));
  }

  double _toRad(double d) => d * pi / 180;

  Future<void> _loadVisitActivities() async {
    try {
      String? json = await storage.read(key: visitActivityKey);
      if (json != null) {
        setState(() {
          visitActivities = List<String>.from(jsonDecode(json));
        });
      }
    } catch (e) {
      debugPrint("Error loading visit activities: $e");
    }
  }

  Future<void> fetchVisitData() async {
    try {
      String custId = widget.custId;
      String? token = await storage.read(key: "token");
      String? userId = await storage.read(key: "user_id");

      debugPrint("[VisitForm] fetchVisitData: custId=$custId userId=$userId token=${token != null ? 'ok' : 'null'}");

      if (token == null || userId == null) {
        setState(() {
          errorMessage = "Authentication data missing.";
          isLoading = false;
        });
        return;
      }

      final reqBody = {'cust_id': int.tryParse(custId) ?? custId};
      debugPrint("[VisitForm] request body: $reqBody");

      final response = await http.post(
        Uri.parse("$baseUrl/fetch-visit-data"),
        headers: {
          'X-App-Version': '2.1.1',
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        print("fetch visit data response## $data");
        final innerData = data['data'];

        if (innerData == null) {
          setState(() {
            errorMessage = "Invalid response from server.";
            isLoading = false;
          });
          return;
        }

        if (data['success'] == true && innerData['status'] == true) {
          setState(() {
            visitData = innerData['data'];
            visitData?['isGpUpdated'] = innerData['isGpUpdated'];
            isLoading = false;
          });
          _fadeController.forward();
          _cardController.forward();
        } else {
          setState(() {
            errorMessage = data['message'] ?? "Unknown error occurred.";
            isLoading = false;
          });
        }
      } else {
        setState(() {
          errorMessage = "Server error (${response.statusCode}). Please try again.";
          isLoading = false;
        });
      }
    } catch (e, st) {
      debugPrint("[VisitForm] fetchVisitData exception: $e\n$st");
      setState(() {
        errorMessage = "An error occurred: $e";
        isLoading = false;
      });
    }
  }

  void _showSnackBar(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(
              isError ? Icons.error_outline : Icons.check_circle_outline,
              color: Colors.white,
              size: 20,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w500,
                  fontSize: 14,
                ),
              ),
            ),
          ],
        ),
        backgroundColor:
            isError ? const Color(0xFFDD2026) : const Color(0xFFDD2026),
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        elevation: 6,
        duration: const Duration(seconds: 3),
      ),
    );
  }

  Future<void> _showConfirmationDialog() async {
    await _loadVisitActivities();
    _notesController.clear();
    setState(() => _remarksError = false);

    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black.withOpacity(0.6),
      builder: (BuildContext dialogContext) {
        return StatefulBuilder(
          builder: (BuildContext ctx, StateSetter setDialogState) {
            return Dialog(
              backgroundColor: Colors.transparent,
              insetPadding: const EdgeInsets.symmetric(horizontal: 20),
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.grey.withOpacity(0.3),
                      blurRadius: 30,
                      offset: const Offset(0, 12),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Header with Color(0xFFDD2026)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 20),
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          colors: [Color(0xFFDD2026), Color(0xFFFF4A4F)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.only(
                          topLeft: Radius.circular(24),
                          topRight: Radius.circular(24),
                        ),
                      ),
                      child: Column(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.2),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.exit_to_app_rounded,
                                color: Colors.white, size: 26),
                          ),
                          const SizedBox(height: 10),
                          const Text(
                            'End Visit',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.3,
                            ),
                          ),
                        ],
                      ),
                    ),
                    // Body
                    Flexible(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                        child: Form(
                          key: _formKey,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              // Activities with gray theme
                              if (visitActivities.isNotEmpty) ...[
                                Row(
                                  children: [
                                    Container(
                                      width: 3,
                                      height: 14,
                                      decoration: BoxDecoration(
                                        color: Colors.grey[600],
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      'Activities Completed',
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                        color: Colors.grey[800],
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFF5F5F5),
                                    borderRadius: BorderRadius.circular(12),
                                    border:
                                        Border.all(color: Colors.grey.shade300),
                                  ),
                                  child: Column(
                                    children: visitActivities
                                        .map(
                                          (activity) => Padding(
                                            padding: const EdgeInsets.symmetric(
                                                vertical: 4),
                                            child: Row(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Icon(
                                                    Icons
                                                        .check_circle_outline_rounded,
                                                    color: Colors.grey[600],
                                                    size: 18),
                                                const SizedBox(width: 8),
                                                Expanded(
                                                  child: Text(
                                                    activity,
                                                    style: TextStyle(
                                                      fontSize: 13,
                                                      color: Colors.grey[700],
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        )
                                        .toList(),
                                  ),
                                ),
                              ] else ...[
                                Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFF5F5F5),
                                    borderRadius: BorderRadius.circular(10),
                                    border:
                                        Border.all(color: Colors.grey.shade300),
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(Icons.info_outline,
                                          color: Colors.grey[600], size: 16),
                                      const SizedBox(width: 8),
                                      Text(
                                        'No activities recorded for this visit',
                                        style: TextStyle(
                                          color: Colors.grey[700],
                                          fontSize: 13,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                              const SizedBox(height: 16),

                              // Remarks Label with Color(0xFFDD2026)
                              Row(
                                children: [
                                  Container(
                                    width: 3,
                                    height: 14,
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFDD2026),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    'Remarks',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.grey[800],
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    '*',
                                    style: TextStyle(
                                      color: const Color(0xFFDD2026),
                                      fontSize: 14,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),

                              // Remarks Field
                              AnimatedContainer(
                                duration: const Duration(milliseconds: 200),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: _remarksError
                                        ? const Color(0xFFDD2026)
                                        : Colors.grey.shade300,
                                    width: _remarksError ? 1.5 : 1,
                                  ),
                                  color: _remarksError
                                      ? const Color(0xFFFFF5F5)
                                      : Colors.grey.shade50,
                                ),
                                child: TextFormField(
                                  controller: _notesController,
                                  maxLines: 4,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    color: Color(0xFF1A1A2E),
                                  ),
                                  decoration: InputDecoration(
                                    hintText:
                                        'Describe your visit experience...',
                                    hintStyle: TextStyle(
                                      color: Colors.grey[400],
                                      fontSize: 13.5,
                                    ),
                                    contentPadding: const EdgeInsets.all(14),
                                    border: InputBorder.none,
                                  ),
                                  onChanged: (value) {
                                    if (_remarksError &&
                                        value.trim().isNotEmpty) {
                                      setDialogState(
                                          () => _remarksError = false);
                                    }
                                  },
                                ),
                              ),
                              if (_remarksError)
                                Padding(
                                  padding: const EdgeInsets.only(top: 6),
                                  child: Row(
                                    children: [
                                      const Icon(Icons.error_outline,
                                          size: 14, color: Color(0xFFDD2026)),
                                      const SizedBox(width: 4),
                                      Text(
                                        _remarksErrorMessage,
                                        style: const TextStyle(
                                          color: Color(0xFFDD2026),
                                          fontSize: 12,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    // Actions
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                      child: Row(
                        children: [
                          Expanded(
                            child: TextButton(
                              onPressed: () => Navigator.of(ctx).pop(),
                              style: TextButton.styleFrom(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 14),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  side: BorderSide(color: Colors.grey.shade300),
                                ),
                              ),
                              child: Text(
                                'Cancel',
                                style: TextStyle(
                                  color: Colors.grey[700],
                                  fontWeight: FontWeight.w600,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: ElevatedButton(
                              onPressed: () {
                                if (_notesController.text.trim().isEmpty) {
                                  setDialogState(() => _remarksError = true);
                                } else {
                                  Navigator.of(ctx).pop();
                                  endVisit();
                                }
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFFDD2026),
                                padding:
                                    const EdgeInsets.symmetric(vertical: 14),
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12)),
                              ),
                              child: const Text(
                                'End Visit',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> endVisit() async {
    setState(() => isEndingVisit = true);
    try {
      _geofenceTimer?.cancel();

      String? token = await storage.read(key: "token");
      String? userId = await storage.read(key: "user_id");
      String? visitId = await storage.read(key: "visit_id");

      if (token == null || userId == null || visitId == null) {
        _showSnackBar("Authentication data missing.", isError: true);
        return;
      }

      Position position = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.high);

      final response = await http.post(
        Uri.parse("$baseUrl/visit-end"),
        headers: {
          'X-App-Version': '2.1.1',
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'user_id': userId,
          'lati': position.latitude,
          'longi': position.longitude,
          'visitId': int.parse(visitId),
          'remarks': _notesController.text.trim(),
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['success'] == true && data['data']['status'] == true) {
          await storage.delete(key: visitActivityKey);
          await storage.delete(key: "visit_id");
          await storage.delete(key: "isCustomerVisited");
          await storage.delete(key: "isVisited");
          _showSnackBar(data['message'] ?? "Visit ended successfully.");
          Navigator.pushReplacementNamed(context, 'Dashboard');
        } else {
          _showSnackBar(data['message'] ?? "Visit could not be ended.",
              isError: true);
        }
      } else {
        _showSnackBar("Failed to end visit. Please try again.", isError: true);
      }
    } catch (e) {
      _showSnackBar("Something went wrong! Please try again.", isError: true);
    } finally {
      setState(() => isEndingVisit = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // backgroundColor: const Color(0xFFF5F5F5),
      backgroundColor: Colors.grey,
      appBar: myAppBar("Visit"),
      drawer: CustomDrawer(),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (isLoading) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ScaleTransition(
              scale: _pulseAnimation,
              child: Container(
                width: 68,
                height: 68,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFFDD2026), Color(0xFFFF4A4F)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.grey.withOpacity(0.3),
                      blurRadius: 20,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: const Icon(Icons.map_rounded,
                    color: Colors.white, size: 30),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'Loading visit details...',
              style: TextStyle(
                color: Colors.grey[600],
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      );
    }

    if (errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: const Color(0xFFF5F5F5),
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.error_outline_rounded,
                    color: Colors.grey[600], size: 40),
              ),
              const SizedBox(height: 20),
              Text(
                'Something went wrong',
                style: TextStyle(
                  color: Colors.grey[800],
                  fontWeight: FontWeight.w700,
                  fontSize: 17,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                errorMessage!,
                style: TextStyle(
                    color: Colors.grey[500], fontSize: 13.5, height: 1.5),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              ElevatedButton.icon(
                onPressed: () {
                  setState(() {
                    isLoading = true;
                    errorMessage = null;
                  });
                  fetchVisitData();
                },
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('Retry'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFDD2026),
                  foregroundColor: Colors.white,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 28, vertical: 12),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                  elevation: 0,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return FadeTransition(
      opacity: _fadeAnimation,
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Geofence Status Banner with gray theme ────────────────
            if (geofenceMessage != null) ...[
              _buildGeofenceBanner(),
              const SizedBox(height: 12),
            ],

            // ── Customer Info Card ────────────────────────────────────
            SlideTransition(
              position: _cardSlideAnimation,
              child: _buildCustomerCard(),
            ),

            const SizedBox(height: 14),

            // ── Main Content (GP Update or Tasks) ─────────────────────
            visitData?['isGpUpdated'] == true
                ? VisitTasksTabview()
                : UpdateGps(),
          ],
        ),
      ),
    );
  }

  Widget _buildGeofenceBanner() {
    final bool inside = isWithinGeofence;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 400),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: inside
              ? [Colors.grey[800]!, Colors.grey[600]!]
              : [Colors.grey[600]!, Colors.grey[400]!],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ),
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.3),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.2),
              borderRadius: BorderRadius.circular(10),
            ),
            child: inside
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.radar_rounded,
                    color: Colors.white, size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  inside ? 'Auto-Ending Visit' : 'Geofence Active',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.3,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  geofenceMessage!,
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.85),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCustomerCard() {
    final name = visitData?['customer_name'] ?? 'N/A';
    final custId = visitData?['cust_erp_id'] ?? 'N/A';
    final contact = visitData?['customer_contact'] ?? 'N/A';

    return GestureDetector(
      onTap: () => setState(() => _isExpanded = !_isExpanded),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeInOut,
        decoration: BoxDecoration(
          // color: Colors.white,
          color: Colors.yellow,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.grey.withOpacity(0.1),
              blurRadius: 16,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // ── Collapsed Header ──────────────────────────────────────
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                children: [
                  // Avatar with Color(0xFFDD2026)
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFFDD2026), Color(0xFFFF4A4F)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Center(
                      child: Text(
                        name.isNotEmpty ? name[0].toUpperCase() : '?',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  // Name + subtitle
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF1A1A2E),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Tap to ${_isExpanded ? 'collapse' : 'view details'}',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: Colors.grey[400],
                          ),
                        ),
                      ],
                    ),
                  ),
                  // Expand toggle
                  AnimatedRotation(
                    turns: _isExpanded ? 0.5 : 0,
                    duration: const Duration(milliseconds: 300),
                    child: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade100,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(
                        Icons.keyboard_arrow_down_rounded,
                        size: 20,
                        color: Colors.grey[600],
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // ── Expanded Details ──────────────────────────────────────
            if (_isExpanded) ...[
              Divider(height: 1, color: Colors.grey.shade200),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Info rows with gray theme
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _infoRow(
                            icon: Icons.badge_outlined,
                            label: 'Customer ID',
                            value: custId,
                          ),
                          const SizedBox(height: 10),
                          _infoRow(
                            icon: Icons.phone_outlined,
                            label: 'Contact',
                            value: contact,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    // End Visit Button with Color(0xFFDD2026)
                    _buildEndVisitButton(),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _infoRow({
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: const Color(0xFFF5F5F5),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, size: 15, color: Colors.grey[600]),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 10.5,
                  color: Colors.grey[500],
                  fontWeight: FontWeight.w500,
                ),
              ),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF1A1A2E),
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildEndVisitButton() {
    return GestureDetector(
      onTap: isEndingVisit ? null : _showConfirmationDialog,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: 64,
        height: 64,
        decoration: BoxDecoration(
          gradient: isEndingVisit
              ? null
              : const LinearGradient(
                  colors: [Color(0xFFDD2026), Color(0xFFFF4A4F)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
          color: isEndingVisit ? Colors.grey.shade200 : null,
          borderRadius: BorderRadius.circular(16),
          boxShadow: isEndingVisit
              ? []
              : [
                  BoxShadow(
                    color: const Color(0xFFDD2026).withOpacity(0.35),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
        ),
        child: Center(
          child: isEndingVisit
              ? const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.5,
                    color: Color(0xFFDD2026),
                  ),
                )
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: const [
                    Icon(Icons.exit_to_app_rounded,
                        color: Colors.white, size: 22),
                    SizedBox(height: 3),
                    Text(
                      'End',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.3,
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}
