import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart';
import 'SpecificEventLead.dart';
import 'SpecificEventImage.dart';
import 'package:test/config/url.dart';

class SpecificEvents extends StatefulWidget {
  final int meetingId;

  const SpecificEvents({super.key, required this.meetingId});

  @override
  State<SpecificEvents> createState() => _SpecificEventsState();
}

class _SpecificEventsState extends State<SpecificEvents> {
  Map<String, dynamic> meetingData = {};
  bool isLoading = true;
  String errorMessage = '';
  bool _meetingStarted = false;
  bool _hasJoined = false;

  final storage = const FlutterSecureStorage();

  static const _accent = Color(0xFFDD2026);
  static const _bg = Color(0xFFF4F5F9);
  static const _textPrimary = Color(0xFF0F1419);
  static const _textMuted = Color(0xFF8492A6);

  @override
  void initState() {
    super.initState();
    _fetchMeetingData();
  }

  Future<void> _fetchMeetingData() async {
    setState(() {
      isLoading = true;
      errorMessage = '';
    });

    try {
      final userId = await storage.read(key: 'user_id');
      final token = await storage.read(key: 'token');

      if (userId == null) throw Exception('User not logged in');

      final int? parsedUserId = int.tryParse(userId);
      if (parsedUserId == null) throw Exception('Invalid user ID format');

      final response = await http.post(
        Uri.parse('$baseUrl/get-meeting-data'),
        headers: {
          'X-App-Version': '2.1.1',
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: json.encode({
          'meeting_id': widget.meetingId,
          'user_id': parsedUserId,
        }),
      );

      if (response.statusCode == 200) {
        final jsonResponse = json.decode(response.body);
        print("Event Details :  $jsonResponse");

        if (jsonResponse['success'] == true &&
            jsonResponse['data'] != null &&
            jsonResponse['data'] is Map) {
          setState(() {
            meetingData = jsonResponse['data'];

            final isStartedValue = meetingData['is_started'];
            if (isStartedValue is int) {
              _meetingStarted = isStartedValue == 1;
            } else if (isStartedValue is String) {
              _meetingStarted = isStartedValue == '1';
            } else if (isStartedValue is bool) {
              _meetingStarted = isStartedValue;
            }

            if (meetingData.containsKey('join_status')) {
              final joinStatusValue = meetingData['join_status'];
              if (joinStatusValue is bool) {
                _hasJoined = joinStatusValue;
              } else if (joinStatusValue is int) {
                _hasJoined = joinStatusValue == 1;
              } else if (joinStatusValue is String) {
                _hasJoined = joinStatusValue == '1' ||
                    joinStatusValue.toLowerCase() == 'true';
              }
            }

            isLoading = false;
          });
        } else {
          setState(() {
            errorMessage = jsonResponse['data']?.toString() ??
                jsonResponse['message']?.toString() ??
                'Failed to load event data';
            isLoading = false;
          });
        }
      } else {
        setState(() {
          errorMessage = 'Server error: ${response.statusCode}';
          isLoading = false;
        });
      }
    } catch (e) {
      setState(() {
        errorMessage = 'Error: $e';
        isLoading = false;
      });
    }
  }

  String _formatDate(String dateString) {
    try {
      final date = DateTime.parse(dateString);
      const months = [
        'January', 'February', 'March', 'April', 'May', 'June',
        'July', 'August', 'September', 'October', 'November', 'December'
      ];
      return '${months[date.month - 1]} ${date.day}, ${date.year}';
    } catch (e) {
      return dateString;
    }
  }

  String _formatTime(String timeString) {
    try {
      final parts = timeString.split(':');
      if (parts.length >= 2) {
        final hour = int.tryParse(parts[0]) ?? 0;
        final minute = parts[1];
        final period = hour >= 12 ? 'PM' : 'AM';
        final display = hour > 12 ? hour - 12 : (hour == 0 ? 12 : hour);
        return '${display.toString().padLeft(2, '0')}:$minute $period';
      }
      return timeString;
    } catch (e) {
      return timeString;
    }
  }

  Future<bool> _requestLocationPermission() async {
    final status = await Permission.location.request();
    if (status.isGranted) return true;
    if (status.isPermanentlyDenied) openAppSettings();
    _showSnackBar(
      status.isPermanentlyDenied
          ? 'Please enable location permission in settings'
          : 'Location permission is required',
      isError: true,
    );
    return false;
  }

  Future<Position?> _getCurrentLocation() async {
    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        _showSnackBar('Please enable location services', isError: true);
        return null;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          _showSnackBar('Location permission denied', isError: true);
          return null;
        }
      }
      if (permission == LocationPermission.deniedForever) {
        _showSnackBar('Location permission permanently denied', isError: true);
        return null;
      }

