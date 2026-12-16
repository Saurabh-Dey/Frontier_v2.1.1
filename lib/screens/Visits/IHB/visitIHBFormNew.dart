import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:dropdown_button2/dropdown_button2.dart';
import 'package:test/screens/Visits/IHB/ihb_details_tab_view.dart';
import 'package:test/widgets/custom_drawer.dart';
import 'dart:convert';
import 'dart:io';
import 'dart:async';
import '../../../config/url.dart';
import 'package:record/record.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:http_parser/http_parser.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:test/helper/voice_analysis_helper.dart';
import 'package:test/screens/Help/ai_chat_modal.dart';

class _C {
  static const brand = Color(0xFFDD2026);
  static const bg = Color(0xFFF6F7FB);
  static const textPrimary = Color(0xFF1C1F2E);
  static const textSecondary = Color(0xFF8A8FA8);
  static const surface = Color(0xFFFFFFFF);
}

class VisitIHBFormNew extends StatefulWidget {
  const VisitIHBFormNew({super.key});

  @override
  _VisitIHBFormNewState createState() => _VisitIHBFormNewState();
}

class _VisitIHBFormNewState extends State<VisitIHBFormNew> {
  final FlutterSecureStorage storage = const FlutterSecureStorage();
  final String visitActivityKey = "ihb_visit_activity";
  final String capturedImageKey = "capturedImage";
  final TextEditingController _notesController = TextEditingController();
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final ImagePicker _picker = ImagePicker();

  bool isLoading = true;
  bool isEndingVisit = false;
  String? errorMessage;
  Map<String, dynamic>? visitData;
  bool isGpUpdated = false;
  bool isPinUpdated = false;
  String? selectedGps;
  List<String> visitActivities = [];
  bool _remarksError = false;
  final String _remarksErrorMessage =
      '** Remarks are required to end the visit';
  bool _isExpanded = false;
  bool isUpdating = false;
  bool _convertToggleValue = false;
  bool _closeToggleValue = false;
  bool _isConverted = false; // New flag to track if conversion is complete
  bool _secondConvertToggleValue = false; // New toggle for second conversion
  bool _isDialogLoading = false;

  // Image capture related variables
  bool isCapturedImage = false;
  File? capturedImageFile;
  bool isCapturingImage = false;
  bool isUploadingImage = false;

  // Visit end image capture related variables
  File? _capturedImageFile;
  String? _capturedImageBase64;
  bool _isImageCaptured = false;
  bool _isImageLoading = false;

  List<Map<String, dynamic>> gpsData = [];
  bool isUpdatingGp = false;
  bool isLoadingGps = false;
  String? selectedGpsForUpdate;

  // New variables for lead status
  List<String> leadStatusOptions = [];
  String? selectedLeadStatus;
  bool _leadStatusError = false;
  final String _leadStatusErrorMessage = '** Please select a lead status';

  // New variables for the conversion dialog
  String? _selectedOption;
  final TextEditingController _numberController = TextEditingController();
  final TextEditingController _customerSearchController =
      TextEditingController();
  DateTime? _selectedDate;
  final TextEditingController _dropdownSearchController =
      TextEditingController();

  // Pincode related variables
  final TextEditingController _pincodeController = TextEditingController();
  bool _isPincodeValid = true;
  final String _pincodeErrorMessage = 'Please enter a valid 6-digit pincode';

  // Dummy data for dropdown
  // Customer data from API
  List<Map<String, dynamic>> _customerOptions = [];
  bool _isLoadingCustomers = false;

  // Zone data from API
  List<Map<String, dynamic>> _zoneOptions = [];
  bool _isLoadingZones = false;
  String? _selectedZone;
  String? gpName;
  
  int? currentVisitId;
  String? currentCustId;

  String? _audioAnalysisJson;
  StateSetter? _dialogSetState;
  late VoiceAnalysisHelper _voiceHelper;

  @override
  void initState() {
    super.initState();
    _voiceHelper = VoiceAnalysisHelper(
      notesController: _notesController,
      onStateChanged: () {
        if (mounted) setState(() {});
      },
      onDialogStateChanged: () => _dialogSetState?.call(() {}),
      onRemarksErrorCleared: () {
        if (mounted) setState(() => _remarksError = false);
      },
      onAnalysisReady: (json) {
        if (mounted) setState(() => _audioAnalysisJson = json);
      },
      context: context,
    );
    _retrieveLostData();
    fetchVisitData();
    _loadVisitActivities();
    _checkImageCaptureStatus();
  }

  Future<void> _retrieveLostData() async {
    final LostDataResponse response = await _picker.retrieveLostData();
    if (response.isEmpty) {
      return;
    }
    if (response.file != null) {
      setState(() {
        capturedImageFile = File(response.file!.path);
        isCapturedImage = false; // Reset until successfully uploaded
      });
      print("Recovered captured image from lost data.");
    } else {
      print("Error recovering image: ${response.exception}");
    }
  }

  @override
  void dispose() {
    _notesController.dispose();
    _numberController.dispose();
    _customerSearchController.dispose();
    _dropdownSearchController.dispose();
    _pincodeController.dispose();
    _voiceHelper.dispose();
    super.dispose();
  }

  String _parseApiMessage(dynamic message, String defaultMsg) {
    if (message == null) return defaultMsg;
    if (message is String) {
      return message.trim().isNotEmpty ? message : defaultMsg;
    }
    if (message is Map) {
      final List<String> errorLines = [];
      message.forEach((key, value) {
        if (value is List) {
          errorLines.add(value.join(", "));
        } else if (value is Map) {
          errorLines.add(_parseApiMessage(value, ""));
        } else {
          errorLines.add(value.toString());
        }
      });
      final joined = errorLines.where((s) => s.trim().isNotEmpty).join("\n");
      return joined.isNotEmpty ? joined : defaultMsg;
    }
    if (message is List) {
      return message.join(", ");
    }
    return message.toString();
  }

