import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'pjp_tab_screen.dart';
import 'performance_tab_screen.dart';
import 'attendance_tab_screen.dart';
import '../../config/url.dart';

class UserDetails extends StatefulWidget {
  final String userId;

  const UserDetails({super.key, required this.userId});

  @override
  State<UserDetails> createState() => _UserDetailsState();
}

class _UserDetailsState extends State<UserDetails>
    with SingleTickerProviderStateMixin {
  final storage = const FlutterSecureStorage();
  Map<String, dynamic>? userData;
  bool isLoading = true;
  late TabController _tabController;
  String? errorMessage;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    fetchUserDetails(widget.userId);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> fetchUserDetails(String userId) async {
    print("userId fetchUserDetails### $userId");
    setState(() {
      isLoading = true;
      errorMessage = null;
    });

    try {
      String? token = await storage.read(key: 'token');
      if (token == null) {
        throw Exception(
            'Authentication token is missing. Please login again.');
      }

      const String apiUrl = "$baseUrl/fetch-user-details";
      final response = await http.post(
        Uri.parse(apiUrl),
        headers: {
          'X-App-Version': '2.1.1',
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: json.encode({'emp_id': userId}),
      );

      print("Response status code: ${response.statusCode}");
      print("Response body: ${response.body}");

      if (response.statusCode == 200) {
        final Map<String, dynamic> responseData = json.decode(response.body);

        if (responseData['success'] == true) {
          var fetchedData = responseData['data']['data'];

          print("Fetched data type: ${fetchedData.runtimeType}");
          print("Fetched data content: $fetchedData");

          if (fetchedData is List<dynamic>) {
            if (fetchedData.isNotEmpty) {
              setState(() {
                userData = fetchedData[0] as Map<String, dynamic>;
                isLoading = false;
              });
            } else {
              throw Exception('No user data found in the response');
            }
          } else if (fetchedData is Map<String, dynamic>) {
            setState(() {
              userData = fetchedData;
              isLoading = false;
            });
          } else {
            throw Exception(
                'Unexpected data format received from server. Expected Map or List, got ${fetchedData.runtimeType}');
          }

          print("Final userData: $userData");
        } else {
          throw Exception(
              responseData['message'] ?? 'Failed to fetch user details');
        }
      } else if (response.statusCode == 401) {
        throw Exception('Authentication failed. Please login again.');
      } else if (response.statusCode == 404) {
        throw Exception('User not found.');
      } else {
        throw Exception(
            'Server error. Please try again later. (Status: ${response.statusCode})');
      }
    } catch (error) {
      print("Error fetching user details: $error");
      setState(() {
        isLoading = false;
        errorMessage = error.toString();
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: $error'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 3),
          ),
        );
      }
    }
  }

  Widget _buildErrorWidget() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.error_outline,
              size: 64,
              color: Colors.grey[400],
            ),
            const SizedBox(height: 16),
            const Text(
              'Failed to load user details',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: Colors.black87,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              errorMessage ?? 'Unknown error occurred',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                color: Colors.grey[500],
              ),
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: () => fetchUserDetails(widget.userId),
              icon: const Icon(Icons.refresh, size: 18),
              label: const Text('Retry'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFDD2026),
                foregroundColor: Colors.white,
                elevation: 0,
                padding:
                    const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(
                'Go Back',
                style: TextStyle(
                  color: Colors.grey.shade600,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLoadingWidget() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const CircularProgressIndicator(
            valueColor: AlwaysStoppedAnimation<Color>(Color(0xFFDD2026)),
            strokeWidth: 2.5,
          ),
          const SizedBox(height: 16),
          Text(
            'Loading user details...',
            style: TextStyle(
              fontSize: 14,
              color: Colors.grey[600],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUserInfoCard() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Card(
        color: Colors.white,
        elevation: 2,
        shadowColor: Colors.black12,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: Colors.grey.shade200),
        ),
        child: Theme(
          data: Theme.of(context).copyWith(
            dividerColor: Colors.transparent,
          ),
          child: ExpansionTile(
            tilePadding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            leading: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFFDD2026).withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(
                Icons.person_outline,
                color: Color(0xFFDD2026),
                size: 22,
              ),
            ),
            title: Text(
              '${userData?['name'] ?? userData?['employee'] ?? 'N/A'}',
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: Colors.black87,
              ),
            ),
            subtitle: Text(
              userData?['designation'] ??
                  userData?['user_designation'] ??
                  'N/A',
              style: TextStyle(
                fontSize: 12,
                color: Colors.grey.shade600,
              ),
            ),
            iconColor: const Color(0xFFDD2026),
            collapsedIconColor: Colors.grey.shade500,
            children: [
              Divider(height: 1, color: Colors.grey.shade200),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildInfoRow(Icons.badge_outlined, 'Employee Code',
                        userData?['emp_code'] ??
                            userData?['employee_code'] ??
                            'N/A'),
                    const SizedBox(height: 10),
                    _buildInfoRow(
                        Icons.work_outline,
                        'Designation',
                        userData?['designation'] ??
                            userData?['user_designation'] ??
                            'N/A'),
                    const SizedBox(height: 10),
                    _buildInfoRow(Icons.fingerprint, 'User ID',
                        userData?['user_id']?.toString() ?? 'N/A'),
                    if (userData?['email'] != null) ...[
                      const SizedBox(height: 10),
                      _buildInfoRow(
                          Icons.email_outlined, 'Email', userData!['email']),
                    ],
                    if (userData?['phone'] != null) ...[
                      const SizedBox(height: 10),
                      _buildInfoRow(
                          Icons.phone_outlined, 'Phone', userData!['phone']),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInfoRow(IconData icon, String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Icon(
          icon,
          size: 16,
          color: const Color(0xFFDD2026).withValues(alpha: 0.6),
        ),
        const SizedBox(width: 10),
        Text(
          '$label: ',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: Colors.grey.shade600,
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(
              fontSize: 12,
              color: Colors.black87,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade50,
      appBar: AppBar(
        title: const Text(
          'Employee Details',
          style: TextStyle(
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.3,
          ),
        ),
        centerTitle: true,
        elevation: 0,
        backgroundColor: const Color(0xFFDD2026),
        iconTheme: const IconThemeData(color: Colors.white),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios, color: Colors.white, size: 20),
          onPressed: () {
            Navigator.pop(context);
          },
        ),
        actions: [
          if (!isLoading && userData != null)
            IconButton(
              icon:
                  const Icon(Icons.refresh_outlined, color: Colors.white, size: 22),
              onPressed: () => fetchUserDetails(widget.userId),
            ),
        ],
      ),
      body: isLoading
          ? _buildLoadingWidget()
          : errorMessage != null
              ? _buildErrorWidget()
              : userData == null
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.person_off_outlined,
                              size: 64, color: Colors.grey[400]),
                          const SizedBox(height: 16),
                          Text(
                            'No user data available',
                            style: TextStyle(
                                fontSize: 14, color: Colors.grey[600]),
                          ),
                          const SizedBox(height: 16),
                          ElevatedButton.icon(
                            onPressed: () =>
                                fetchUserDetails(widget.userId),
                            icon: const Icon(Icons.refresh, size: 18),
                            label: const Text('Retry'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFFDD2026),
                              foregroundColor: Colors.white,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                          ),
                        ],
                      ),
                    )
                  : Column(
                      children: [
                        _buildUserInfoCard(),
                        Expanded(
                          child: Column(
                            children: [
                              Container(
                                margin: const EdgeInsets.symmetric(
                                    horizontal: 16, vertical: 4),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                      color: Colors.grey.shade200),
                                ),
                                child: TabBar(
                                  controller: _tabController,
                                  indicatorColor:
                                      const Color(0xFFDD2026),
                                  indicatorWeight: 3,
                                  indicatorSize:
                                      TabBarIndicatorSize.label,
                                  labelColor:
                                      const Color(0xFFDD2026),
                                  unselectedLabelColor:
                                      Colors.grey.shade500,
                                  labelStyle: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 13,
                                  ),
                                  unselectedLabelStyle:
                                      const TextStyle(
                                    fontWeight: FontWeight.w400,
                                    fontSize: 13,
                                  ),
                                  dividerColor: Colors.transparent,
                                  tabs: const [
                                    Tab(text: "PJP"),
                                    Tab(text: "Performance"),
                                    Tab(text: "Attendance"),
                                  ],
                                ),
                              ),
                              Expanded(
                                child: TabBarView(
                                  controller: _tabController,
                                  children: [
                                    PJPTabScreen(userData: userData),
                                    PerformanceTabScreen(
                                        userData: userData),
                                    AttendanceTabScreen(
                                        userData: userData),
                                  ],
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
