import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:test/config/url.dart';

class NewInfluencersVisitForm extends StatefulWidget {
  @override
  _NewInfluencersVisitFormState createState() =>
      _NewInfluencersVisitFormState();
}

class _NewInfluencersVisitFormState extends State<NewInfluencersVisitForm> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController influencerNameController =
      TextEditingController();

  final TextEditingController proprietorNameController =
      TextEditingController();
  final TextEditingController contactController = TextEditingController();
  final TextEditingController remarksController = TextEditingController();
  DateTime? selectedDate;
  DateTime? selectedBirthday;
  DateTime? selectedAnniversary;
  String? selectedInfluencerType;
  int maxSelection = 0;

  // Zone and GP related variables
  List<Map<String, dynamic>> zones = [];
  String? selectedZone;
  int? selectedZoneId;
  List<Map<String, dynamic>> gps = [];
  String? selectedGP;

  final FlutterSecureStorage _secureStorage = FlutterSecureStorage();
  bool _isSubmitting = false; // Added to track submission state

  @override
  void initState() {
    super.initState();
    _fetchZones();
  }

  Future<void> _fetchZones() async {
    String? userId = await _secureStorage.read(key: 'user_id');
    String? token = await _secureStorage.read(key: 'token');

    final response = await http.post(
      Uri.parse('$baseUrl/fetch-new-customer-zones'),
      headers: {
          'X-App-Version': '2.1.1',
        'Authorization': 'Bearer $token',
      },
      body: {
        'user_id': userId ?? '',
      },
    );

    if (response.statusCode == 200) {
      final data = json.decode(response.body);
      if (data['success']) {
        setState(() {
          zones = List<Map<String, dynamic>>.from(data['data']);
        });
      } else {
        print("Failed to fetch zones: ${data['message']}");
      }
    } else {
      print("Failed to fetch zones. Status Code: ${response.statusCode}");
    }
  }

  Future<void> _fetchGPs(int zoneId) async {
    String? token = await _secureStorage.read(key: 'token');

    final response = await http.post(
      Uri.parse('$baseUrl/fetch-new-customer-gps'),
      headers: {
          'X-App-Version': '2.1.1',
        'Authorization': 'Bearer $token',
      },
      body: {
        'zone_id': zoneId.toString(),
      },
    );

    if (response.statusCode == 200) {
      final data = json.decode(response.body);
      if (data['success']) {
        setState(() {
          gps = List<Map<String, dynamic>>.from(data['data']);
          selectedGP = null; // Reset selected GP when zone changes
        });
      } else {
        print("Failed to fetch GPs: ${data['message']}");
      }
    } else {
      print("Failed to fetch GPs. Status Code: ${response.statusCode}");
    }
  }

  // Location permission handler
  Future<bool> _handleLocationPermission() async {
    bool serviceEnabled;
    LocationPermission permission;

    serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
              'Location services are disabled. Please enable the services'),
          backgroundColor: Colors.orange,
        ),
      );
      return false;
    }

    permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Location permissions are denied'),
            backgroundColor: Colors.red,
          ),
        );
        return false;
      }
    }

    if (permission == LocationPermission.deniedForever) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Location permissions are permanently denied'),
          backgroundColor: Colors.red,
        ),
      );
      return false;
    }

    return true;
  }

  void _submitForm() async {
    if (_formKey.currentState!.validate()) {
      setState(() {
        _isSubmitting = true;
      });

      try {
        // Get location permission and current position
        bool hasPermission = await _handleLocationPermission();
        if (!hasPermission) {
          setState(() {
            _isSubmitting = false;
          });
          return;
        }

        // Get current position
        Position position = await Geolocator.getCurrentPosition(
            desiredAccuracy: LocationAccuracy.high);

        String? userId = await _secureStorage.read(key: 'user_id');
        String? token = await _secureStorage.read(key: 'token');

        final formData = {
          'user_id': userId,
          'name_of_firm': "",
          'prop_name': influencerNameController.text,
          'contact_no': contactController.text,
          'remarks': remarksController.text,
          'next_visit': selectedDate?.toIso8601String().split('T').first ?? '',
          'dob': selectedBirthday?.toIso8601String().split('T').first ?? '',
          'aniversary': selectedAnniversary?.toIso8601String().split('T').first,
          'block': selectedZoneId?.toString() ?? '',
          'gp': selectedGP ?? '',
          'cust_type': maxSelection.toString(),
          'lati': position.latitude.toString(),
          'longi': position.longitude.toString(),
        };

        print("FORM_DATA ## $formData");

        final response = await http.post(
          Uri.parse('$baseUrl/add-new-customer'),
          headers: {
          'X-App-Version': '2.1.1',
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
          },
          body: json.encode(formData),
        );

        setState(() {
          _isSubmitting = false;
        });

        if (response.statusCode == 200) {
          final responseData = json.decode(response.body);
          if (responseData['success']) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(responseData['message']),
                backgroundColor: Colors.green,
              ),
            );
            Navigator.pop(context, true);
          } else {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(responseData['message'] ?? 'Submission failed'),
                backgroundColor: Colors.red,
              ),
            );
          }
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Error: ${response.statusCode}'),
              backgroundColor: Colors.red,
            ),
          );
        }
      } catch (e) {
        setState(() {
          _isSubmitting = false;
        });
      }
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Please fill in all required fields'),
          backgroundColor: Colors.orange,
        ),
      );
    }
  }

  Future<void> _pickDate({required Function(DateTime?) onDatePicked}) async {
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
      onDatePicked(picked);
    }
  }

  Future<void> pickDateForNextVisit({
    required BuildContext context,
    required Function(DateTime?) onDatePicked,
  }) async {
    print("next visit called");
    DateTime? picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime
          .now(), // Set firstDate to today to prevent selecting previous dates
      lastDate: DateTime.now().add(
        Duration(days: 365),
      ),
    );

    if (picked != null) {
      onDatePicked(picked);
    }
  }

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

  Widget _buildDropdown<T>({
    required String? value,
    required String label,
    required List<String> items,
    required IconData icon,
    required Function(String?) onChanged,
  }) {
    return DropdownButtonFormField<String>(
      decoration: _inputDecoration(label, icon).copyWith(
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      ),
      items: items.map((item) {
        return DropdownMenuItem(
          value: item,
          child: Text(item, style: const TextStyle(fontSize: 14)),
        );
      }).toList(),
      onChanged: onChanged,
      validator: (val) => val == null ? 'Please select $label' : null,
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

  Widget _buildDateField({
    required String label,
    required DateTime? selectedDate,
    required BuildContext context,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: () {
        if (label == 'Next Visit') {
          pickDateForNextVisit(
            context: context,
            onDatePicked: (pickedDate) {
              if (pickedDate != null) {
                onTap(); // Call the provided callback to handle the selected date
              }
            },
          );
        } else {
          onTap();
        }
      },
      child: AbsorbPointer(
        child: TextFormField(
          decoration: _inputDecoration(label, Icons.calendar_today),
          controller: TextEditingController(
            text: selectedDate != null
                ? "${selectedDate.toLocal()}".split(' ')[0]
                : '',
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('New Influencer Visit', style: TextStyle(
          fontSize: 16)),
        backgroundColor: const Color(0xffDD2026),
        elevation: 0,
        centerTitle: true,
        iconTheme: const IconThemeData(color: Colors.white),
        titleTextStyle: const TextStyle(
          color: Colors.white,
          fontSize: 18,
          fontWeight: FontWeight.w600,
        ),
      ),
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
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
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildSectionHeader('Influencer Details'),
                        _buildDropdown(
                          value: selectedInfluencerType,
                          label: 'Select Influencers Type',
                          icon: Icons.group,
                          items: ['Engineer', 'Mason', 'Contractor'],
                          onChanged: (value) {
                            setState(() {
                              selectedInfluencerType = value;
                              if (value == 'Engineer') {
                                maxSelection = 3;
                              } else if (value == 'Mason') {
                                maxSelection = 4;
                              } else if (value == 'Contractor') {
                                maxSelection = 5;
                              }
                            });
                          },
                        ),
                        const SizedBox(height: 16.0),
                        _buildTextField(
                          controller: influencerNameController,
                          label: 'Name of Influencer',
                          icon: Icons.person,
                          validator: (value) {
                            if (value == null || value.isEmpty) {
                              return 'Please enter Influencer name';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 16.0),
                        _buildTextField(
                          controller: contactController,
                          label: 'Contact No.',
                          keyboardType: TextInputType.phone,
                          icon: Icons.contact_phone,
                          validator: (value) {
                            if (value == null || value.isEmpty) {
                              return 'Please enter the contact number';
                            }
                            if (int.tryParse(value) == null) {
                              return 'Please enter a valid number';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 16.0),
                        DropdownButtonFormField<String>(
                          decoration: _inputDecoration('Select Block', Icons.location_on).copyWith(
                            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                          ),
                          items: zones.map((zone) {
                            return DropdownMenuItem(
                              value: zone['zone_id'].toString(),
                              child: Text(zone['zone_name'], style: const TextStyle(fontSize: 14)),
                            );
                          }).toList(),
                          onChanged: (value) {
                            setState(() {
                              selectedZone = value;
                              selectedZoneId = int.parse(value!);
                              _fetchGPs(selectedZoneId!);
                            });
                          },
                          validator: (value) =>
                              value == null ? 'Please select a zone' : null,
                        ),
                        const SizedBox(height: 16.0),
                        DropdownButtonFormField<String>(
                          decoration: _inputDecoration('Select GP/MC', Icons.location_city).copyWith(
                            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                          ),
                          items: gps.map((gp) {
                            return DropdownMenuItem(
                              value: gp['gp_id'].toString(),
                              child: Text(gp['gp_name'], style: const TextStyle(fontSize: 14)),
                            );
                          }).toList(),
                          value: selectedGP,
                          onChanged: selectedZone == null
                              ? null
                              : (value) {
                                  setState(() {
                                    selectedGP = value;
                                  });
                                },
                          validator: (value) =>
                              value == null ? 'Please select a GP' : null,
                        ),
                        const SizedBox(height: 16.0),
                        _buildTextField(
                          controller: remarksController,
                          label: 'Remarks',
                          icon: Icons.edit_note,
                        ),
                        const SizedBox(height: 16.0),
                        _buildDateField(
                          label: 'Birthday',
                          selectedDate: selectedBirthday,
                          onTap: () => _pickDate(
                            onDatePicked: (date) =>
                                setState(() => selectedBirthday = date),
                          ),
                          context: context,
                        ),
                        const SizedBox(height: 16.0),
                        _buildDateField(
                          label: 'Anniversary',
                          selectedDate: selectedAnniversary,
                          onTap: () => _pickDate(
                            onDatePicked: (date) =>
                                setState(() => selectedAnniversary = date),
                          ),
                          context: context,
                        ),
                        const SizedBox(height: 16.0),
                        _buildDateField(
                          label: 'Next Visit',
                          selectedDate: selectedDate,
                          onTap: () => pickDateForNextVisit(
                            onDatePicked: (date) =>
                                setState(() => selectedDate = date),
                            context: context,
                          ),
                          context: context,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 20),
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
}
