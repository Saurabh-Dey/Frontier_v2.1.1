import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:dropdown_button2/dropdown_button2.dart';
import 'package:test/screens/Visits/Customer/visitCustomerForm.dart';
import 'package:provider/provider.dart';
import 'package:test/providers/visit_provider.dart';
import 'package:test/config/url.dart';

class NewLead extends StatefulWidget {
  const NewLead({super.key});

  @override
  _NewLeadState createState() => _NewLeadState();
}

class _NewLeadState extends State<NewLead> {
  final _storage = FlutterSecureStorage();
  final String visitActivityKey = "influencer_visit_activity";
  final _formKey = GlobalKey<FormState>();
  final TextEditingController ihbNameController = TextEditingController();
  final TextEditingController contactController = TextEditingController();
  final TextEditingController tmtRequiredController = TextEditingController();
  final TextEditingController siteAreaController = TextEditingController();

  // Search controllers for dropdowns
  final TextEditingController professionSearchController =
      TextEditingController();
  final TextEditingController constructionSearchController =
      TextEditingController();
  final TextEditingController blockSearchController = TextEditingController();
  final TextEditingController statusSearchController = TextEditingController();

  late Future<List<dynamic>> _blocksFuture;
  int? selectedBlock;
  String? selectedConstructionType;
  String? selectedSiteStatus;
  String? selectedIhbProfession;
  bool _isSubmitting = false;

  final List<String> constructionTypes = [
    'Residential',
    'Commercial',
    'Industrial',
    'Institutional',
    'Infrastructural',
    'Educational',
    'Assembly',
    'Storage',
  ];

  final List<String> siteStatuses = [
    'Layout',
    'Excavation',
    'Foundation',
    'Tie Beam',
    'Plinth Level',
    'GF Lintel Level',
    'GF Slab Level',
    'FF Lintel Level',
    'FF Slab Level',
    'SF Lintel Level'
  ];

  final List<String> ihbProfessions = [
    'Engineer',
    'Doctor',
    'Professor',
    'Advocate',
    'Teacher',
    'Service Holder',
    'Farmer',
    'Army',
    'Nurse',
    'Business Person',
    'Other'
  ];

  @override
  void initState() {
    super.initState();
    _blocksFuture = fetchUserBlocks();
  }

  @override
  void dispose() {
    professionSearchController.dispose();
    constructionSearchController.dispose();
    blockSearchController.dispose();
    statusSearchController.dispose();
    ihbNameController.dispose();
    contactController.dispose();
    tmtRequiredController.dispose();
    siteAreaController.dispose();
    super.dispose();
  }

