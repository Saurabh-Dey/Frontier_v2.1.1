import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:dropdown_button2/dropdown_button2.dart';
import 'package:test/config/url.dart';

class LeadCollectionTab extends StatefulWidget {
  final int meetingId;
  final int attendiesId;
  final int attUserId;

  const LeadCollectionTab({
    super.key,
    required this.meetingId,
    required this.attendiesId,
    required this.attUserId,
  });

  @override
  _LeadCollectionTabState createState() => _LeadCollectionTabState();
}

class _LeadCollectionTabState extends State<LeadCollectionTab> {
  final _storage = FlutterSecureStorage();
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
  final TextEditingController dealerRetailerSearchController =
      TextEditingController();
  final TextEditingController masonSearchController = TextEditingController();

  int? selectedBlock;
  String? selectedConstructionType;
  String? selectedSiteStatus;
  String? selectedIhbProfession;
  bool _isSubmitting = false;
  late Future<List<dynamic>> _blocksFuture;

  // New variables for dealer/retailer and mason
  List<Map<String, dynamic>> _dealerRetailerList = [];
  List<Map<String, dynamic>> _masonList = [];
  bool _isLoadingReferences = false;
  Map<String, dynamic>? _selectedDealerRetailer;
  Map<String, dynamic>? _selectedMason;

  // Dummy data for dropdowns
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
    'Yet to start',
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
    dealerRetailerSearchController.dispose();
    masonSearchController.dispose();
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
        print("IHB fetchUserBlocks response: ${responseData}");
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

  // Method to fetch dealer/retailer and mason based on selected block
  Future<void> fetchReferences(int zoneId) async {
    setState(() {
      _isLoadingReferences = true;
      _dealerRetailerList = [];
      _masonList = [];
      _selectedDealerRetailer = null;
      _selectedMason = null;
    });

    try {
      String? token = await _storage.read(key: 'token');

      if (token == null) {
        throw Exception("Token not found");
      }

      final response = await http.post(
        Uri.parse('$baseUrl/ihb-dealer-mason-tag'), 
        headers: {
          'X-App-Version': '2.1.1',
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({'blocks': zoneId}),
      );

      if (response.statusCode == 200) {
        final Map<String, dynamic> responseData = jsonDecode(response.body);
        print("REFERENCES##$responseData");
        if (responseData['success']) {
          setState(() {
            _dealerRetailerList = List<Map<String, dynamic>>.from(
              responseData['data']['dealer_retailer'] ?? []
            );
            _masonList = List<Map<String, dynamic>>.from(
              responseData['data']['mason'] ?? []
            );
          });
        } else {
          throw Exception(responseData['message'] ?? "Failed to fetch references");
        }
      } else {
        throw Exception("Failed to load data: ${response.reasonPhrase}");
      }
    } catch (e) {
      print("Error fetching references: $e");
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Error loading references: $e")),
      );
    } finally {
      setState(() {
        _isLoadingReferences = false;
      });
    }
  }

