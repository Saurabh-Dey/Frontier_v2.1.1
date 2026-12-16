import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:test/config/url.dart';

class TeamLeave extends StatefulWidget {
  const TeamLeave({super.key});

  @override
  _TeamLeaveState createState() => _TeamLeaveState();
}

class _TeamLeaveState extends State<TeamLeave> {
  final FlutterSecureStorage _secureStorage = const FlutterSecureStorage();
  List<Map<String, dynamic>> _leaveDetails = [];
  List<Map<String, dynamic>> _filteredLeaveDetails = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _fetchLeaveDetails();
  }

  Future<void> _fetchLeaveDetails() async {
    print("API called for team leave");
    String? userId = await _secureStorage.read(key: 'user_id');
    String? token = await _secureStorage.read(key: 'token');
    print("User ID: $userId");

    if (userId != null && token != null) {
      final response = await http.post(
        Uri.parse('$baseUrl/team-leave'),
        headers: {
          'X-App-Version': '2.1.1',
          'Authorization': 'Bearer $token',
        },
        body: {"user_id": userId},
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        print("Response data for team leave: $data");
        if (data['success'] == true) {
          setState(() {
            _leaveDetails = List<Map<String, dynamic>>.from(data['data']);
            _filteredLeaveDetails = _leaveDetails;
            _isLoading = false;
          });
        } else {
          setState(() {
            _isLoading = false;
          });
        }
      } else {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  void _onSearch(String query) {
    setState(() {
      if (query.isEmpty) {
        _filteredLeaveDetails = _leaveDetails;
      } else {
        _filteredLeaveDetails = _leaveDetails
            .where((leave) =>
                leave['name_of_appliers']
                    ?.toLowerCase()
                    ?.contains(query.toLowerCase()) ??
                false)
            .toList();
      }
    });
  }

  Widget _buildSearchBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Card(
        color: Colors.white,
        elevation: 2,
        shadowColor: Colors.black12,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: Colors.grey.shade200),
        ),
        child: TextField(
          onChanged: _onSearch,
          style: const TextStyle(fontSize: 13),
          decoration: InputDecoration(
            hintText: "Search by name...",
            hintStyle: TextStyle(
              fontSize: 13,
              color: Colors.grey.shade400,
            ),
            prefixIcon: Icon(
              Icons.search,
              color: const Color(0xFFDD2026).withValues(alpha: 0.6),
              size: 20,
            ),
            border: InputBorder.none,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          ),
        ),
      ),
    );
  }

  Future<void> _handleLeaveAction(int index, String action) async {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return Center(
          child: Card(
            color: Colors.white,
            elevation: 2,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Padding(
              padding: EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(
                    color: Color(0xFFDD2026),
                    strokeWidth: 2.5,
                  ),
                  SizedBox(height: 16),
                  Text(
                    'Processing...',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );

    final leave = _leaveDetails[index];
    final leaveId = leave['leave_id'];
    final status = action == 'approve' ? '1' : '2';
    final fromDate = leave['from_date'];
    final toDate = leave['to_date'];

    try {
      String? token = await _secureStorage.read(key: 'token');
      String? userId = await _secureStorage.read(key: 'user_id');
      if (token != null) {
        final body = {
          'leave_id': leaveId.toString(),
          'status': status,
          'from_date': fromDate,
          'to_date': toDate,
          'user_id': userId
        };

        final response = await http.post(
          Uri.parse('$baseUrl/approved-leave'),
          headers: {
          'X-App-Version': '2.1.1',
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
          },
          body: json.encode(body),
        );

        Navigator.pop(context);

        final responseData = json.decode(response.body);

        if (response.statusCode == 200 && responseData['success'] == true) {
          setState(() {
            _leaveDetails[index]['status'] = status;
          });

          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                  responseData['message'] ?? 'Status updated successfully'),
              backgroundColor: const Color(0xFF10B981),
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8)),
              duration: const Duration(seconds: 2),
            ),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(responseData['message'] ??
                  'Failed to update leave status. Please try again.'),
              backgroundColor: const Color(0xFFEF4444),
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8)),
              duration: const Duration(seconds: 2),
            ),
          );
        }
      } else {
        Navigator.pop(context);

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Token not found. Please log in again.'),
            backgroundColor: const Color(0xFFEF4444),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8)),
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      Navigator.pop(context);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('An error occurred. Please try again.'),
          backgroundColor: const Color(0xFFEF4444),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8)),
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  String _getStatusText(String status) {
    switch (status) {
      case '0':
        return "Applied";
      case '1':
        return "Approved";
      case '2':
        return "Rejected";
      default:
        return "Unknown";
    }
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case '0':
        return const Color(0xFFF59E0B);
      case '1':
        return const Color(0xFF10B981);
      case '2':
        return const Color(0xFFEF4444);
      default:
        return Colors.grey;
    }
  }

  IconData _getStatusIcon(String status) {
    switch (status) {
      case '0':
        return Icons.schedule_outlined;
      case '1':
        return Icons.check_circle_outlined;
      case '2':
        return Icons.cancel_outlined;
      default:
        return Icons.info_outline;
    }
  }

  Future<void> _pickDate(
      BuildContext context, int index, bool isFromDate) async {
    DateTime initialDate = isFromDate
        ? DateTime.parse(_leaveDetails[index]['from_date'])
        : DateTime.parse(_leaveDetails[index]['to_date']);

    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: DateTime.now(),
      lastDate: DateTime(2100),
    );

    if (picked != null && picked != initialDate) {
      setState(() {
        if (isFromDate) {
          _leaveDetails[index]['from_date'] =
              picked.toIso8601String().split('T')[0];
        } else {
          _leaveDetails[index]['to_date'] =
              picked.toIso8601String().split('T')[0];
        }
      });
    }
  }

  Widget _buildActionButtons(int index, String status) {
    final leave = _leaveDetails[index];
    final fromDate = DateTime.parse(leave['from_date']);
    final currentDate = DateTime.now();

    final isPastLeave = fromDate.isBefore(currentDate);

    if (isPastLeave) {
      return Row(
        children: [
          Expanded(
            child: _buildStyledButton(
              label: 'Approve',
              icon: Icons.check_outlined,
              color: const Color(0xFF10B981),
              onPressed: null,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _buildStyledButton(
              label: 'Reject',
              icon: Icons.close_outlined,
              color: const Color(0xFFEF4444),
              onPressed: null,
            ),
          ),
        ],
      );
    }

    switch (status) {
      case '0':
        return Row(
          children: [
            Expanded(
              child: _buildStyledButton(
                label: 'Approve',
                icon: Icons.check_outlined,
                color: const Color(0xFF10B981),
                onPressed: () => _handleLeaveAction(index, 'approve'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _buildStyledButton(
                label: 'Reject',
                icon: Icons.close_outlined,
                color: const Color(0xFFEF4444),
                onPressed: () => _handleLeaveAction(index, 'reject'),
              ),
            ),
          ],
        );
      case '1':
        return _buildStyledButton(
          label: 'Reject',
          icon: Icons.close_outlined,
          color: const Color(0xFFEF4444),
          onPressed: () => _handleLeaveAction(index, 'reject'),
        );
      case '2':
        return _buildStyledButton(
          label: 'Approve',
          icon: Icons.check_outlined,
          color: const Color(0xFF10B981),
          onPressed: () => _handleLeaveAction(index, 'approve'),
        );
      default:
        return const SizedBox.shrink();
    }
  }

  Widget _buildStyledButton({
    required String label,
    required IconData icon,
    required Color color,
    required VoidCallback? onPressed,
  }) {
    return SizedBox(
      height: 38,
      child: ElevatedButton.icon(
        onPressed: onPressed,
        icon: Icon(icon, size: 16),
        label: Text(
          label,
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: color,
          foregroundColor: Colors.white,
          disabledBackgroundColor: color.withValues(alpha: 0.3),
          disabledForegroundColor: Colors.white70,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade50,
      body: Column(
        children: [
          _buildSearchBar(),
          Expanded(
            child: _isLoading
                ? const Center(
                    child: CircularProgressIndicator(
                      color: Color(0xFFDD2026),
                      strokeWidth: 2.5,
                    ),
                  )
                : _filteredLeaveDetails.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.group_outlined,
                                size: 56, color: Colors.grey[400]),
                            const SizedBox(height: 14),
                            const Text(
                              'No leave requests found',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: Colors.black87,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'No pending approvals at the moment',
                              style: TextStyle(
                                fontSize: 13,
                                color: Colors.grey.shade500,
                              ),
                            ),
                          ],
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                        itemCount: _filteredLeaveDetails.length,
                        itemBuilder: (context, index) {
                          final leave = _filteredLeaveDetails[index];
                          final status = leave['status'] ?? '0';
                          final statusText = _getStatusText(status);
                          final statusColor = _getStatusColor(status);
                          final fromDate =
                              DateTime.parse(leave['from_date']);
                          final currentDate = DateTime.now();
                          final isPastLeave =
                              fromDate.isBefore(currentDate);

                          return Card(
                            color: Colors.white,
                            elevation: 2,
                            shadowColor: Colors.black12,
                            margin: const EdgeInsets.only(bottom: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                              side: BorderSide(
                                  color: Colors.grey.shade200),
                            ),
                            child: AbsorbPointer(
                              absorbing: isPastLeave,
                              child: Opacity(
                                opacity: isPastLeave ? 0.5 : 1.0,
                                child: Padding(
                                  padding: const EdgeInsets.all(14),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      // Header: Name + Status badge
                                      Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment
                                                .spaceBetween,
                                        children: [
                                          Expanded(
                                            child: Row(
                                              children: [
                                                Container(
                                                  width: 3,
                                                  height: 14,
                                                  decoration:
                                                      BoxDecoration(
                                                    color:
                                                        const Color(
                                                            0xFFDD2026),
                                                    borderRadius:
                                                        BorderRadius
                                                            .circular(
                                                                2),
                                                  ),
                                                ),
                                                const SizedBox(
                                                    width: 8),
                                                Expanded(
                                                  child: Text(
                                                    leave['name_of_appliers'] ??
                                                        'Unknown',
                                                    style:
                                                        const TextStyle(
                                                      fontSize: 14,
                                                      fontWeight:
                                                          FontWeight
                                                              .w700,
                                                      color: Colors
                                                          .black87,
                                                    ),
                                                    overflow:
                                                        TextOverflow
                                                            .ellipsis,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          // Status pill
                                          Container(
                                            padding: const EdgeInsets
                                                .symmetric(
                                                horizontal: 10,
                                                vertical: 4),
                                            decoration: BoxDecoration(
                                              color: statusColor
                                                  .withValues(
                                                      alpha: 0.1),
                                              borderRadius:
                                                  BorderRadius
                                                      .circular(20),
                                              border: Border.all(
                                                color: statusColor
                                                    .withValues(
                                                        alpha: 0.4),
                                              ),
                                            ),
                                            child: Row(
                                              mainAxisSize:
                                                  MainAxisSize.min,
                                              children: [
                                                Icon(
                                                  _getStatusIcon(
                                                      status),
                                                  size: 14,
                                                  color: statusColor,
                                                ),
                                                const SizedBox(
                                                    width: 4),
                                                Text(
                                                  statusText,
                                                  style: TextStyle(
                                                    fontSize: 11,
                                                    fontWeight:
                                                        FontWeight
                                                            .w600,
                                                    color:
                                                        statusColor,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 10),
                                      // Leave Type
                                      Row(
                                        children: [
                                          Icon(
                                              Icons
                                                  .assignment_outlined,
                                              size: 14,
                                              color: Colors
                                                  .grey.shade500),
                                          const SizedBox(width: 6),
                                          Text(
                                            'Type: ${leave['leave_type'] ?? 'N/A'}',
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight:
                                                  FontWeight.w500,
                                              color: Colors
                                                  .grey.shade600,
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 8),
                                      // Dates
                                      Row(
                                        children: [
                                          Expanded(
                                            child:
                                                GestureDetector(
                                              onTap: () => _pickDate(
                                                  context,
                                                  index,
                                                  true),
                                              child: Row(
                                                children: [
                                                  Icon(
                                                    Icons
                                                        .calendar_today_outlined,
                                                    size: 14,
                                                    color: const Color(
                                                            0xFFDD2026)
                                                        .withValues(
                                                            alpha:
                                                                0.6),
                                                  ),
                                                  const SizedBox(
                                                      width: 6),
                                                  Column(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .start,
                                                    children: [
                                                      Text(
                                                        'From',
                                                        style:
                                                            TextStyle(
                                                          fontSize:
                                                              10,
                                                          fontWeight:
                                                              FontWeight
                                                                  .w500,
                                                          color: Colors
                                                              .grey
                                                              .shade500,
                                                        ),
                                                      ),
                                                      Text(
                                                        '${leave['from_date']}',
                                                        style:
                                                            const TextStyle(
                                                          fontSize:
                                                              12,
                                                          fontWeight:
                                                              FontWeight
                                                                  .w600,
                                                          color: Colors
                                                              .black87,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                          Expanded(
                                            child:
                                                GestureDetector(
                                              onTap: () => _pickDate(
                                                  context,
                                                  index,
                                                  false),
                                              child: Row(
                                                children: [
                                                  Icon(
                                                    Icons
                                                        .event_outlined,
                                                    size: 14,
                                                    color: const Color(
                                                            0xFFDD2026)
                                                        .withValues(
                                                            alpha:
                                                                0.6),
                                                  ),
                                                  const SizedBox(
                                                      width: 6),
                                                  Column(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .start,
                                                    children: [
                                                      Text(
                                                        'To',
                                                        style:
                                                            TextStyle(
                                                          fontSize:
                                                              10,
                                                          fontWeight:
                                                              FontWeight
                                                                  .w500,
                                                          color: Colors
                                                              .grey
                                                              .shade500,
                                                        ),
                                                      ),
                                                      Text(
                                                        '${leave['to_date']}',
                                                        style:
                                                            const TextStyle(
                                                          fontSize:
                                                              12,
                                                          fontWeight:
                                                              FontWeight
                                                                  .w600,
                                                          color: Colors
                                                              .black87,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 8),
                                      // Reason
                                      Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Icon(
                                              Icons
                                                  .chat_bubble_outline,
                                              size: 14,
                                              color: Colors
                                                  .grey.shade500),
                                          const SizedBox(width: 6),
                                          Expanded(
                                            child: Text(
                                              leave['reason'] ??
                                                  'N/A',
                                              style: TextStyle(
                                                fontSize: 12,
                                                color: Colors
                                                    .grey.shade600,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 14),
                                      // Action buttons
                                      _buildActionButtons(
                                          index, status),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}