  Future<List<dynamic>> fetchUserBlocks() async {
    try {
      String? token = await _storage.read(key: 'token');
      String? userId = await _storage.read(key: 'user_id');

      if (token == null || userId == null) {
        throw Exception("Token or User ID not found");
      }

      Map<String, String> body = {'user_id': userId};

      final response = await http.post(
        Uri.parse('$baseUrl/user-blocks'),
        headers: {
          'X-App-Version': '2.1.1',
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode(body),
      );

      if (response.statusCode == 200) {
        final Map<String, dynamic> responseData = jsonDecode(response.body);
        print("BLOCKS DATA for new lead ##$responseData");
        if (responseData['success']) {
          return responseData['data'];
        } else {
          throw Exception(responseData['message'] ?? "Failed to fetch blocks");
        }
      } else {
        throw Exception("Failed to load data: ${response.reasonPhrase}");
      }
    } catch (e) {
      print("Error fetching blocks: $e");
      return [];
    }
  }

  Future<void> _addVisitActivity(String activity) async {
    print("Adding visit activity: $activity");
    try {
      String? existingActivities = await _storage.read(key: visitActivityKey);
      List<String> activities = existingActivities != null
          ? List<String>.from(jsonDecode(existingActivities))
          : [];

      if (!activities.contains(activity)) {
        activities.add(activity);
        await _storage.write(
            key: visitActivityKey, value: jsonEncode(activities));
        print("Successfully added activity: $activity");
      }
    } catch (e) {
      print("Error saving visit activity: $e");
    }
  }

  Future<void> submitForm() async {
    if (_formKey.currentState!.validate()) {
      setState(() {
        _isSubmitting = true;
      });

      try {
        final visitProvider =
            Provider.of<VisitProvider>(context, listen: false);
        final custId = visitProvider.custId;
        String? token = await _storage.read(key: 'token');
        String? userId = await _storage.read(key: 'user_id');

        if (token == null || custId == null || userId == null) {
          throw Exception("Token, Customer, or User data missing");
        }

        Map<String, dynamic> formData = {
          'influenser_id': custId,
          'customer_contact': contactController.text,
          'customer_name': ihbNameController.text,
          'user_id': userId,
          'site_status': selectedSiteStatus,
          'tmt_required': tmtRequiredController.text,
          'site_area': siteAreaController.text,
          'ihb_proffession': selectedIhbProfession,
          'contruction_type': selectedConstructionType,
          'customer_block': selectedBlock,
          'refered_by': 1
        };

        print("FORMDATA $formData");

        final response = await http.post(
          Uri.parse('$baseUrl/add-ihb'),
          headers: {
            'X-App-Version': '2.1.1',
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $token',
          },
          body: jsonEncode(formData),
        );

        if (response.statusCode == 200) {
          final Map<String, dynamic> responseData = jsonDecode(response.body);
          print("RESPONSE DATA LOAD ## $responseData");
          if (responseData['success']) {
            await _addVisitActivity("Lead taken");

            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(responseData['message']),
                backgroundColor: Colors.green,
              ),
            );

            _formKey.currentState!.reset();

            Navigator.pushReplacement(
              context,
              MaterialPageRoute(
                builder: (context) => VisitCustomerForm(),
              ),
            );
          } else {
            throw Exception(responseData['message'] ?? "Failed to add lead");
          }
        } else {
          throw Exception("Failed to submit data: ${response.reasonPhrase}");
        }
      } catch (e) {
        print("Error submitting form: $e");
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Error: $e")),
        );
      } finally {
        setState(() {
          _isSubmitting = false;
        });
      }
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