  Future<void> submitForm() async {
    if (_formKey.currentState!.validate()) {
      setState(() {
        _isSubmitting = true;
      });

      try {
        String? token = await _storage.read(key: 'token');
        String? custId = await _storage.read(key: 'cust_id');
        String? userId = await _storage.read(key: 'user_id');

        print("CUST ID : $custId");
        print("TOKEN : $token");
        print("USER ID : $userId");

        if (token == null || userId == null) {
          throw Exception("Token, Customer ID, or User ID not found");
        }

        // Determine tag_customer value - send 0 if null or empty
        dynamic tagCustomerValue;
        if (_selectedDealerRetailer != null && 
            _selectedDealerRetailer!['cust_id'] != null && 
            _selectedDealerRetailer!['cust_id'].toString().isNotEmpty) {
          tagCustomerValue = _selectedDealerRetailer!['cust_id'];
        } else {
          tagCustomerValue = 0;
        }

        // Determine tag_mason value - send 0 if null or empty
        dynamic tagMasonValue;
        if (_selectedMason != null && 
            _selectedMason!['cust_id'] != null && 
            _selectedMason!['cust_id'].toString().isNotEmpty) {
          tagMasonValue = _selectedMason!['cust_id'];
        } else {
          tagMasonValue = 0;
        }

        Map<String, dynamic> formData = {
          'customer_name': ihbNameController.text,
          'customer_contact': contactController.text,
          'customer_block': selectedBlock,
          'contruction_type': selectedConstructionType,
          'influenser_id': widget.attUserId,
          'site_status': selectedSiteStatus,
          'tmt_required': tmtRequiredController.text,
          'site_area': siteAreaController.text,
          'ihb_proffession': selectedIhbProfession,
          'refered_by': 3.toString(),
          'tag_customer': tagCustomerValue,
          'tag_mason': tagMasonValue,
          'meeting_id': widget.meetingId,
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
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(responseData['message']),
                backgroundColor: Colors.green,
              ),
            );

            _formKey.currentState!.reset();
            Navigator.pop(context);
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Form(
            key: _formKey,
            child: Column(
              children: [
                // Meeting & Attendee ID Banner
                // Container(
                //   padding: const EdgeInsets.all(12),
                //   decoration: BoxDecoration(
                //     color: Colors.blue.shade50,
                //     borderRadius: BorderRadius.circular(8),
                //     border: Border.all(color: Colors.blue.shade200),
                //   ),
                //   child: Row(
                //     mainAxisAlignment: MainAxisAlignment.spaceAround,
                //     children: [
                //       Text(
                //         'Meeting ID: ${widget.meetingId}',
                //         style: TextStyle(
                //           fontWeight: FontWeight.w600,
                //           color: Colors.blue.shade800,
                //         ),
                //       ),
                //       Text(
                //         'Attendee ID: ${widget.attendiesId}',
                //         style: TextStyle(
                //           fontWeight: FontWeight.w600,
                //           color: Colors.blue.shade800,
                //         ),
                //       ),
                //       Text(
                //         'User ID: ${widget.attUserId}',
                //         style: TextStyle(
                //           fontWeight: FontWeight.w600,
                //           color: Colors.blue.shade800,
                //         ),
                //       ),
                //     ],
                //   ),
                // ),
                // SizedBox(height: 16),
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
                          decoration: _inputDecoration(
                              'IHB Name', FontAwesomeIcons.user),
                          inputFormatters: [
                            CapitalizeInputFormatter(),
                          ],
                          validator: (value) {
                            if (value == null || value.isEmpty) {
                              return 'Please enter IHB Name';
                            }
                            return null;
                          },
                        ),
                        SizedBox(height: 16),
                        TextFormField(
                          enableInteractiveSelection: false,
                          controller: contactController,
                          decoration: _inputDecoration(
                              'Contact', FontAwesomeIcons.phone),
                          keyboardType: TextInputType.phone,
                          validator: (value) {
                            if (value == null || value.isEmpty) {
                              return 'Please enter Contact';
                            } else if (!RegExp(r'^[0-9]{10}$')
                                .hasMatch(value)) {
                              return 'Contact must be exactly 10 digits';
                            }
                            return null;
                          },
                        ),
                        SizedBox(height: 16),
                        // IHB Profession Dropdown with DropdownButton2
                        DropdownButtonFormField2<String>(
                          value: selectedIhbProfession,
                          decoration: InputDecoration(
                            labelText: 'IHB Profession',
                            labelStyle: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: Colors.grey.shade700,
                            ),
                            prefixIcon: Icon(FontAwesomeIcons.briefcase,
                                size: 18, color: Colors.grey.shade600),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                              borderSide:
                                  BorderSide(color: Colors.grey.shade300),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                              borderSide:
                                  BorderSide(color: Colors.grey.shade300),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                              borderSide: BorderSide(
                                  color: Color(0xffDD2026), width: 1.5),
                            ),
                            contentPadding: EdgeInsets.zero,
                          ),
                          isExpanded: true,
                          hint: Text('Select IHB Profession'),
                          items: ihbProfessions.map((String value) {
                            return DropdownMenuItem<String>(
                              value: value,
                              child: Text(value),
                            );
                          }).toList(),
                          onChanged: (String? newValue) {
                            setState(() {
                              selectedIhbProfession = newValue;
                            });
                          },
                          validator: (value) {
                            if (value == null || value.isEmpty) {
                              return 'Please select IHB Profession';
                            }
                            return null;
                          },
                          buttonStyleData: ButtonStyleData(
                            height: 60,
                            padding: EdgeInsets.only(left: 0, right: 10),
                          ),
                          dropdownStyleData: DropdownStyleData(
                            maxHeight: 300,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          menuItemStyleData: MenuItemStyleData(
                            height: 50,
                          ),
                          dropdownSearchData: DropdownSearchData(
                            searchController: professionSearchController,
                            searchInnerWidgetHeight: 50,
                            searchInnerWidget: Container(
                              height: 50,
                              padding: EdgeInsets.only(
                                top: 8,
                                bottom: 4,
                                right: 8,
                                left: 8,
                              ),
                              child: TextFormField(
                                controller: professionSearchController,
                                decoration: InputDecoration(
                                  isDense: true,
                                  contentPadding: EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 8,
                                  ),
                                  hintText: 'Search profession...',
                                  hintStyle: TextStyle(fontSize: 12),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                              ),
                            ),
                            searchMatchFn: (item, searchValue) {
                              return item.value
                                  .toString()
                                  .toLowerCase()
                                  .contains(searchValue.toLowerCase());
                            },
                          ),
                          onMenuStateChange: (isOpen) {
                            if (!isOpen) {
                              professionSearchController.clear();
                            }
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
                        // Construction Type Dropdown with DropdownButton2
                        DropdownButtonFormField2<String>(
                          value: selectedConstructionType,
                          decoration: InputDecoration(
                            labelText: 'Construction Type',
                            labelStyle: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: Colors.grey.shade700,
                            ),
                            prefixIcon: Icon(FontAwesomeIcons.hardHat,
                                size: 18, color: Colors.grey.shade600),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                              borderSide:
                                  BorderSide(color: Colors.grey.shade300),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                              borderSide:
                                  BorderSide(color: Colors.grey.shade300),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                              borderSide: BorderSide(
                                  color: Color(0xffDD2026), width: 1.5),
                            ),
                            contentPadding: EdgeInsets.zero,
                          ),
                          isExpanded: true,
                          hint: Text('Select Construction Type'),
                          items: constructionTypes.map((String value) {
                            return DropdownMenuItem<String>(
                              value: value,
                              child: Text(value),
                            );
                          }).toList(),
                          onChanged: (String? newValue) {
                            setState(() {
                              selectedConstructionType = newValue;
                            });
                          },
                          validator: (value) {
                            if (value == null || value.isEmpty) {
                              return 'Please select Construction Type';
                            }
                            return null;
                          },
                          buttonStyleData: ButtonStyleData(
                            height: 60,
                            padding: EdgeInsets.only(left: 0, right: 10),
                          ),
                          dropdownStyleData: DropdownStyleData(
                            maxHeight: 300,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          menuItemStyleData: MenuItemStyleData(
                            height: 50,
                          ),
                          dropdownSearchData: DropdownSearchData(
                            searchController: constructionSearchController,
                            searchInnerWidgetHeight: 50,
                            searchInnerWidget: Container(
                              height: 50,
                              padding: EdgeInsets.only(
                                top: 8,
                                bottom: 4,
                                right: 8,
                                left: 8,
                              ),
                              child: TextFormField(
                                controller: constructionSearchController,
                                decoration: InputDecoration(
                                  isDense: true,
                                  contentPadding: EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 8,
                                  ),
                                  hintText: 'Search construction type...',
                                  hintStyle: TextStyle(fontSize: 12),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                              ),
                            ),
                            searchMatchFn: (item, searchValue) {
                              return item.value
                                  .toString()
                                  .toLowerCase()
                                  .contains(searchValue.toLowerCase());
                            },
                          ),
                          onMenuStateChange: (isOpen) {
                            if (!isOpen) {
                              constructionSearchController.clear();
                            }
                          },
                        ),
                        SizedBox(height: 16),
                        // Block Dropdown with DropdownButton2
                        FutureBuilder<List<dynamic>>(
                          future: _blocksFuture,
                          builder: (context, snapshot) {
                            if (snapshot.connectionState ==
                                ConnectionState.waiting) {
                              return Center(
                                  child: CircularProgressIndicator(
                                color: Color(0xffDD2026),
                              ));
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
                                decoration: InputDecoration(
                                  labelText: 'Block',
                                  labelStyle: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500,
                                    color: Colors.grey.shade700,
                                  ),
                                  prefixIcon: Icon(FontAwesomeIcons.building,
                                      size: 18, color: Colors.grey.shade600),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(8),
                                    borderSide:
                                        BorderSide(color: Colors.grey.shade300),
                                  ),
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(8),
                                    borderSide:
                                        BorderSide(color: Colors.grey.shade300),
                                  ),
                                  focusedBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(8),
                                    borderSide: BorderSide(
                                        color: Color(0xffDD2026), width: 1.5),
                                  ),
                                  contentPadding: EdgeInsets.zero,
                                ),
                                isExpanded: true,
                                hint: Text('Select Block'),
                                items: blocks.map((dynamic value) {
                                  return DropdownMenuItem<int?>(
                                    value: value['zone_id'] is int
                                        ? value['zone_id']
                                        : int.tryParse(
                                            value['zone_id']?.toString() ??
                                                '0'),
                                    child: Text(value['zone_name'] ?? ''),
                                  );
                                }).toList(),
                                onChanged: (int? newValue) {
                                  setState(() {
                                    selectedBlock = newValue;
                                  });
                                  if (newValue != null) {
                                    fetchReferences(newValue);
                                  }
                                },
                                validator: (value) {
                                  if (value == null) {
                                    return 'Please select a Block';
                                  }
                                  return null;
                                },
                                buttonStyleData: ButtonStyleData(
                                  height: 60,
                                  padding: EdgeInsets.only(left: 0, right: 10),
                                ),
                                dropdownStyleData: DropdownStyleData(
                                  maxHeight: 300,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                                menuItemStyleData: MenuItemStyleData(
                                  height: 50,
                                ),
                                dropdownSearchData: DropdownSearchData(
                                  searchController: blockSearchController,
                                  searchInnerWidgetHeight: 50,
                                  searchInnerWidget: Container(
                                    height: 50,
                                    padding: EdgeInsets.only(
                                      top: 8,
                                      bottom: 4,
                                      right: 8,
                                      left: 8,
                                    ),
                                    child: TextFormField(
                                      controller: blockSearchController,
                                      decoration: InputDecoration(
                                        isDense: true,
                                        contentPadding: EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 8,
                                        ),
                                        hintText: 'Search block...',
                                        hintStyle: TextStyle(fontSize: 12),
                                        border: OutlineInputBorder(
                                          borderRadius:
                                              BorderRadius.circular(8),
                                        ),
                                      ),
                                    ),
                                  ),
                                  searchMatchFn: (item, searchValue) {
                                    return blocks
                                        .firstWhere((block) =>
                                            block['zone_id'] ==
                                            item.value)['zone_name']
                                        .toString()
                                        .toLowerCase()
                                        .contains(searchValue.toLowerCase());
                                  },
                                ),
                                onMenuStateChange: (isOpen) {
                                  if (!isOpen) {
                                    blockSearchController.clear();
                                  }
                                },
                              );
                            }
                          },
                        ),
                        
                        // Dealer/Retailer Dropdown
                        if (_dealerRetailerList.isNotEmpty || _isLoadingReferences) ...[
                          SizedBox(height: 16),
                          _isLoadingReferences
                              ? Center(
                                  child: Padding(
                                    padding: EdgeInsets.all(8.0),
                                    child: CircularProgressIndicator(
                                      color: Color(0xffDD2026),
                                      strokeWidth: 2,
                                    ),
                                  ),
                                )
                              : DropdownButtonFormField2<Map<String, dynamic>>(
                                  value: _selectedDealerRetailer,
                                  decoration: InputDecoration(
                                    labelText: 'Dealer/Retailer',
                                    labelStyle: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w500,
                                      color: Colors.grey.shade700,
                                    ),
                                    prefixIcon: Icon(FontAwesomeIcons.store,
                                        size: 18, color: Colors.grey.shade600),
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(8),
                                      borderSide:
                                          BorderSide(color: Colors.grey.shade300),
                                    ),
                                    enabledBorder: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(8),
                                      borderSide:
                                          BorderSide(color: Colors.grey.shade300),
                                    ),
                                    focusedBorder: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(8),
                                      borderSide: BorderSide(
                                          color: Color(0xffDD2026), width: 1.5),
                                    ),
                                    contentPadding: EdgeInsets.zero,
                                  ),
                                  isExpanded: true,
                                  hint: Text('Select Dealer/Retailer'),
                                  items: _dealerRetailerList.map((Map<String, dynamic> value) {
                                    return DropdownMenuItem<Map<String, dynamic>>(
                                      value: value,
                                      child: Text(
                                        value['details'] ?? '',
                                        style: TextStyle(fontSize: 14),
                                      ),
                                    );
                                  }).toList(),
                                  onChanged: (Map<String, dynamic>? newValue) {
                                    setState(() {
                                      _selectedDealerRetailer = newValue;
                                    });
                                  },
                                  buttonStyleData: ButtonStyleData(
                                    height: 60,
                                    padding: EdgeInsets.only(left: 0, right: 10),
                                  ),
                                  dropdownStyleData: DropdownStyleData(
                                    maxHeight: 300,
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                  ),
                                  menuItemStyleData: MenuItemStyleData(
                                    height: 50,
                                  ),
                                  dropdownSearchData: DropdownSearchData(
                                    searchController: dealerRetailerSearchController,
                                    searchInnerWidgetHeight: 50,
                                    searchInnerWidget: Container(
                                      height: 50,
                                      padding: EdgeInsets.only(
                                        top: 8,
                                        bottom: 4,
                                        right: 8,
                                        left: 8,
                                      ),
                                      child: TextFormField(
                                        controller: dealerRetailerSearchController,
                                        decoration: InputDecoration(
                                          isDense: true,
                                          contentPadding: EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 8,
                                          ),
                                          hintText: 'Search dealer/retailer...',
                                          hintStyle: TextStyle(fontSize: 12),
                                          border: OutlineInputBorder(
                                            borderRadius: BorderRadius.circular(8),
                                          ),
                                        ),
                                      ),
                                    ),
                                    searchMatchFn: (item, searchValue) {
                                      return (item.value?['details']?.toString() ?? '')
                                          .toLowerCase()
                                          .contains(searchValue.toLowerCase());
                                    },
                                  ),
                                  onMenuStateChange: (isOpen) {
                                    if (!isOpen) {
                                      dealerRetailerSearchController.clear();
                                    }
                                  },
                                ),
                        ],
                        
                        // Mason Dropdown
                        if (_masonList.isNotEmpty || _isLoadingReferences) ...[
                          SizedBox(height: 16),
                          _isLoadingReferences
                              ? Center(
                                  child: Padding(
                                    padding: EdgeInsets.all(8.0),
                                    child: CircularProgressIndicator(
                                      color: Color(0xffDD2026),
                                      strokeWidth: 2,
                                    ),
                                  ),
                                )
                              : DropdownButtonFormField2<Map<String, dynamic>>(
                                  value: _selectedMason,
                                  decoration: InputDecoration(
                                    labelText: 'Mason',
                                    labelStyle: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w500,
                                      color: Colors.grey.shade700,
                                    ),
                                    prefixIcon: Icon(FontAwesomeIcons.hardHat,
                                        size: 18, color: Colors.grey.shade600),
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(8),
                                      borderSide:
                                          BorderSide(color: Colors.grey.shade300),
                                    ),
                                    enabledBorder: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(8),
                                      borderSide:
                                          BorderSide(color: Colors.grey.shade300),
                                    ),
                                    focusedBorder: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(8),
                                      borderSide: BorderSide(
                                          color: Color(0xffDD2026), width: 1.5),
                                    ),
                                    contentPadding: EdgeInsets.zero,
                                  ),
                                  isExpanded: true,
                                  hint: Text('Select Mason'),
                                  items: _masonList.map((Map<String, dynamic> value) {
                                    return DropdownMenuItem<Map<String, dynamic>>(
                                      value: value,
                                      child: Text(
                                        value['details'] ?? '',
                                        style: TextStyle(fontSize: 14),
                                      ),
                                    );
                                  }).toList(),
                                  onChanged: (Map<String, dynamic>? newValue) {
                                    setState(() {
                                      _selectedMason = newValue;
                                    });
                                  },
                                  buttonStyleData: ButtonStyleData(
                                    height: 60,
                                    padding: EdgeInsets.only(left: 0, right: 10),
                                  ),
                                  dropdownStyleData: DropdownStyleData(
                                    maxHeight: 300,
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                  ),
                                  menuItemStyleData: MenuItemStyleData(
                                    height: 50,
                                  ),
                                  dropdownSearchData: DropdownSearchData(
                                    searchController: masonSearchController,
                                    searchInnerWidgetHeight: 50,
                                    searchInnerWidget: Container(
                                      height: 50,
                                      padding: EdgeInsets.only(
                                        top: 8,
                                        bottom: 4,
                                        right: 8,
                                        left: 8,
                                      ),
                                      child: TextFormField(
                                        controller: masonSearchController,
                                        decoration: InputDecoration(
                                          isDense: true,
                                          contentPadding: EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 8,
                                          ),
                                          hintText: 'Search mason...',
                                          hintStyle: TextStyle(fontSize: 12),
                                          border: OutlineInputBorder(
                                            borderRadius: BorderRadius.circular(8),
                                          ),
                                        ),
                                      ),
                                    ),
                                    searchMatchFn: (item, searchValue) {
                                      return (item.value?['details']?.toString() ?? '')
                                          .toLowerCase()
                                          .contains(searchValue.toLowerCase());
                                    },
                                  ),
                                  onMenuStateChange: (isOpen) {
                                    if (!isOpen) {
                                      masonSearchController.clear();
                                    }
                                  },
                                ),
                        ],
                        
                        SizedBox(height: 16),
                        // Site Status Dropdown with DropdownButton2
                        DropdownButtonFormField2<String>(
                          value: selectedSiteStatus,
                          decoration: InputDecoration(
                            labelText: 'Site Status',
                            labelStyle: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: Colors.grey.shade700,
                            ),
                            prefixIcon: Icon(FontAwesomeIcons.infoCircle,
                                size: 18, color: Colors.grey.shade600),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                              borderSide:
                                  BorderSide(color: Colors.grey.shade300),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                              borderSide:
                                  BorderSide(color: Colors.grey.shade300),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                              borderSide: BorderSide(
                                  color: Color(0xffDD2026), width: 1.5),
                            ),
                            contentPadding: EdgeInsets.zero,
                          ),
                          isExpanded: true,
                          hint: Text('Select Site Status'),
                          items: siteStatuses.map((String value) {
                            return DropdownMenuItem<String>(
                              value: value,
                              child: Text(value),
                            );
                          }).toList(),
                          onChanged: (String? newValue) {
                            setState(() {
                              selectedSiteStatus = newValue;
                            });
                          },
                          validator: (value) {
                            if (value == null || value.isEmpty) {
                              return 'Please select Site Status';
                            }
                            return null;
                          },
                          buttonStyleData: ButtonStyleData(
                            height: 60,
                            padding: EdgeInsets.only(left: 0, right: 10),
                          ),
                          dropdownStyleData: DropdownStyleData(
                            maxHeight: 300,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          menuItemStyleData: MenuItemStyleData(
                            height: 50,
                          ),
                          dropdownSearchData: DropdownSearchData(
                            searchController: statusSearchController,
                            searchInnerWidgetHeight: 50,
                            searchInnerWidget: Container(
                              height: 50,
                              padding: EdgeInsets.only(
                                top: 8,
                                bottom: 4,
                                right: 8,
                                left: 8,
                              ),
                              child: TextFormField(
                                controller: statusSearchController,
                                decoration: InputDecoration(
                                  isDense: true,
                                  contentPadding: EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 8,
                                  ),
                                  hintText: 'Search site status...',
                                  hintStyle: TextStyle(fontSize: 12),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                              ),
                            ),
                            searchMatchFn: (item, searchValue) {
                              return item.value
                                  .toString()
                                  .toLowerCase()
                                  .contains(searchValue.toLowerCase());
                            },
                          ),
                          onMenuStateChange: (isOpen) {
                            if (!isOpen) {
                              statusSearchController.clear();
                            }
                          },
                        ),
                        SizedBox(height: 16),
                        TextFormField(
                          keyboardType: TextInputType.number,
                          controller: siteAreaController,
                          decoration: _inputDecoration('Site Area (sqft)',
                              FontAwesomeIcons.mapMarkerAlt),
                          inputFormatters: [
                            CapitalizeInputFormatter(),
                          ],
                        ),
                        SizedBox(height: 16),
                        TextFormField(
                          keyboardType: TextInputType.number,
                          controller: tmtRequiredController,
                          decoration: _inputDecoration(
                              'TMT Required (MT)', FontAwesomeIcons.cogs),
                          inputFormatters: [
                            CapitalizeInputFormatter(),
                          ],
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