  Future<void> _placeOrder({
    dynamic zoneId,
    String? zoneName,
    required dynamic customerId,
    required String customerName,
    required dynamic quantity,
    required DateTime? date,
    bool convertedStatus = true,
    bool isReorder = false,
  }) async {
    try {
      String? token = await storage.read(key: "token");
      String? userId = await storage.read(key: "user_id");
      String? custId = currentCustId; // This is ihb_id

      if (token == null || custId == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Authentication data missing."),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }

      final String formattedDate = date != null
          ? "${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}"
          : DateTime.now().toIso8601String().split('T').first;

      final Map<String, dynamic> requestPayload = {
        if (userId != null) 'user_id': int.tryParse(userId) ?? userId,
        if (zoneId != null) 'zoneId': int.tryParse(zoneId.toString()) ?? zoneId,
        if (zoneName != null && zoneName.isNotEmpty) 'zoneName': zoneName,
        'ihb_id': int.tryParse(custId.toString()) ?? custId,
        'cust_id': int.tryParse(customerId.toString()) ?? customerId,
        'customer_id': int.tryParse(customerId.toString()) ?? customerId,
        if (customerName.isNotEmpty) 'customerName': customerName,
        'order_quantity': int.tryParse(quantity.toString()) ??
            double.tryParse(quantity.toString()) ??
            quantity,
        'date': formattedDate,
        'convertedStatus': convertedStatus,
      };

      print("IHB Order Request Payload: ${jsonEncode(requestPayload)}");

      final url = Uri.parse("$baseUrl/ihb-order");
      final response = await http.post(
        url,
        headers: {
          'X-App-Version': '2.1.1',
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode(requestPayload),
      );

      print("IHB Order status code: ${response.statusCode}");
      print("IHB Order response body: ${response.body}");

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        print("Order placement response: 1 $data");

        bool isSuccess = data['success'] == true &&
            (data['data'] == null ||
                data['data'] is! Map ||
                data['data']['status'] == true ||
                data['status'] == true);

        dynamic rawMsg = data['message'];
        if (rawMsg == null && data['data'] is Map) {
          rawMsg = data['data']['message'];
        }

        String displayMsg = _parseApiMessage(
          rawMsg,
          isSuccess ? "Order placed successfully!" : "Failed to place order.",
        );

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(displayMsg),
            backgroundColor: isSuccess ? Colors.green : Colors.red,
          ),
        );
      } else {
        String serverErrorMsg = "Failed to place order. Please try again.";
        try {
          final errorData = jsonDecode(response.body);
          serverErrorMsg = _parseApiMessage(
            errorData['message'],
            "Failed to place order. Please try again.",
          );
        } catch (_) {}
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(serverErrorMsg),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("An error occurred while placing order: $e"),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _fetchZoneList() async {
    setState(() {
      _isLoadingZones = true;
    });

    try {
      String? token = await storage.read(key: "token");
      String? custId = currentCustId;

      if (token == null || custId == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Authentication data missing."),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }

      final url =
          Uri.parse("$baseUrl/fetch-customer-blocks");
      final response = await http.post(
        url,
        headers: {
          'X-App-Version': '2.1.1',
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'customerId': custId,
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        print("Zone list response: $data");

        if (data['success'] == true && data['data']['status'] == true) {
          setState(() {
            _zoneOptions =
                List<Map<String, dynamic>>.from(data['data']['zones']);
          });
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(data['message'] ?? "Failed to fetch zones."),
              backgroundColor: Colors.red,
            ),
          );
        }
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Failed to fetch zones. Please try again."),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("An error occurred: $e"),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      setState(() {
        _isLoadingZones = false;
      });
    }
  }

  Future<void> _showPincodeUpdateConfirmationDialog() async {
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Confirmation'),
          content: const Text('Are you sure you want to update the Pincode?'),
          actions: <Widget>[
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
              },
              child: const Text(
                'Cancel',
                style: TextStyle(color: Colors.red),
              ),
            ),
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
                _updatePincodeOnly();
              },
              child: const Text(
                'Confirm',
                style: TextStyle(color: Colors.green),
              ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _updatePincodeOnly() async {
    if (_pincodeController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Please enter pincode."),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    if (!_isPincodeValid) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Please enter a valid 6-digit pincode."),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() {
      isUpdatingGp = true;
    });

    try {
      Position position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );

      String? custId = currentCustId;
      String? token = await storage.read(key: "token");
      String? userId = await storage.read(key: "user_id");
      String? visitId = currentVisitId?.toString();

      if (custId == null ||
          token == null ||
          userId == null ||
          visitId == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Authentication data missing."),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }
      String? customerGps = visitData?['customer_gps']?.toString();

      // Prepare form data
      Map<String, dynamic> formData = {
        'cust_id': custId,
        // 'user_id': userId,
        // 'lati': position.latitude,
        // 'longi': position.longitude,
        // 'visit_id': int.tryParse(visitId),
        'customer_pin_code': _pincodeController.text,
        'customer_gps': customerGps,
      };

      // Print form data
      print('Pincode Update Form Data: $formData');

      final url = Uri.parse("$baseUrl/update-visit-data");
      final response = await http.post(
        url,
        headers: {
          'X-App-Version': '2.1.1',
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode(formData),
      );
      print(jsonEncode(formData));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        print("Pincode update response: $data");

        // Modified condition: Check both success and data.status
        if (data['success'] == true && data['data']['status'] == true) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(data['message'] ?? "Pincode updated successfully!"),
              backgroundColor: Colors.green,
            ),
          );

          setState(() {
            isPinUpdated = true;
          });

          // Refresh visit data to update isPinUpdated flag
          await fetchVisitData();

          if (mounted && !isPinUpdated) {
            setState(() {
              isPinUpdated = true;
            });
          }
        } else {
          // Show error message from API or default message
          String errorMessage = data['message'] ?? "Failed to update pincode.";
          if (data['data'] != null && data['data']['message'] != null) {
            errorMessage = data['data']['message'];
          }

          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(errorMessage),
              backgroundColor: Colors.red,
            ),
          );
        }
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Failed to update pincode. Please try again."),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("An error occurred: $e"),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      setState(() {
        isUpdatingGp = false;
      });
    }
  }

  Future<void> _fetchCustomerList({String? search, StateSetter? setDialogState}) async {
    void updateState(VoidCallback fn) {
      if (setDialogState != null) {
        setDialogState(fn);
      } else {
        setState(fn);
      }
    }

    updateState(() {
      _isLoadingCustomers = true;
      _selectedOption = null;
      _customerOptions.clear();
    });

    try {
      String? token = await storage.read(key: "token");
      String? custId = currentCustId;

      if (token == null || custId == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Authentication data missing."),
            backgroundColor: Colors.red,
          ),
        );
        updateState(() {
          _isLoadingCustomers = false;
        });
        return;
      }

      // Prepare request body with search key
      Map<String, dynamic> requestBody = {
        'customerId': custId,
        'search': search?.trim() ?? '',
      };

      final url = Uri.parse("$baseUrl/fetch-customer-list");
      final response = await http.post(
        url,
        headers: {
          'X-App-Version': '2.1.1',
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode(requestBody),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        print("Customer list response: $data");

        if (data['success'] == true && data['data']['status'] == true) {
          final customers =
              List<Map<String, dynamic>>.from(data['data']['customers'] ?? []);
          updateState(() {
            _customerOptions = customers;
            _isLoadingCustomers = false;
          });
          print("Loaded ${_customerOptions.length} customers");
        } else {
          updateState(() {
            _customerOptions = [];
            _isLoadingCustomers = false;
          });
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(data['message'] ?? "No customers found."),
              backgroundColor: Colors.red,
            ),
          );
        }
      } else {
        updateState(() {
          _customerOptions = [];
          _isLoadingCustomers = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Failed to fetch customers. Please try again."),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      updateState(() {
        _customerOptions = [];
        _isLoadingCustomers = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("An error occurred: $e"),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      updateState(() {
        _isLoadingCustomers = false;
      });
    }
  }

  Future<void> _checkImageCaptureStatus() async {
    try {
      String? capturedStatus = await storage.read(key: capturedImageKey);

      setState(() {
        isCapturedImage = capturedStatus == "true";
      });
    } catch (e) {
      print("Error checking image capture status: $e");
      setState(() {
        isCapturedImage = false;
      });
    }
  }

  Future<void> _fetchGpsData() async {
    setState(() {
      isLoadingGps = true;
    });

    try {
      String? token = await storage.read(key: "token");

      // Get customer_block from visitData instead of storage
      String? customerBlock = visitData?['customer_block']?.toString();

      if (token == null || customerBlock == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Authentication data missing."),
            backgroundColor: Colors.red,
          ),
        );
        setState(() {
          isLoadingGps = false;
        });
        return;
      }

      final url = Uri.parse("$baseUrl/fetch-gps");
      final response = await http.post(
        url,
        headers: {
          'X-App-Version': '2.1.1',
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({'customer_block': int.parse(customerBlock)}),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        print("GPS data responsedd: $data");

        if (data['success'] == true && data['data']['status'] == true) {
          setState(() {
            gpsData = List<Map<String, dynamic>>.from(data['data']['data']);
          });
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(data['message'] ?? "Failed to fetch GPS data."),
              backgroundColor: Colors.red,
            ),
          );
        }
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Failed to fetch GPS data. Please try again."),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("An error occurred while fetching GPS: $e"),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      setState(() {
        isLoadingGps = false;
      });
    }
  }

  Future<void> _updateGpLocation() async {
    // Validate pincode (Mandatory)
    if (_pincodeController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Please enter pincode."),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    if (!_isPincodeValid) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Please enter a valid 6-digit pincode."),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() {
      isUpdatingGp = true;
    });

    try {
      Position position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );

      String? custId = currentCustId;
      String? token = await storage.read(key: "token");
      String? userId = await storage.read(key: "user_id");
      String? visitId = currentVisitId?.toString();

      if (custId == null ||
          token == null ||
          userId == null ||
          visitId == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Authentication data missing."),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }

      final url = Uri.parse("$baseUrl/update-visit-data");
      final response = await http.post(
        url,
        headers: {
          'X-App-Version': '2.1.1',
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'cust_id': custId,
          'user_id': userId,
          'lati': position.latitude,
          'longi': position.longitude,
          'customer_gps': selectedGpsForUpdate,
          'visit_id': int.tryParse(visitId),
          'customer_pin_code':
              _pincodeController.text, // Added pincode to API call
        }),
      );

      print(jsonEncode({
        'cust_id': custId,
        'user_id': userId,
        'lati': position.latitude,
        'longi': position.longitude,
        'customer_gps': selectedGpsForUpdate,
        'visit_id': int.tryParse(visitId),
        'customer_pin_code': _pincodeController.text,
      }));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        print("GP update response: $data");

        if (data['success'] == true) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(data['message'] ?? "Updated successfully!"),
              backgroundColor: Colors.green,
            ),
          );

          setState(() {
            isPinUpdated = true;
            if (selectedGpsForUpdate != null) {
              isGpUpdated = true;
            }
          });

          // Refresh visit data
          await fetchVisitData();

          if (mounted && !isPinUpdated) {
            setState(() {
              isPinUpdated = true;
            });
          }
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(data['message'] ?? "Failed to update GP."),
              backgroundColor: Colors.red,
            ),
          );
        }
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Failed to update GP. Please try again."),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("An error occurred: $e"),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      setState(() {
        isUpdatingGp = false;
      });
    }
  }

  Future<void> _showGpUpdateConfirmationDialog() async {
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Confirmation'),
          content: Text(selectedGpsForUpdate != null
              ? 'Are you sure you want to update the GP/MC Location and Pincode?'
              : 'Are you sure you want to update the Pincode?'),
          actions: <Widget>[
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
              },
              child: const Text(
                'Cancel',
                style: TextStyle(color: Colors.red),
              ),
            ),
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
                _updateGpLocation();
              },
              child: const Text(
                'Confirm',
                style: TextStyle(color: Colors.green),
              ),
            ),
          ],
        );
      },
    );
  }

  // Method to validate pincode
  void _validatePincode(String value) {
    setState(() {
      _isPincodeValid =
          value.length == 6 && RegExp(r'^[0-9]+$').hasMatch(value);
    });
  }

  Widget _buildGpUpdateWidget() {
    // Scenario 1: Both GP and Pin not updated - Show dropdown and pincode
    if (!isGpUpdated && !isPinUpdated) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: _C.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.grey.withOpacity(0.15)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.02),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.orange.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.location_on_rounded,
                    size: 28,
                    color: Colors.orange[700],
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        "Update GP/MC Location & Pincode",
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: _C.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        "Required before proceeding",
                        style: TextStyle(
                          fontSize: 13,
                          color: _C.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),

            // GP Dropdown
            if (isLoadingGps)
              Container(
                height: 50,
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.grey.shade300),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Center(
                  child: SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: _C.brand),
                  ),
                ),
              )
            else
              DropdownButtonFormField<String>(
                decoration: _inputDecoration(
                        'Select GP/MC Location (Optional)', Icons.location_on)
                    .copyWith(
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                  suffixIcon: selectedGpsForUpdate != null
                      ? IconButton(
                          icon: const Icon(Icons.clear, size: 18),
                          onPressed: () {
                            setState(() {
                              selectedGpsForUpdate = null;
                            });
                          },
                        )
                      : null,
                ),
                value: selectedGpsForUpdate,
                icon: const Icon(Icons.arrow_drop_down),
                isExpanded: true,
                onChanged: (String? newValue) {
                  setState(() {
                    selectedGpsForUpdate = newValue;
                  });
                },
                items: gpsData.map((gps) {
                  return DropdownMenuItem<String>(
                    value: gps['gp_id'].toString(),
                    child: Text(gps['gp_name'],
                        style: const TextStyle(fontSize: 14)),
                  );
                }).toList(),
              ),

            const SizedBox(height: 16),

            // Pincode Input Field (Mandatory)
            TextFormField(
              controller: _pincodeController,
              keyboardType: TextInputType.number,
              maxLength: 6,
              decoration:
                  _inputDecoration('PINCODE *', Icons.pin_drop).copyWith(
                hintText: 'Enter 6-digit pincode',
                counterText: '',
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(
                    color: _isPincodeValid ? _C.brand : Colors.red,
                    width: 1.5,
                  ),
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(
                    color: _isPincodeValid ? Colors.grey.shade300 : Colors.red,
                  ),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(
                    color: _isPincodeValid ? Colors.grey.shade300 : Colors.red,
                  ),
                ),
              ),
              onChanged: _validatePincode,
            ),
            if (!_isPincodeValid && _pincodeController.text.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  _pincodeErrorMessage,
                  style: const TextStyle(
                    color: Colors.red,
                    fontSize: 12,
                  ),
                ),
              ),

            const SizedBox(height: 28),

            // Update Button
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: isUpdatingGp ||
                        !_isPincodeValid ||
                        _pincodeController.text.isEmpty
                    ? null
                    : _showGpUpdateConfirmationDialog,
                icon: isUpdatingGp
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.edit_location_alt, color: Colors.white),
                label: Text(
                  isUpdatingGp ? "Updating..." : "Update Location & Pincode",
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                    fontSize: 15,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _C.brand,
                  disabledBackgroundColor: Colors.grey.shade400,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    // Scenario 2: GP updated but Pin not updated - Show GP name and allow pincode entry
    else if (isGpUpdated && !isPinUpdated) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: _C.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.grey.withOpacity(0.15)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.02),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.green.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.pin_drop_rounded,
                    size: 28,
                    color: Colors.green[700],
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        "Update Pincode",
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: _C.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        "Enter the pincode for this location",
                        style: TextStyle(
                          fontSize: 13,
                          color: _C.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),

            // Display GP Name
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.green.withOpacity(0.05),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.green.withOpacity(0.2)),
              ),
              child: Row(
                children: [
                  Icon(Icons.check_circle_rounded,
                      color: Colors.green[700], size: 22),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'GP/MC Location',
                          style: TextStyle(
                            fontSize: 11,
                            color: _C.textSecondary,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.5,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          gpName ?? 'N/A',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: _C.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            // Pincode Input Field
            TextFormField(
              controller: _pincodeController,
              keyboardType: TextInputType.number,
              maxLength: 6,
              decoration: _inputDecoration('Pincode', Icons.pin_drop).copyWith(
                hintText: 'Enter 6-digit pincode',
                counterText: '',
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(
                    color: _isPincodeValid ? _C.brand : Colors.red,
                    width: 1.5,
                  ),
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(
                    color: _isPincodeValid ? Colors.grey.shade300 : Colors.red,
                  ),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(
                    color: _isPincodeValid ? Colors.grey.shade300 : Colors.red,
                  ),
                ),
              ),
              onChanged: _validatePincode,
            ),
            if (!_isPincodeValid && _pincodeController.text.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  _pincodeErrorMessage,
                  style: const TextStyle(
                    color: Colors.red,
                    fontSize: 12,
                  ),
                ),
              ),

            const SizedBox(height: 28),

            // Update Pincode Button
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: isUpdatingGp ||
                        !_isPincodeValid ||
                        _pincodeController.text.isEmpty
                    ? null
                    : _showPincodeUpdateConfirmationDialog,
                icon: isUpdatingGp
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.pin_drop, color: Colors.white),
                label: Text(
                  isUpdatingGp ? "Updating..." : "Update Pincode",
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                    fontSize: 15,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _C.brand,
                  disabledBackgroundColor: Colors.grey.shade400,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    // Scenario 3: Both updated - This should never be shown as image capture will take over
    else {
      return const SizedBox.shrink();
    }
  }

  Widget _buildImageCaptureWidget() {
    return Container(
      width: double.infinity,
      height: 550,
      decoration: BoxDecoration(
        color: _C.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.withOpacity(0.15)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (capturedImageFile != null) ...[
            // Show captured image but not yet uploaded
            Container(
              width: 280,
              height: 280,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border:
                    Border.all(color: Colors.grey.withOpacity(0.2), width: 2),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.05),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Image.file(
                  capturedImageFile!,
                  fit: BoxFit.cover,
                ),
              ),
            ),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.blue.withOpacity(0.08),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                "Image captured! Please upload to proceed",
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: Colors.blue[700],
                ),
              ),
            ),
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                ElevatedButton.icon(
                  onPressed: isCapturingImage ? null : _retakeImage,
                  icon: const Icon(Icons.camera_alt_rounded,
                      color: Colors.white, size: 20),
                  label: const Text("Retake",
                      style: TextStyle(
                          color: Colors.white, fontWeight: FontWeight.w600)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.orange.shade700,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 24, vertical: 14),
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                ElevatedButton.icon(
                  onPressed: isUploadingImage ? null : _uploadImage,
                  icon: isUploadingImage
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.cloud_upload_rounded,
                          color: Colors.white, size: 20),
                  label: Text(
                    isUploadingImage ? "Uploading..." : "Upload Image",
                    style: const TextStyle(
                        color: Colors.white, fontWeight: FontWeight.w600),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _C.brand,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 24, vertical: 14),
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ],
            ),
          ] else ...[
            // Show capture button
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: _C.bg,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.camera_alt_rounded,
                size: 56,
                color: _C.textSecondary,
              ),
            ),
            const SizedBox(height: 24),
            Text(
              "Image Required",
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: _C.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 40),
              child: Text(
                "Take a selfie with the Individual House Builder (IHB)",
                style: TextStyle(
                  fontSize: 14,
                  color: _C.textSecondary,
                  height: 1.4,
                ),
                textAlign: TextAlign.center,
              ),
            ),
            const SizedBox(height: 32),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 40),
              child: SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: isCapturingImage ? null : _captureImage,
                  icon: isCapturingImage
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.camera_alt_rounded,
                          color: Colors.white, size: 20),
                  label: Text(
                    isCapturingImage ? "Capturing..." : "Capture Image",
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                      fontSize: 15,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _C.brand,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _captureImage() async {
    setState(() {
      isCapturingImage = true;
    });

    try {
      final XFile? image = await _picker.pickImage(
        source: ImageSource.camera,
        imageQuality: 80,
        maxWidth: 1024,
        maxHeight: 1024,
      );

      if (image != null) {
        // Store the captured image
        setState(() {
          capturedImageFile = File(image.path);
        });

        setState(() {
          isCapturedImage = false; // Reset until successfully uploaded
        });

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Image captured successfully!"),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("Failed to capture image: $e"),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      setState(() {
        isCapturingImage = false;
      });
    }
  }

  Future<void> _retakeImage() async {
    await _captureImage();
  }

  Future<void> _uploadImage() async {
    if (capturedImageFile == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Please capture an image first!"),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() {
      isUploadingImage = true;
    });

    try {
      String? token = await storage.read(key: "token");
      String? userId = await storage.read(key: "user_id");
      String? custId = currentCustId;
      String? visitId = currentVisitId?.toString();

      if (token == null ||
          userId == null ||
          custId == null ||
          visitId == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Authentication data missing."),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }

      // Convert image to base64 with prefix
      List<int> imageBytes = await capturedImageFile!.readAsBytes();
      String base64Image = base64Encode(imageBytes);
      String imageData = "data:image/png;base64,$base64Image";

      final url = Uri.parse("$baseUrl/visit-image");
      final response = await http.post(
        url,
        headers: {
          'X-App-Version': '2.1.1',
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'user_id': userId,
          'customer_id': custId,
          'visit_id': visitId,
          'ihb_image': imageData, // Send as base64 string with prefix
        }),
      );

      final data = jsonDecode(response.body);

      if (response.statusCode == 200) {
        print("response capture image $data");
        if (data['success'] == true && data['data']['status'] == true) {
          // Store only the capturedImageKey as true when upload is successful
          await storage.write(key: capturedImageKey, value: "true");

          setState(() {
            isCapturedImage = true;
          });

          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(data['message'] ?? "Image uploaded successfully!"),
              backgroundColor: Colors.green,
            ),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(data['message'] ?? "Failed to upload image."),
              backgroundColor: Colors.red,
            ),
          );
        }
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Failed to upload image. Please try again."),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("An error occurred: $e"),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      setState(() {
        isUploadingImage = false;
      });
    }
  }

  Future<void> _loadVisitActivities() async {
    try {
      String? activitiesJson = await storage.read(key: visitActivityKey);
      if (activitiesJson != null) {
        setState(() {
          visitActivities = List<String>.from(jsonDecode(activitiesJson));
        });
      } else {
        await storage.write(key: visitActivityKey, value: jsonEncode([]));
        setState(() {
          visitActivities = [];
        });
      }
    } catch (e) {
      await storage.write(key: visitActivityKey, value: jsonEncode([]));
      setState(() {
        visitActivities = [];
      });
    }
  }

  Future<void> fetchVisitData() async {
    try {
      String? token = await storage.read(key: "token");

      if (token == null) {
        setState(() {
          errorMessage = "Authentication data missing.";
          isLoading = false;
        });
        return;
      }

      final url = Uri.parse("$baseUrl/fetch-visit-data");
      final response = await http.post(
        url,
        headers: {
          'X-App-Version': '2.1.1',
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({}),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        print("FETCH-visit-data for IHB ##$data");
        if (data['success'] == true && data['data']['status'] == true) {
          setState(() {
            visitData = data['data']['data'];
            isGpUpdated = data['data']['isGpUpdated'] ?? false;
            isPinUpdated = data['data']['isPinUpdated'] ?? false;
            gpName = visitData?['gp_name'];

            currentVisitId = data['data']['visit_id'];
            if (data['data']['data'] != null) {
              currentCustId = data['data']['data']['cust_id']?.toString();
            }

            // ADD THIS: Extract lead status options
            leadStatusOptions = data['data']['leadstatus'] != null
                ? List<String>.from(data['data']['leadstatus'])
                : [];

            // Set toggle values based on API response
            _convertToggleValue = visitData?['converted_val'] == "1";
            _closeToggleValue = visitData?['closed_val'] == "1";
            _isConverted = _convertToggleValue;

            isLoading = false;
          });

          // Fetch GPS data only if GP is not updated
          if (!isGpUpdated) {
            await _fetchGpsData();
          }
        } else {
          setState(() {
            errorMessage = data['message'] ?? "Unknown error occurred.";
            isLoading = false;
          });
        }
      } else {
        setState(() {
          errorMessage = "Failed to fetch data. Please try again.";
          isLoading = false;
        });
      }
    } catch (e) {
      setState(() {
        errorMessage = "An error occurred: $e";
        isLoading = false;
      });
    }
  }

  Future<void> _showConvertConfirmationDialog() async {
    // Reset form data when dialog is opened
    _selectedOption = null;
    _selectedZone = null;
    _numberController.clear();
    _selectedDate = null;
    _dropdownSearchController.clear();
    _customerSearchController.clear();
    _customerOptions.clear();

    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setDialogState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(6),
              ),
              insetPadding: const EdgeInsets.symmetric(
                horizontal: 20,
                vertical: 20,
              ),
              content: SizedBox(
                width: 400,
                height: 500,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 30),
                      const Text(
                        'Please provide conversion details:',
                        style: TextStyle(
                            fontSize: 16,
                            color: Colors.black,
                            fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 30),

                      // Customer Search Input & Search Button
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _customerSearchController,
                              decoration: _inputDecoration(
                                      'Search Customer', Icons.person_search)
                                  .copyWith(
                                hintText: 'Enter customer name...',
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 14,
                                ),
                              ),
                              onFieldSubmitted: (value) {
                                if (value.trim().isNotEmpty) {
                                  _fetchCustomerList(
                                    search: value.trim(),
                                    setDialogState: setDialogState,
                                  );
                                }
                              },
                            ),
                          ),
                          const SizedBox(width: 8),
                          ElevatedButton(
                            onPressed: _isLoadingCustomers
                                ? null
                                : () {
                                    final query =
                                        _customerSearchController.text.trim();
                                    if (query.isEmpty) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        const SnackBar(
                                          content: Text(
                                              "Please enter a customer name to search"),
                                          backgroundColor: Colors.red,
                                        ),
                                      );
                                      return;
                                    }
                                    _fetchCustomerList(
                                      search: query,
                                      setDialogState: setDialogState,
                                    );
                                  },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: _C.brand,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 14,
                              ),
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            child: _isLoadingCustomers
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Icon(Icons.search, color: Colors.white),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),

                      // Dropdown for customers with search
                      _isLoadingCustomers
                          ? Container(
                              height: 60,
                              decoration: BoxDecoration(
                                border: Border.all(color: Colors.grey.shade300),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Center(
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: _C.brand,
                                ),
                              ),
                            )
                          : DropdownButtonFormField2<String>(
                              value: _selectedOption,
                              decoration: _inputDecoration(
                                      'Select Customer', Icons.person)
                                  .copyWith(
                                contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 14),
                              ),
                              isExpanded: true,
                              hint: Text(
                                _customerOptions.isEmpty
                                    ? 'Search customer first'
                                    : 'Select Customer',
                                style: TextStyle(
                                  fontSize: 14,
                                  color: _customerOptions.isEmpty
                                      ? Colors.grey
                                      : Colors.black54,
                                ),
                              ),
                              iconStyleData: const IconStyleData(
                                icon: Icon(
                                  Icons.arrow_drop_down,
                                  color: Colors.black45,
                                ),
                              ),
                              dropdownStyleData: DropdownStyleData(
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                              ),
                              items: _customerOptions
                                  .map((customer) => DropdownMenuItem<String>(
                                        value: customer['cust_id'].toString(),
                                        child: Text(
                                          customer['customer_name'] ?? 'Unknown',
                                          style: const TextStyle(
                                            fontSize: 14,
                                          ),
                                        ),
                                      ))
                                  .toList(),
                              validator: (value) {
                                if (value == null) {
                                  return 'Please select Customer';
                                }
                                return null;
                              },
                              onChanged: _customerOptions.isEmpty
                                  ? null
                                  : (String? value) {
                                      setDialogState(() {
                                        _selectedOption = value;
                                      });
                                    },
                              onMenuStateChange: (isOpen) {
                                if (!isOpen) {
                                  _dropdownSearchController.clear();
                                }
                              },
                              dropdownSearchData: _customerOptions.isEmpty
                                  ? null
                                  : DropdownSearchData(
                                      searchController:
                                          _dropdownSearchController,
                                      searchInnerWidgetHeight: 50,
                                      searchInnerWidget: Container(
                                        height: 50,
                                        padding: const EdgeInsets.only(
                                          top: 8,
                                          bottom: 4,
                                          right: 8,
                                          left: 8,
                                        ),
                                        child: TextFormField(
                                          expands: true,
                                          maxLines: null,
                                          controller:
                                              _dropdownSearchController,
                                          decoration: _inputDecoration(
                                                  'Search in results...')
                                              .copyWith(
                                            isDense: true,
                                            contentPadding:
                                                const EdgeInsets.symmetric(
                                                    horizontal: 10,
                                                    vertical: 8),
                                            floatingLabelBehavior:
                                                FloatingLabelBehavior.never,
                                          ),
                                        ),
                                      ),
                                      searchMatchFn: (item, searchValue) {
                                        final customer = _customerOptions.firstWhere(
                                          (customer) =>
                                              customer['cust_id'].toString() ==
                                              item.value,
                                          orElse: () => {'customer_name': ''},
                                        );
                                        String customerName =
                                            customer['customer_name']?.toString() ??
                                                '';
                                        return customerName
                                            .toLowerCase()
                                            .contains(
                                                searchValue.toLowerCase());
                                      },
                                    ),
                            ),
                      const SizedBox(height: 30),

                      TextFormField(
                        controller: _numberController,
                        keyboardType: TextInputType.number,
                        decoration: _inputDecoration('Quantity (KG)'),
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'Please enter Quantity';
                          }
                          if (double.tryParse(value) == null) {
                            return 'Please enter a valid number';
                          }
                          double quantity = double.parse(value);
                          if (quantity < 100) {
                            return 'Quantity must be at least 100 (3 digits)';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 30),

                      InkWell(
                        onTap: () async {
                          final DateTime? picked = await showDatePicker(
                            context: context,
                            initialDate: _selectedDate ?? DateTime.now(),
                            firstDate: DateTime.now()
                                .subtract(const Duration(days: 15)),
                            lastDate:
                                DateTime.now().add(const Duration(days: 365)),
                          );
                          if (picked != null && picked != _selectedDate) {
                            setDialogState(() {
                              _selectedDate = picked;
                            });
                          }
                        },
                        child: InputDecorator(
                          decoration: _inputDecoration('Lift Date').copyWith(
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 14),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                _selectedDate != null
                                    ? '${_selectedDate!.day}/${_selectedDate!.month}/${_selectedDate!.year}'
                                    : 'Select a date',
                              ),
                              const Icon(Icons.calendar_today),
                            ],
                          ),
                        ),
                      ),
                      if (_selectedDate == null)
                        const Text(
                          'Please select a date',
                          style: TextStyle(color: Colors.red, fontSize: 12),
                        ),
                    ],
                  ),
                ),
              ),
              actions: <Widget>[
                TextButton(
                  onPressed: () {
                    Navigator.of(context).pop();
                  },
                  child: const Text(
                    'Cancel',
                    style: TextStyle(color: Colors.red),
                  ),
                ),
                TextButton(
                  onPressed: () async {
                    if (_selectedOption == null ||
                        _numberController.text.isEmpty ||
                        double.tryParse(_numberController.text) == null ||
                        double.parse(_numberController.text) < 100 ||
                        _selectedDate == null) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                              'Please fill all fields correctly. Quantity must be at least 100.'),
                          backgroundColor: Colors.red,
                        ),
                      );
                      return;
                    }

                    final selectedCustomer = _customerOptions.firstWhere(
                        (customer) =>
                            customer['cust_id'].toString() ==
                            _selectedOption,
                        orElse: () => {});

                    String customerName =
                        selectedCustomer['customer_name']?.toString() ?? '';
                    dynamic custZoneId = selectedCustomer['zone_id'] ??
                        selectedCustomer['zoneId'] ??
                        _selectedZone;
                    String custZoneName =
                        selectedCustomer['zone_name']?.toString() ??
                            selectedCustomer['zoneName']?.toString() ??
                            '';

                    Map<String, dynamic> formData = {
                      'zoneId': custZoneId,
                      'zoneName': custZoneName,
                      'cust_id': _selectedOption,
                      'customerId': _selectedOption,
                      'customerName': customerName,
                      'quantity': _numberController.text,
                      'liftDate': _selectedDate != null
                          ? '${_selectedDate!.day}/${_selectedDate!.month}/${_selectedDate!.year}'
                          : null,
                      'convertedStatus': true,
                    };

                    print('Conversion Form Data: $formData');

                    Navigator.of(context).pop();

                    await _placeOrder(
                      zoneId: custZoneId,
                      zoneName: custZoneName,
                      customerId: _selectedOption!,
                      customerName: customerName,
                      quantity: _numberController.text,
                      date: _selectedDate,
                      convertedStatus: true,
                      isReorder: false,
                    );

                    _updateConvertStatus(true);
                  },
                  child: const Text(
                    'Confirm',
                    style: TextStyle(color: Colors.green),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _showSecondConvertConfirmationDialog() async {
    // Reset form data when dialog is opened
    _selectedOption = null;
    _selectedZone = null;
    _numberController.clear();
    _selectedDate = null;
    _dropdownSearchController.clear();
    _customerSearchController.clear();
    _customerOptions.clear();

    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setDialogState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(6),
              ),
              insetPadding: const EdgeInsets.symmetric(
                horizontal: 20,
                vertical: 20,
              ),
              content: SizedBox(
                width: 400,
                height: 500,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 30),
                      const Text(
                        'Please provide reorder details:',
                        style: TextStyle(
                            fontSize: 16,
                            color: Colors.black,
                            fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 30),

                      // Customer Search Input & Search Button
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _customerSearchController,
                              decoration: _inputDecoration(
                                      'Search Customer', Icons.person_search)
                                  .copyWith(
                                hintText: 'Enter customer name...',
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 14,
                                ),
                              ),
                              onFieldSubmitted: (value) {
                                if (value.trim().isNotEmpty) {
                                  _fetchCustomerList(
                                    search: value.trim(),
                                    setDialogState: setDialogState,
                                  );
                                }
                              },
                            ),
                          ),
                          const SizedBox(width: 8),
                          ElevatedButton(
                            onPressed: _isLoadingCustomers
                                ? null
                                : () {
                                    final query =
                                        _customerSearchController.text.trim();
                                    if (query.isEmpty) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        const SnackBar(
                                          content: Text(
                                              "Please enter a customer name to search"),
                                          backgroundColor: Colors.red,
                                        ),
                                      );
                                      return;
                                    }
                                    _fetchCustomerList(
                                      search: query,
                                      setDialogState: setDialogState,
                                    );
                                  },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: _C.brand,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 14,
                              ),
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            child: _isLoadingCustomers
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Icon(Icons.search, color: Colors.white),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),

                      // Dropdown for customers with search
                      _isLoadingCustomers
                          ? Container(
                              height: 60,
                              decoration: BoxDecoration(
                                border: Border.all(color: Colors.grey.shade300),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Center(
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: _C.brand,
                                ),
                              ),
                            )
                          : DropdownButtonFormField2<String>(
                              value: _selectedOption,
                              decoration: _inputDecoration(
                                      'Select Customer', Icons.person)
                                  .copyWith(
                                contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 14),
                              ),
                              isExpanded: true,
                              hint: Text(
                                _customerOptions.isEmpty
                                    ? 'Search customer first'
                                    : 'Select Customer',
                                style: TextStyle(
                                  fontSize: 14,
                                  color: _customerOptions.isEmpty
                                      ? Colors.grey
                                      : Colors.black54,
                                ),
                              ),
                              iconStyleData: const IconStyleData(
                                icon: Icon(
                                  Icons.arrow_drop_down,
                                  color: Colors.black45,
                                ),
                              ),
                              dropdownStyleData: DropdownStyleData(
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                              ),
                              items: _customerOptions
                                  .map((customer) => DropdownMenuItem<String>(
                                        value: customer['cust_id'].toString(),
                                        child: Text(
                                          customer['customer_name'] ?? 'Unknown',
                                          style: const TextStyle(
                                            fontSize: 14,
                                          ),
                                        ),
                                      ))
                                  .toList(),
                              validator: (value) {
                                if (value == null) {
                                  return 'Please select Customer';
                                }
                                return null;
                              },
                              onChanged: _customerOptions.isEmpty
                                  ? null
                                  : (String? value) {
                                      setDialogState(() {
                                        _selectedOption = value;
                                      });
                                    },
                              onMenuStateChange: (isOpen) {
                                if (!isOpen) {
                                  _dropdownSearchController.clear();
                                }
                              },
                              dropdownSearchData: _customerOptions.isEmpty
                                  ? null
                                  : DropdownSearchData(
                                      searchController:
                                          _dropdownSearchController,
                                      searchInnerWidgetHeight: 50,
                                      searchInnerWidget: Container(
                                        height: 50,
                                        padding: const EdgeInsets.only(
                                          top: 8,
                                          bottom: 4,
                                          right: 8,
                                          left: 8,
                                        ),
                                        child: TextFormField(
                                          expands: true,
                                          maxLines: null,
                                          controller:
                                              _dropdownSearchController,
                                          decoration: _inputDecoration(
                                                  'Search in results...')
                                              .copyWith(
                                            isDense: true,
                                            contentPadding:
                                                const EdgeInsets.symmetric(
                                                    horizontal: 10,
                                                    vertical: 8),
                                            floatingLabelBehavior:
                                                FloatingLabelBehavior.never,
                                          ),
                                        ),
                                      ),
                                      searchMatchFn: (item, searchValue) {
                                        final customer = _customerOptions.firstWhere(
                                          (customer) =>
                                              customer['cust_id'].toString() ==
                                              item.value,
                                          orElse: () => {'customer_name': ''},
                                        );
                                        String customerName =
                                            customer['customer_name']?.toString() ??
                                                '';
                                        return customerName
                                            .toLowerCase()
                                            .contains(
                                                searchValue.toLowerCase());
                                      },
                                    ),
                            ),
                      const SizedBox(height: 30),

                      TextFormField(
                        controller: _numberController,
                        keyboardType: TextInputType.number,
                        decoration: _inputDecoration('Quantity (KG)'),
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'Please enter Quantity';
                          }
                          if (double.tryParse(value) == null) {
                            return 'Please enter a valid number';
                          }
                          // Add minimum 3-digit validation
                          double quantity = double.parse(value);
                          if (quantity < 100) {
                            return 'Quantity must be at least 100 (3 digits)';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 30),

                      // Date picker
                      InkWell(
                        onTap: () async {
                          final DateTime? picked = await showDatePicker(
                            context: context,
                            initialDate: _selectedDate ?? DateTime.now(),
                            firstDate: DateTime.now()
                                .subtract(const Duration(days: 15)),
                            lastDate:
                                DateTime.now().add(const Duration(days: 365)),
                          );
                          if (picked != null && picked != _selectedDate) {
                            setDialogState(() {
                              _selectedDate = picked;
                            });
                          }
                        },
                        child: InputDecorator(
                          decoration: _inputDecoration('Lift Date').copyWith(
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 14),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                _selectedDate != null
                                    ? '${_selectedDate!.day}/${_selectedDate!.month}/${_selectedDate!.year}'
                                    : 'Select a date',
                              ),
                              const Icon(Icons.calendar_today),
                            ],
                          ),
                        ),
                      ),
                      if (_selectedDate == null)
                        const Text(
                          'Please select a date',
                          style: TextStyle(color: Colors.red, fontSize: 12),
                        ),
                    ],
                  ),
                ),
              ),
              actions: <Widget>[
                TextButton(
                  onPressed: () {
                    Navigator.of(context).pop();
                  },
                  child: const Text(
                    'Cancel',
                    style: TextStyle(color: Colors.red),
                  ),
                ),
                TextButton(
                  onPressed: () async {
                    if (_selectedOption == null ||
                        _numberController.text.isEmpty ||
                        double.tryParse(_numberController.text) == null ||
                        double.parse(_numberController.text) < 100 ||
                        _selectedDate == null) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                              'Please fill all fields correctly. Quantity must be at least 100.'),
                          backgroundColor: Colors.red,
                        ),
                      );
                      return;
                    }

                    final selectedCustomer = _customerOptions.firstWhere(
                        (customer) =>
                            customer['cust_id'].toString() ==
                            _selectedOption,
                        orElse: () => {});

                    String customerName =
                        selectedCustomer['customer_name']?.toString() ?? '';
                    dynamic custZoneId = selectedCustomer['zone_id'] ??
                        selectedCustomer['zoneId'] ??
                        _selectedZone;
                    String custZoneName =
                        selectedCustomer['zone_name']?.toString() ??
                            selectedCustomer['zoneName']?.toString() ??
                            '';

                    Map<String, dynamic> formData = {
                      'zoneId': custZoneId,
                      'zoneName': custZoneName,
                      'cust_id': _selectedOption,
                      'customerId': _selectedOption,
                      'customerName': customerName,
                      'quantity': _numberController.text,
                      'liftDate': _selectedDate != null
                          ? '${_selectedDate!.day}/${_selectedDate!.month}/${_selectedDate!.year}'
                          : null,
                      'convertedStatus': true,
                    };

                    print('Second Conversion Form Data: $formData');

                    Navigator.of(context).pop();

                    // Place the reorder first
                    await _placeOrder(
                      zoneId: custZoneId,
                      zoneName: custZoneName,
                      customerId: _selectedOption!,
                      customerName: customerName,
                      quantity: _numberController.text,
                      date: _selectedDate,
                      convertedStatus: true,
                      isReorder: true,
                    );

                    // Then update second convert status
                    _updateSecondConvertStatus(true);
                  },
                  child: const Text(
                    'Confirm',
                    style: TextStyle(color: Colors.green),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _showCloseConfirmationDialog(bool newValue) async {
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Confirm Status Change'),
          content: Text(
              'Are you sure you want to ${newValue ? 'mark as Closed' : 'remove Closed status'}?'),
          actions: <Widget>[
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
              },
              child: const Text(
                'Cancel',
                style: TextStyle(color: Colors.red),
              ),
            ),
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
                _updateCloseStatus(newValue);
              },
              child: const Text(
                'Confirm',
                style: TextStyle(color: Colors.green),
              ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _updateConvertStatus(bool newValue) async {
    setState(() {
      _convertToggleValue = newValue;
    });
    await updateIhbStatus();
  }

  Future<void> _updateSecondConvertStatus(bool newValue) async {
    setState(() {
      _secondConvertToggleValue = newValue;
    });
    await updateSecondIhbStatus();
  }

  Future<void> _updateCloseStatus(bool newValue) async {
    setState(() {
      _closeToggleValue = newValue;
    });
    await updateIhbStatus();
  }

  Future<void> updateIhbStatus() async {
    setState(() {
      isUpdating = true;
    });

    try {
      String? custId = currentCustId;
      String? token = await storage.read(key: "token");
      String? userId = await storage.read(key: "user_id");

      if (custId == null || token == null || userId == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Authentication data missing.")),
        );
        return;
      }

      final url = Uri.parse("$baseUrl/ihb-status-change");
      final response = await http.post(
        url,
        headers: {
          'X-App-Version': '2.1.1',
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'ihb_id': custId,
          'converted_val': _convertToggleValue ? "1" : "0",
          'closed_val': _closeToggleValue ? "1" : "0",
          'created_by': userId,
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        print("response data convert status 1 $data");
        if (data['success'] == true) {
          setState(() {
            _isConverted = _convertToggleValue;
          });

          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(_parseApiMessage(data['message'], "Status updated successfully.")),
              backgroundColor: Colors.green,
            ),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(_parseApiMessage(data['message'], "Status update failed.")),
              backgroundColor: Colors.red,
            ),
          );
          // Revert the toggle values if update failed
          setState(() {
            _convertToggleValue = !_convertToggleValue;
            _closeToggleValue = !_closeToggleValue;
          });
        }
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Failed to update status. Please try again."),
            backgroundColor: Colors.red,
          ),
        );
        // Revert the toggle values if update failed
        setState(() {
          _convertToggleValue = !_convertToggleValue;
          _closeToggleValue = !_closeToggleValue;
        });
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("An error occurred: $e"),
          backgroundColor: Colors.red,
        ),
      );
      // Revert the toggle values if update failed
      setState(() {
        _convertToggleValue = !_convertToggleValue;
        _closeToggleValue = !_closeToggleValue;
      });
    } finally {
      setState(() {
        isUpdating = false;
      });
    }
  }

  Future<void> updateSecondIhbStatus() async {
    setState(() {
      isUpdating = true;
    });

    try {
      String? custId = currentCustId;
      String? token = await storage.read(key: "token");
      String? userId = await storage.read(key: "user_id");

      if (custId == null || token == null || userId == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Authentication data missing.")),
        );
        return;
      }

      final url = Uri.parse("$baseUrl/ihb-status-change");
      final response = await http.post(
        url,
        headers: {
          'X-App-Version': '2.1.1',
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'ihb_id': custId,
          'converted_val': _secondConvertToggleValue ? "1" : "0",
          'created_by': userId,
          'closed_val': _closeToggleValue ? "1" : "0",
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        print("response data second convert status $data");
        if (data['success'] == true) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(_parseApiMessage(data['message'], "Status updated successfully.")),
              backgroundColor: Colors.green,
            ),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(_parseApiMessage(data['message'], "Status update failed.")),
              backgroundColor: Colors.red,
            ),
          );
          // Revert the toggle values if update failed
          setState(() {
            _secondConvertToggleValue = !_secondConvertToggleValue;
          });
        }
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Failed to update status. Please try again."),
            backgroundColor: Colors.red,
          ),
        );
        // Revert the toggle values if update failed
        setState(() {
          _secondConvertToggleValue = !_secondConvertToggleValue;
        });
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("An error occurred: $e"),
          backgroundColor: Colors.red,
        ),
      );
      // Revert the toggle values if update failed
      setState(() {
        _secondConvertToggleValue = !_secondConvertToggleValue;
      });
    } finally {
      setState(() {
        isUpdating = false;
      });
    }
  }

  Future<void> _showConfirmationDialog() async {
    await _loadVisitActivities();
    _notesController.clear();
    setState(() {
      _remarksError = false;
      selectedLeadStatus = null; // Reset lead status
      _leadStatusError = false;
      _capturedImageFile = null;
      _capturedImageBase64 = null;
      _isImageCaptured = false;
      _isImageLoading = false;
      _audioAnalysisJson = null;
      _voiceHelper.reset();
    });
    _dialogSetState = null;

    Future<void> captureAndCompressImage(StateSetter setDialogState) async {
      try {
        final ImagePicker picker = ImagePicker();
        final XFile? photo = await picker.pickImage(
          source: ImageSource.camera,
          imageQuality: 100,
        );
        if (photo == null) return;

        setDialogState(() {
          _isImageLoading = true;
        });
        
        File file = File(photo.path);
        int length = await file.length();
        
        if (length < 200 * 1024) {
          final bytes = await file.readAsBytes();
          setDialogState(() {
            _capturedImageBase64 = base64Encode(bytes);
            _capturedImageFile = file;
            _isImageCaptured = true;
            _isImageLoading = false;
          });
          return;
        }
        
        int quality = 80;
        XFile? compressedFile;
        String targetPath = "${photo.path}_compressed.jpg";
        
        while (quality > 5) {
          compressedFile = await FlutterImageCompress.compressAndGetFile(
            photo.path,
            targetPath,
            quality: quality,
          );
          if (compressedFile != null) {
            int compressedLength = await compressedFile.length();
            if (compressedLength < 200 * 1024) {
              break;
            }
          }
          quality -= 15;
        }
        
        if (compressedFile != null) {
          final bytes = await compressedFile.readAsBytes();
          setDialogState(() {
            _capturedImageBase64 = base64Encode(bytes);
            _capturedImageFile = File(compressedFile!.path);
            _isImageCaptured = true;
            _isImageLoading = false;
          });
        } else {
          setDialogState(() {
            _isImageLoading = false;
          });
        }
      } catch (e) {
        debugPrint("Error capturing image: $e");
        setDialogState(() {
          _isImageLoading = false;
        });
      }
    }

    bool isSubmittingVisit = false;

    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black.withOpacity(0.6),
      builder: (BuildContext dialogContext) {
        return StatefulBuilder(
          builder: (BuildContext ctx, StateSetter setDialogState) {
            _dialogSetState = setDialogState;
            _voiceHelper.context = context;
            return Dialog(
              backgroundColor: Colors.transparent,
              insetPadding: const EdgeInsets.symmetric(horizontal: 20),
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.grey.withOpacity(0.3),
                      blurRadius: 30,
                      offset: const Offset(0, 12),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Header with brand color
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 20),
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          colors: [_C.brand, Color(0xFFFF4A4F)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.only(
                          topLeft: Radius.circular(24),
                          topRight: Radius.circular(24),
                        ),
                      ),
                      child: Column(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.2),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.exit_to_app_rounded,
                                color: Colors.white, size: 26),
                          ),
                          const SizedBox(height: 10),
                          const Text(
                            'End Visit',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.3,
                            ),
                          ),
                        ],
                      ),
                    ),
                    // Body
                    Flexible(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                        child: Form(
                          key: _formKey,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              // Activities Completed
                              if (visitActivities.isNotEmpty) ...[
                                Row(
                                  children: [
                                    Container(
                                      width: 3,
                                      height: 14,
                                      decoration: BoxDecoration(
                                        color: Colors.grey[600],
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      'Activities Completed',
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                        color: Colors.grey[800],
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFF5F5F5),
                                    borderRadius: BorderRadius.circular(12),
                                    border:
                                        Border.all(color: Colors.grey.shade300),
                                  ),
                                  child: Column(
                                    children: visitActivities
                                        .map((activity) => Padding(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      vertical: 4),
                                              child: Row(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Icon(
                                                      Icons
                                                          .check_circle_outline_rounded,
                                                      color: Colors.grey[600],
                                                      size: 18),
                                                  const SizedBox(width: 8),
                                                  Expanded(
                                                    child: Text(
                                                      activity,
                                                      style: TextStyle(
                                                        fontSize: 13,
                                                        color: Colors.grey[700],
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ))
                                        .toList(),
                                  ),
                                ),
                              ] else ...[
                                Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFF5F5F5),
                                    borderRadius: BorderRadius.circular(10),
                                    border:
                                        Border.all(color: Colors.grey.shade300),
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(Icons.info_outline,
                                          color: Colors.grey[600], size: 16),
                                      const SizedBox(width: 8),
                                      Text(
                                        'No activities recorded for this visit',
                                        style: TextStyle(
                                          color: Colors.grey[700],
                                          fontSize: 13,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                              const SizedBox(height: 16),

                              // Lead Status Section
                              Row(
                                children: [
                                  Container(
                                    width: 3,
                                    height: 14,
                                    decoration: BoxDecoration(
                                      color: _C.brand,
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    'Current IHB Status',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.grey[800],
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  const Text(
                                    '*',
                                    style: TextStyle(
                                      color: _C.brand,
                                      fontSize: 14,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              DropdownButtonFormField<String>(
                                value: selectedLeadStatus,
                                hint: const Text('Select Status'),
                                icon: const Icon(Icons.arrow_drop_down),
                                decoration: InputDecoration(
                                  contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 14, vertical: 12),
                                  filled: true,
                                  fillColor: _leadStatusError
                                      ? const Color(0xFFFFF5F5)
                                      : Colors.grey.shade50,
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide: BorderSide(
                                      color: _leadStatusError
                                          ? _C.brand
                                          : Colors.grey.shade300,
                                      width: _leadStatusError ? 1.5 : 1,
                                    ),
                                  ),
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide: BorderSide(
                                      color: _leadStatusError
                                          ? _C.brand
                                          : Colors.grey.shade300,
                                      width: _leadStatusError ? 1.5 : 1,
                                    ),
                                  ),
                                  focusedBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide: const BorderSide(
                                      color: _C.brand,
                                      width: 1.5,
                                    ),
                                  ),
                                ),
                                onChanged: (String? newValue) {
                                  setDialogState(() {
                                    selectedLeadStatus = newValue;
                                    if (_leadStatusError && newValue != null) {
                                      _leadStatusError = false;
                                    }
                                  });
                                },
                                items: leadStatusOptions.map((String status) {
                                  return DropdownMenuItem<String>(
                                    value: status,
                                    child: Text(status),
                                  );
                                }).toList(),
                              ),
                              if (_leadStatusError)
                                Padding(
                                  padding: const EdgeInsets.only(top: 6),
                                  child: Row(
                                    children: [
                                      const Icon(Icons.error_outline,
                                          size: 14, color: _C.brand),
                                      const SizedBox(width: 4),
                                      Text(
                                        _leadStatusErrorMessage,
                                        style: const TextStyle(
                                          color: _C.brand,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              const SizedBox(height: 16),

                              // Voice row & waveform from helper
                              _voiceHelper.buildVoiceRow(label: 'Remarks'),  
                              _voiceHelper.buildWaveform(),
                              const SizedBox(height: 8),

                              // Remarks Field
                              AnimatedContainer(
                                duration: const Duration(milliseconds: 200),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: _remarksError
                                        ? _C.brand
                                        : Colors.grey.shade300,
                                    width: _remarksError ? 1.5 : 1,
                                  ),
                                  color: _remarksError
                                      ? const Color(0xFFFFF5F5)
                                      : Colors.grey.shade50,
                                ),
                                child: TextFormField(
                                  controller: _notesController,
                                  maxLines: 4,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    color: Color(0xFF1A1A2E),
                                  ),
                                  decoration: InputDecoration(
                                    hintText:
                                        'Describe your visit experience...',
                                    hintStyle: TextStyle(
                                      color: Colors.grey[400],
                                      fontSize: 13.5,
                                    ),
                                    contentPadding: const EdgeInsets.all(14),
                                    border: InputBorder.none,
                                  ),
                                  onChanged: (value) {
                                    if (_remarksError &&
                                        value.trim().isNotEmpty) {
                                      setDialogState(
                                          () => _remarksError = false);
                                    }
                                  },
                                ),
                              ),
                              if (_remarksError)
                                Padding(
                                  padding: const EdgeInsets.only(top: 6),
                                  child: Row(
                                    children: [
                                      const Icon(Icons.error_outline,
                                          size: 14, color: _C.brand),
                                      const SizedBox(width: 4),
                                      Text(
                                        _remarksErrorMessage,
                                        style: const TextStyle(
                                          color: _C.brand,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              const SizedBox(height: 16),
                              // Image Capture Label
                              Row(
                                children: [
                                  Container(
                                    width: 3,
                                    height: 14,
                                    decoration: BoxDecoration(
                                      color: _C.brand,
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    'Capture Image',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.grey[800],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              // Image Capture / Preview Box
                              if (_isImageLoading)
                                Container(
                                  width: double.infinity,
                                  height: 150,
                                  decoration: BoxDecoration(
                                    color: Colors.grey.shade50,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: Colors.grey.shade300,
                                      width: 1,
                                    ),
                                  ),
                                  child: const Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      SizedBox(
                                        width: 28,
                                        height: 28,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2.5,
                                          color: _C.brand,
                                        ),
                                      ),
                                      SizedBox(height: 10),
                                      Text(
                                        'Loading image...',
                                        style: TextStyle(
                                          color: Colors.grey,
                                          fontSize: 13,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ],
                                  ),
                                )
                              else if (_isImageCaptured && _capturedImageFile != null)
                                Stack(
                                  children: [
                                    Container(
                                      width: double.infinity,
                                      height: 150,
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(12),
                                        color: Colors.grey.shade100,
                                        border: Border.all(color: Colors.grey.shade300),
                                        image: DecorationImage(
                                          image: FileImage(_capturedImageFile!),
                                          fit: BoxFit.cover,
                                        ),
                                      ),
                                    ),
                                    Positioned(
                                      top: 8,
                                      right: 8,
                                      child: GestureDetector(
                                        onTap: () {
                                          setDialogState(() {
                                            _isImageCaptured = false;
                                            _capturedImageFile = null;
                                            _capturedImageBase64 = null;
                                          });
                                        },
                                        child: Container(
                                          padding: const EdgeInsets.all(6),
                                          decoration: BoxDecoration(
                                            color: Colors.white,
                                            shape: BoxShape.circle,
                                            boxShadow: [
                                              BoxShadow(
                                                color: Colors.black.withOpacity(0.1),
                                                blurRadius: 4,
                                              )
                                            ],
                                          ),
                                          child: const Icon(Icons.close, size: 18, color: _C.brand),
                                        ),
                                      ),
                                    ),
                                  ],
                                )
                              else
                                GestureDetector(
                                  onTap: () async {
                                    await captureAndCompressImage(setDialogState);
                                  },
                                  child: Container(
                                    width: double.infinity,
                                    height: 100,
                                    decoration: BoxDecoration(
                                      color: Colors.grey.shade50,
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: Colors.grey.shade300,
                                        width: 1,
                                      ),
                                    ),
                                    child: Column(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Icon(Icons.camera_alt_outlined, color: Colors.grey[500], size: 28),
                                        const SizedBox(height: 8),
                                        Text(
                                          'Tap to capture image',
                                          style: TextStyle(
                                            color: Colors.grey[600],
                                            fontSize: 13,
                                            fontWeight: FontWeight.w500,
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
                    // Actions
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                      child: Row(
                        children: [
                          Expanded(
                            child: TextButton(
                              onPressed: () => Navigator.of(ctx).pop(),
                              style: TextButton.styleFrom(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 14),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  side: BorderSide(color: Colors.grey.shade300),
                                ),
                              ),
                              child: Text(
                                'Cancel',
                                style: TextStyle(
                                  color: Colors.grey[700],
                                  fontWeight: FontWeight.w600,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: ElevatedButton(
                              onPressed: (_isImageLoading || isSubmittingVisit)
                                  ? null
                                  : () async {
                                      bool hasErrors = false;

                                      // Validate lead status
                                      if (selectedLeadStatus == null) {
                                        setDialogState(() {
                                          _leadStatusError = true;
                                        });
                                        hasErrors = true;
                                      }

                                      // Validate remarks
                                      if (_notesController.text.trim().isEmpty) {
                                        setDialogState(() {
                                          _remarksError = true;
                                        });
                                        hasErrors = true;
                                      }

                                      if (!hasErrors) {
                                        setDialogState(() {
                                          isSubmittingVisit = true;
                                        });
                                        await _voiceHelper.prepareForSubmit();
                                        if (!ctx.mounted) return;
                                        Navigator.of(ctx).pop();
                                        endVisit();
                                      }
                                    },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: _C.brand,
                                disabledBackgroundColor: Colors.grey.shade300,
                                padding:
                                    const EdgeInsets.symmetric(vertical: 14),
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12)),
                              ),
                              child: Text(
                                'End Visit',
                                style: TextStyle(
                                  color: _isImageLoading
                                      ? Colors.grey.shade500
                                      : Colors.white,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14,
                                ),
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
          },
        );
      },
    ).then((_) {
      _dialogSetState = null;
      if (!isSubmittingVisit) {
        _voiceHelper.discardOnCancel();
      }
    });
  }

  Future<void> endVisit() async {
    setState(() {
      isEndingVisit = true;
    });
    try {
      String? token = await storage.read(key: "token");
      String? userId = await storage.read(key: "user_id");
      String? visitId = currentVisitId?.toString();
      String? custId = currentCustId;

      if (token == null || userId == null || visitId == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Authentication data missing.")),
        );
        return;
      }

      Position position = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.high);
      double lati = position.latitude;
      double longi = position.longitude;

      var request =
          http.MultipartRequest('POST', Uri.parse("$baseUrl/visit-end"));
      request.headers.addAll({
        'X-App-Version': '2.1.1',
        'Authorization': 'Bearer $token',
        'Accept': 'application/json',
      });
      if (custId != null) request.fields['cust_id'] = custId;
      request.fields['lati'] = lati.toString();
      request.fields['longi'] = longi.toString();
      request.fields['visitId'] = visitId;
      request.fields['remarks'] = _notesController.text.trim();
      if (selectedLeadStatus != null) {
        request.fields['lead_status'] = selectedLeadStatus!;
      }
      request.fields['converted_val'] = _convertToggleValue ? "1" : "0";
      request.fields['closed_val'] = _closeToggleValue ? "1" : "0";
      request.fields['second_converted_val'] =
          _secondConvertToggleValue ? "1" : "0";

      if (_capturedImageBase64 != null) {
        request.fields['end_image'] = _capturedImageBase64!;
      }

      await _voiceHelper.attachToRequest(request);

      var streamedResponse = await request.send();
      var response = await http.Response.fromStream(streamedResponse);

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        print("visit end data $data");
        if (data['success'] == true && data['data']['status'] == true) {
          await storage.delete(key: visitActivityKey);
          await storage.delete(key: capturedImageKey);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(data['message'] ?? "Visit ended successfully."),
              backgroundColor: Colors.green,
            ),
          );
          await storage.delete(key: "visit_id");
          await storage.delete(key: "isVisited");
          await storage.delete(key: "isCustomerVisited");
          _audioAnalysisJson = null;
          await _voiceHelper.deleteTempAudio();
          Navigator.pushReplacementNamed(context, 'Dashboard');
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(data['message'] ?? "Visit could not be ended."),
              backgroundColor: Colors.red,
            ),
          );
        }
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Failed to end visit. Please try again."),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("Something went wrong! Please try again: $e"),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      setState(() {
        isEndingVisit = false;
      });
    }
  }

  InputDecoration _inputDecoration(String label, [IconData? icon]) {
    return InputDecoration(
      labelText: label,
      labelStyle: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w500,
        color: Colors.grey.shade700,
      ),
      prefixIcon:
          icon != null ? Icon(icon, size: 18, color: _C.textSecondary) : null,
      filled: true,
      fillColor: _C.bg,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Colors.grey.shade300),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Colors.grey.shade300),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: _C.brand, width: 1.5),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      errorStyle: const TextStyle(height: 0),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _C.bg,
      appBar: AppBar(
        title: const Text('Visit IHB'),
        backgroundColor: _C.brand,
        elevation: 0,
        centerTitle: true,
        iconTheme: const IconThemeData(color: Colors.white),
        titleTextStyle: const TextStyle(
          color: Colors.white,
          fontSize: 18,
          fontWeight: FontWeight.w600,
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.support_agent_rounded,
                color: Colors.white, size: 24),
            tooltip: 'Visit Help',
            onPressed: () => AIChatModal.show(context,
                initialPrompt: 'How to end IHB visit?'),
          ),
        ],
      ),
      drawer: const CustomDrawer(),
      body: SingleChildScrollView(
        child: isLoading
            ? const Center(
                child: CircularProgressIndicator(
                  color: _C.brand,
                ),
              )
            : errorMessage != null
                ? Center(child: Text(errorMessage!))
                : Container(
                    padding: const EdgeInsets.all(12.0),
                    child: SingleChildScrollView(
                      child: Column(
                        children: [
                          GestureDetector(
                              onTap: () {
                                setState(() {
                                  _isExpanded = !_isExpanded;
                                });
                              },
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 300),
                                decoration: BoxDecoration(
                                  color: _C.surface,
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                      color: Colors.grey.withOpacity(0.15)),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withOpacity(0.02),
                                      blurRadius: 10,
                                      offset: const Offset(0, 4),
                                    ),
                                  ],
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.all(16.0),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      /// Header Row (Customer name + expand icon)
                                      Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          Expanded(
                                            child: Text(
                                              visitData?['customer_name'] ??
                                                  'N/A',
                                              style: const TextStyle(
                                                fontSize: 18.0,
                                                fontWeight: FontWeight.w700,
                                                color: _C.textPrimary,
                                              ),
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                          Container(
                                            padding: const EdgeInsets.all(4),
                                            decoration: BoxDecoration(
                                              color: _C.bg,
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                            ),
                                            child: Icon(
                                              _isExpanded
                                                  ? Icons
                                                      .keyboard_arrow_up_rounded
                                                  : Icons
                                                      .keyboard_arrow_down_rounded,
                                              size: 24,
                                              color: _C.textSecondary,
                                            ),
                                          ),
                                        ],
                                      ),

                                      /// Expanded Section
                                      if (_isExpanded) ...[
                                        const SizedBox(height: 12.0),

                                        /// CUST ID Row + Converted Badge
                                        Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.spaceBetween,
                                          children: [
                                            Row(
                                              children: [
                                                Text("CUST ID: ",
                                                    style: TextStyle(
                                                        fontSize: 13.0,
                                                        color: _C.textSecondary,
                                                        fontWeight:
                                                            FontWeight.w500)),
                                                Text(
                                                  visitData?['cust_erp_id'] ??
                                                      'N/A',
                                                  style: const TextStyle(
                                                      fontSize: 14.0,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                      color: _C.textPrimary),
                                                ),
                                              ],
                                            ),
                                            if (_isConverted)
                                              Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                        horizontal: 12,
                                                        vertical: 6),
                                                decoration: BoxDecoration(
                                                  color: Colors.green,
                                                  borderRadius:
                                                      BorderRadius.circular(20),
                                                ),
                                                child: const Text(
                                                  "CONVERTED",
                                                  style: TextStyle(
                                                    color: Colors.white,
                                                    fontWeight: FontWeight.w600,
                                                    fontSize: 11,
                                                    letterSpacing: 0.5,
                                                  ),
                                                ),
                                              ),
                                          ],
                                        ),

                                        const SizedBox(height: 8.0),

                                        /// Contact Row
                                        Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.spaceBetween,
                                          children: [
                                            Row(
                                              children: [
                                                Text("Contact: ",
                                                    style: TextStyle(
                                                        fontSize: 13.0,
                                                        color: _C.textSecondary,
                                                        fontWeight:
                                                            FontWeight.w500)),
                                                Text(
                                                  visitData?[
                                                          'customer_contact'] ??
                                                      'N/A',
                                                  style: const TextStyle(
                                                      fontSize: 14.0,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                      color: _C.textPrimary),
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),

                                        const SizedBox(height: 16.0),

                                        /// Action Buttons Row
                                        Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.spaceBetween,
                                          children: [
                                            /// Convert/Close Border Area
                                            Expanded(
                                              child: Container(
                                                padding:
                                                    const EdgeInsets.all(12.0),
                                                decoration: BoxDecoration(
                                                  border: Border.all(
                                                      color: Colors.grey
                                                          .withOpacity(0.2)),
                                                  borderRadius:
                                                      BorderRadius.circular(
                                                          12.0),
                                                ),
                                                child: Row(
                                                  mainAxisAlignment:
                                                      MainAxisAlignment
                                                          .spaceBetween,
                                                  children: [
                                                    /// Convert / Re-Order Button
                                                    if (!_isConverted)
                                                      ElevatedButton(
                                                        onPressed: () =>
                                                            _showConvertConfirmationDialog(),
                                                        style: ElevatedButton
                                                            .styleFrom(
                                                          backgroundColor:
                                                              Colors.green,
                                                          padding:
                                                              const EdgeInsets
                                                                  .symmetric(
                                                                  horizontal:
                                                                      16,
                                                                  vertical: 10),
                                                          elevation: 0,
                                                          shape:
                                                              RoundedRectangleBorder(
                                                            borderRadius:
                                                                BorderRadius
                                                                    .circular(
                                                                        10),
                                                          ),
                                                        ),
                                                        child: const Text(
                                                            "Convert",
                                                            style: TextStyle(
                                                              color:
                                                                  Colors.white,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w600,
                                                            )),
                                                      ),

                                                    /// Re-Order Button (only if converted)
                                                    if (_isConverted)
                                                      ElevatedButton(
                                                        onPressed: () =>
                                                            _showSecondConvertConfirmationDialog(),
                                                        style: ElevatedButton
                                                            .styleFrom(
                                                          backgroundColor:
                                                              Colors.blue,
                                                          padding:
                                                              const EdgeInsets
                                                                  .symmetric(
                                                                  horizontal:
                                                                      16,
                                                                  vertical: 10),
                                                          elevation: 0,
                                                          shape:
                                                              RoundedRectangleBorder(
                                                            borderRadius:
                                                                BorderRadius
                                                                    .circular(
                                                                        10),
                                                          ),
                                                        ),
                                                        child: const Text(
                                                            "Re-Order",
                                                            style: TextStyle(
                                                              color:
                                                                  Colors.white,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w600,
                                                            )),
                                                      ),

                                                    /// Close Switch
                                                    Row(
                                                      children: [
                                                        Text("Close",
                                                            style: TextStyle(
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w600,
                                                                color: _C
                                                                    .textPrimary,
                                                                fontSize: 13)),
                                                        const SizedBox(
                                                            width: 4),
                                                        Switch(
                                                          value:
                                                              _closeToggleValue,
                                                          onChanged: (value) =>
                                                              _showCloseConfirmationDialog(
                                                                  value),
                                                          activeColor: _C.brand,
                                                        ),
                                                      ],
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ),

                                            const SizedBox(width: 12.0),

                                            /// End Visit Button (Right side)
                                            Container(
                                              decoration: BoxDecoration(
                                                color: isCapturedImage
                                                    ? _C.brand
                                                    : Colors.grey.shade400,
                                                borderRadius:
                                                    BorderRadius.circular(12),
                                              ),
                                              child: isEndingVisit
                                                  ? const Padding(
                                                      padding:
                                                          EdgeInsets.all(8),
                                                      child: SizedBox(
                                                        width: 24,
                                                        height: 24,
                                                        child:
                                                            CircularProgressIndicator(
                                                          strokeWidth: 2.5,
                                                          color: Colors.white,
                                                        ),
                                                      ),
                                                    )
                                                  : IconButton(
                                                      icon: const Icon(
                                                        Icons.exit_to_app,
                                                        color: Colors.white,
                                                      ),
                                                      onPressed: isCapturedImage
                                                          ? _showConfirmationDialog
                                                          : null,
                                                      tooltip: 'End Visit',
                                                    ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              )),
                          const SizedBox(height: 8.0),
                          Container(
                            decoration: BoxDecoration(
                              color: _C.surface,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                  color: Colors.grey.withOpacity(0.15)),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withOpacity(0.02),
                                  blurRadius: 10,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(10.0),
                              height: 600,
                              child: (!isPinUpdated)
                                  ? _buildGpUpdateWidget()
                                  : (isCapturedImage
                                      ? IHBTabView()
                                      : _buildImageCaptureWidget()),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
      ),
    );
  }
}





