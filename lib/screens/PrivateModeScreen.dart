import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'dart:io';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:image_picker/image_picker.dart';
import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:http/http.dart' as http;
import '../config/url.dart';
import '../services/location_tracking_service.dart';

class PrivateModeScreen extends StatefulWidget {
  const PrivateModeScreen({super.key});

  @override
  State<PrivateModeScreen> createState() => _PrivateModeScreenState();
}

class _PrivateModeScreenState extends State<PrivateModeScreen> {
  final TextEditingController _manualOdoController = TextEditingController();
  File? _capturedImage;
  String? _latitude;
  String? _longitude;
  bool _isLoading = false;
  bool _isLocationLoading = false;
  final FlutterSecureStorage _secureStorage = const FlutterSecureStorage();
  final ImagePicker _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    _retrieveLostData();
  }

  Future<void> _retrieveLostData() async {
    final LostDataResponse response = await _picker.retrieveLostData();
    if (response.isEmpty) {
      return;
    }
    if (response.file != null) {
      File imageFile = File(response.file!.path);
      String base64Image = await _convertImageToBase64(imageFile);
      String base64WithPrefix = "data:image/jpeg;base64,$base64Image";
      
      setState(() {
        _capturedImage = imageFile;
        print("Recovered Image in Base64 format with prefix: $base64WithPrefix");
      });
    } else {
      print("Error recovering image: ${response.exception}");
      // Can't show snackbar here immediately without post frame callback safely, 
      // but we will just print to console for safety in initState.
    }
  }

  // Method to convert image to base64
  Future<String> _convertImageToBase64(File image) async {
    List<int> imageBytes = await image.readAsBytes();
    return base64Encode(imageBytes);
  }

  Future<void> _captureODOImage() async {
    try {
      final pickedFile =
          await _picker.pickImage(source: ImageSource.camera, maxWidth: 600);

      if (pickedFile != null) {
        File imageFile = File(pickedFile.path);
        String base64Image = await _convertImageToBase64(imageFile);
        String base64WithPrefix = "data:image/jpeg;base64,$base64Image";

        setState(() {
          _capturedImage = imageFile;
          print("Captured Image in Base64 format with prefix: $base64WithPrefix");
        });
      } else {
        print("No image selected.");
      }
    } catch (e) {
      print("Error capturing image: $e");
    }
  }

  // Method to open app settings
  Future<void> _openAppSettings() async {
    try {
      await openAppSettings();
    } catch (e) {
      print("Error opening app settings: $e");
      _showSnackBar("Unable to open app settings", Colors.red);
    }
  }

  // Enhanced location permission check and request (from PrivateVehicleScreen)
  Future<bool> _checkAndRequestLocationPermission() async {
    // First, always try to request location permission to trigger the system popup
    PermissionStatus permissionStatus = await Permission.location.status;

    if (permissionStatus.isDenied) {
      // Request permission - this will show the system popup
      permissionStatus = await Permission.location.request();
    }

    // If permission is still denied after request
    if (permissionStatus.isDenied) {
      _showLocationDialog(
        title: "Location Permission Required",
        message: "Please grant location permission to end your duty.",
        isError: true,
        showSettingsButton: false,
        onSettingsPressed: null,
      );
      return false;
    }

    // If permission is permanently denied
    if (permissionStatus.isPermanentlyDenied) {
      _showLocationDialog(
        title: "Location Permission Denied",
        message:
            "Location permission is permanently denied. Please enable it from app settings to continue.",
        isError: true,
        showSettingsButton: true,
        onSettingsPressed: _openAppSettings,
      );
      return false;
    }

    // Now check if location services are enabled (after permission is granted)
    if (permissionStatus.isGranted) {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        _showLocationDialog(
          title: "Location Services Disabled",
          message: "Please enable your location services to continue.",
          isError: true,
          showSettingsButton: true,
          onSettingsPressed: () async {
            await Geolocator.openLocationSettings();
          },
        );
        return false;
      }
    }

    return permissionStatus.isGranted;
  }

  // Get the current location (latitude and longitude) - Enhanced version
  Future<bool> _getLocation() async {
    setState(() {
      _isLocationLoading = true;
    });

    try {
      // Check and request location permission
      bool hasPermission = await _checkAndRequestLocationPermission();
      if (!hasPermission) {
        setState(() {
          _isLocationLoading = false;
        });
        return false;
      }

      // Get current position with timeout and high accuracy
      Position position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
        timeLimit: const Duration(seconds: 30), // Increased timeout
      ).timeout(
        const Duration(seconds: 30),
        onTimeout: () {
          throw TimeoutException(
              'Location request timed out', const Duration(seconds: 30));
        },
      );

      setState(() {
        _latitude = position.latitude.toString();
        _longitude = position.longitude.toString();
        _isLocationLoading = false;
      });


      return true;
    } on TimeoutException catch (e) {
      setState(() {
        _isLocationLoading = false;
      });
      print("Location timeout: $e");
      _showLocationDialog(
        title: "Location Timeout",
        message:
            "Location request timed out. Please try again or check if you're in an area with good GPS signal.",
        isError: true,
        showSettingsButton: false,
        onSettingsPressed: null,
      );
      return false;
    } catch (e) {
      setState(() {
        _isLocationLoading = false;
      });
      print("Error getting location: $e");

      String errorMessage =
          "Failed to get your location. Please ensure location is enabled and try again.";

      // Handle specific error cases
      if (e is LocationServiceDisabledException) {
        errorMessage =
            "Location services are disabled. Please enable them in your device settings.";
      } else if (e is PermissionDeniedException) {
        errorMessage =
            "Location permission is denied. Please grant permission to continue.";
      }

      _showLocationDialog(
        title: "Location Error",
        message: errorMessage,
        isError: true,
        showSettingsButton: true,
        onSettingsPressed: _openAppSettings,
      );
      return false;
    }
  }

  // Enhanced location dialog with settings button option (from PrivateVehicleScreen)
  void _showLocationDialog({
    required String title,
    required String message,
    required bool isError,
    required bool showSettingsButton,
    required VoidCallback? onSettingsPressed,
  }) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: isError
                      ? Colors.red.withOpacity(0.1)
                      : Colors.green.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  isError ? Icons.location_off : Icons.location_on,
                  color: isError ? Colors.red : Colors.green,
                  size: 24,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: isError ? Colors.red : Colors.green,
                  ),
                ),
              ),
            ],
          ),
          content: Text(
            message,
            style: const TextStyle(fontSize: 16),
          ),
          actions: [
            if (showSettingsButton && onSettingsPressed != null) ...[
              TextButton(
                onPressed: () {
                  Navigator.of(context).pop();
                  onSettingsPressed();
                },
                style: TextButton.styleFrom(
                  backgroundColor: Colors.blue.withOpacity(0.1),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                ),
                child: const Text(
                  "Open Settings",
                  style: TextStyle(
                    color: Colors.blue,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(width: 8),
            ],
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(
                "OK",
                style: TextStyle(
                  color: isError ? Colors.red : Colors.green,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _saveData() async {
    // First validate all fields
    if (_capturedImage == null) {
      _showSnackBar("Please capture the ODO Image!", Colors.red);
      return;
    }

    if (_manualOdoController.text.isEmpty) {
      _showSnackBar("Please enter the ODO value!", Colors.red);
      return;
    }

    // Get location first
    bool locationObtained = await _getLocation();
    if (!locationObtained) {
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      // Convert image to base64 and prepend the appropriate prefix
      String base64Image = await _convertImageToBase64(_capturedImage!);
      String imageUrl = 'data:image/jpeg;base64,$base64Image';

      String odoValue = _manualOdoController.text;

      // Fetch token and user_id from secure storage
      String? token = await _secureStorage.read(key: 'token');

      if (token == null ) {
        throw Exception("Token or User ID not found in secure storage.");
      }

      // Prepare data payload
      Map<String, dynamic> dutyData = {
        "lati": double.parse(_latitude!),
        "longi": double.parse(_longitude!),
        "file_url": imageUrl,
        "end_km": odoValue,
        "duty_mode": "private",
      };

      print("Duty DATA ***************############# $dutyData");

      // Send POST request
      final response = await http.post(
        Uri.parse("$baseUrl/duty-end"),
        headers: {
          'X-App-Version': '2.1.1',
          "Authorization": "Bearer $token",
          "Content-Type": "application/json",
        },
        body: jsonEncode(dutyData),
      );

      setState(() {
        _isLoading = false;
      });

      if (response.statusCode == 200) {
        final responseData = jsonDecode(response.body);
        print("duty end response $responseData");
        if (responseData["success"] == true) {
          _showSnackBar(responseData["message"], Colors.green);

          // Delete vehicle_mode data from secure storage
          await _secureStorage.delete(key: 'vehicle_mode');

          // Mark duty as ended in secure storage
          await _secureStorage.write(key: 'isDutyStarted', value: 'false');
          await LocationTrackingService.updateDutyStatus(false);
          Navigator.pushReplacementNamed(context, 'Dashboard');
        } else {
          _showSnackBar("Error: ${responseData["message"]}", Colors.red);
        }
      } else {
        throw Exception(
            "Failed to end duty. Status Code: ${response.statusCode}");
      }
    } catch (error) {
      setState(() {
        _isLoading = false;
      });
      _showSnackBar("Error: $error", Colors.red);
    }
  }

  void _showSnackBar(String message, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              color == Colors.green ? Icons.check_circle : Icons.error,
              color: Colors.white,
            ),
            const SizedBox(width: 8),
            // Wrap text in Expanded to prevent overflow and allow wrapping
            Expanded(
              child: Text(
                message,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                  color: Colors.white,
                ),
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        backgroundColor: color,
        duration: const Duration(seconds: 3),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
        margin: const EdgeInsets.all(16),
      ),
    );
  }

  // Confirmation dialog before saving data
  Future<void> _showConfirmationDialog() async {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          title: const Text(
            "End Duty Confirmation",
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          content: const Text(
            "Are you sure you want to end your duty?",
            style: TextStyle(fontSize: 16),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text(
                "Cancel",
                style: TextStyle(color: Colors.grey),
              ),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.of(context).pop();
                _saveData();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
              ),
              child: const Text("End Duty"),
            ),
          ],
        );
      },
    );
  }

  @override
  void dispose() {
    _manualOdoController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade50,
      appBar: AppBar(
        backgroundColor: const Color(0xFFDD2026),
        centerTitle: true,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pushReplacementNamed(context, 'Dashboard'),
        ),
        title: const Text(
          'End Duty',
          style: TextStyle(
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.3,
          ),
        ),
      ),
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 10, 10, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Image Capture Section
              Card(
                color: Colors.white,
                elevation: 2,
                shadowColor: Colors.black12,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                  side: BorderSide(color: Colors.grey.shade200, width: 1),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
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
                            "ODO Image",
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: Colors.black87,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      if (_capturedImage == null)
                        Column(
                          children: [
                            Container(
                              width: double.infinity,
                              height: 200,
                              decoration: BoxDecoration(
                                color: Colors.grey.shade100,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: Colors.grey.shade300,
                                ),
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.camera_alt_outlined,
                                    size: 48,
                                    color: Colors.grey.shade400,
                                  ),
                                  const SizedBox(height: 10),
                                  Text(
                                    "No image captured",
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w500,
                                      color: Colors.grey.shade500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 14),
                            SizedBox(
                              width: double.infinity,
                              child: ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.black87,
                                  foregroundColor: Colors.white,
                                  elevation: 0,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 12),
                                ),
                                onPressed: _captureODOImage,
                                child: const Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(Icons.camera_alt_outlined, size: 18),
                                    SizedBox(width: 8),
                                    Text(
                                      "Capture ODO Image",
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        )
                      else
                        Column(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(10),
                              child: Image.file(
                                _capturedImage!,
                                height: 250,
                                width: double.infinity,
                                fit: BoxFit.cover,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: Colors.green.shade50,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: Colors.green.shade200),
                              ),
                              child: Row(
                                children: [
                                  Icon(Icons.check_circle,
                                      color: Colors.green.shade600, size: 18),
                                  const SizedBox(width: 8),
                                  const Expanded(
                                    child: Text(
                                      "Image captured successfully",
                                      style: TextStyle(
                                        color: Colors.green,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                  TextButton(
                                    onPressed: _captureODOImage,
                                    style: TextButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 12, vertical: 4),
                                      minimumSize: Size.zero,
                                      tapTargetSize:
                                          MaterialTapTargetSize.shrinkWrap,
                                    ),
                                    child: const Text(
                                      "Retake",
                                      style: TextStyle(
                                        color: Color(0xFFDD2026),
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 8),

              // ODO Value Input
              Card(
                color: Colors.white,
                elevation: 2,
                shadowColor: Colors.black12,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                  side: BorderSide(color: Colors.grey.shade200, width: 1),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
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
                            "ODO Reading",
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: Colors.black87,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: _manualOdoController,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          labelText: "Enter final ODO Value",
                          labelStyle: TextStyle(
                            fontSize: 13,
                            color: Colors.grey.shade600,
                          ),
                          hintText: "e.g., 12500",
                          hintStyle: TextStyle(
                            fontSize: 13,
                            color: Colors.grey.shade400,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: BorderSide(color: Colors.grey.shade300),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: BorderSide(color: Colors.grey.shade300),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: const BorderSide(
                              color: Color(0xFFDD2026),
                              width: 1.5,
                            ),
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 14,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 16),

              // End Duty Button
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFDD2026),
                      foregroundColor: Colors.white,
                      elevation: 2,
                      shadowColor: Colors.black12,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    onPressed: (_isLoading || _isLocationLoading)
                        ? null
                        : _showConfirmationDialog,
                    child: (_isLoading || _isLocationLoading)
                        ? Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  valueColor:
                                      AlwaysStoppedAnimation(Colors.white),
                                  strokeWidth: 2,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Text(
                                _isLocationLoading
                                    ? "Getting Location..."
                                    : "Ending Duty...",
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          )
                        : const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.stop_rounded, size: 22),
                              SizedBox(width: 8),
                              Text(
                                "End Duty",
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                  ),
                ),
              ),

              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }
}
