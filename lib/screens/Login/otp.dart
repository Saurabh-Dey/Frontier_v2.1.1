
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:pinput/pinput.dart';
import 'package:test/helper/location_service.dart';
import 'package:unique_identifier/unique_identifier.dart';
import 'dart:async';
import 'package:flutter/services.dart';
import '../../config/url.dart'; // Import the location service

class MyOtp extends StatefulWidget {
  const MyOtp({super.key});

  @override
  State<MyOtp> createState() => _MyOtpState();
}

class _MyOtpState extends State<MyOtp> {
  final TextEditingController otpController = TextEditingController();
  final FocusNode otpFocusNode = FocusNode();
  final ValueNotifier<bool> isButtonEnabled = ValueNotifier(false);
  String? _identifier;
  final storage = const FlutterSecureStorage();
  bool _isLoading = false;
  bool _isSnackBarShown = false; // Track whether SnackBar has been shown
  Position? _currentPosition;
  bool _isLocationLoading = false;

  @override
  void initState() {
    super.initState();
    initUniqueIdentifierState();
    _getCurrentLocation();

    otpController.addListener(() {
      isButtonEnabled.value = otpController.text.trim().length == 6;
    });

    Future.delayed(Duration.zero, () {
      FocusScope.of(context).requestFocus(otpFocusNode);
    });
  }

  @override
  void dispose() {
    otpController.dispose();
    otpFocusNode.dispose();
    isButtonEnabled.dispose();
    super.dispose();
  }

  Future<void> initUniqueIdentifierState() async {
    String identifier = 'Unknown Identifier';
    try {
      String? serial = await UniqueIdentifier.serial;
      identifier = serial ?? 'Failed to get Unique Identifier';
    } on PlatformException {
      identifier = 'Failed to get Unique Identifier';
    }

    if (!mounted) return;

    setState(() {
      _identifier = identifier;
    });
  }

  Future<void> _getCurrentLocation() async {
    setState(() {
      _isLocationLoading = true;
    });

    try {
      // Use the existing location service
      Position position = await getLocation();

      setState(() {
        _currentPosition = position;
        _isLocationLoading = false;
      });

      print("Location fetched: ${position.latitude}, ${position.longitude}");
    } catch (e) {
      print("Error getting location: $e");
      setState(() {
        _isLocationLoading = false;
      });
      _showSnackBar(
        e.toString(),
        isError: true,
      );
    }
  }

  Future<void> verifyOtp() async {
    const url = "$baseUrl/login";
    final uri = Uri.parse(url);

    setState(() {
      _isLoading = true;
    });

    try {
      String? userId = await storage.read(key: 'user_id');

      if (userId == null) {
        _showSnackBar("Session expired. Please enter your phone number again.",
            isError: true);
        Future.delayed(const Duration(seconds: 2), () {
          Navigator.pushNamedAndRemoveUntil(context, 'phone', (route) => false);
        });
        setState(() {
          _isLoading = false;
        });
        return;
      }

      final String otp = otpController.text.trim();
      if (otp.isEmpty) {
        _showSnackBar("Error: Please enter the OTP.", isError: true);
        setState(() {
          _isLoading = false;
        });
        return;
      }

      // Check if location is available
      if (_currentPosition == null) {
        _showSnackBar(
          "Unable to get your location. Please ensure GPS is enabled and try again.",
          isError: true,
        );
        setState(() {
          _isLoading = false;
        });
        return;
      }

      final response = await http.post(
        uri,
        headers: <String, String>{
          'Content-Type': 'application/json; charset=UTF-8',
          'X-App-Version': '2.1.1',
        },
        body: jsonEncode(<String, dynamic>{
          'user_id': userId,
          'otp': otp,
          'device_id': _identifier ?? '',
          'lati': _currentPosition!.latitude,
          'longi': _currentPosition!.longitude,
        }),
      );

      setState(() {
        _isLoading = false;
      });

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        print("response for login $data");
        if (data['success'] == true) {
          final String token = data['data']['token'];

          await storage.write(key: 'token', value: token.toString());

          _showSnackBar(
            data['data']['error'] ??
                "OTP verified successfully. You are now logged in.",
            isError: false,
          );

          Future.delayed(const Duration(seconds: 2), () {
            Navigator.pushNamedAndRemoveUntil(
                context, 'Dashboard', (route) => false);
          });
        } else {
          _showSnackBar(data['data']['error'] ?? "OTP verification failed.",
              isError: true);
        }
      } else {
        _showSnackBar("Something went wrong !", isError: true);
      }
    } catch (e) {
      setState(() {
        _isLoading = false;
      });
      _showSnackBar("Something went wrong !", isError: true);
    }
  }

  void _showSnackBar(String message, {bool isError = false}) {
    final snackBar = SnackBar(
      content: Text(message),
      backgroundColor: isError ? Colors.red : Colors.green,
      duration: const Duration(seconds: 3),
    );
    ScaffoldMessenger.of(context).showSnackBar(snackBar);
  }

  @override
  Widget build(BuildContext context) {
    // Ensure the SnackBar is shown only once
    if (!_isSnackBarShown) {
      final String? message =
          ModalRoute.of(context)?.settings.arguments as String?;
      if (message != null && message.isNotEmpty) {
        Future.delayed(Duration.zero, () {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(message),
              duration: const Duration(seconds: 3),
              backgroundColor: Colors.green,
            ),
          );
        });
        _isSnackBarShown = true; // Mark SnackBar as shown
      }
    }

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          onPressed: () {
            Navigator.pop(context);
          },
          icon: const Icon(
            Icons.arrow_back_ios_new_rounded,
            color: Colors.black,
          ),
        ),
      ),
      body: Container(
        margin: const EdgeInsets.only(left: 25, right: 25),
        alignment: Alignment.center,
        child: SingleChildScrollView(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Image.asset(
                'assets/shakambhari_logo.png',
                width: 180,
                height: 180,
              ),
              const SizedBox(height: 25),
              const Text(
                'Enter the OTP sent to your registered mobile number.',
                style: TextStyle(fontSize: 16),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 30),
              Pinput(
                length: 6,
                showCursor: true,
                controller: otpController,
                focusNode: otpFocusNode,
              ),
              const SizedBox(height: 20),
              SizedBox(
                height: 45,
                width: double.infinity,
                child: ValueListenableBuilder<bool>(
                  valueListenable: isButtonEnabled,
                  builder: (context, isEnabled, _) {
                    return ElevatedButton(
                      onPressed: isEnabled && !_isLoading && !_isLocationLoading
                          ? verifyOtp
                          : null, // Disable button based on conditions
                      style: ElevatedButton.styleFrom(
                        backgroundColor:
                            const Color(0xFF000000), // Black background
                        disabledBackgroundColor: const Color(
                            0xFFAAAAAA), // Lighter grey for disabled state
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: _isLoading || _isLocationLoading
                          ? Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    color: Colors.white,
                                    strokeWidth: 2,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Text(
                                  _isLocationLoading
                                      ? 'Getting location...'
                                      : 'Verifying...',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 15,
                                  ),
                                ),
                              ],
                            )
                          : const Text(
                              'Verify',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 17,
                              ),
                            ),
                    );
                  },
                ),
              ),
              // Show location status
              if (_currentPosition != null)
                Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.location_on,
                        size: 14,
                        color: Colors.green.shade600,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        "Location detected",
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.green.shade600,
                        ),
                      ),
                    ],
                  ),
                ),
              if (_isLocationLoading && _currentPosition == null)
                Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.grey.shade600,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        "Fetching location...",
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
