import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:image_picker/image_picker.dart';
import 'dart:io';
import 'package:geolocator/geolocator.dart';
import 'package:image/image.dart' as img;
import 'package:flutter/services.dart';
import 'package:test/config/url.dart';

class GiftAllocationScreen extends StatefulWidget {
  final int giftId;
  final VoidCallback? onSuccessCallback;

  const GiftAllocationScreen(
      {super.key, required this.giftId, this.onSuccessCallback});

  @override
  _GiftAllocationScreenState createState() => _GiftAllocationScreenState();
}

class _GiftAllocationScreenState extends State<GiftAllocationScreen>
    with SingleTickerProviderStateMixin {
  // Constants
  static const Color primaryColor = Color(0xFFDD2026);
  static const Color primaryLight = Color(0xFFFF6B6E);
  static const Color surfaceColor = Color(0xFFF4F6FA);
  static const Color cardColor = Colors.white;
  static const Color textPrimary = Color(0xFF1A1D23);
  static const Color textSecondary = Color(0xFF5A6072);
  static const Color borderColor = Color(0xFFE8ECF0);
  static const Color successColor = Color(0xFF27AE60);
  static const String base64ImagePrefix = 'data:image/jpeg;base64,';
  static const int maxImageSizeKB = 200;
  static const int compressionQuality = 85;
  static const Duration requestTimeout = Duration(seconds: 30);

  // Services
  final storage = const FlutterSecureStorage();
  final ImagePicker _picker = ImagePicker();

  // State variables
  bool isLoading = false;
  bool isOtpGenerating = false;
  bool isOtpVerifying = false;
  bool isSubmitting = false;
  String errorMessage = '';
  String successMessage = '';
  Map<String, dynamic>? giftDetails;
  bool dealerOtpVerified = false;
  bool achieverOtpVerified = false;
  File? allocationImage;
  File? aadharImage;
  final TextEditingController otpController = TextEditingController();
  Position? currentPosition;
  bool isGettingLocation = false;
  bool isProcessingImages = false;
  bool _allocationImageError = false;
  bool _aadharImageError = false;

  late AnimationController _fadeController;
  late Animation<double> _fadeAnimation;

  // Isolate function for image compression — UNCHANGED
  static Future<Map<String, dynamic>> _compressImageInIsolate(
      Map<String, dynamic> params) async {
    try {
      final String imagePath = params['imagePath'];
      final int quality = params['quality'];
      final int maxSizeKB = params['maxSizeKB'];

      final bytes = await File(imagePath).readAsBytes();
      final originalImage = img.decodeImage(bytes);

      if (originalImage == null) {
        throw Exception('Failed to decode image');
      }

      img.Image resizedImage = originalImage;
      if (originalImage.width > 1024 || originalImage.height > 1024) {
        resizedImage = img.copyResize(
          originalImage,
          width: originalImage.width > originalImage.height ? 1024 : null,
          height: originalImage.height > originalImage.width ? 1024 : null,
        );
      }

      final targetSize = maxSizeKB * 1024;
      int currentQuality = quality;
      List<int> compressedBytes =
          img.encodeJpg(resizedImage, quality: currentQuality);

      while (compressedBytes.length > targetSize && currentQuality > 10) {
        currentQuality -= 10;
        compressedBytes = img.encodeJpg(resizedImage, quality: currentQuality);
      }

      final base64String = base64Encode(compressedBytes);

      return {
        'success': true,
        'base64': base64String,
        'originalSize': bytes.length,
        'compressedSize': compressedBytes.length,
        'quality': currentQuality,
      };
    } catch (e) {
      return {
        'success': false,
        'error': e.toString(),
      };
    }
  }

  // API Methods — ALL LOGIC UNCHANGED
  Future<http.Response> _makeHttpRequest(
      String url, Map<String, dynamic> body, String token) async {
    return await http
        .post(
          Uri.parse(url),
          headers: _buildHeaders(token),
          body: jsonEncode(body),
        )
        .timeout(requestTimeout);
  }

  Future<void> _allocateGift() async {
    setState(() {
      isLoading = true;
      errorMessage = '';
      successMessage = '';
    });

    try {
      final token = await storage.read(key: 'token');
      final userId = await storage.read(key: 'user_id');

      if (token == null || userId == null) {
        _handleError('Authentication required. Please login again.');
        return;
      }

      final response = await _makeHttpRequest(
        '$baseUrl/allocate-gift-details',
        {
          'g_id': widget.giftId,
          'user_id': userId,
        },
        token,
      );

      final responseData = jsonDecode(response.body);
      print("Gift response data: $responseData");
      if (responseData['success'] == true) {
        setState(() {
          giftDetails = responseData['data'][0];
          
          int approvedStatus = 0;
          if (giftDetails!['approved_status'] != null) {
            approvedStatus = int.tryParse(giftDetails!['approved_status'].toString()) ?? 0;
          }
          
          if (approvedStatus == 1) {
            dealerOtpVerified = true;
          } else if (approvedStatus >= 2) {
            dealerOtpVerified = true;
            achieverOtpVerified = true;
          }
          
          isLoading = false;
        });
        _fadeController.forward();
      } else {
        _handleError(responseData['message'] ?? 'Failed to allocate gift');
      }
    } catch (e) {
      _handleError('Network error. Please check your connection and try again.');
    }
  }

  Future<void> _showOtpConfirmationDialog(bool isDealer) async {
    final contact = isDealer
        ? (giftDetails != null && giftDetails!['dealer_contact'] != null
            ? giftDetails!['dealer_contact'].toString()
            : null)
        : (giftDetails != null && giftDetails!['achiver_contact'] != null
            ? giftDetails!['achiver_contact'].toString()
            : null);

    if (contact == null) {
      _showSnackBar('Contact information not available', isError: true);
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => _buildConfirmationDialog(isDealer, contact),
    );

    if (confirmed == true) {
      await _generateOtp(isDealer);
    }
  }

  Future<void> _generateOtp(bool isDealer) async {
    setState(() {
      isOtpGenerating = true;
      errorMessage = '';
    });

    try {
      final token = await storage.read(key: 'token');
      final userId = await storage.read(key: 'user_id');
      final contact = isDealer
          ? (giftDetails != null && giftDetails!['dealer_contact'] != null
              ? giftDetails!['dealer_contact'].toString()
              : null)
          : (giftDetails != null && giftDetails!['achiver_contact'] != null
              ? giftDetails!['achiver_contact'].toString()
              : null);

      if (token == null || userId == null || contact == null) {
        _showSnackBar('Required information not available', isError: true);
        return;
      }

      final response = await _makeHttpRequest(
        '$baseUrl/genarate-gift-otp',
        {
          'v_no': contact,
          'g_id': widget.giftId,
          'user_id': userId,
        },
        token,
      );

      final responseData = jsonDecode(response.body);
      print("response data of otp: $responseData");
      if (responseData['success'] == true) {
        _showSnackBar(
            'OTP sent to ${isDealer ? 'Dealer' : 'Achiever'}',
            isError: false);
        _showOtpDialog(isDealer);
      } else {
        _showSnackBar(responseData['message'] ?? 'Failed to generate OTP',
            isError: true);
      }
    } catch (e) {
      _showSnackBar(
          'Network error. Please check your connection and try again.',
          isError: true);
    } finally {
      setState(() => isOtpGenerating = false);
    }
  }

  Future<bool> _verifyOtp(bool isDealer, String otp) async {
    setState(() {
      isOtpVerifying = true;
      errorMessage = '';
    });

    try {
      final token = await storage.read(key: 'token');
      if (token == null) {
        _showSnackBar('Authentication required. Please login again.',
            isError: true);
        return false;
      }

      final response = await _makeHttpRequest(
        '$baseUrl/verify-gift-otp',
        {
          'gift_id': widget.giftId,
          'otp': otp,
          'approvedStatus': isDealer ? 1 : 2,
        },
        token,
      );

      final responseData = jsonDecode(response.body);
      print("Otp response data: $responseData");
      if (responseData['status'] == true) {
        _showSnackBar(
            '${isDealer ? 'Dealer' : 'Achiever'} verified successfully',
            isError: false);
        return true;
      } else {
        _showSnackBar(responseData['message'] ?? 'OTP verification failed',
            isError: true);
        return false;
      }
    } catch (e) {
      _showSnackBar(
          'Network error. Please check your connection and try again.',
          isError: true);
      return false;
    } finally {
      setState(() => isOtpVerifying = false);
    }
  }

  Future<void> _getCurrentLocation() async {
    setState(() {
      isGettingLocation = true;
      errorMessage = '';
    });

    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        _showSnackBar('Location services are disabled. Please enable them.',
            isError: true);
        return;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          _showSnackBar('Location permissions are denied', isError: true);
          return;
        }
      }

      if (permission == LocationPermission.deniedForever) {
        _showSnackBar('Location permissions are permanently denied',
            isError: true);
        return;
      }

      Position position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
        timeLimit: const Duration(seconds: 10),
      );
      setState(() {
        currentPosition = position;
        isGettingLocation = false;
      });
    } catch (e) {
      _showSnackBar('Error getting location: ${e.toString()}', isError: true);
      setState(() => isGettingLocation = false);
    }
  }

  Future<List<String>> _convertImagesToBase64() async {
    setState(() => isProcessingImages = true);
    List<String> base64Images = [];

    try {
      if (allocationImage != null) {
        final allocationResult = await compute(_compressImageInIsolate, {
          'imagePath': allocationImage!.path,
          'quality': compressionQuality,
          'maxSizeKB': maxImageSizeKB,
        });

        if (allocationResult['success'] == true) {
          base64Images.add('$base64ImagePrefix${allocationResult['base64']}');
        } else {
          final bytes = await allocationImage!.readAsBytes();
          base64Images.add('$base64ImagePrefix${base64Encode(bytes)}');
        }
      }

      if (aadharImage != null) {
        final aadharResult = await compute(_compressImageInIsolate, {
          'imagePath': aadharImage!.path,
          'quality': compressionQuality,
          'maxSizeKB': maxImageSizeKB,
        });

        if (aadharResult['success'] == true) {
          base64Images.add('$base64ImagePrefix${aadharResult['base64']}');
        } else {
          final bytes = await aadharImage!.readAsBytes();
          base64Images.add('$base64ImagePrefix${base64Encode(bytes)}');
        }
      }

      return base64Images;
    } catch (e) {
      throw Exception('Error processing images: $e');
    } finally {
      setState(() => isProcessingImages = false);
    }
  }

  Future<void> _submitAllocation() async {
    bool isValid = true;
    setState(() {
      _allocationImageError = allocationImage == null;
      _aadharImageError = aadharImage == null;

      if (allocationImage == null || aadharImage == null) {
        isValid = false;
        _showSnackBar('Please upload both images', isError: true);
      }
    });

    if (!isValid) return;

    setState(() {
      isSubmitting = true;
      errorMessage = '';
      successMessage = '';
    });

    try {
      List<String> base64Images = await _convertImagesToBase64();

      await _getCurrentLocation();
      if (currentPosition == null) {
        _showSnackBar('Could not get current location', isError: true);
        return;
      }

      final token = await storage.read(key: 'token');
      final userId = await storage.read(key: 'user_id');
      if (token == null || userId == null) {
        _showSnackBar('Authentication required. Please login again.',
            isError: true);
        return;
      }

      final response = await _makeHttpRequest(
        '$baseUrl/gift-submit',
        {
          'user_id': userId,
          'gift_id': widget.giftId,
          'image_url': base64Images,
          'lati': currentPosition!.latitude,
          'longi': currentPosition!.longitude,
        },
        token,
      );

      final responseData = jsonDecode(response.body);
      if (responseData['status'] == true) {
        setState(() {
          successMessage = 'Gift allocation completed successfully!';
          allocationImage = null;
          aadharImage = null;
          dealerOtpVerified = false;
          achieverOtpVerified = false;
        });
        _showSnackBar('Allocation submitted successfully!', isError: false);

        if (widget.onSuccessCallback != null) {
          widget.onSuccessCallback!();
        }

        if (mounted) {
          Navigator.pop(context, true);
        }
      } else {
        _showSnackBar(responseData['message'] ?? 'Failed to submit allocation',
            isError: true);
      }
    } catch (e) {
      _showSnackBar('Error submitting allocation: ${e.toString()}',
          isError: true);
    } finally {
      setState(() => isSubmitting = false);
    }
  }

  // Helper Methods — UNCHANGED
  Map<String, String> _buildHeaders(String token) {
    return {
      'X-App-Version': '2.1.1',
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $token',
    };
  }

  void _handleError(String message) {
    _showSnackBar(message, isError: true);
    if (mounted) {
      Navigator.pop(context);
    }
  }

  void _showSnackBar(String message, {bool isError = false}) {
    if (mounted) {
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
                  child: Text(message,
                      style: const TextStyle(
                          fontSize: 13, fontWeight: FontWeight.w500))),
            ],
          ),
          backgroundColor: isError
              ? const Color(0xFFEF4444)
              : const Color(0xFF10B981),
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          duration: Duration(seconds: isError ? 4 : 3),
          elevation: 8,
        ),
      );
    }
  }

  void _showOtpDialog(bool isDealer) {
    otpController.clear();
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => OtpDialog(
        isDealer: isDealer,
        controller: otpController,
        isVerifying: isOtpVerifying,
        onVerify: (otp) async {
          final verified = await _verifyOtp(isDealer, otp);
          if (verified) {
            Navigator.of(context).pop();
            setState(() {
              if (isDealer) {
                dealerOtpVerified = true;
              } else {
                achieverOtpVerified = true;
              }
            });
          }
        },
        onCancel: () => Navigator.of(context).pop(),
      ),
    );
  }

  Future<void> _pickImage(bool isAllocationImage) async {
    try {
      final image = await _picker.pickImage(
        source: ImageSource.camera,
        imageQuality: 85,
        maxWidth: 1024,
        maxHeight: 1024,
      );
      if (image != null) {
        setState(() {
          if (isAllocationImage) {
            allocationImage = File(image.path);
            _allocationImageError = false;
          } else {
            aadharImage = File(image.path);
            _aadharImageError = false;
          }
        });
        _showSnackBar('Image added successfully!', isError: false);
      }
    } catch (e) {
      _showSnackBar('Error: ${e.toString()}', isError: true);
    }
  }

  void _removeImage(bool isAllocationImage) {
    setState(() {
      if (isAllocationImage) {
        allocationImage = null;
        _allocationImageError = true;
      } else {
        aadharImage = null;
        _aadharImageError = true;
      }
    });
    _showSnackBar('Image removed', isError: false);
  }

  // ─── REDESIGNED UI BUILDERS ───────────────────────────────────────────────

  Widget _buildConfirmationDialog(bool isDealer, String contact) {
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
                    color: primaryColor,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(width: 8),
                const Icon(
                  Icons.sms_outlined,
                  color: primaryColor,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Send OTP to ${isDealer ? 'Dealer' : 'Achiever'}?',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: Colors.black87,
                      letterSpacing: 0.3,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'An OTP will be sent to $contact. Do you want to proceed?',
                  style: TextStyle(
                    fontSize: 13,
                    color: Colors.grey.shade700,
                    fontWeight: FontWeight.w400,
                    height: 1.5,
                  ),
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
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      side: const BorderSide(color: borderColor, width: 1.5),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: const Text('Cancel',
                        style: TextStyle(
                            color: textSecondary,
                            fontWeight: FontWeight.w600,
                            fontSize: 13)),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    onPressed: () => Navigator.of(context).pop(true),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primaryColor,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: const Text('Send OTP',
                        style: TextStyle(
                            fontWeight: FontWeight.w600, fontSize: 13)),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildVerificationCard(String title, Map<String, dynamic> details,
      bool isVerified, bool isDealer) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isVerified
              ? successColor.withOpacity(0.3)
              : borderColor,
          width: isVerified ? 1.5 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: isDealer
                            ? primaryColor.withOpacity(0.1)
                            : const Color(0xFF6366F1).withOpacity(0.1),
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: Icon(
                        isDealer
                            ? Icons.storefront_outlined
                            : Icons.person_outline,
                        size: 18,
                        color: isDealer
                            ? primaryColor
                            : const Color(0xFF6366F1),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(title,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: textPrimary,
                        )),
                  ],
                ),
                if (!isVerified)
                  // Only show Send OTP button for achiever AFTER dealer is verified
                  (isDealer || dealerOtpVerified)
                      ? _buildOtpButton(isDealer)
                      : Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: Colors.grey.shade100,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.grey.shade300),
                          ),
                          child: Text(
                            'Pending',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey.shade500,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        )
                else
                  _buildVerifiedBadge(),
              ],
            ),
            const SizedBox(height: 14),
            const Divider(color: borderColor, height: 1),
            const SizedBox(height: 14),
            _buildDetailRow(
                Icons.badge_outlined,
                'Name',
                details[isDealer ? 'dealer_name' : 'achiver_name'] ?? 'N/A'),
            const SizedBox(height: 10),
            _buildDetailRow(
                Icons.phone_outlined,
                'Contact',
                details[isDealer ? 'dealer_contact' : 'achiver_contact']
                        ?.toString() ??
                    'N/A'),
            const SizedBox(height: 10),
            _buildDetailRow(
                Icons.category_outlined,
                'Type',
                isDealer
                    ? 'Dealer'
                    : details['achiver_type'] == '0'
                        ? 'Individual'
                        : 'Organization'),
          ],
        ),
      ),
    );
  }

  Widget _buildOtpButton(bool isDealer) {
    return GestureDetector(
      onTap: isOtpGenerating ? null : () => _showOtpConfirmationDialog(isDealer),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          gradient: isOtpGenerating
              ? null
              : const LinearGradient(
                  colors: [Colors.green, Colors.green],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
          color: isOtpGenerating ? Colors.grey.shade200 : null,
          borderRadius: BorderRadius.circular(8),
        ),
        child: isOtpGenerating
            ? const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor:
                      AlwaysStoppedAnimation<Color>(Colors.grey),
                ),
              )
            : const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.send_outlined, color: Colors.white, size: 14),
                  SizedBox(width: 6),
                  Text('Send OTP',
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w600)),
                ],
              ),
      ),
    );
  }

  Widget _buildVerifiedBadge() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 12),
      decoration: BoxDecoration(
        color: successColor.withOpacity(0.08),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: successColor.withOpacity(0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.verified_rounded, color: successColor, size: 15),
          const SizedBox(width: 5),
          Text('Verified',
              style: TextStyle(
                color: successColor,
                fontWeight: FontWeight.w600,
                fontSize: 13,
              )),
        ],
      ),
    );
  }

  Widget _buildDetailRow(IconData icon, String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16, color: textSecondary),
        const SizedBox(width: 8),
        SizedBox(
          width: 68,
          child: Text('$label',
              style: const TextStyle(
                  fontSize: 13,
                  color: textSecondary,
                  fontWeight: FontWeight.w500)),
        ),
        const Text(' · ',
            style: TextStyle(color: textSecondary, fontSize: 13)),
        Expanded(
          child: Text(value,
              style: const TextStyle(
                  fontSize: 13,
                  color: textPrimary,
                  fontWeight: FontWeight.w600)),
        ),
      ],
    );
  }

  Widget _buildHeaderSection() {
    return Container(
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFDD2026).withOpacity(0.08),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFDD2026).withOpacity(0.18)),
              ),
              child: const Icon(
                Icons.card_giftcard,
                color: Color(0xFFDD2026),
                size: 26,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    giftDetails!['gift_item'] ?? 'Gift Item',
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: primaryColor.withOpacity(0.08),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      'FY: ${giftDetails!['fin_year'] ?? 'N/A'}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: primaryColor,
                        fontWeight: FontWeight.w600,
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
  }

  Widget _buildStepIndicator() {
    final steps = [
      {'label': 'Dealer', 'done': dealerOtpVerified},
      {'label': 'Achiever', 'done': achieverOtpVerified},
      {'label': 'Upload', 'done': allocationImage != null && aadharImage != null},
    ];

    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 18),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: List.generate(steps.length * 2 - 1, (index) {
          if (index.isOdd) {
            final prevDone = steps[index ~/ 2]['done'] as bool;
            return Expanded(
              child: Container(
                height: 2,
                decoration: BoxDecoration(
                  gradient: prevDone
                      ? const LinearGradient(
                          colors: [successColor, Color(0xFF6EE7B7)])
                      : null,
                  color: prevDone ? null : borderColor,
                  borderRadius: BorderRadius.circular(1),
                ),
              ),
            );
          }

          final stepIndex = index ~/ 2;
          final step = steps[stepIndex];
          final isDone = step['done'] as bool;
          final isActive = stepIndex == 0
              ? true
              : stepIndex == 1
                  ? true
                  : (dealerOtpVerified && achieverOtpVerified);

          return Column(
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: isDone
                      ? successColor
                      : isActive
                          ? primaryColor.withOpacity(0.12)
                          : borderColor,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: isDone
                        ? successColor
                        : isActive
                            ? primaryColor
                            : Colors.transparent,
                    width: 1.5,
                  ),
                ),
                child: Icon(
                  isDone ? Icons.check_rounded : Icons.circle,
                  size: isDone ? 16 : 8,
                  color: isDone
                      ? Colors.white
                      : isActive
                          ? primaryColor
                          : Colors.grey.shade400,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                step['label'] as String,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: isDone
                      ? successColor
                      : isActive
                          ? textPrimary
                          : textSecondary,
                ),
              ),
            ],
          );
        }),
      ),
    );
  }

  Widget _buildImageUploadSection(
      String title, String hint, bool isAllocationImage) {
    final image = isAllocationImage ? allocationImage : aadharImage;
    final hasError =
        isAllocationImage ? _allocationImageError : _aadharImageError;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              isAllocationImage
                  ? Icons.photo_camera_outlined
                  : Icons.credit_card_outlined,
              size: 17,
              color: textSecondary,
            ),
            const SizedBox(width: 8),
            Text(title,
                style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: textPrimary)),
            if (hasError) ...[
              const SizedBox(width: 8),
              const Text('Required',
                  style: TextStyle(
                      fontSize: 12,
                      color: Color(0xFFEF4444),
                      fontWeight: FontWeight.w500)),
            ],
          ],
        ),
        const SizedBox(height: 10),
        if (image == null)
          GestureDetector(
            onTap: () => _pickImage(isAllocationImage),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              height: 130,
              width: double.infinity,
              decoration: BoxDecoration(
                color: hasError
                    ? const Color(0xFFFEF2F2)
                    : const Color(0xFFF8F9FC),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: hasError
                      ? const Color(0xFFEF4444).withOpacity(0.4)
                      : borderColor,
                  width: 1.5,
                ),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: hasError
                          ? const Color(0xFFEF4444).withOpacity(0.1)
                          : primaryColor.withOpacity(0.08),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.add_a_photo_outlined,
                      color:
                          hasError ? const Color(0xFFEF4444) : primaryColor,
                      size: 20,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(hint,
                      style: TextStyle(
                          fontSize: 13,
                          color: hasError
                              ? const Color(0xFFEF4444)
                              : textSecondary,
                          fontWeight: FontWeight.w500)),
                ],
              ),
            ),
          )
        else
          Stack(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Image.file(
                  image,
                  fit: BoxFit.cover,
                  height: 130,
                  width: double.infinity,
                ),
              ),
              Positioned.fill(
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.black.withOpacity(0.0),
                        Colors.black.withOpacity(0.3),
                      ],
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 10,
                right: 10,
                child: GestureDetector(
                  onTap: () => _removeImage(isAllocationImage),
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.6),
                      shape: BoxShape.circle,
                    ),
                    padding: const EdgeInsets.all(6),
                    child:
                        const Icon(Icons.close, color: Colors.white, size: 16),
                  ),
                ),
              ),
              Positioned(
                bottom: 10,
                left: 12,
                child: Row(
                  children: [
                    const Icon(Icons.check_circle,
                        color: Colors.green, size: 16),
                    const SizedBox(width: 5),
                    Text(
                      'Photo captured',
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.9),
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
      ],
    );
  }

  Widget _buildSubmitButton() {
    return Column(
      children: [
        const SizedBox(height: 28),
        SizedBox(
          width: double.infinity,
          height: 52,
          child: ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.transparent,
              shadowColor: Colors.transparent,
              padding: EdgeInsets.zero,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14)),
            ),
            onPressed: isSubmitting || isGettingLocation || isProcessingImages
                ? null
                : _submitAllocation,
            child: Ink(
              decoration: BoxDecoration(
                gradient: isSubmitting || isGettingLocation || isProcessingImages
                    ? null
                    : const LinearGradient(
                        colors: [primaryColor, primaryColor],
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                      ),
                color: isSubmitting || isGettingLocation || isProcessingImages
                    ? Colors.grey.shade300
                    : null,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Center(
                child: isSubmitting
                    ? const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.5,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                  Colors.white),
                            ),
                          ),
                          SizedBox(width: 12),
                          Text('Submitting...',
                              style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 15,
                                  letterSpacing: 0.3)),
                        ],
                      )
                    : const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.check_circle_outline,
                              color: Colors.white, size: 20),
                          SizedBox(width: 10),
                          Text('Submit Allocation',
                              style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 15,
                                  letterSpacing: 0.3)),
                        ],
                      ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
      ],
    );
  }

  // Lifecycle Methods
  @override
  void initState() {
    super.initState();
    _fadeController = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 500));
    _fadeAnimation =
        CurvedAnimation(parent: _fadeController, curve: Curves.easeOut);
    _allocateGift();
  }

  @override
  void dispose() {
    otpController.dispose();
    _fadeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: surfaceColor,
      appBar: _buildAppBar(),
      body: _buildBody(),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      title: const Text('Gift Allocation',
          style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w700,
              fontSize: 16,
              letterSpacing: 0.3)),
      centerTitle: true,
      backgroundColor: primaryColor,
      elevation: 0,
      iconTheme: const IconThemeData(color: Colors.white),
      systemOverlayStyle: SystemUiOverlayStyle.light,
    );
  }

  Widget _buildBody() {
    if (isLoading) return _buildLoadingIndicator();
    if (giftDetails == null) return const SizedBox.shrink();

    return FadeTransition(
      opacity: _fadeAnimation,
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 40),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildHeaderSection(),
            const SizedBox(height: 20),
            _buildStepIndicator(),
            _buildVerificationCard(
                'Dealer Verification', giftDetails!, dealerOtpVerified, true),
            _buildVerificationCard('Achiever Verification', giftDetails!,
                achieverOtpVerified, false),
            if (dealerOtpVerified && achieverOtpVerified) ...[
              const SizedBox(height: 4),
              _buildUploadCard(),
              _buildSubmitButton(),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildUploadCard() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.upload_file_outlined, size: 18, color: textPrimary),
              SizedBox(width: 8),
              Text('Upload Documents',
                  style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: textPrimary)),
            ],
          ),
          const SizedBox(height: 16),
          _buildImageUploadSection(
              'Allocation Photo', 'Tap to capture gift photo', true),
          const SizedBox(height: 18),
          _buildImageUploadSection(
              'Aadhar Card', 'Tap to capture Aadhar', false),
        ],
      ),
    );
  }

  Widget _buildLoadingIndicator() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const SizedBox(
            width: 42,
            height: 42,
            child: CircularProgressIndicator(
              strokeWidth: 2.5,
              valueColor: AlwaysStoppedAnimation<Color>(primaryColor),
            ),
          ),
          const SizedBox(height: 18),
          Text('Loading gift details...',
              style: TextStyle(
                  color: textSecondary,
                  fontSize: 14,
                  fontWeight: FontWeight.w500)),
        ],
      ),
    );
  }
}

