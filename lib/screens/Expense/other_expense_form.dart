import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:io';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:geolocator/geolocator.dart';
import 'package:intl/intl.dart';
import 'dart:typed_data';
import '../../config/url.dart';
import '../../helper/image_compressor.dart';

class OtherExpenseForm extends StatefulWidget {
  const OtherExpenseForm({super.key});

  @override
  _OtherExpenseFormState createState() => _OtherExpenseFormState();
}

class _OtherExpenseFormState extends State<OtherExpenseForm> {
  final TextEditingController descriptionController = TextEditingController();
  final TextEditingController amountController = TextEditingController();
  DateTime selectedDate = DateTime.now();
  File? _capturedImage;
  String? _base64Image;
  final ImagePicker _picker = ImagePicker();
  bool isLoading = false;

  // ── NEW: preview bytes for the captured image ──
  Uint8List? _previewBytes;
  bool _isCompressing = false; // shows a small progress indicator

  // Design tokens
  final Color _kRed = const Color(0xffDD2026);

  // ── Section header with red accent ──
  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        children: [
          Container(
            width: 3,
            height: 14,
            decoration: BoxDecoration(
              color: _kRed,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            title,
            style: const TextStyle(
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

  // ── Consistent input decoration ──
  InputDecoration _inputDecoration(String label, IconData icon,
      {int maxLines = 1}) {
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
        borderSide: BorderSide(color: _kRed, width: 1.5),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
    );
  }

  Future<void> _selectDate(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
    );
    if (picked != null && picked != selectedDate) {
      setState(() {
        selectedDate = picked;
      });
    }
  }

  // ── UPDATED: capture image → compress → store bytes + base64 ──
  Future<void> _captureImage() async {
    final pickedFile =
        await _picker.pickImage(source: ImageSource.camera);
    if (pickedFile == null) return;

    setState(() => _isCompressing = true);

    try {
      final Uint8List rawBytes = await pickedFile.readAsBytes();
      final Uint8List compressedBytes =
          await compressImageToMaxSize(rawBytes, maxSizeKB: 250);

      final int originalKB = rawBytes.lengthInBytes ~/ 1024;
      final int compressedKB = compressedBytes.lengthInBytes ~/ 1024;

      setState(() {
        _capturedImage = File(pickedFile.path);
        _previewBytes = compressedBytes;
        _base64Image =
            'data:image/jpeg;base64,${base64Encode(compressedBytes)}';
        _isCompressing = false;
      });

      // Optional: Add snackbar here if you want to show compression info
    } catch (e) {
      setState(() => _isCompressing = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Image compression failed: $e'),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  // ── NEW: full-screen image viewer ──
  void _showImagePreview(Uint8List bytes) {
    showDialog(
      context: context,
      barrierColor: Colors.black87,
      builder: (_) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: EdgeInsets.zero,
        child: Stack(
          alignment: Alignment.topRight,
          children: [
            InteractiveViewer(
              child: Image.memory(bytes, fit: BoxFit.contain),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: GestureDetector(
                onTap: () => Navigator.of(context).pop(),
                child: Container(
                  decoration: const BoxDecoration(
                    color: Colors.black54,
                    shape: BoxShape.circle,
                  ),
                  padding: const EdgeInsets.all(8),
                  child: const Icon(Icons.close, color: Colors.white, size: 20),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── NEW: inline image preview card ──
  Widget _buildImagePreview() {
    if (_isCompressing) {
      return Container(
        height: 90,
        decoration: BoxDecoration(
          color: Colors.grey.shade100,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.grey.shade300),
        ),
        alignment: Alignment.center,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox(
              height: 18,
              width: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: _kRed,
              ),
            ),
            const SizedBox(width: 10),
            Text(
              'Compressing image…',
              style:
                  TextStyle(fontSize: 13, color: Colors.grey.shade600),
            ),
          ],
        ),
      );
    }

    if (_previewBytes == null) return const SizedBox.shrink();

    return GestureDetector(
      onTap: () => _showImagePreview(_previewBytes!),
      child: Stack(
        alignment: Alignment.topRight,
        children: [
          Container(
            height: 110,
            width: double.infinity,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.grey.shade300),
              boxShadow: [
                BoxShadow(
                  color: Colors.grey.withOpacity(0.12),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Image.memory(
                _previewBytes!,
                fit: BoxFit.cover,
                width: double.infinity,
              ),
            ),
          ),
          // Size badge
          Positioned(
            bottom: 8,
            left: 8,
            child: Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: Colors.black54,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                '${(_previewBytes!.lengthInBytes / 1024).toStringAsFixed(0)} KB',
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.w600),
              ),
            ),
          ),
          // Tap-to-preview hint
          Positioned(
            bottom: 8,
            right: 8,
            child: Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: Colors.black45,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Row(
                children: [
                  Icon(Icons.zoom_in_rounded,
                      color: Colors.white, size: 12),
                  SizedBox(width: 3),
                  Text('Tap to preview',
                      style:
                          TextStyle(color: Colors.white, fontSize: 10)),
                ],
              ),
            ),
          ),
          // Retake button
          Positioned(
            top: 6,
            right: 6,
            child: GestureDetector(
              onTap: _captureImage,
              child: Container(
                padding: const EdgeInsets.all(5),
                decoration: const BoxDecoration(
                  color: Colors.black54,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.refresh_rounded,
                    color: Colors.white, size: 14),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<Position> _getLocation() async {
    bool serviceEnabled;
    LocationPermission permission;

    serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      return Future.error('Location services are disabled');
    }

    permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission != LocationPermission.whileInUse &&
          permission != LocationPermission.always) {
        return Future.error('Location permissions are denied');
      }
    }

    return await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high);
  }

  Future<void> _submitOtherExpense() async {
    setState(() {
      isLoading = true;
    });

    final String description = descriptionController.text.trim();
    final String amountString = amountController.text.trim();
    final int? amount = int.tryParse(amountString);

    if (description.isEmpty || amount == null || _base64Image == null) {
      setState(() {
        isLoading = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Please fill all the fields!'),
            backgroundColor: Colors.red),
      );
      return;
    }

    try {
      const storage = FlutterSecureStorage();
      String? userIdString = await storage.read(key: 'user_id');
      String? token = await storage.read(key: 'token');

      if (userIdString == null || token == null) {
        setState(() {
          isLoading = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('User not logged in!')),
        );
        return;
      }

      int userId = int.parse(userIdString);
      String formattedDate = DateFormat('yyyy-MM-dd').format(selectedDate);
      Position position = await _getLocation();

      final Map<String, dynamic> expenseData = {
        'user_id': userId,
        'lati': position.latitude.toString(),
        'longi': position.longitude.toString(),
        'exp_date': formattedDate,
        'amount': amount,
        'exp_description': description,
        'img_url': _base64Image,
      };

      String apiUrl = '$baseUrl/other-exp';

      final response = await http.post(
        Uri.parse(apiUrl),
        headers: {
          'X-App-Version': '2.1.1',
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: json.encode(expenseData),
      );

      setState(() {
        isLoading = false;
      });

      if (response.statusCode == 200) {
        final responseData = json.decode(response.body);

        if (responseData['success'] == true) {
          String message = responseData['message'];
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(message),
              backgroundColor: Colors.green,
            ),
          );
          descriptionController.clear();
          amountController.clear();
          setState(() {
            _capturedImage = null;
            _base64Image = null;
            _previewBytes = null; // <- clear preview
            selectedDate = DateTime.now();
          });
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
                content:
                    Text('Failed to submit expense. Please try again.')),
          );
        }
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Failed to submit expense. Try again!')),
        );
      }
    } catch (e) {
      setState(() {
        isLoading = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.grey[50],
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── Other Expense Card ──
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
                      _buildSectionHeader('Other Expense'),
                      Text(
                        'Subject to Approval',
                        style: TextStyle(
                          fontSize: 11,
                          color: Colors.grey[600],
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Date Picker
                      GestureDetector(
                        onTap: () => _selectDate(context),
                        child: AbsorbPointer(
                          child: TextField(
                            controller: TextEditingController(
                              text: DateFormat('yyyy-MM-dd')
                                  .format(selectedDate),
                            ),
                            decoration: _inputDecoration(
                                'Expense Date', Icons.date_range),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Description
                      TextField(
                        controller: descriptionController,
                        maxLines: 3,
                        decoration: _inputDecoration(
                            'Expense Description', Icons.description_outlined),
                      ),
                      const SizedBox(height: 16),

                      // Amount
                      TextField(
                        controller: amountController,
                        keyboardType: TextInputType.number,
                        decoration: _inputDecoration(
                            'Amount', Icons.currency_rupee_rounded),
                      ),
                      const SizedBox(height: 16),

                      // ── Camera Button ──
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: _isCompressing ? null : _captureImage,
                          icon: _isCompressing
                              ? const SizedBox(
                                  height: 18,
                                  width: 18,
                                  child: CircularProgressIndicator(
                                      color: Colors.white, strokeWidth: 2),
                                )
                              : const Icon(Icons.camera_alt_outlined,
                                  color: Colors.white),
                          label: Text(
                            _isCompressing
                                ? 'Compressing…'
                                : _previewBytes != null
                                    ? 'Retake Image'
                                    : 'Take Expense Image',
                            style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w600),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.blue.shade700,
                            padding:
                                const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                            elevation: 0,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),

                      // ── Image Preview ──
                      _buildImagePreview(),

                      if (_previewBytes != null) const SizedBox(height: 12),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 24),

              // ── Submit Button ──
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: isLoading ? null : _submitOtherExpense,
                  icon: isLoading
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2,
                          ),
                        )
                      : const Icon(Icons.cloud_upload_outlined,
                          color: Colors.white),
                  label: Text(
                    isLoading ? 'Submitting...' : 'Submit Expense',
                    style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 15),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _kRed,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    elevation: 2,
                    shadowColor: _kRed.withOpacity(0.3),
                  ),
                ),
              ),
              const SizedBox(height: 40),
            ],
          ),
        ),
      ),
    );
  }
}