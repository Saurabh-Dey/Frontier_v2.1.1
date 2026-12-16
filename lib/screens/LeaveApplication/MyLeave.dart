import 'package:flutter/material.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:intl/intl.dart';
import 'package:test/config/url.dart';

class MyLeave extends StatefulWidget {
  const MyLeave({super.key});

  @override
  _MyLeaveState createState() => _MyLeaveState();
}

class _MyLeaveState extends State<MyLeave> {
  final storage = FlutterSecureStorage();
  bool isLoading = true;
  List<dynamic> leaveData = [];
  String? errorMessage;

  @override
  void initState() {
    super.initState();
    fetchMyLeave();
  }

  Future<void> fetchMyLeave() async {
    try {
      String? token = await storage.read(key: 'token');
      String? userId = await storage.read(key: 'user_id');

      if (token == null || userId == null) {
        setState(() {
          isLoading = false;
          errorMessage = "Authentication details not found.";
        });
        return;
      }

      final url = Uri.parse('$baseUrl/my-leave');
      final response = await http.post(
        url,
        headers: {
          'X-App-Version': '2.1.1',
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: json.encode({'user_id': userId}),
      );

      if (response.statusCode == 200) {
        final jsonResponse = json.decode(response.body);
        print("JSON DATA MY LEAVEs## $jsonResponse");
        if (jsonResponse['success']) {
          setState(() {
            leaveData = jsonResponse['data'].map((leave) {
              return {
                ...leave,
                'from_date': _formatDate(leave['from_date']),
                'to_date': _formatDate(leave['to_date']),
                'approved_from_date': _formatDate(leave['approved_from_date']),
                'approved_to_date': _formatDate(leave['approved_to_date']),
              };
            }).toList();
            isLoading = false;
          });
        } else {
          setState(() {
            isLoading = false;
            errorMessage = jsonResponse['message'];
          });
        }
      } else {
        setState(() {
          isLoading = false;
          errorMessage =
              "Failed to fetch data. Status code: ${response.statusCode}";
        });
      }
    } catch (e) {
      setState(() {
        isLoading = false;
        errorMessage = "An error occurred: $e";
      });
    }
  }

  String _formatDate(String? date) {
    if (date == null || date.isEmpty) return "N/A";
    try {
      final parsedDate = DateTime.parse(date);
      return DateFormat('dd-MM-yyyy').format(parsedDate);
    } catch (e) {
      return "Invalid Date";
    }
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case "Approved":
        return const Color(0xFF10B981);
      case "Reject":
        return const Color(0xFFEF4444);
      case "Applied":
        return const Color(0xFFF59E0B);
      default:
        return Colors.grey;
    }
  }

  IconData _getStatusIcon(String status) {
    switch (status) {
      case "Approved":
        return Icons.check_circle_outlined;
      case "Reject":
        return Icons.cancel_outlined;
      case "Applied":
        return Icons.schedule_outlined;
      default:
        return Icons.info_outline;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade50,
      body: isLoading
          ? const Center(
              child: CircularProgressIndicator(
                color: Color(0xFFDD2026),
                strokeWidth: 2.5,
              ),
            )
          : errorMessage != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.error_outline,
                            size: 56, color: Colors.grey[400]),
                        const SizedBox(height: 14),
                        Text(
                          errorMessage!,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13,
                            color: Colors.grey.shade600,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              : leaveData.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.event_busy_outlined,
                              size: 56, color: Colors.grey[400]),
                          const SizedBox(height: 14),
                          const Text(
                            'No leaves found',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: Colors.black87,
                            ),
                          ),
                        ],
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: leaveData.length,
                      itemBuilder: (context, index) {
                        final leave = leaveData[index];
                        final status = leave['status'] ?? "Unknown";
                        final statusColor = _getStatusColor(status);

                        return Card(
                          color: Colors.white,
                          elevation: 2,
                          shadowColor: Colors.black12,
                          margin: const EdgeInsets.only(bottom: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                            side: BorderSide(color: Colors.grey.shade200),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // Header row: leave type + status badge
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Row(
                                      children: [
                                        Container(
                                          width: 3,
                                          height: 14,
                                          decoration: BoxDecoration(
                                            color: const Color(0xFFDD2026),
                                            borderRadius:
                                                BorderRadius.circular(2),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Text(
                                          '${leave['leave_type'] ?? "Not Specified"}',
                                          style: const TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w700,
                                            color: Colors.black87,
                                          ),
                                        ),
                                      ],
                                    ),
                                    // Status pill badge
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 10, vertical: 4),
                                      decoration: BoxDecoration(
                                        color:
                                            statusColor.withValues(alpha: 0.1),
                                        borderRadius: BorderRadius.circular(20),
                                        border: Border.all(
                                          color: statusColor.withValues(
                                              alpha: 0.4),
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            _getStatusIcon(status),
                                            size: 14,
                                            color: statusColor,
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            status,
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w600,
                                              color: statusColor,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                // Date row
                                Row(
                                  children: [
                                    _buildInfoChip(Icons.calendar_today_outlined,
                                        'From', leave['from_date'] ?? 'N/A'),
                                    const SizedBox(width: 16),
                                    _buildInfoChip(Icons.event_outlined, 'To',
                                        leave['to_date'] ?? 'N/A'),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                // Total days + Reason
                                Row(
                                  children: [
                                    Icon(Icons.timelapse_outlined,
                                        size: 14,
                                        color: Colors.grey.shade500),
                                    const SizedBox(width: 6),
                                    Text(
                                      'Total: ${leave['total_days'] ?? "N/A"} days',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w500,
                                        color: Colors.grey.shade600,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Icon(Icons.chat_bubble_outline,
                                        size: 14,
                                        color: Colors.grey.shade500),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        leave['reason'] ?? 'N/A',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: Colors.grey.shade600,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                // Approved info section
                                if (leave['approved_from_date'] != null ||
                                    leave['approved_to_date'] != null) ...[
                                  Divider(
                                      height: 20, color: Colors.grey.shade200),
                                  Container(
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: Colors.grey.shade50,
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(
                                          color: Colors.grey.shade200),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Approval Details',
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                            color: Colors.grey.shade500,
                                          ),
                                        ),
                                        const SizedBox(height: 8),
                                        _buildApprovalRow('From',
                                            leave['approved_from_date'] ?? 'N/A'),
                                        const SizedBox(height: 4),
                                        _buildApprovalRow('To',
                                            leave['approved_to_date'] ?? 'N/A'),
                                        const SizedBox(height: 4),
                                        _buildApprovalRow('By',
                                            leave['approved_by'] ?? 'N/A'),
                                      ],
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        );
                      },
                    ),
    );
  }

  Widget _buildInfoChip(IconData icon, String label, String value) {
    return Expanded(
      child: Row(
        children: [
          Icon(icon, size: 14, color: const Color(0xFFDD2026).withValues(alpha: 0.6)),
          const SizedBox(width: 6),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w500,
                  color: Colors.grey.shade500,
                ),
              ),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Colors.black87,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildApprovalRow(String label, String value) {
    return Row(
      children: [
        Text(
          '$label: ',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: Colors.grey.shade500,
          ),
        ),
        Text(
          value,
          style: const TextStyle(
            fontSize: 11,
            color: Colors.black87,
          ),
        ),
      ],
    );
  }
}
