import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:geolocator/geolocator.dart';
import 'package:test/config/url.dart';

class NewCustomerVisitForm extends StatefulWidget {
  const NewCustomerVisitForm({super.key});

  @override
  _NewCustomerVisitFormState createState() => _NewCustomerVisitFormState();
}

class _NewCustomerVisitFormState extends State<NewCustomerVisitForm> {
  final _formKey = GlobalKey<FormState>();
  bool _isSubmitting = false;

  final TextEditingController dealerFirmController = TextEditingController();
  final TextEditingController proprietorNameController =
      TextEditingController();
  final TextEditingController contactController = TextEditingController();
  final TextEditingController remarksController = TextEditingController();
  final TextEditingController birthdayController = TextEditingController();
  final TextEditingController anniversaryController = TextEditingController();
  final TextEditingController nextVisitController = TextEditingController();
  final List<String> customerTypes = ['Dealer', 'Retailer'];
  String? selectedCustomerType;
  final storage = const FlutterSecureStorage();
  List<Map<String, dynamic>> zones = [];
  String? selectedZone;
  List<Map<String, dynamic>> gps = [];
  String? selectedGp;

  List<Map<String, dynamic>> tmtBrands = [];
  List<Map<String, dynamic>> cementBrands = [];
  Map<String, TextEditingController> tmtVolumeControllers = {};
  Map<String, TextEditingController> cementVolumeControllers = {};

  @override
  void initState() {
    super.initState();
    fetchZones();
    fetchBrands();
  }

  @override
  void dispose() {
    dealerFirmController.dispose();
    proprietorNameController.dispose();
    contactController.dispose();
    birthdayController.dispose();
    anniversaryController.dispose();

    super.dispose();
  }

  Future<Position?> _getCurrentLocation(BuildContext context) async {
    try {
      // Check location permission
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          throw Exception('Location permission denied');
        }
      }

      if (permission == LocationPermission.deniedForever) {
        throw Exception(
            'Location permissions are permanently denied. Please enable them in settings.');
      }

