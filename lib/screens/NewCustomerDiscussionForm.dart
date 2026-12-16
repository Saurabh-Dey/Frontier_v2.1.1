import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'dart:convert';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import 'package:test/screens/NewCustomerVisitDetails.dart';
import 'package:test/config/url.dart';

class NewCustomerDiscussionForm extends StatefulWidget {
  final int prospectId;

  NewCustomerDiscussionForm({required this.prospectId});

  @override
  _NewCustomerDiscussionFormState createState() =>
      _NewCustomerDiscussionFormState();
}

class _NewCustomerDiscussionFormState extends State<NewCustomerDiscussionForm> {
  final TextEditingController _remarksController = TextEditingController();
  final TextEditingController _nextVisitController = TextEditingController();

  bool _statusPositive = false;
  bool _statusNegative = false;

  double? _latitude;
  double? _longitude;

  final FlutterSecureStorage _storage = FlutterSecureStorage();

  bool _isSubmitting = false;

  // Get the current location
  Future<void> _getCurrentLocation() async {
    bool serviceEnabled;
    LocationPermission permission;

    serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      _showSnackbar('Location services are disabled.', Colors.red);
      return;
    }

    permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        _showSnackbar('Location permission denied.', Colors.red);
        return;
      }
    }

    Position position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high);

    print('Latitude: ${position.latitude}, Longitude: ${position.longitude}');
    _latitude = position.latitude;
    _longitude = position.longitude;
  }

  // Function to handle form submission and make the API call
  Future<void> _submitForm() async {
    if (_remarksController.text.isNotEmpty) {
      // Get user_id and token from secure storage
      String? userId = await _storage.read(key: 'user_id');
      String? token = await _storage.read(key: 'token');

      if (userId == null || token == null) {
        _showSnackbar('User not authenticated', Colors.red);
        return;
      }

      // Prepare the form data
      Map<String, dynamic> formData = {
        'prospect_id': widget.prospectId,
        'remarks': _remarksController.text,
        'next_visit': _nextVisitController.text.isNotEmpty
            ? _nextVisitController.text
            : null, // Make next visit optional
        'status':
            _statusPositive ? '1' : '0', // "1" for Positive, "0" for Negative
        'lati': _latitude,
        'longi': _longitude,
        'user_id': userId, // Add user_id to the form data
      };

      // Prepare headers
      Map<String, String> headers = {
        'Authorization': 'Bearer $token', // Add token to the headers
        'Content-Type': 'application/json', // Set content type as JSON
        'X-App-Version': '2.1.1',
      };

      setState(() {
        _isSubmitting = true; // Show loader and disable the submit button
      });

      // Make the POST request
      try {
        final response = await http.post(
          Uri.parse('$baseUrl/next-visit-details'),
          headers: headers,
          body: json.encode(formData),
         );

        setState(() {
          _isSubmitting = false; // Hide loader after the request is complete
        });

        if (response.statusCode == 200) {
          _showSnackbar('Form submitted successfully', Colors.green);
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) =>
                  NewCustomerVisitDetails(prospectId: widget.prospectId),
            ),
          );
          ;
        } else {
          _showSnackbar('Failed to submit form: ${response.body}', Colors.red);
        }
      } catch (error) {
        setState(() {
          _isSubmitting = false; // Hide loader in case of an error
        });
        _showSnackbar('Error: $error', Colors.red);
      }
    } else {
      _showSnackbar('Please fill all required fields!', Colors.red);
    }
  }

  // To handle the date picker and set next visit date
  Future<void> _selectDate(BuildContext context) async {
    final DateTime? pickedDate = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2101),
    );

    if (pickedDate != null) {
      setState(() {
        _nextVisitController.text =
            '${pickedDate.toLocal()}'.split(' ')[0]; // Format the date
      });
    }
  }

  void _showSnackbar(String message, Color backgroundColor) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: backgroundColor),
    );
  }

  // ── Dashboard-style section header with red accent ──
  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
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
          Text(
            title,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: Colors.black87,
              letterSpacing: 0.3,
            ),
          ),
        ],
      ),
    );
  }

  // ── Consistent input decoration matching dashboard style ──
  InputDecoration _inputDecoration(String label, IconData icon) {
    return InputDecoration(
      labelText: label,
      labelStyle: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w500,
        color: Colors.grey.shade700,
      ),
      prefixIcon: Icon(icon, size: 18, color: Colors.grey.shade600),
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
        borderSide: BorderSide(color: Color(0xffDD2026), width: 1.5),
      ),
      contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 14),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        backgroundColor: Color(0xffDD2026),
        elevation: 0,
        centerTitle: true,
        title: Text(
          'New Customer Discussion',
          style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.3,
              fontSize: 16),
        ),
        iconTheme: IconThemeData(color: Colors.white),
        actionsIconTheme: IconThemeData(color: Colors.white),
      ),
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            children: [
              Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.grey.shade200),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.grey.withOpacity(0.1),
                      blurRadius: 8,
                      spreadRadius: 2,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildSectionHeader('Discussion Details'),
                      TextFormField(
                        controller: _remarksController,
                        maxLines: 5,
                        keyboardType: TextInputType.multiline,
                        decoration: InputDecoration(
                          labelText: 'Remarks',
                          labelStyle: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: Colors.grey.shade700,
                          ),
                          prefixIcon: Padding(
                            padding: const EdgeInsets.only(bottom: 72.0), // Align icon to top
                            child: Icon(FontAwesomeIcons.commentDots, size: 18, color: Colors.grey.shade600),
                          ),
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
                            borderSide: BorderSide(color: Color(0xffDD2026), width: 1.5),
                          ),
                          contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                          alignLabelWithHint: true,
                        ),
                        textInputAction: TextInputAction.done,
                      ),
                      SizedBox(height: 16),
                      TextFormField(
                        controller: _nextVisitController,
                        decoration: InputDecoration(
                          labelText: 'Next Visit Date',
                          labelStyle: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: Colors.grey.shade700,
                          ),
                          prefixIcon: Icon(FontAwesomeIcons.calendarAlt, size: 18, color: Colors.grey.shade600),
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
                            borderSide: BorderSide(color: Color(0xffDD2026), width: 1.5),
                          ),
                          contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                          suffixIcon: IconButton(
                            icon: Icon(
                              Icons.calendar_today,
                              color: Color(0xffDD2026),
                            ),
                            onPressed: () => _selectDate(context),
                          ),
                        ),
                        readOnly: true,
                        onTap: () => _selectDate(context),
                      ),
                      SizedBox(height: 16),
                      _buildSectionHeader('Chance of Conversion'),
                      Column(
                        children: [
                          RadioListTile<bool>(
                            contentPadding: EdgeInsets.zero,
                            title: Text('Still Positive', style: TextStyle(fontSize: 14, color: Colors.black87)),
                            value: true,
                            groupValue: _statusPositive,
                            activeColor: Color(0xffDD2026),
                            onChanged: (value) {
                              setState(() {
                                _statusPositive = value ?? false;
                                _statusNegative = false;
                              });
                            },
                          ),
                          RadioListTile<bool>(
                            contentPadding: EdgeInsets.zero,
                            title: Text('Negative', style: TextStyle(fontSize: 14, color: Colors.black87)),
                            value: true,
                            groupValue: _statusNegative,
                            activeColor: Color(0xffDD2026),
                            onChanged: (value) {
                              setState(() {
                                _statusNegative = value ?? false;
                                _statusPositive = false;
                              });
                            },
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _isSubmitting
                      ? null
                      : () {
                          _getCurrentLocation().then((_) => _submitForm());
                        },
                  icon: _isSubmitting
                      ? SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2,
                          ),
                        )
                      : Icon(Icons.send, color: Colors.white),
                  label: _isSubmitting
                      ? Text("Submitting...",
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                          ))
                      : Text("Submit",
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                          )),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Color(0xffDD2026),
                    padding: EdgeInsets.symmetric(vertical: 16),
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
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
}
