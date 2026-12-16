import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import '../../config/url.dart';

class MyPhone extends StatefulWidget {
  const MyPhone({super.key});

  @override
  State<MyPhone> createState() => _MyPhoneState();
}

class _MyPhoneState extends State<MyPhone> {
  TextEditingController countrycode = TextEditingController();
  TextEditingController phoneController = TextEditingController();
  final storage = const FlutterSecureStorage();
  bool isLoading = false; // Loading state
  bool isButtonEnabled = false; // Button enabled state

  @override
  void initState() {
    super.initState();
    countrycode.text = "+91"; // Default country code
    phoneController.addListener(_validatePhoneNumber);
  }

  // Validate phone number to ensure it is 10 digits
  void _validatePhoneNumber() {
    setState(() {
      isButtonEnabled = RegExp(r'^\d{10}$').hasMatch(phoneController.text);
    });
  }

  String _parseMessage(dynamic message, String fallback) {
    if (message == null) return fallback;
    if (message is String) {
      return message.trim().isNotEmpty ? message : fallback;
    }
    if (message is Map) {
      final errors = <String>[];
      message.forEach((_, value) {
        if (value is List) {
          errors.add(value.join(', '));
        } else if (value is Map) {
          errors.add(_parseMessage(value, ''));
        } else if (value != null) {
          errors.add(value.toString());
        }
      });
      final joined = errors.where((e) => e.trim().isNotEmpty).join('\n');
      return joined.isNotEmpty ? joined : fallback;
    }
    if (message is List) {
      final joined = message.map((e) => e.toString()).join(', ');
      return joined.trim().isNotEmpty ? joined : fallback;
    }
    return message.toString();
  }

  Future<void> _writeUserIdSafely(String userId) async {
    try {
      await storage.write(key: 'user_id', value: userId);
    } on PlatformException catch (e) {
      // EncryptedSharedPreferences can fail after backup restore or keystore mismatch;
      // clear stale entries on login and retry once.
      debugPrint("SecureStorage write failed, clearing and retrying: $e");
      await storage.deleteAll();
      await storage.write(key: 'user_id', value: userId);
    }
  }

  // Send OTP to the server
  Future<void> sendOtp() async {
    final String mobileNo = phoneController.text.trim();
    final String apiUrl = "$baseUrl/generate-otp";

    print("apiUrl : $apiUrl");

    if (mobileNo.isEmpty || !isButtonEnabled) {
      _showAlertDialog("Error", "Enter a valid 10-digit mobile number.");
      return;
    }

    setState(() {
      isLoading = true;
    });

    try {
      final response = await http
          .post(
            Uri.parse(apiUrl),
            body: {'mobile_no': mobileNo, 'appType': 1.toString()},
            headers: {'X-App-Version': '2.1.1'},
          )
          .timeout(const Duration(seconds: 30));

      print("OTP Status Code: ${response.statusCode}");
      print("OTP Response Body: ${response.body}");

      if (response.statusCode == 200) {
        final dynamic decoded = json.decode(response.body);
        print("Login Response $decoded");

        if (decoded is! Map<String, dynamic>) {
          _showAlertDialog("Alert", "Unexpected server response format.");
          return;
        }

        final String message = _parseMessage(
          decoded['message'],
          "Unable to process request.",
        );

        if (decoded['success'] == true &&
            decoded['data'] is Map &&
            decoded['data']['user_id'] != null) {
          final String userId = decoded['data']['user_id'].toString();

          await _writeUserIdSafely(userId);

          if (!mounted) return;
          Navigator.pushNamed(
            context,
            'otp',
            arguments: message,
          );
        } else {
          _showAlertDialog("Alert", message);
        }
      } else {
        String errorText = "Failed to send OTP (Status ${response.statusCode})";
        try {
          final dynamic decodedError = json.decode(response.body);
          if (decodedError is Map && decodedError['message'] != null) {
            errorText = _parseMessage(decodedError['message'], errorText);
          } else if (response.body.trim().isNotEmpty) {
            errorText = "Failed to send OTP: ${response.body}";
          }
        } catch (_) {
          if (response.body.trim().isNotEmpty) {
            errorText = "Failed to send OTP: ${response.body}";
          }
        }
        _showAlertDialog("Alert", errorText);
      }
    } on SocketException catch (e) {
      print("SocketException in sendOtp: $e");
      _showAlertDialog(
        "Alert",
        "Unable to connect to server. Please check your Internet Connection.",
      );
    } on TimeoutException catch (e) {
      print("TimeoutException in sendOtp: $e");
      _showAlertDialog(
        "Alert",
        "Request timed out. Please check your Internet Connection and try again.",
      );
    } on HandshakeException catch (e) {
      print("HandshakeException in sendOtp: $e");
      _showAlertDialog(
        "Alert",
        "SSL connection failed: ${e.message}",
      );
    } on http.ClientException catch (e) {
      print("ClientException in sendOtp: $e");
      _showAlertDialog(
        "Alert",
        "Network client error: ${e.message}",
      );
    } on FormatException catch (e) {
      print("FormatException in sendOtp: $e");
      _showAlertDialog(
        "Alert",
        "Invalid response received from server. Please try again.",
      );
    } on PlatformException catch (e) {
      print("PlatformException in sendOtp: $e");
      _showAlertDialog(
        "Alert",
        "Device storage error: ${e.message ?? e.code}",
      );
    } catch (e, stackTrace) {
      print("Unexpected error in sendOtp: $e\n$stackTrace");
      _showAlertDialog("Alert", "Something went wrong: $e");
    } finally {
      if (mounted) {
        setState(() {
          isLoading = false;
        });
      }
    }
  }