      // Check if location service is enabled
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        throw Exception(
            'Location services are disabled. Please enable location services.');
      }

      // Get current position
      Position position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );

      return position;
    } catch (e) {
      _showErrorDialog('Error getting location: $e');
      return null;
    }
  }

  Future<void> fetchZones() async {
    try {
      String? userId = await storage.read(key: "user_id");
      String? token = await storage.read(key: "token");

      if (userId == null || token == null) {
        throw Exception("User ID or Token is missing.");
      }

      final response = await http.post(
        Uri.parse("$baseUrl/fetch-new-customer-zones"),
        headers: {
          'X-App-Version': '2.1.1',
          "Authorization": "Bearer $token",
          "Content-Type": "application/json",
        },
        body: jsonEncode({"user_id": userId}),
      );

      if (response.statusCode == 200) {
        final Map<String, dynamic> responseData = json.decode(response.body);
        if (responseData["success"] == true) {
          setState(() {
            zones = List<Map<String, dynamic>>.from(responseData["data"]);
          });
        } else {
          throw Exception(responseData["message"]);
        }
      } else {
        throw Exception(
            "Failed to fetch zones. Status code: ${response.statusCode}");
      }
    } catch (error) {
      _showErrorDialog("Failed to fetch zones: $error");
    }
  }

  Future<void> fetchGps(String zoneId) async {
    try {
      String? token = await storage.read(key: "token");

      if (token == null) {
        throw Exception("Token is missing.");
      }

      final response = await http.post(
        Uri.parse("$baseUrl/fetch-new-customer-gps"),
        headers: {
          'X-App-Version': '2.1.1',
          "Authorization": "Bearer $token",
          "Content-Type": "application/json",
        },
        body: jsonEncode({"zone_id": zoneId}),
      );

      if (response.statusCode == 200) {
        final Map<String, dynamic> responseData = json.decode(response.body);
        if (responseData["success"] == true) {
          setState(() {
            gps = List<Map<String, dynamic>>.from(responseData["data"]);
            selectedGp = null; // Reset selected GP
          });
        } else {
          throw Exception(responseData["message"]);
        }
      } else {
        throw Exception(
            "Failed to fetch GPS. Status code: ${response.statusCode}");
      }
    } catch (error) {
      _showErrorDialog("Failed to fetch GPS: $error");
    }
  }

  Future<void> fetchBrands() async {
    try {
      String? token = await storage.read(key: "token");
      if (token == null) {
        throw Exception("Token is missing.");
      }

      final response = await http.post(
        Uri.parse("$baseUrl/fetch-other-brands"),
        headers: {
          'X-App-Version': '2.1.1',
          "Authorization": "Bearer $token",
          "Content-Type": "application/json",
        },
      );

      if (response.statusCode == 200) {
        final Map<String, dynamic> responseData = json.decode(response.body);
        print("responseData for fetchBrands $responseData");
        if (responseData["success"] == true) {
          setState(() {
            tmtBrands =
                List<Map<String, dynamic>>.from(responseData["data"]["tmt"]);
            cementBrands =
                List<Map<String, dynamic>>.from(responseData["data"]["cement"]);

            // Initialize controllers for each brand
            tmtVolumeControllers.clear();
            cementVolumeControllers.clear();

            for (var brand in tmtBrands) {
              tmtVolumeControllers[brand['brand_name']] =
                  TextEditingController();
            }

            for (var brand in cementBrands) {
              cementVolumeControllers[brand['brand_name']] =
                  TextEditingController();
            }
          });
        } else {
          throw Exception(responseData["message"]);
        }
      } else {
        throw Exception(
            "Failed to fetch brands. Status code: ${response.statusCode}");
      }
    } catch (error) {
      _showErrorDialog("Failed to fetch brands: $error");
    }
  }

  Future<void> _submitForm() async {
    if (_formKey.currentState!.validate()) {
      try {
        setState(() {
          _isSubmitting = true;
        });

        // Get current location first
        Position? position = await _getCurrentLocation(context);

        if (position == null) {
          setState(() {
            _isSubmitting = false;
          });
          return;
        }

        // Get user_id and token from storage
        String? userId = await storage.read(key: "user_id");
        String? token = await storage.read(key: "token");

        if (userId == null || token == null) {
          throw Exception("User ID or token is missing");
        }

        // Validate TMT brands
        bool isTmtVolumeEmpty = true;
        for (var brand in tmtBrands) {
          String brandName = brand['brand_name'];
          String volume = tmtVolumeControllers[brandName]?.text ?? '';
          if (volume.isNotEmpty) {
            isTmtVolumeEmpty = false;
            break; // Exit early if at least one value is found
          }
        }

        if (isTmtVolumeEmpty) {
          showDialog(
            context: context,
            builder: (BuildContext context) {
              return AlertDialog(
                title: const Text(
                  'Alert',
                  style: TextStyle(color: Colors.red),
                ),
                content: const Text(
                  'Please provide at least one value for TMT.',
                  style: TextStyle(color: Colors.red),
                ),
                actions: [
                  TextButton(
                    child: const Text('OK'),
                    onPressed: () {
                      Navigator.pop(context);
                    },
                  ),
                ],
              );
            },
          );
          setState(() {
            _isSubmitting = false;
          });
          return;
        }

        // Get zone, GP, and block IDs
        int? zoneId;
        int? gpId;
        int? blockId;

        // Find the selected zone data
        if (selectedZone != null) {
          final selectedZoneData = zones.firstWhere(
            (zone) => zone["zone_name"] == selectedZone,
            orElse: () => {},
          );

          // Print zone data for debugging
          print('Selected Zone Data: $selectedZoneData');

          if (selectedZoneData.isNotEmpty) {
            zoneId = selectedZoneData["district_id"];
            if (selectedZoneData["district_id"] != null) {
              blockId =
                  int.tryParse(selectedZoneData["district_id"].toString());
              print('Parsed Block ID: $blockId'); // Debug print
            }
          }
        }

        // Find the selected GP data
        if (selectedGp != null) {
          final selectedGpData = gps.firstWhere(
            (gp) => gp["gp_name"] == selectedGp,
            orElse: () => {},
          );

          if (selectedGpData.isNotEmpty && selectedGpData["gp_id"] != null) {
            gpId = int.tryParse(selectedGpData["gp_id"].toString());
          }
        }

        // Prepare other brand data
        List<Map<String, dynamic>> otherBrandData = [];

        // Add TMT brand volumes
        for (var brand in tmtBrands) {
          String brandName = brand['brand_name'];
          String volume = tmtVolumeControllers[brandName]?.text ?? '';
          if (volume.isNotEmpty) {
            otherBrandData.add({
              "other_brand_id": brand['other_brand_id'],
              "current_brand_type": int.parse(brand['brand_type']),
              "lifting": volume.isEmpty ? 0 : double.parse(volume)
            });
          }
        }

        // Add Cement brand volumes
        for (var brand in cementBrands) {
          String brandName = brand['brand_name'];
          String volume = cementVolumeControllers[brandName]?.text ?? '';
          if (volume.isNotEmpty) {
            otherBrandData.add({
              "other_brand_id": brand['other_brand_id'],
              "current_brand_type": int.parse(brand['brand_type']),
              "lifting": volume.isEmpty ? 0 : double.parse(volume)
            });
          }
        }

        // Create the final form data object
        final Map<String, dynamic> formData = {
          "cust_type": selectedCustomerType == 'Dealer' ? 1 : 2,
          "name_of_firm": dealerFirmController.text,
          "prop_name": proprietorNameController.text,
          "contact_no": int.tryParse(contactController.text) ?? 0,
          "block": blockId,
          "gp": gpId,
          "dob": birthdayController.text.isNotEmpty
              ? birthdayController.text
              : null,
          "aniversary": anniversaryController.text.isNotEmpty
              ? anniversaryController.text
              : null,
          "user_id": int.parse(userId),
          "next_visit": nextVisitController.text.isNotEmpty
              ? nextVisitController.text
              : null,
          "remarks":
              remarksController.text.isNotEmpty ? remarksController.text : null,
          "lati": position.latitude,
          "longi": position.longitude,
          "other_brand_data": otherBrandData,
        };

        print('\nRaw JSON Data:');
        print(json.encode(formData));

        // Send the data to API
        final response = await http.post(
          Uri.parse('$baseUrl/add-new-customer'),
          headers: {
          'X-App-Version': '2.1.1',
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $token',
          },
          body: json.encode(formData),
        );

        setState(() {
          _isSubmitting = false;
        });

        if (response.statusCode == 200) {
          final responseData = json.decode(response.body);

          print("response For newCustomer form ## $responseData");
          if (responseData['success'] == true) {
            // Show success snackbar and navigate back
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(responseData['message']),
                backgroundColor: Colors.green,
                duration: const Duration(seconds: 2),
                behavior: SnackBarBehavior.floating,
                margin: const EdgeInsets.all(16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            );

            // Navigate back after a short delay to allow the snackbar to be seen
            Future.delayed(const Duration(seconds: 2), () {
              Navigator.pop(context, true);
            });
          } else {
            throw Exception(
                responseData['message'] ?? 'Failed to add customer');
          }
        } else {
          throw Exception(
              'Failed to add customer. Status: ${response.statusCode}');
        }
      } catch (e) {
        setState(() {
          _isSubmitting = false;
        });

        // Show error in Snackbar
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('$e'),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
            margin: const EdgeInsets.all(16),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
        );
      }
    }
  }

  void _showErrorDialog(String message) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Error"),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("OK"),
          ),
        ],
      ),
    );
  }

  Future<void> _selectDate(
      BuildContext context, TextEditingController controller) async {
    final currentYear = DateTime.now().year;

    DateTime? picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime(
          1940), // Set firstDate to today to prevent selecting previous dates
      lastDate: DateTime(currentYear, 12, 31),
      selectableDayPredicate: (DateTime date) {
        return date.isBefore(DateTime.now()) &&
            date.year <=
                DateTime.now()
                    .year; // Only allow dates in the past and years up to the current year
      },
    );

    if (picked != null) {
      setState(() {
        controller.text = "${picked.toLocal()}".split(' ')[0];
      });
    }
  }

  Future<void> _selectDateForNextVisit(
      BuildContext context, TextEditingController controller) async {
    DateTime? picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(
        const Duration(days: 365),
      ),
    );

    if (picked != null) {
      setState(() {
        controller.text = "${picked.toLocal()}".split(' ')[0];
      });
    }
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
        borderSide: const BorderSide(color: Color(0xffDD2026), width: 1.5),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        title: const Text('New Customer Visit', style: TextStyle(
          fontSize: 16)),
        backgroundColor: const Color(0xffDD2026),
        elevation: 0,
        centerTitle: true,
        iconTheme: const IconThemeData(color: Colors.white),
        titleTextStyle: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.3,
          fontSize: 20,
        ),
      ),
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            children: [
              // ── Main Form Card ──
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
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildSectionHeader('Customer Details'),
                        _buildDropdown<String>(
                          value: selectedCustomerType,
                          label: 'Select Customer Type',
                          items: customerTypes,
                          icon: Icons.person_outline,
                          onChanged: (value) {
                            setState(() {
                              selectedCustomerType = value;
                            });
                          },
                        ),
                        const SizedBox(height: 16.0),
                        _buildTextField(
                          controller: dealerFirmController,
                          label: 'Name of Firm',
                          icon: Icons.business,
                          validator: (value) {
                            if (value == null || value.isEmpty) {
                              return 'Please enter the dealer firm name';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 16.0),
                        _buildTextField(
                          controller: proprietorNameController,
                          label: 'Proprietor Name',
                          icon: Icons.person,
                          validator: (value) {
                            if (value == null || value.isEmpty) {
                              return 'Please enter the proprietor name';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 16.0),
                        if (zones.isNotEmpty)
                          _buildDropdown<String>(
                            value: selectedZone,
                            label: 'Select Block',
                            icon: Icons.map_outlined,
                            items: zones
                                .map((zone) => zone["zone_name"] as String)
                                .toList(),
                            onChanged: (value) {
                              setState(() {
                                selectedZone = value;
                                selectedGp = null; // Reset GP
                              });
                              final selectedZoneData = zones.firstWhere(
                                (zone) => zone["zone_name"] == value,
                              );
                              fetchGps(selectedZoneData["zone_id"].toString());
                            },
                          ),
                        const SizedBox(height: 16.0),
                        if (gps.isNotEmpty)
                          _buildDropdown<String>(
                            value: selectedGp,
                            label: 'Select GP/MC',
                            icon: Icons.location_on_outlined,
                            items: gps
                                .map((gp) => gp["gp_name"] as String)
                                .toList(),
                            onChanged: (value) {
                              setState(() {
                                selectedGp = value;
                              });
                            },
                          ),
                        const SizedBox(height: 16.0),
                        _buildTextField(
                          controller: contactController,
                          label: 'Contact No.',
                          icon: Icons.contact_phone,
                          keyboardType: TextInputType.phone,
                          validator: (value) {
                            if (value == null || value.isEmpty) {
                              return 'Please enter the Contact No.';
                            }
                            if (int.tryParse(value) == null) {
                              return 'Please enter a valid number';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 16.0),
                        _buildTextField(
                          controller: remarksController,
                          label: 'Remarks.',
                          icon: Icons.border_color_outlined,
                        ),
                        const SizedBox(height: 16.0),
                        _buildDateField(
                          controller: birthdayController,
                          label: 'Birthday',
                          icon: Icons.calendar_month,
                        ),
                        const SizedBox(height: 16.0),
                        _buildDateField(
                          controller: anniversaryController,
                          label: 'Anniversary',
                          icon: Icons.calendar_month,
                        ),
                        const SizedBox(height: 16.0),
                        _buildDateField(
                          controller: nextVisitController,
                          label: 'Next Visit',
                          icon: Icons.calendar_month,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // ── Brands Section ──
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
                      _buildSectionHeader('Brand Volumes (MT)'),
                      const SizedBox(height: 8.0),
                      Text(
                        'Currently working with TMT brands',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: Colors.grey.shade800,
                        ),
                      ),
                      const SizedBox(height: 12.0),
                      ListView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: tmtBrands.length,
                        itemBuilder: (context, index) {
                          final brandName = tmtBrands[index]['brand_name'];
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 12.0),
                            child: Row(
                              children: [
                                Expanded(
                                  flex: 2,
                                  child: Text(
                                    brandName ?? '',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w500,
                                      color: Colors.grey.shade700,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 16.0),
                                Expanded(
                                  flex: 3,
                                  child: TextFormField(
                                    controller: tmtVolumeControllers[brandName],
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                            decimal: true),
                                    decoration: InputDecoration(
                                      isDense: true,
                                      contentPadding: const EdgeInsets.symmetric(
                                          horizontal: 12, vertical: 12),
                                      border: OutlineInputBorder(
                                        borderRadius:
                                            BorderRadius.circular(8.0),
                                        borderSide: BorderSide(
                                            color: Colors.grey.shade300),
                                      ),
                                      enabledBorder: OutlineInputBorder(
                                        borderRadius:
                                            BorderRadius.circular(8.0),
                                        borderSide: BorderSide(
                                            color: Colors.grey.shade300),
                                      ),
                                      focusedBorder: OutlineInputBorder(
                                        borderRadius:
                                            BorderRadius.circular(8.0),
                                        borderSide: const BorderSide(
                                            color: Color(0xffDD2026),
                                            width: 1.5),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                      const Divider(height: 24),
                      Text(
                        'Currently working with CEMENT brands',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: Colors.grey.shade800,
                        ),
                      ),
                      const SizedBox(height: 12.0),
                      ListView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: cementBrands.length,
                        itemBuilder: (context, index) {
                          final brandName = cementBrands[index]['brand_name'];
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 12.0),
                            child: Row(
                              children: [
                                Expanded(
                                  flex: 2,
                                  child: Text(
                                    brandName ?? '',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w500,
                                      color: Colors.grey.shade700,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 16.0),
                                Expanded(
                                  flex: 3,
                                  child: TextFormField(
                                    enableInteractiveSelection: false,
                                    controller:
                                        cementVolumeControllers[brandName],
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                            decimal: true),
                                    decoration: InputDecoration(
                                      isDense: true,
                                      contentPadding: const EdgeInsets.symmetric(
                                          horizontal: 12, vertical: 12),
                                      border: OutlineInputBorder(
                                        borderRadius:
                                            BorderRadius.circular(8.0),
                                        borderSide: BorderSide(
                                            color: Colors.grey.shade300),
                                      ),
                                      enabledBorder: OutlineInputBorder(
                                        borderRadius:
                                            BorderRadius.circular(8.0),
                                        borderSide: BorderSide(
                                            color: Colors.grey.shade300),
                                      ),
                                      focusedBorder: OutlineInputBorder(
                                        borderRadius:
                                            BorderRadius.circular(8.0),
                                        borderSide: const BorderSide(
                                            color: Color(0xffDD2026),
                                            width: 1.5),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 20),

              // ── Submit Button ──
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _isSubmitting ? null : _submitForm,
                  icon: _isSubmitting
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2,
                          ),
                        )
                      : const Icon(Icons.send, color: Colors.white),
                  label: _isSubmitting
                      ? const Text(
                          "Submitting...",
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                          ),
                        )
                      : const Text(
                          "Submit",
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                          ),
                        ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xffDD2026),
                    padding: const EdgeInsets.symmetric(vertical: 16),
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

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    TextInputType? keyboardType,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      enableInteractiveSelection: false,
      keyboardType: keyboardType,
      decoration: _inputDecoration(label, icon),
      validator: validator,
    );
  }

  Widget _buildDropdown<T>({
    required String? value,
    required String label,
    required List<String> items,
    required IconData icon,
    required Function(String?) onChanged,
  }) {
    return DropdownButtonFormField<String>(
      value: value,
      decoration: _inputDecoration(label, icon).copyWith(
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      ),
      items: items.map((item) {
        return DropdownMenuItem(
          value: item,
          child: Text(item),
        );
      }).toList(),
      onChanged: onChanged,
      validator: (val) {
        if (val == null || val.isEmpty) {
          return 'Please select $label';
        }
        return null;
      },
      icon: const Icon(Icons.arrow_drop_down, color: Colors.grey),
    );
  }

  Widget _buildDateField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
  }) {
    return GestureDetector(
      onTap: () {
        if (label == 'Next Visit') {
          _selectDateForNextVisit(context, controller);
        } else {
          _selectDate(context, controller);
        }
      },
      child: AbsorbPointer(
        child: _buildTextField(
          controller: controller,
          label: label,
          icon: icon,
        ),
      ),
    );
  }
}
