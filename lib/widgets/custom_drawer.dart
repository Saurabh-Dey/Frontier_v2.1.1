import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:geolocator/geolocator.dart';
import 'package:test/helper/location_service.dart';
import 'package:test/screens/Login/phone.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:test/services/location_tracking_service.dart';
import 'package:test/helper/language_helper.dart';
import 'package:test/config/url.dart';


class CustomDrawer extends StatefulWidget {
  const CustomDrawer({super.key});

  @override
  _CustomDrawerState createState() => _CustomDrawerState();
}

class _CustomDrawerState extends State<CustomDrawer>
    with SingleTickerProviderStateMixin {
  bool isDutyStarted = false;
  bool isHistoryExpanded = false;
  bool _isMeetingsVisible = false; // ← NEW: controls Meetings visibility
  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;
  bool _isLoggingOut = false;
  int _offlineSyncCount = 0;
  bool _isSyncing = false;

  // Design tokens matching dashboard
  static const Color _primaryRed = Color(0xffDD2026);
  static const Color _textPrimary = Colors.black87;
  static const Color _textSecondary = Color(0xFF6B7280);

  // API endpoints
  static const String _logoutApiUrl = '$baseUrl/logout';
  static const String _dutyActivityUrl =
      '$baseUrl/duty-activity'; // ← NEW

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeInOut),
    );
    _loadDutyStatus();
    _fetchDutyActivity(); // ← NEW: fetch duty activity on init
    _fetchOfflineSyncCount();
    _animationController.forward();
  }

  Future<void> _fetchOfflineSyncCount() async {
    int count = await LocationTrackingService().getOfflineLocationCount();
    setState(() {
      _offlineSyncCount = count;
    });
  }

  Future<void> _handleManualSync() async {
    if (_isSyncing || _offlineSyncCount == 0) return;
    
    setState(() {
      _isSyncing = true;
    });
    
    bool synced = await LocationTrackingService().syncOfflineLocationsManually();
    
    if (synced) {
      await _fetchOfflineSyncCount();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Offline locations synced successfully')),
        );
      }
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No internet connection for sync')),
        );
      }
    }
    
    setState(() {
      _isSyncing = false;
    });
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  Future<void> _loadDutyStatus() async {
    const storage = FlutterSecureStorage();
    final String? dutyStatus = await storage.read(key: 'isDutyStarted');
    setState(() {
      isDutyStarted = dutyStatus == 'true';
    });
  }

  // ─── NEW: fetch /duty-activity and update _isMeetingsVisible ─────────────
  Future<void> _fetchDutyActivity() async {
    try {
      const storage = FlutterSecureStorage();
      final String? token = await storage.read(key: 'token');

      if (token == null || token.isEmpty) return;

      final response = await http.post(
        Uri.parse(_dutyActivityUrl),
        headers: {
          'Authorization': 'Bearer $token',
          'X-App-Version': '2.1.1',
          'Content-Type': 'application/json',
        },
      );

      if (response.statusCode == 200) {
        final Map<String, dynamic> responseData = json.decode(response.body);

        if (responseData['success'] == true) {
          final data = responseData['data'];
          final bool dutyStarted = data['isDutyStarted'] == true;

          setState(() {
            _isMeetingsVisible = dutyStarted;
            // Also sync isDutyStarted from API response
            isDutyStarted = dutyStarted;
          });
          await LocationTrackingService.updateDutyStatus(dutyStarted);

          print('Duty activity fetched. isDutyStarted: $dutyStarted');
        }
      } else {
        print('Duty activity API failed: ${response.statusCode}');
      }
    } catch (e) {
      print('Error fetching duty activity: $e');
    }
  }
  // ─────────────────────────────────────────────────────────────────────────

  Future<Position?> _getLocation() async {
    try {
      Position position = await getLocation();
      return position;
    } catch (e) {
      print('Error getting location for logout: $e');
      return null;
    }
  }

  Future<void> _callLogoutApi(String token, Position? position) async {
    try {
      Map<String, dynamic> requestBody = {};

      if (position != null) {
        requestBody['lati'] = position.latitude;
        requestBody['longi'] = position.longitude;
        print(
            'Logout with location: ${position.latitude}, ${position.longitude}');
      } else {
        print('Logout without location data');
      }

      final response = await http.post(
        Uri.parse(_logoutApiUrl),
        headers: {
          'Authorization': 'Bearer $token',
          'X-App-Version': '2.1.1',
          'Content-Type': 'application/json',
        },
        body: jsonEncode(requestBody),
      );

      if (response.statusCode == 200) {
        final Map<String, dynamic> responseData = json.decode(response.body);
        if (responseData['success'] == true) {
          print('Logout API call successful: ${responseData['message']}');
        } else {
          print('Logout API returned error: ${responseData['message']}');
        }
      } else {
        print(
            'Logout API call failed with status code: ${response.statusCode}');
        print('Response body: ${response.body}');
      }
    } catch (e) {
      print('Error calling logout API: $e');
    }
  }

  Future<void> _logout(BuildContext context) async {
    setState(() {
      _isLoggingOut = true;
    });

    const storage = FlutterSecureStorage();
    final String? token = await storage.read(key: 'token');

    final allData = await storage.readAll();
    print('Secure Storage Data before logout:');
    allData.forEach((key, value) {
      print('$key: $value');
    });

    Position? position;
    if (token != null && token.isNotEmpty) {
      position = await _getLocation();
    }

    if (token != null && token.isNotEmpty) {
      await _callLogoutApi(token, position);
    }

    await storage.delete(key: 'user_id');
    await storage.delete(key: 'token');
    await storage.delete(key: 'vehicle_mode');
    await storage.delete(key: 'isVisited');
    await LocationTrackingService.updateDutyStatus(false);

    print('Secure Storage Data after logout:');
    allData.forEach((key, value) {
      print('$key: $value');
    });

    setState(() {
      _isLoggingOut = false;
    });

    Navigator.pushAndRemoveUntil(context, MaterialPageRoute(builder: (context) {
      return const MyPhone();
    }), (route) => false);
  }

  Future<void> _showLogoutConfirmationDialog(BuildContext context) async {
    if (isDutyStarted) {
      _showEndDutyAlertDialog(context);
    } else {
      final bool shouldLogout = await showDialog(
            context: context,
            barrierDismissible: false,
            builder: (context) => Dialog(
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
                            color: _primaryRed,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Icon(
                          Icons.logout_rounded,
                          color: _primaryRed,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        const Text(
                          'Confirm Logout',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: _textPrimary,
                            letterSpacing: 0.3,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: Text(
                        'Are you sure you want to log out? You will need to sign in again to access your account.',
                        style: TextStyle(
                          fontSize: 13,
                          color: Colors.grey.shade700,
                          fontWeight: FontWeight.w400,
                          height: 1.5,
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => Navigator.of(context).pop(false),
                            style: OutlinedButton.styleFrom(
                              side: BorderSide(color: Colors.grey.shade300),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                            ),
                            child: Text(
                              'Cancel',
                              style: TextStyle(
                                color: Colors.grey.shade700,
                                fontWeight: FontWeight.w600,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: ElevatedButton(
                            onPressed: () => Navigator.of(context).pop(true),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: _primaryRed,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                              elevation: 0,
                            ),
                            child: const Text(
                              'Logout',
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 13,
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
          ) ??
          false;

      if (shouldLogout) {
        _logout(context);
      }
    }
  }

  Future<void> _showEndDutyAlertDialog(BuildContext context) async {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return Dialog(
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
                        color: Colors.red,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Icon(
                      Icons.warning_rounded,
                      color: Colors.red,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    const Text(
                      'Duty Active',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: _textPrimary,
                        letterSpacing: 0.3,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: Text(
                    'Please end your current duty session before logging out.',
                    style: TextStyle(
                      fontSize: 13,
                      color: Colors.grey.shade700,
                      fontWeight: FontWeight.w400,
                      height: 1.5,
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _primaryRed,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      elevation: 0,
                    ),
                    child: const Text(
                      'Got it',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildDrawerItem({
    required IconData icon,
    required String title,
    required VoidCallback onTap,
    Color iconColor = _primaryRed,
    bool isSubItem = false,
    bool showDutyIndicator = false,
  }) {
    return Container(
      margin: EdgeInsets.symmetric(
        horizontal: isSubItem ? 8 : 12,
        vertical: 2,
      ),
      child: Stack(
        children: [
          Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              splashColor: _primaryRed.withOpacity(0.06),
              highlightColor: _primaryRed.withOpacity(0.03),
              onTap: onTap,
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: isSubItem ? 20 : 16,
                  vertical: 12,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: iconColor.withOpacity(0.08),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        icon,
                        color: iconColor,
                        size: 18,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Text(
                        title,
                        style: TextStyle(
                          fontSize: isSubItem ? 13 : 14,
                          fontWeight: FontWeight.w500,
                          color: _textPrimary,
                          letterSpacing: 0.2,
                        ),
                      ),
                    ),
                    Icon(
                      Icons.chevron_right_rounded,
                      color: Colors.grey.shade300,
                      size: 18,
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (showDutyIndicator && isDutyStarted)
            Positioned(
              right: 36,
              top: 0,
              bottom: 0,
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.green.shade50,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: Colors.green.shade200,
                      width: 1,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: Colors.green.shade500,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'On Duty',
                        style: TextStyle(
                          color: Colors.green.shade700,
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.3,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Drawer(
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.only(
          topRight: Radius.circular(16),
          bottomRight: Radius.circular(16),
        ),
      ),
      child: FadeTransition(
        opacity: _fadeAnimation,
        child: Column(
          children: [
            // Header with logo
            Container(
              width: double.infinity,
              height: 180,
              decoration: const BoxDecoration(
                color: Color(0xffDD2026),
                borderRadius: BorderRadius.only(
                  topRight: Radius.circular(16),
                ),
              ),
              child: Stack(
                children: [
                  ClipRRect(
                    borderRadius: const BorderRadius.only(
                      topRight: Radius.circular(16),
                    ),
                    child: SizedBox(
                      width: double.infinity,
                      height: double.infinity,
                      child: Image.asset(
                        'assets/elegantlogo.jpg',
                        width: double.infinity,
                        height: double.infinity,
                      ),
                    ),
                  ),
                  Container(
                    width: double.infinity,
                    height: double.infinity,
                    decoration: BoxDecoration(
                      borderRadius: const BorderRadius.only(
                        topRight: Radius.circular(16),
                      ),
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.transparent,
                          Colors.black.withOpacity(0.2),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Section title
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 6),
              child: Row(
                children: [
                  Container(
                    width: 3,
                    height: 14,
                    decoration: BoxDecoration(
                      color: _primaryRed,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Text(
                    'Menu',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: _textSecondary,
                      letterSpacing: 0.5,
                    ),
                  ),
                ],
              ),
            ),

            // Navigation Items
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.only(top: 4, bottom: 8),
                child: ValueListenableBuilder<String>(
                  valueListenable: LanguageHelper.currentLanguage,
                  builder: (context, currentLang, _) {
                    return Column(
                      children: [
                        _buildDrawerItem(
                          icon: Icons.dashboard_rounded,
                          title: LanguageHelper.tr('Dashboard'),
                          onTap: () => Navigator.pushNamed(context, 'Dashboard'),
                          showDutyIndicator: true,
                        ),
                        _buildDrawerItem(
                          icon: Icons.people_rounded,
                          title: LanguageHelper.tr('Team'),
                          iconColor: Colors.blue,
                          onTap: () => Navigator.pushNamed(context, 'MyTeam'),
                        ),
                    _buildDrawerItem(
                      icon: Icons.card_giftcard_rounded,
                      title: 'Gift Distribution',
                      iconColor: Colors.blue,
                      onTap: () => Navigator.pushNamed(context, 'GiftDistribution'),
                    ),
                    _buildDrawerItem(
                      icon: Icons.checklist_rounded,
                      title: 'Attendance',
                      iconColor: Colors.green,
                      onTap: () => Navigator.pushNamed(context, 'Attendance'),
                    ),
                    _buildDrawerItem(
                      icon: Icons.account_balance_wallet_rounded,
                      title: 'Expenses',
                      iconColor: Colors.orange,
                      onTap: () => Navigator.pushNamed(context, 'Expenses'),
                    ),
                    _buildDrawerItem(
                      icon: Icons.event_available_rounded,
                      title: 'Leave',
                      iconColor: Colors.purple,
                      onTap: () => Navigator.pushNamed(context, 'Apply Leave'),
                    ),
                    _buildDrawerItem(
                      icon: Icons.help,
                      title: 'Help',
                      iconColor: Colors.purple,
                      onTap: () => Navigator.pushNamed(context, 'Help'),
                    ),
                    // _buildDrawerItem(
                    //   icon: Icons.local_offer_rounded,
                    //   title: 'Scheme',
                    //   iconColor: Colors.amber.shade800,
                    //   onTap: () => Navigator.pushNamed(context, 'Scheme'),
                    // ),
                    // _buildDrawerItem(
                    //   icon: Icons.event_note_outlined,
                    //   title: 'PJP',
                    //   iconColor: Colors.purple,
                    //   onTap: () => Navigator.pushNamed(context, 'Pjp'),
                    // ),
                    // _buildDrawerItem(
                    //   icon: Icons.event_note_outlined,
                    //   title: 'PJP Blockwise',
                    //   iconColor: Colors.purple,
                    //   onTap: () => Navigator.pushNamed(context, 'Pjp'),
                    // ),
                    
                    _buildDrawerItem(
                      icon: Icons.shopping_cart,
                      title: 'Remote Orders',
                      iconColor: Colors.indigo,
                      onTap: () =>
                          Navigator.pushNamed(context, 'OfflineOrderTabView'),
                    ),
                    _buildDrawerItem(
                      icon: Icons.sync,
                      title: _isSyncing ? 'Syncing...' : 'Sync Locations ($_offlineSyncCount)',
                      iconColor: Colors.teal,
                      onTap: () {
                        if (_offlineSyncCount > 0) {
                          _handleManualSync();
                        } else if (!_isSyncing) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('No offline data to sync')),
                          );
                        }
                      },
                    ),

                    // ─── Meetings: only shown when isDutyStarted is true ───
                    if (_isMeetingsVisible)
                      _buildDrawerItem(
                        icon: Icons.calendar_today,
                        title: 'Meetings / Events',
                        iconColor: Colors.cyan,
                        onTap: () =>
                            Navigator.pushNamed(context, 'Meetings'),
                      ),
                    // ──────────────────────────────────────────────────────

                    // Divider before History
                    Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 20, vertical: 6),
                      child: Divider(
                        color: Colors.grey.shade200,
                        height: 1,
                      ),
                    ),

                    // History Accordion
                    Container(
                      margin: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 2),
                      child: Theme(
                        data: Theme.of(context)
                            .copyWith(dividerColor: Colors.transparent),
                        child: ExpansionTile(
                          leading: Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: Colors.amber.withOpacity(0.08),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(
                              Icons.history_rounded,
                              color: Colors.amber.shade700,
                              size: 18,
                            ),
                          ),
                          title: const Text(
                            'History',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                              color: _textPrimary,
                              letterSpacing: 0.2,
                            ),
                          ),
                          trailing: Icon(
                            isHistoryExpanded
                                ? Icons.keyboard_arrow_up_rounded
                                : Icons.keyboard_arrow_down_rounded,
                            color: Colors.grey.shade400,
                            size: 20,
                          ),
                          onExpansionChanged: (expanded) {
                            setState(() {
                              isHistoryExpanded = expanded;
                            });
                          },
                          tilePadding:
                              const EdgeInsets.symmetric(horizontal: 16),
                          childrenPadding: const EdgeInsets.only(left: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          children: [
                            _buildDrawerItem(
                              icon: Icons.shopping_cart_rounded,
                              title: 'Orders',
                              iconColor: Colors.deepOrange,
                              onTap: () =>
                                  Navigator.pushNamed(context, 'OrdersHistory'),
                              isSubItem: true,
                            ),
                            _buildDrawerItem(
                              icon: Icons.location_on_rounded,
                              title: LanguageHelper.tr('Visits'),
                              iconColor: Colors.blue.shade600,
                              onTap: () =>
                                  Navigator.pushNamed(context, 'VisitsHistory'),
                              isSubItem: true,
                            ),
                          ],
                        ),
                      ),
                    ),

                    // Language Selector
                    // Padding(
                    //   padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                    //   child: Row(
                    //     children: [
                    //       Icon(Icons.language, color: Colors.grey.shade600, size: 22),
                    //       const SizedBox(width: 12),
                    //       Expanded(
                    //         child: DropdownButtonHideUnderline(
                    //           child: DropdownButton<String>(
                    //             value: currentLang,
                    //             isExpanded: true,
                    //             icon: Icon(Icons.arrow_drop_down, color: Colors.grey.shade600),
                    //             style: const TextStyle(
                    //               fontSize: 14,
                    //               fontWeight: FontWeight.w500,
                    //               color: _textPrimary,
                    //             ),
                    //             onChanged: (String? newValue) {
                    //               if (newValue != null) {
                    //                 LanguageHelper.currentLanguage.value = newValue;
                    //               }
                    //             },
                    //             items: <String>['English', 'Hindi', 'Bengali']
                    //                 .map<DropdownMenuItem<String>>((String value) {
                    //               return DropdownMenuItem<String>(
                    //                 value: value,
                    //                 child: Text(value),
                    //               );
                    //             }).toList(),
                    //           ),
                    //         ),
                    //       ),
                    //     ],
                    //   ),
                    // ),
                  ],
                );
              }),
            ),
          ),

          // Logout Button
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: _isLoggingOut
                      ? null
                      : () => _showLogoutConfirmationDialog(context),
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: _primaryRed.withOpacity(0.3)),
                    backgroundColor: _primaryRed.withOpacity(0.04),
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: _isLoggingOut
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: _primaryRed,
                          ),
                        )
                      : Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.logout_rounded,
                              size: 18,
                              color: _primaryRed,
                            ),
                            const SizedBox(width: 10),
                            const Text(
                              'Logout',
                              style: TextStyle(
                                color: _primaryRed,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                letterSpacing: 0.3,
                              ),
                            ),
                          ],
                        ),
                ),
              ),
            ),

            // Version & Copyright
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Column(
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade50,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: Colors.grey.shade200,
                        width: 1,
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.verified_rounded,
                          size: 14,
                          color: Colors.green.shade600,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Frontier v2.1.0',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: Colors.grey.shade600,
                            letterSpacing: 0.3,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '© 2026 Shakambhari Group',
                    style: TextStyle(
                      fontSize: 10,
                      color: Colors.grey.shade400,
                      letterSpacing: 0.2,
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}