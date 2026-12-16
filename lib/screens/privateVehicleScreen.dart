import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'dart:io';
import 'package:image_picker/image_picker.dart';
import 'package:geolocator/geolocator.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:http/http.dart' as http;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/services.dart';
import '../config/url.dart';
import '../services/location_tracking_service.dart';

class PrivateVehicleScreen extends StatefulWidget {
  const PrivateVehicleScreen({super.key});

  @override
  State<PrivateVehicleScreen> createState() => _PrivateVehicleScreenState();
}

class _PrivateVehicleScreenState extends State<PrivateVehicleScreen> {
  final TextEditingController _manualOdoController = TextEditingController();
  File? _capturedImage;
  String? _latitude;
  String? _longitude;
  final FlutterSecureStorage _secureStorage = const FlutterSecureStorage();
  String? _selectedVehicleType;
  final List<String> _vehicleTypes = ['Car', 'Bike'];
  bool _isLoading = false;
  bool _isLocationLoading = false;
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
      
      // We process the recovered image the same way as captured one
      try {
        String base64Image = await _convertImageToBase64(imageFile);
        String base64WithPrefix = "data:image/jpeg;base64,$base64Image";

        setState(() {
          _capturedImage = imageFile;
          print("Recovered Image in Base64 format with prefix: ${base64WithPrefix.length} characters");
        });
      } catch (e) {
        print("Error processing recovered image: $e");
      }
    } else {
      print("Error recovering image: ${response.exception}");
    }
  }

  // Compress image to be under 200KB
  Future<File> _compressImage(File imageFile) async {
    // Read the image
    Uint8List imageBytes = await imageFile.readAsBytes();

    // Decode the image
    ui.Codec codec = await ui.instantiateImageCodec(imageBytes);
    ui.FrameInfo frameInfo = await codec.getNextFrame();
    ui.Image image = frameInfo.image;

    // Start with high quality and reduce if needed
    int quality = 85;
    Uint8List? compressedBytes;

    do {
      // Convert to bytes with current quality
      ByteData? byteData = await image.toByteData(
        format: ui.ImageByteFormat.png,
      );

      if (byteData != null) {
        compressedBytes = byteData.buffer.asUint8List();

        // If still too large, reduce dimensions
        if (compressedBytes.length > 200 * 1024) {
          // Calculate new dimensions (reduce by 10% each time)
          int newWidth = (image.width * 0.9).round();
          int newHeight = (image.height * 0.9).round();

          // Resize the image
          ui.PictureRecorder recorder = ui.PictureRecorder();
          Canvas canvas = Canvas(recorder);

          // Draw the resized image
          Rect srcRect = Rect.fromLTWH(
              0, 0, image.width.toDouble(), image.height.toDouble());
          Rect dstRect =
              Rect.fromLTWH(0, 0, newWidth.toDouble(), newHeight.toDouble());
          canvas.drawImageRect(image, srcRect, dstRect, Paint());

          // Convert to image
          ui.Picture picture = recorder.endRecording();
          ui.Image resizedImage = await picture.toImage(newWidth, newHeight);

          image.dispose(); // Dispose old image
          image = resizedImage;
        }
      }

      quality -= 10;
    } while (compressedBytes != null &&
        compressedBytes.length > 200 * 1024 &&
        quality > 10);

    // Create a new file with compressed image
    String dir = imageFile.parent.path;
    String newPath =
        '$dir/compressed_${DateTime.now().millisecondsSinceEpoch}.jpg';
    File compressedFile = File(newPath);

    if (compressedBytes != null) {
      await compressedFile.writeAsBytes(compressedBytes);
    }

    // Dispose the image
    image.dispose();

    return compressedFile;
  }

  // Alternative simpler compression method using image quality reduction
  Future<File> _simpleCompressImage(File imageFile) async {
    Uint8List imageBytes = await imageFile.readAsBytes();

    // If already under 200KB, return original
    if (imageBytes.length <= 200 * 1024) {
      return imageFile;
    }

    // Decode and re-encode with lower quality
    ui.Codec codec = await ui.instantiateImageCodec(
      imageBytes,
      targetWidth: 800, // Reduce width to 800px max
      targetHeight: 600, // Reduce height to 600px max
    );
    ui.FrameInfo frameInfo = await codec.getNextFrame();
    ui.Image image = frameInfo.image;

    // Convert to JPEG format with compression
    ByteData? byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();

    if (byteData != null) {
      Uint8List compressedBytes = byteData.buffer.asUint8List();

      // Create compressed file
      String dir = imageFile.parent.path;
      String newPath =
          '$dir/compressed_${DateTime.now().millisecondsSinceEpoch}.jpg';
      File compressedFile = File(newPath);
      await compressedFile.writeAsBytes(compressedBytes);

      // Check if still too large
      if (compressedBytes.length > 200 * 1024) {
        // Further reduce by taking only a portion of bytes (not recommended but as fallback)
        int targetSize = 200 * 1024;
        Uint8List furtherCompressed = compressedBytes.sublist(0, targetSize);
        await compressedFile.writeAsBytes(furtherCompressed);
      }

      return compressedFile;
    }

    return imageFile; // Return original if compression fails
  }

  // Convert the image to Base64 format with compression
  Future<String> _convertImageToBase64(File image) async {
    try {
      // First compress the image
      File compressedImage = await _simpleCompressImage(image);

      // Read compressed image bytes
      List<int> imageBytes = await compressedImage.readAsBytes();

      // Check final size
      double sizeInKB = imageBytes.length / 1024;
      print("Final compressed image size: ${sizeInKB.toStringAsFixed(2)} KB");

      // If compressed file is different from original, clean up
      if (compressedImage.path != image.path) {
        // You might want to delete the temporary compressed file later
        // compressedImage.delete();
      }

      return base64Encode(imageBytes);
    } catch (e) {
      print("Error compressing image: $e");
      // Fallback to original image
      List<int> imageBytes = await image.readAsBytes();
      return base64Encode(imageBytes);
    }
  }

  // Capture the ODO image from the camera
  Future<void> _captureODOImage() async {
    try {
      final pickedFile = await _picker.pickImage(
        source: ImageSource.camera,
        maxWidth: 1024, // Reduce initial capture size
        maxHeight: 768,
        imageQuality: 80, // Reduce initial quality
      );

    if (pickedFile != null) {
      File imageFile = File(pickedFile.path);

      // Show loading while processing
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (BuildContext context) {
          return const AlertDialog(
            content: Row(
              children: [
                CircularProgressIndicator(),
                SizedBox(width: 16),
                Text("Processing image..."),
              ],
            ),
          );
        },
      );

      try {
        String base64Image = await _convertImageToBase64(imageFile);
        String base64WithPrefix = "data:image/jpeg;base64,$base64Image";

        Navigator.of(context).pop(); // Close loading dialog

        setState(() {
          _capturedImage = imageFile;
          print(
              "Captured Image in Base64 format with prefix: ${base64WithPrefix.length} characters");
        });
      } catch (e) {
        Navigator.of(context).pop(); // Close loading dialog
        print("Error processing image: $e");
        _showSnackBar("Error processing image. Please try again.", Colors.red);
      }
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

  // Enhanced location permission check and request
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
        message: "Please grant location permission to start your duty.",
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

  // Get the current location (latitude and longitude)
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

  // Enhanced location dialog with settings button option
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

  // Save the data
  Future<void> _saveData() async {
    // First validate all fields
    if (_selectedVehicleType == null) {
      _showSnackBar("Please select a vehicle type!", Colors.red);
      return;
    }

    if (_capturedImage == null) {
      _showSnackBar("Please capture the ODO image!", Colors.red);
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

      double? odoValue = double.tryParse(_manualOdoController.text);
      String vehicleType = _selectedVehicleType!;

      // Fetch token and user_id from secure storage
      String? token = await _secureStorage.read(key: 'token');
      // String? userId = await _secureStorage.read(key: 'user_id');

      if (token == null ) {
        throw Exception("Token or User ID not found in secure storage.");
      }

      // Prepare data payload
      Map<String, dynamic> dutyData = {
        // "user_id": userId,
        "duty_mode": "private",
        "lati": _latitude,
        "longi": _longitude,
        "exp_via": vehicleType,
        "file_url": imageUrl,
        "start_km": odoValue,
      };

      print("Duty DATA ############# $dutyData");

      // Send POST request
      final response = await http.post(
        Uri.parse("$baseUrl/duty-starts"),
        headers: {
          "Authorization": "Bearer $token",
          "Content-Type": "application/json",
          'X-App-Version': '2.1.1',
        },
        body: jsonEncode(dutyData),
      );

      setState(() {
        _isLoading = false;
      });

      if (response.statusCode == 200) {
        final responseData = jsonDecode(response.body);
        print("duty start response $responseData");
        if (responseData["success"] == true) {
          _showSnackBar(responseData["message"], Colors.green);
          await _secureStorage.write(key: 'isDutyStarted', value: 'true');
          await _secureStorage.write(key: 'vehicle_mode', value: 'private');
          await LocationTrackingService.updateDutyStatus(true);
          Navigator.pushReplacementNamed(context, 'Dashboard');
        } else {
          _showSnackBar("Error: ${responseData["message"]}", Colors.red);
        }
      } else {
        throw Exception(
            "Failed to start duty. Status Code: ${response.statusCode}");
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
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Duty Start',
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
              // Vehicle Type Dropdown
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
                            "Vehicle Type",
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: Colors.black87,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      DropdownButtonFormField<String>(
                        decoration: InputDecoration(
                          labelText: "Select Vehicle Type",
                          labelStyle: TextStyle(
                            fontSize: 13,
                            color: Colors.grey.shade600,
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
                        value: _selectedVehicleType,
                        items: _vehicleTypes.map((type) {
                          return DropdownMenuItem(
                            value: type,
                            child: Text(type),
                          );
                        }).toList(),
                        onChanged: (value) {
                          setState(() {
                            _selectedVehicleType = value;
                          });
                        },
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 8),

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
                          labelText: "Enter ODO Value",
                          labelStyle: TextStyle(
                            fontSize: 13,
                            color: Colors.grey.shade600,
                          ),
                          hintText: "e.g., 12345",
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

              // Start Duty Button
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
                    onPressed:
                        (_isLoading || _isLocationLoading) ? null : _saveData,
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
                                    : "Starting Duty...",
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
                              Icon(Icons.play_arrow_rounded, size: 22),
                              SizedBox(width: 8),
                              Text(
                                "Start Duty",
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
