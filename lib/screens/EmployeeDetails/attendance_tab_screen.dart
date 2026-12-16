import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:dropdown_button2/dropdown_button2.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:test/config/url.dart';

class AttendanceTabScreen extends StatefulWidget {
  final Map<String, dynamic>? userData;

  const AttendanceTabScreen({super.key, this.userData});

  @override
  _AttendanceTabScreenState createState() => _AttendanceTabScreenState();
}

class _AttendanceTabScreenState extends State<AttendanceTabScreen>
    with SingleTickerProviderStateMixin {
  late String selectedMonthValue;
  late String selectedYear;
  int fullDays = 0;
  int halfDays = 0;
  int totalDays = 0;
  bool showAttendanceData = false;
  bool isLoading = false;
  final storage = const FlutterSecureStorage();
  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    var now = DateTime.now();
    selectedMonthValue = DateFormat('MM').format(now);
    selectedYear = now.year.toString();

    _animationController = AnimationController(
      duration: const Duration(milliseconds: 600),
      vsync: this,
    );
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  Future<void> fetchAttendance() async {
    setState(() {
      isLoading = true;
      showAttendanceData = false;
    });

    String? token = await storage.read(key: 'token');
    String empId = widget.userData?['emp_id'].toString() ?? '';

    print("EMP_ID ## $empId");

    if (token == null || empId.isEmpty) {
      print("Token or Employee ID is missing!");
      setState(() => isLoading = false);
      return;
    }

    final url = Uri.parse("$baseUrl/attendence-monthly");

    try {
      final response = await http.post(
        url,
        headers: {
          'X-App-Version': '2.1.1',
          "Content-Type": "application/json",
          "Authorization": "Bearer $token",
        },
        body: jsonEncode({
          "month": selectedMonthValue,
          "year": selectedYear,
          "emp_id": empId,
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        print("DATA ATTENDANCE $data");
        if (data['success']) {
          setState(() {
            fullDays = data['data']['fullday'];
            halfDays = data['data']['halfday'];
            totalDays = data['data']['totalday'];
            showAttendanceData = true;
            isLoading = false;
          });
          _animationController.forward(from: 0.0);
        }
      } else {
        print("Failed to fetch data: ${response.body}");
        setState(() => isLoading = false);
      }
    } catch (e) {
      print("Error: $e");
      setState(() => isLoading = false);
    }
  }

  List<Map<String, String>> _getMonthList() {
    return List.generate(12, (index) {
      DateTime monthDate = DateTime(2024, index + 1, 1);
      return {
        "name": DateFormat.MMMM().format(monthDate),
        "value": DateFormat('MM').format(monthDate),
      };
    });
  }

  List<String> _getYearList() {
    int currentYear = DateTime.now().year;
    return [currentYear.toString(), (currentYear - 1).toString()];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade50,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildSelectionCard(),
              const SizedBox(height: 16),
              Expanded(
                child: isLoading
                    ? _buildLoadingState()
                    : showAttendanceData
                        ? _buildAttendanceCards()
                        : _buildEmptyState(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSelectionCard() {
    return Card(
      color: Colors.white,
      elevation: 2,
      shadowColor: Colors.black12,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Section header with accent bar
            Row(
              children: [
                Container(
                  width: 3,
                  height: 14,
                  decoration: BoxDecoration(
                    color: const Color(0xFFDD2026),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(width: 8),
                const Text(
                  'Select Period',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: Colors.black87,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(child: _buildMonthDropdown()),
                const SizedBox(width: 12),
                Expanded(child: _buildYearDropdown()),
              ],
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              height: 46,
              child: ElevatedButton(
                onPressed: isLoading ? null : fetchAttendance,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFDD2026),
                  foregroundColor: Colors.white,
                  elevation: 0,
                  disabledBackgroundColor: Colors.grey.shade300,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: const Text(
                  "View Attendance",
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.3,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMonthDropdown() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          "Month",
          style: TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 12,
            color: Colors.grey.shade600,
          ),
        ),
        const SizedBox(height: 6),
        Container(
          height: 46,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.grey.shade300),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton2<String>(
              value: selectedMonthValue,
              isExpanded: true,
              items: _getMonthList()
                  .map((month) => DropdownMenuItem(
                        value: month['value'],
                        child: Text(
                          month['name']!,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w400,
                          ),
                        ),
                      ))
                  .toList(),
              onChanged: (value) {
                setState(() {
                  selectedMonthValue = value!;
                });
              },
              buttonStyleData: const ButtonStyleData(
                height: 46,
                padding: EdgeInsets.only(left: 14, right: 14),
              ),
              dropdownStyleData: DropdownStyleData(
                maxHeight: 200,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  color: Colors.white,
                ),
              ),
              iconStyleData: IconStyleData(
                icon: Icon(
                  Icons.keyboard_arrow_down_rounded,
                  color: Colors.grey.shade500,
                ),
                iconSize: 20,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildYearDropdown() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          "Year",
          style: TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 12,
            color: Colors.grey.shade600,
          ),
        ),
        const SizedBox(height: 6),
        Container(
          height: 46,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.grey.shade300),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton2<String>(
              value: selectedYear,
              isExpanded: true,
              items: _getYearList()
                  .map((year) => DropdownMenuItem(
                        value: year,
                        child: Text(
                          year,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w400,
                          ),
                        ),
                      ))
                  .toList(),
              onChanged: (value) {
                setState(() {
                  selectedYear = value!;
                });
              },
              buttonStyleData: const ButtonStyleData(
                height: 46,
                padding: EdgeInsets.only(left: 14, right: 14),
              ),
              dropdownStyleData: DropdownStyleData(
                maxHeight: 180,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  color: Colors.white,
                ),
              ),
              iconStyleData: IconStyleData(
                icon: Icon(
                  Icons.keyboard_arrow_down_rounded,
                  color: Colors.grey.shade500,
                ),
                iconSize: 20,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildLoadingState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(
            width: 40,
            height: 40,
            child: CircularProgressIndicator(
              strokeWidth: 2.5,
              valueColor: AlwaysStoppedAnimation<Color>(Color(0xFFDD2026)),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            "Loading attendance...",
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w400,
              color: Colors.grey.shade600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.calendar_month_outlined,
            size: 56,
            color: Colors.grey[400],
          ),
          const SizedBox(height: 14),
          const Text(
            "No Data Yet",
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: Colors.black87,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            "Select month and year to view\nyour attendance records",
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              color: Colors.grey.shade500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAttendanceCards() {
    return FadeTransition(
      opacity: _fadeAnimation,
      child: ListView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 8),
        children: [
          _buildAttendanceCard(
            "Full Days",
            fullDays,
            Icons.check_circle_outlined,
            const Color(0xFF10B981),
          ),
          const SizedBox(height: 12),
          _buildAttendanceCard(
            "Half Days",
            halfDays,
            Icons.schedule_outlined,
            const Color(0xFFF59E0B),
          ),
          const SizedBox(height: 12),
          _buildAttendanceCard(
            "Total Days",
            totalDays,
            Icons.event_available_outlined,
            const Color(0xFF3B82F6),
          ),
        ],
      ),
    );
  }

  Widget _buildAttendanceCard(
    String title,
    int value,
    IconData icon,
    Color primaryColor,
  ) {
    return Card(
      color: Colors.white,
      elevation: 2,
      shadowColor: Colors.black12,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: primaryColor.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                icon,
                size: 24,
                color: primaryColor,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Colors.grey.shade600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    value.toString(),
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      color: primaryColor,
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: primaryColor.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: primaryColor.withValues(alpha: 0.3),
                ),
              ),
              child: Text(
                "Days",
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: primaryColor,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