  void _showAlertDialog(String title, String message) {
    if (!mounted) return;
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          backgroundColor: const Color.fromARGB(255, 255, 255, 255),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          elevation: 10,
          title: Text(
            title,
            style: const TextStyle(
              color: Color.fromARGB(255, 250, 0, 0),
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          content: Text(
            message,
            style: const TextStyle(
              color: Color.fromARGB(239, 250, 0, 0),
              fontSize: 16,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(context).pop(); // Close the dialog
              },
              child: const Text(
                "OK",
                style: TextStyle(
                  color: Color.fromARGB(
                      255, 3, 3, 3), // White color for the button text
                  fontSize: 16, // Button text size
                  fontWeight: FontWeight
                      .w600, // Slightly bolder font weight for the button text
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        margin: const EdgeInsets.symmetric(horizontal: 25),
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
                'Elegant Frontier',
                style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: Colors.red),
              ),
              const SizedBox(height: 20),
              const Text(
                'Enter your registered mobile number to LOGIN',
                style: TextStyle(fontSize: 16),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 30),
              // Phone number input with country code and Indian flag
              Container(
                height: 55,
                decoration: BoxDecoration(
                  border: Border.all(width: 1, color: Colors.grey),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    const SizedBox(width: 10),
                    // Indian flag and country code (non-editable)
                    const Row(
                      children: [
                        Text(
                          "🇮🇳", // Indian flag emoji
                          style: TextStyle(fontSize: 20),
                        ),
                        SizedBox(width: 5),
                        Text(
                          "+91",
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: Colors.black87,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(width: 10),
                    const Text("|",
                        style: TextStyle(fontSize: 25, color: Colors.grey)),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: phoneController,
                        keyboardType: TextInputType.phone,
                        decoration: const InputDecoration(
                          border: InputBorder.none,
                          hintText: "Phone",
                        ),
                        onChanged: (value) => _validatePhoneNumber(),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              // Send OTP button
              SizedBox(
                height: 45,
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: isButtonEnabled && !isLoading ? sendOtp : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor:
                        const Color(0xFF000000), // Black background
                    disabledBackgroundColor:
                        const Color(0xFFAAAAAA), // Dark grey for disabled state
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: isLoading
                      ? const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2,
                              ),
                            ),
                            SizedBox(width: 10),
                            Text(
                              'Sending...',
                              style:
                                  TextStyle(color: Colors.white, fontSize: 16),
                            ),
                          ],
                        )
                      : const Text(
                          'Send Code',
                          style: TextStyle(
                            color: Colors.white, // White text for contrast
                            fontSize: 16,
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
