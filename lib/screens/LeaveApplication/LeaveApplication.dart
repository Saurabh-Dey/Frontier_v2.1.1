import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:test/config/url.dart';

class LeaveApplication extends StatefulWidget {
  const LeaveApplication({super.key});

  @override
  _LeaveApplicationState createState() => _LeaveApplicationState();
}

class _LeaveApplicationState extends State<LeaveApplication> {
  final _formKey = GlobalKey<FormState>();
  final _storage = const FlutterSecureStorage();
  String? _leaveType;
  DateTime? _fromDate;
  DateTime? _toDate;
  final TextEditingController _reasonController = TextEditingController();
  bool _isSubmitting = false;

  String? _dateError;
  bool _showValidationErrors = false;

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  Future<void> _submitLeaveApplication() async {
    if (!_validateForm()) {
      setState(() {
        _showValidationErrors = true;
      });
      _showSnackbar(
        context,
        'Please fill in all required fields correctly.',
      );
      return;
    }

    try {
      setState(() {
        _isSubmitting = true;
      });

      final userId = await _storage.read(key: 'user_id');
      final token = await _storage.read(key: 'token');

      if (userId == null || token == null) {
        throw Exception('Authentication error');
      }

      final body = {
        'user_id': userId,
        'type': _leaveType,
        'from_date': _formatDate(_fromDate!),
        'to_date': _formatDate(_toDate!),
        'reason': _reasonController.text.trim(),
      };

      final response = await http.post(
        Uri.parse('$baseUrl/new-leave'),
        headers: {
          'X-App-Version': '2.1.1',
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode(body),
      );

      final responseData = jsonDecode(response.body);
      print("response data for new leave $responseData");

      if (response.statusCode == 200) {
        _showSuccessMessage();
        _resetForm();

        print("abc1");
        print("abc2");
      } else {
        String errorMessage =
            responseData['message'] ?? 'Failed to submit leave application';
        throw Exception(errorMessage);
      }
    } catch (e) {
      String errorMessage = e.toString();
      if (errorMessage.contains('Authentication error')) {
        errorMessage = 'Please login again.';
      } else if (errorMessage.contains('Failed host lookup')) {
        errorMessage =
            'Network connection error. Please check your internet connection.';
      } else if (e is FormatException) {
        errorMessage = 'Invalid response from server.';
      }
      _showError(errorMessage);
    } finally {
      setState(() {
        _isSubmitting = false;
      });
    }
  }

  void _showSnackbar(BuildContext context, String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        duration: const Duration(seconds: 3),
        behavior: SnackBarBehavior.floating,
        backgroundColor: const Color(0xFFDD2026),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
    );
  }

  String _formatDate(DateTime date) {
    return "${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}";
  }

  void _resetForm() {
    setState(() {
      _leaveType = null;
      _fromDate = null;
      _toDate = null;
      _reasonController.clear();
      _dateError = null;
      _showValidationErrors = false;
    });
  }