  // ── Shared decoration for DropdownButton2 fields ──
  InputDecoration _dropdownDecoration(String label, IconData icon) {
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
      contentPadding: EdgeInsets.zero,
    );
  }

  // ── Shared DropdownButton2 style data ──
  ButtonStyleData get _buttonStyle => ButtonStyleData(
        height: 60,
        padding: EdgeInsets.only(left: 0, right: 10),
      );

  DropdownStyleData get _dropdownStyle => DropdownStyleData(
        maxHeight: 300,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
        ),
      );

  MenuItemStyleData get _menuItemStyle => MenuItemStyleData(height: 50);

  // ── Shared search inner widget builder ──
  Widget _searchInnerWidget(
      TextEditingController controller, String hintText) {
    return Container(
      height: 50,
      padding: EdgeInsets.only(top: 8, bottom: 4, right: 8, left: 8),
      child: TextFormField(
        controller: controller,
        decoration: InputDecoration(
          isDense: true,
          contentPadding:
              EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          hintText: hintText,
          hintStyle: TextStyle(fontSize: 12),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.all(8.0),
        child: Form(
          key: _formKey,
          child: Column(
            children: [
              // ── Personal Details Section ──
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
                      _buildSectionHeader('Personal Details'),
                      TextFormField(
                        controller: ihbNameController,
                        decoration:
                            _inputDecoration('IHB Name', FontAwesomeIcons.user),
                        inputFormatters: [CapitalizeInputFormatter()],
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'Please enter IHB Name';
                          }
                          return null;
                        },
                      ),
                      SizedBox(height: 16),
                      TextFormField(
                        controller: contactController,
                        decoration:
                            _inputDecoration('Contact', FontAwesomeIcons.phone),
                        keyboardType: TextInputType.phone,
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'Please enter Contact';
                          } else if (!RegExp(r'^[0-9]{10}$').hasMatch(value)) {
                            return 'Contact must be exactly 10 digits';
                          }
                          return null;
                        },
                      ),
                      SizedBox(height: 16),
                      // IHB Profession Dropdown with search
                      DropdownButtonFormField2<String>(
                        value: selectedIhbProfession,
                        decoration: _dropdownDecoration(
                            'IHB Profession', FontAwesomeIcons.briefcase),
                        isExpanded: true,
                        hint: Text('Select IHB Profession', style: TextStyle(fontSize: 14)),
                        items: ihbProfessions
                            .map((value) => DropdownMenuItem<String>(
                                  value: value,
                                  child: Text(value),
                                ))
                            .toList(),
                        onChanged: (newValue) =>
                            setState(() => selectedIhbProfession = newValue),
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'Please select IHB Profession';
                          }
                          return null;
                        },
                        buttonStyleData: _buttonStyle,
                        dropdownStyleData: _dropdownStyle,
                        menuItemStyleData: _menuItemStyle,
                        dropdownSearchData: DropdownSearchData(
                          searchController: professionSearchController,
                          searchInnerWidgetHeight: 50,
                          searchInnerWidget: _searchInnerWidget(
                              professionSearchController,
                              'Search profession...'),
                          searchMatchFn: (item, searchValue) => item.value
                              .toString()
                              .toLowerCase()
                              .contains(searchValue.toLowerCase()),
                        ),
                        onMenuStateChange: (isOpen) {
                          if (!isOpen) professionSearchController.clear();
                        },
                      ),
                    ],
                  ),
                ),
              ),

              SizedBox(height: 16),

              // ── Site Details Section ──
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
                      _buildSectionHeader('Site Details'),

                      // Construction Type Dropdown with search
                      DropdownButtonFormField2<String>(
                        value: selectedConstructionType,
                        decoration: _dropdownDecoration(
                            'Construction Type', FontAwesomeIcons.hardHat),
                        isExpanded: true,
                        hint: Text('Select Construction Type', style: TextStyle(fontSize: 14)),
                        items: constructionTypes
                            .map((value) => DropdownMenuItem<String>(
                                  value: value,
                                  child: Text(value),
                                ))
                            .toList(),
                        onChanged: (newValue) => setState(
                            () => selectedConstructionType = newValue),
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'Please select Construction Type';
                          }
                          return null;
                        },
                        buttonStyleData: _buttonStyle,
                        dropdownStyleData: _dropdownStyle,
                        menuItemStyleData: _menuItemStyle,
                        dropdownSearchData: DropdownSearchData(
                          searchController: constructionSearchController,
                          searchInnerWidgetHeight: 50,
                          searchInnerWidget: _searchInnerWidget(
                              constructionSearchController,
                              'Search construction type...'),
                          searchMatchFn: (item, searchValue) => item.value
                              .toString()
                              .toLowerCase()
                              .contains(searchValue.toLowerCase()),
                        ),
                        onMenuStateChange: (isOpen) {
                          if (!isOpen) constructionSearchController.clear();
                        },
                      ),
                      SizedBox(height: 16),

                      // Block Dropdown with search
                      FutureBuilder<List<dynamic>>(
                        future: _blocksFuture,
                        builder: (context, snapshot) {
                          if (snapshot.connectionState ==
                              ConnectionState.waiting) {
                            return Center(
                              child: CircularProgressIndicator(
                                  color: Color(0xffDD2026)),
                            );
                          } else if (snapshot.hasError) {
                            return Center(
                                child: Text("Error: ${snapshot.error}"));
                          } else if (!snapshot.hasData ||
                              snapshot.data!.isEmpty) {
                            return Center(child: Text("No blocks found."));
                          } else {
                            List<dynamic> blocks = snapshot.data!;
                            return DropdownButtonFormField2<int?>(
                              value: selectedBlock,
                              decoration: _dropdownDecoration(
                                  'Block', FontAwesomeIcons.building),
                              isExpanded: true,
                              hint: Text('Select Block', style: TextStyle(fontSize: 14)),
                              items: blocks
                                  .map((value) => DropdownMenuItem<int?>(
                                        value: value['zone_id'] is int
                                            ? value['zone_id']
                                            : int.tryParse(
                                                value['zone_id']?.toString() ??
                                                    '0'),
                                        child:
                                            Text(value['zone_name'] ?? ''),
                                      ))
                                  .toList(),
                              onChanged: (newValue) =>
                                  setState(() => selectedBlock = newValue),
                              validator: (value) {
                                if (value == null) {
                                  return 'Please select a Block';
                                }
                                return null;
                              },
                              buttonStyleData: _buttonStyle,
                              dropdownStyleData: _dropdownStyle,
                              menuItemStyleData: _menuItemStyle,
                              dropdownSearchData: DropdownSearchData(
                                searchController: blockSearchController,
                                searchInnerWidgetHeight: 50,
                                searchInnerWidget: _searchInnerWidget(
                                    blockSearchController, 'Search block...'),
                                searchMatchFn: (item, searchValue) => blocks
                                    .firstWhere((block) =>
                                        block['zone_id'] ==
                                        item.value)['zone_name']
                                    .toString()
                                    .toLowerCase()
                                    .contains(searchValue.toLowerCase()),
                              ),
                              onMenuStateChange: (isOpen) {
                                if (!isOpen) blockSearchController.clear();
                              },
                            );
                          }
                        },
                      ),
                      SizedBox(height: 16),

                      // Site Status Dropdown with search
                      DropdownButtonFormField2<String>(
                        value: selectedSiteStatus,
                        decoration: _dropdownDecoration(
                            'Site Status', FontAwesomeIcons.infoCircle),
                        isExpanded: true,
                        hint: Text('Select Site Status', style: TextStyle(fontSize: 14)),
                        items: siteStatuses
                            .map((value) => DropdownMenuItem<String>(
                                  value: value,
                                  child: Text(value),
                                ))
                            .toList(),
                        onChanged: (newValue) =>
                            setState(() => selectedSiteStatus = newValue),
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'Please select Site Status';
                          }
                          return null;
                        },
                        buttonStyleData: _buttonStyle,
                        dropdownStyleData: _dropdownStyle,
                        menuItemStyleData: _menuItemStyle,
                        dropdownSearchData: DropdownSearchData(
                          searchController: statusSearchController,
                          searchInnerWidgetHeight: 50,
                          searchInnerWidget: _searchInnerWidget(
                              statusSearchController, 'Search site status...'),
                          searchMatchFn: (item, searchValue) => item.value
                              .toString()
                              .toLowerCase()
                              .contains(searchValue.toLowerCase()),
                        ),
                        onMenuStateChange: (isOpen) {
                          if (!isOpen) statusSearchController.clear();
                        },
                      ),
                      SizedBox(height: 16),

                      TextFormField(
                        keyboardType: TextInputType.number,
                        controller: siteAreaController,
                        decoration: _inputDecoration(
                            'Site Area (sqft)', FontAwesomeIcons.mapMarkerAlt),
                        inputFormatters: [CapitalizeInputFormatter()],
                      ),
                      SizedBox(height: 16),

                      TextFormField(
                        keyboardType: TextInputType.number,
                        controller: tmtRequiredController,
                        decoration: _inputDecoration(
                            'TMT Required (approx.)', FontAwesomeIcons.cogs),
                        inputFormatters: [CapitalizeInputFormatter()],
                      ),
                    ],
                  ),
                ),
              ),

              SizedBox(height: 20),

              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _isSubmitting ? null : submitForm,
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

class CapitalizeInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
      TextEditingValue oldValue, TextEditingValue newValue) {
    String text = newValue.text;
    String capitalizedText = text
        .split(' ')
        .map((word) => word.isNotEmpty
            ? '${word[0].toUpperCase()}${word.substring(1)}'
            : '')
        .join(' ');

    return newValue.copyWith(
      text: capitalizedText,
      selection: TextSelection.collapsed(offset: capitalizedText.length),
    );
  }
}