// ─── OTP DIALOG ──────────────────────────────────────────────────────────────

class OtpDialog extends StatelessWidget {
  final bool isDealer;
  final TextEditingController controller;
  final bool isVerifying;
  final Function(String) onVerify;
  final VoidCallback onCancel;

  const OtpDialog({
    super.key,
    required this.isDealer,
    required this.controller,
    required this.isVerifying,
    required this.onVerify,
    required this.onCancel,
  });

  static const Color primaryColor = Color(0xFFDD2026);
  static const Color textPrimary = Color(0xFF1A1D26);
  static const Color textSecondary = Color(0xFF6B7280);
  static const Color successColor = Color(0xFF10B981);
  static const Color borderColor = Color(0xFFE8ECF0);

  @override
  Widget build(BuildContext context) {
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
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 3,
                  height: 16,
                  decoration: BoxDecoration(
                    color: primaryColor,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(width: 8),
                const Icon(
                  Icons.lock_outline_rounded,
                  color: primaryColor,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Enter OTP',
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: Colors.black87,
                          letterSpacing: 0.3,
                        ),
                      ),
                      Text(
                        'For ${isDealer ? 'Dealer' : 'Achiever'} verification',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey.shade600,
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Text(
                'Enter the 6-digit code sent to the contact number',
                style: TextStyle(
                  fontSize: 13,
                  color: Colors.grey.shade700,
                  fontWeight: FontWeight.w400,
                  height: 1.5,
                ),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: controller,
              keyboardType: TextInputType.number,
              maxLength: 6,
              enabled: !isVerifying,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w700,
                color: textPrimary,
                letterSpacing: 10,
              ),
              decoration: InputDecoration(
                hintText: '······',
                hintStyle: const TextStyle(
                    fontSize: 22,
                    letterSpacing: 10,
                    color: Color(0xFFD1D5DB)),
                counterText: '',
                filled: true,
                fillColor: const Color(0xFFF8F9FC),
                contentPadding: const EdgeInsets.symmetric(
                    vertical: 16, horizontal: 16),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide:
                      const BorderSide(color: borderColor, width: 1.5),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide:
                      const BorderSide(color: borderColor, width: 1.5),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide:
                      const BorderSide(color: primaryColor, width: 2),
                ),
              ),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: isVerifying ? null : onCancel,
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      side:
                          const BorderSide(color: borderColor, width: 1.5),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8)),
                    ),
                    child: const Text('Cancel',
                        style: TextStyle(
                            color: textSecondary,
                            fontWeight: FontWeight.w600,
                            fontSize: 13)),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primaryColor,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8)),
                    ),
                    onPressed: isVerifying
                        ? null
                        : () => onVerify(controller.text),
                    child: isVerifying
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.5,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                  Colors.white),
                            ),
                          )
                        : const Text('Verify',
                            style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                                fontSize: 13)),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}