  void _showSuccessMessage() {
    print("_showSuccessMessage called !!");
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('Leave application submitted successfully!'),
        backgroundColor: const Color(0xFF10B981),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
    );
  }

  void _showError(String message) {
    _showSnackbar(context, 'Error: $message');
  }

  bool _validateForm() {
    bool isValid = true;

    if (_leaveType == null) {
      isValid = false;
    }

    if (_fromDate == null || _toDate == null) {
      setState(() {
        _dateError = 'Both dates are required';
      });
      isValid = false;
    } else if (_fromDate!.isAfter(_toDate!)) {
      setState(() {
        _dateError = 'From date cannot be after To date';
      });
      isValid = false;
    } else if (_fromDate!
        .isBefore(DateTime.now().subtract(const Duration(days: 1)))) {
      setState(() {
        _dateError = 'Cannot select past dates';
      });
      isValid = false;
    } else {
      setState(() {
        _dateError = null;
      });
    }

    final reason = _reasonController.text.trim();
    if (reason.isEmpty || reason.length > 100) {
      isValid = false;
    }

    return isValid && _formKey.currentState!.validate();
  }

  String? _validateReason(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Please provide a reason for leave';
    }
    if (value.length > 100) {
      return 'Reason cannot exceed 100 characters';
    }
    return null;
  }

  String? _validateLeaveType(String? value) {
    if (value == null || value.isEmpty) {
      return 'Please select a leave type';
    }
    return null;
  }

  Future<void> _selectDate(BuildContext context, bool isFromDate) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime.now(),
      lastDate: DateTime(2100),
      selectableDayPredicate: (DateTime date) {
        return date.weekday != DateTime.saturday &&
            date.weekday != DateTime.sunday;
      },
    );

    if (picked != null) {
      setState(() {
        if (isFromDate) {
          _fromDate = picked;
          if (_toDate != null && picked.isAfter(_toDate!)) {
            _toDate = null;
          }
        } else {
          _toDate = picked;
        }
        if (_fromDate != null && _toDate != null) {
          _validateForm();
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade50,
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Card(
          color: Colors.white,
          elevation: 2,
          shadowColor: Colors.black12,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: BorderSide(color: Colors.grey.shade200),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Form(
              key: _formKey,
              autovalidateMode: _showValidationErrors
                  ? AutovalidateMode.always
                  : AutovalidateMode.disabled,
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
                        "Leave Details",
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: Colors.black87,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  // Leave Type
                  _buildFieldLabel('Leave Type', Icons.assignment_outlined),
                  const SizedBox(height: 6),
                  DropdownButtonFormField<String>(
                    initialValue: _leaveType,
                    hint: Text(
                      'Select Leave Type',
                      style: TextStyle(
                        fontSize: 13,
                        color: Colors.grey.shade500,
                      ),
                    ),
                    decoration: _buildInputDecoration(),
                    validator: _validateLeaveType,
                    onChanged: _isSubmitting
                        ? null
                        : (value) {
                            setState(() {
                              _leaveType = value;
                            });
                          },
                    items: ['Sick Leave', 'Casual Leave']
                        .map((type) => DropdownMenuItem<String>(
                              value: type,
                              child: Text(
                                type,
                                style: const TextStyle(fontSize: 13),
                              ),
                            ))
                        .toList(),
                    icon: Icon(Icons.keyboard_arrow_down_rounded,
                        color: Colors.grey.shade500, size: 20),
                  ),
                  const SizedBox(height: 16),
                  // From Date
                  _buildFieldLabel('From Date', Icons.calendar_today_outlined),
                  const SizedBox(height: 6),
                  _buildDateSelector(
                    date: _fromDate,
                    placeholder: 'Select From Date',
                    onTap: _isSubmitting
                        ? null
                        : () => _selectDate(context, true),
                    hasError:
                        _dateError != null && _showValidationErrors,
                  ),
                  const SizedBox(height: 16),
                  // To Date
                  _buildFieldLabel('To Date', Icons.event_outlined),
                  const SizedBox(height: 6),
                  _buildDateSelector(
                    date: _toDate,
                    placeholder: 'Select To Date',
                    onTap: _isSubmitting || _fromDate == null
                        ? null
                        : () => _selectDate(context, false),
                    hasError:
                        _dateError != null && _showValidationErrors,
                    isDisabled: _fromDate == null,
                  ),
                  if (_dateError != null && _showValidationErrors) ...[
                    const SizedBox(height: 6),
                    Text(
                      _dateError!,
                      style: const TextStyle(
                        color: Color(0xFFEF4444),
                        fontSize: 11,
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  // Reason
                  _buildFieldLabel('Reason', Icons.chat_bubble_outline),
                  const SizedBox(height: 6),
                  TextFormField(
                    enabled: !_isSubmitting,
                    controller: _reasonController,
                    maxLines: 4,
                    maxLength: 100,
                    style: const TextStyle(fontSize: 13),
                    decoration: _buildInputDecoration().copyWith(
                      hintText: 'Enter reason for leave...',
                      hintStyle: TextStyle(
                        fontSize: 13,
                        color: Colors.grey.shade400,
                      ),
                    ),
                    validator: _validateReason,
                  ),
                  const SizedBox(height: 20),
                  // Submit Button
                  SizedBox(
                    width: double.infinity,
                    height: 46,
                    child: ElevatedButton(
                      onPressed:
                          _isSubmitting ? null : _submitLeaveApplication,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFDD2026),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        disabledBackgroundColor: Colors.grey.shade300,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: _isSubmitting
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2,
                              ),
                            )
                          : const Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.send_outlined, size: 18),
                                SizedBox(width: 8),
                                Text(
                                  'Apply Leave',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    letterSpacing: 0.3,
                                  ),
                                ),
                              ],
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFieldLabel(String label, IconData icon) {
    return Row(
      children: [
        Icon(icon, size: 15, color: const Color(0xFFDD2026).withValues(alpha: 0.6)),
        const SizedBox(width: 6),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: Colors.grey.shade600,
          ),
        ),
      ],
    );
  }

  InputDecoration _buildInputDecoration() {
    return InputDecoration(
      contentPadding:
          const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: Colors.grey.shade300),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: Colors.grey.shade300),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: Color(0xFFDD2026), width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: Color(0xFFEF4444)),
      ),
      errorStyle: const TextStyle(color: Color(0xFFEF4444), fontSize: 11),
      filled: true,
      fillColor: Colors.white,
    );
  }

  Widget _buildDateSelector({
    required DateTime? date,
    required String placeholder,
    required VoidCallback? onTap,
    bool hasError = false,
    bool isDisabled = false,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        decoration: BoxDecoration(
          color: isDisabled ? Colors.grey.shade100 : Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: hasError
                ? const Color(0xFFEF4444)
                : Colors.grey.shade300,
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                date != null
                    ? "${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}"
                    : placeholder,
                style: TextStyle(
                  fontSize: 13,
                  color: date != null
                      ? Colors.black87
                      : Colors.grey.shade500,
                ),
              ),
            ),
            Icon(
              Icons.calendar_today_outlined,
              size: 16,
              color: isDisabled
                  ? Colors.grey.shade400
                  : const Color(0xFFDD2026).withValues(alpha: 0.6),
            ),
          ],
        ),
      ),
    );
  }
}