      return await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          distanceFilter: 0,
        ),
      );
    } catch (e) {
      return null;
    }
  }

  void _showSnackBar(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(
              isError ? Icons.error_outline : Icons.check_circle_outline,
              color: Colors.white,
              size: 18,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        backgroundColor: isError ? Colors.red.shade700 : Colors.green.shade700,
        duration: const Duration(seconds: 3),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
      ),
    );
  }

  void _showLoadingDialog(String message) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => Dialog(
        backgroundColor: Colors.transparent,
        elevation: 0,
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: const Color(0xFFEEEFF4)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CircularProgressIndicator(
                color: _accent,
                strokeWidth: 2.5,
              ),
              const SizedBox(height: 16),
              Text(
                message,
                style: const TextStyle(
                  fontSize: 13,
                  color: _textMuted,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _startMeetingWithLocation() async {
    final hasPermission = await _requestLocationPermission();
    if (!hasPermission) return;

    _showLoadingDialog('Getting your location...');

    try {
      final position = await _getCurrentLocation();
      if (Navigator.canPop(context)) Navigator.of(context).pop();

      if (position == null) {
        _showSnackBar('Unable to get location. Please try again.', isError: true);
        return;
      }

      await _startMeeting(position.latitude, position.longitude);
    } catch (e) {
      if (Navigator.canPop(context)) Navigator.of(context).pop();
      _showSnackBar('Error getting location: $e', isError: true);
    }
  }

  Future<void> _startMeeting(double latitude, double longitude) async {
    _showLoadingDialog('Starting event...');

    try {
      final userId = await storage.read(key: 'user_id');
      final token = await storage.read(key: 'token');
      if (userId == null) throw Exception('User not logged in');

      final response = await http.post(
        Uri.parse('$baseUrl/start-meeting'),
        headers: {
          'X-App-Version': '2.1.1',
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: json.encode({
          'user_id': int.parse(userId),
          'meeting_id': widget.meetingId,
          'lati': latitude.toString(),
          'longi': longitude.toString(),
        }),
      );

      if (Navigator.canPop(context)) Navigator.of(context).pop();

      if (response.statusCode == 200) {
        final jsonResponse = json.decode(response.body);
        print("START EVENT##$jsonResponse");
        final success = jsonResponse['success'];
        if (success == true ||
            success == 1 ||
            success.toString().toLowerCase() == 'true') {
          setState(() {
            _meetingStarted = true;
            _hasJoined = true;
          });
          _showSnackBar(
            jsonResponse['message']?.toString() ?? 'Event started successfully',
          );
        } else {
          String msg = 'Failed to start event';
          if (jsonResponse['message'] != null && 
              jsonResponse['message'] != false && 
              jsonResponse['message'].toString() != 'false' &&
              jsonResponse['message'].toString().isNotEmpty) {
            msg = jsonResponse['message'].toString();
          } else if (jsonResponse['data'] != null) {
            msg = jsonResponse['data'].toString();
          }
          _showErrorAlert('Event Not Approved', msg);
          return;
        }
      } else {
        throw Exception('Server error: ${response.statusCode}');
      }
    } catch (e) {
      if (Navigator.canPop(context)) Navigator.of(context).pop();
      _showSnackBar(
        e.toString().replaceAll('Exception: ', ''),
        isError: true,
      );
    }
  }

  Future<void> _joinMeeting() async {
    _showLoadingDialog('Joining event...');

    try {
      final userId = await storage.read(key: 'user_id');
      final token = await storage.read(key: 'token');
      if (userId == null) throw Exception('User not logged in');

      final response = await http.post(
        Uri.parse('$baseUrl/join-meeting'),
        headers: {
          'X-App-Version': '2.1.1',
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: json.encode({
          'user_id': int.parse(userId),
          'meeting_id': widget.meetingId,
        }),
      );

      if (Navigator.canPop(context)) Navigator.of(context).pop();

      if (response.statusCode == 200) {
        final jsonResponse = json.decode(response.body);
        final success = jsonResponse['success'];
        if (success == true ||
            success == 1 ||
            success.toString().toLowerCase() == 'true') {
          setState(() => _hasJoined = true);
          _showSnackBar(
            jsonResponse['message']?.toString() ?? 'Joined event successfully',
          );
        } else {
          final msg = jsonResponse['message']?.toString().isNotEmpty == true
              ? jsonResponse['message'].toString()
              : jsonResponse['data']?.toString() ?? 'Failed to join event';
          throw Exception(msg);
        }
      } else {
        throw Exception('Server error: ${response.statusCode}');
      }
    } catch (e) {
      if (Navigator.canPop(context)) Navigator.of(context).pop();
      _showSnackBar(
        e.toString().replaceAll('Exception: ', ''),
        isError: true,
      );
    }
  }

  Future<void> _leaveMeeting() async {
    _showLoadingDialog('Leaving event...');

    try {
      final userId = await storage.read(key: 'user_id');
      final token = await storage.read(key: 'token');
      if (userId == null) throw Exception('User not logged in');

      final position = await _getCurrentLocation();
      final lat = position?.latitude ?? 0.0;
      final lng = position?.longitude ?? 0.0;

      final response = await http.post(
        Uri.parse('$baseUrl/leave-meeting'),
        headers: {
          'X-App-Version': '2.1.1',
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: json.encode({
          'user_id': int.parse(userId),
          'meeting_id': widget.meetingId,
          'lati': lat,
          'longi': lng,
        }),
      );

      if (Navigator.canPop(context)) Navigator.of(context).pop();

      if (response.statusCode == 200) {
        final jsonResponse = json.decode(response.body);
        final success = jsonResponse['success'];
        if (success == true ||
            success == 1 ||
            success.toString().toLowerCase() == 'true') {
          setState(() => _hasJoined = false);
          _showSnackBar(
            jsonResponse['message']?.toString() ?? 'Left event successfully',
          );
        } else {
          final msg = jsonResponse['message']?.toString() ??
              jsonResponse['data']?.toString() ??
              'Failed to leave event';
          throw Exception(msg);
        }
      } else {
        throw Exception('Server error: ${response.statusCode}');
      }
    } catch (e) {
      if (Navigator.canPop(context)) Navigator.of(context).pop();
      _showSnackBar(
        e.toString().replaceAll('Exception: ', ''),
        isError: true,
      );
    }
  }

  void _showLeaveConfirmation() {
    showDialog(
      context: context,
      builder: (_) => Dialog(
        backgroundColor: Colors.transparent,
        elevation: 0,
        insetPadding: const EdgeInsets.all(24),
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: const Color(0xFFEEEFF4)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(width: 3, height: 18, color: _accent),
                  const SizedBox(width: 10),
                  const Icon(Icons.exit_to_app_rounded,
                      color: _accent, size: 18),
                  const SizedBox(width: 8),
                  const Text(
                    'Leave Event',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: _textPrimary,
                      letterSpacing: 0.2,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              const Text(
                'Are you sure you want to leave this event?',
                style: TextStyle(
                  fontSize: 13,
                  color: _textMuted,
                  fontWeight: FontWeight.w400,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(context).pop(),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(
                            color: Color(0xFFDDE2EE), width: 1.5),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(6)),
                        padding: const EdgeInsets.symmetric(vertical: 13),
                      ),
                      child: const Text(
                        'Cancel',
                        style: TextStyle(
                          color: _textMuted,
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                          letterSpacing: 0.3,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () async {
                        Navigator.of(context).pop();
                        await _leaveMeeting();
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _accent,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(6)),
                        elevation: 0,
                      ),
                      child: const Text(
                        'Leave',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                          letterSpacing: 0.3,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      appBar: _buildAppBar(),
      body: isLoading
          ? _buildLoading()
          : errorMessage.isNotEmpty
              ? _buildError()
              : _buildBody(),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      leading: IconButton(
        icon: const Icon(Icons.arrow_back_ios_new_rounded,
            color: Colors.white, size: 18),
        onPressed: () => Navigator.of(context).pop(),
      ),
      title: const Text(
        'Event Details',
        style: TextStyle(
          color: Colors.white,
          fontSize: 16,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.3,
        ),
      ),
      backgroundColor: _accent,
      foregroundColor: Colors.white,
      centerTitle: true,
      elevation: 0,
      systemOverlayStyle: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
      ),
      iconTheme: const IconThemeData(color: Colors.white),
    );
  }

  Widget _buildLoading() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const SizedBox(
            width: 32,
            height: 32,
            child: CircularProgressIndicator(color: _accent, strokeWidth: 2.5),
          ),
          const SizedBox(height: 16),
          const Text(
            'Loading event details...',
            style: TextStyle(
              fontSize: 13,
              color: _textMuted,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.3,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildError() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: const Color(0xFFFFEBEB),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: const Color(0xFFFFCDD2)),
              ),
              child: const Icon(Icons.error_outline_rounded,
                  color: _accent, size: 32),
            ),
            const SizedBox(height: 20),
            const Text(
              'Event Not Available',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: _textPrimary,
                letterSpacing: -0.2,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              errorMessage,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13,
                color: _textMuted,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 24),
            SizedBox(
              height: 44,
              child: ElevatedButton.icon(
                onPressed: _fetchMeetingData,
                icon: const Icon(Icons.refresh_rounded, size: 16),
                label: const Text('Try Again'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _accent,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(4)),
                  textStyle: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.5),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildStatusBanner(),
          const SizedBox(height: 12),
          _buildInfoCard(),
          const SizedBox(height: 12),
          _buildDetailsCard(),
          const SizedBox(height: 12),
          _buildActionButton(),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerRight,
            child: ElevatedButton.icon(
              onPressed: () {
                if (!_meetingStarted) {
                  _showMeetingNotStartedAlert();
                  return;
                }
                _showAddDetailsModal(context);
              },
              icon: const Icon(Icons.add_circle_outline, size: 16),
              label: const Text(
                'More Activity',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: _meetingStarted ? const Color(0xFFDD2026) : Colors.grey,
                elevation: 0,
                side: BorderSide(color: _meetingStarted ? const Color(0xFFDD2026) : Colors.grey.shade400),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              ),
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  void _showMeetingNotStartedAlert() {
    showDialog(
      context: context,
      builder: (_) => Dialog(
        backgroundColor: Colors.transparent,
        elevation: 0,
        insetPadding: const EdgeInsets.all(24),
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: const Color(0xFFEEEFF4)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(width: 3, height: 18, color: const Color(0xFFDD2026)),
                  const SizedBox(width: 10),
                  const Icon(Icons.lock_clock_rounded,
                      color: Color(0xFFDD2026), size: 18),
                  const SizedBox(width: 8),
                  const Text(
                    'Event Not Started',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: _textPrimary,
                      letterSpacing: 0.2,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              const Text(
                'More Activity is only available after the event has been started.',
                style: TextStyle(
                  fontSize: 13,
                  color: _textMuted,
                  fontWeight: FontWeight.w400,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () => Navigator.of(context).pop(),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _accent,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(6)),
                    elevation: 0,
                  ),
                  child: const Text(
                    'OK',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                      letterSpacing: 0.3,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showErrorAlert(String title, String message) {
    showDialog(
      context: context,
      builder: (_) => Dialog(
        backgroundColor: Colors.transparent,
        elevation: 0,
        insetPadding: const EdgeInsets.all(24),
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: const Color(0xFFEEEFF4)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(width: 3, height: 18, color: _accent),
                  const SizedBox(width: 10),
                  const Icon(Icons.error_outline_rounded,
                      color: _accent, size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      title,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: _textPrimary,
                        letterSpacing: 0.2,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                message,
                style: const TextStyle(
                  fontSize: 13,
                  color: _textMuted,
                  fontWeight: FontWeight.w400,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () => Navigator.of(context).pop(),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _accent,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(6)),
                    elevation: 0,
                  ),
                  child: const Text(
                    'OK',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                      letterSpacing: 0.3,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showAddDetailsModal(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Container(
          height: MediaQuery.of(context).size.height * 0.7,
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: DefaultTabController(
            length: 2,
            child: Column(
              children: [
                const SizedBox(height: 12),
                Container(
                  width: 40,
                  height: 4,
                  decoration: const BoxDecoration(
                    color: Colors.grey,
                    borderRadius: BorderRadius.all(Radius.circular(2)),
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'More Activity',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 16),
                const TabBar(
                  labelColor: Color(0xFFDD2026),
                  unselectedLabelColor: Colors.black54,
                  indicatorColor: Color(0xFFDD2026),
                  tabs: [
                    Tab(text: 'Lead'),
                    Tab(text: 'Image'),
                  ],
                ),
                Expanded(
                  child: TabBarView(
                    children: [
                      SpecificEventLead(meetingId: widget.meetingId, attendiesId: 0),
                      SpecificEventImage(meetingId: widget.meetingId),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // Top status banner — shows LIVE or NOT STARTED
  Widget _buildStatusBanner() {
    final isLive = _meetingStarted;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: isLive ? const Color(0xFFE0F9F1) : const Color(0xFFFFF3E0),
        borderRadius: BorderRadius.circular(6),
        border: Border(
          left: BorderSide(
            color: isLive ? const Color(0xFF00C07F) : const Color(0xFFF57C00),
            width: 3,
          ),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(
              color: isLive ? const Color(0xFF00C07F) : const Color(0xFFF57C00),
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 10),
          Text(
            isLive ? 'EVENT IS LIVE' : 'EVENT NOT STARTED',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: isLive
                  ? const Color(0xFF00C07F)
                  : const Color(0xFFF57C00),
              letterSpacing: 0.9,
            ),
          ),
          if (_hasJoined && isLive) ...[
            const Spacer(),
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: const Color(0xFF00C07F),
                borderRadius: BorderRadius.circular(3),
              ),
              child: const Text(
                'JOINED',
                style: TextStyle(
                  fontSize: 9,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                  letterSpacing: 0.9,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  // Main info card — event name, type, location
  Widget _buildInfoCard() {
    final name = meetingData['me_name']?.toString() ??
        meetingData['meeting_type']?.toString() ??
        'Unnamed Event';
    final place = (meetingData['meeting_place']?.toString() ?? '')
        .replaceAll('\n', ', ')
        .replaceAll(RegExp(r'ID:\s*\d+,?\s*'), '')
        .trim();

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFE8EAF0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(width: 4, color: _accent),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // EVENT tag
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF3E5F5),
                          borderRadius: BorderRadius.circular(3),
                        ),
                        child: const Text(
                          'EVENT',
                          style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF7B1FA2),
                            letterSpacing: 0.9,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        name,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: _textPrimary,
                          letterSpacing: -0.3,
                          height: 1.2,
                        ),
                      ),
                      if (place.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Container(
                              width: 24,
                              height: 24,
                              decoration: BoxDecoration(
                                color: _accent.withOpacity(0.08),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Icon(Icons.location_on_rounded,
                                  size: 13,
                                  color: _accent.withOpacity(0.85)),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                place,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: _textMuted,
                                  fontWeight: FontWeight.w500,
                                  height: 1.3,
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Details card — date, time, created by, status
  Widget _buildDetailsCard() {
    final date = _formatDate(
        meetingData['meeting_date']?.toString() ?? '');
    final time = meetingData['start_time'] != null
        ? _formatTime(meetingData['start_time'].toString())
        : 'Not set';
    final createdBy =
        meetingData['created_by']?.toString() ?? 'Unknown';
    final status =
        meetingData['meeting_status']?.toString() ?? 'Unknown';

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFE8EAF0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Container(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            decoration: const BoxDecoration(
              color: Color(0xFFF4F5F9),
              borderRadius: BorderRadius.vertical(top: Radius.circular(8)),
            ),
            child: Row(
              children: [
                Container(width: 3, height: 14, color: _accent),
                const SizedBox(width: 8),
                const Text(
                  'EVENT DETAILS',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: _textMuted,
                    letterSpacing: 1.1,
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: Color(0xFFEEEFF4)),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              children: [
                _detailRow(
                  icon: Icons.calendar_today_rounded,
                  label: 'DATE',
                  value: date,
                ),
                const SizedBox(height: 14),
                _detailRow(
                  icon: Icons.access_time_rounded,
                  label: 'TIME',
                  value: time,
                ),
                const SizedBox(height: 14),
                _detailRow(
                  icon: Icons.person_rounded,
                  label: 'CREATED BY',
                  value: createdBy,
                ),
                const SizedBox(height: 14),
                _detailRow(
                  icon: Icons.info_outline_rounded,
                  label: 'STATUS',
                  value: status,
                  valueWidget: _statusPill(status),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _detailRow({
    required IconData icon,
    required String label,
    required String value,
    Widget? valueWidget,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: _accent.withOpacity(0.07),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Icon(icon, size: 15, color: _accent.withOpacity(0.85)),
        ),
        const SizedBox(width: 12),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: const TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: _textMuted,
                letterSpacing: 0.8,
              ),
            ),
            const SizedBox(height: 2),
            valueWidget ??
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: _textPrimary,
                  ),
                ),
          ],
        ),
      ],
    );
  }

  Widget _statusPill(String status) {
    Color color;
    Color bg;
    switch (status.toLowerCase()) {
      case 'approved':
        color = const Color(0xFF00C07F);
        bg = const Color(0xFFE0F9F1);
        break;
      case 'proposed':
        color = const Color(0xFF2979FF);
        bg = const Color(0xFFE8F0FF);
        break;
      case 'rejected':
        color = _accent;
        bg = const Color(0xFFFFEBEB);
        break;
      default:
        color = _textMuted;
        bg = const Color(0xFFF0F0F0);
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(3),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 5,
            height: 5,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 5),
          Text(
            status.toUpperCase(),
            style: TextStyle(
              fontSize: 9,
              fontWeight: FontWeight.w800,
              color: color,
              letterSpacing: 0.8,
            ),
          ),
        ],
      ),
    );
  }

  // Primary CTA — changes based on state
  Widget _buildActionButton() {
    if (_hasJoined) {
      return _actionBtn(
        label: 'LEAVE EVENT',
        icon: Icons.exit_to_app_rounded,
        color: const Color(0xFFE53935),
        onPressed: _showLeaveConfirmation,
      );
    } else if (_meetingStarted) {
      return _actionBtn(
        label: 'JOIN EVENT',
        icon: Icons.group_add_rounded,
        color: const Color(0xFF00C07F),
        onPressed: _joinMeeting,
      );
    } else {
      return _actionBtn(
        label: 'START EVENT',
        icon: Icons.play_arrow_rounded,
        color: _accent,
        onPressed: _startMeetingWithLocation,
      );
    }
  }

  Widget _actionBtn({
    required String label,
    required IconData icon,
    required Color color,
    required VoidCallback onPressed,
  }) {
    return SizedBox(
      width: double.infinity,
      height: 50,
      child: ElevatedButton.icon(
        onPressed: onPressed,
        icon: Icon(icon, size: 20),
        label: Text(
          label,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.0,
          ),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: color,
          foregroundColor: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(6),
          ),
        ),
      ),
    );
  }
}

