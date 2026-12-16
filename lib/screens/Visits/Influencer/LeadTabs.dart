import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:test/screens/Visits/Influencer/visitInfluencerFormNew.dart';
import 'package:dropdown_button2/dropdown_button2.dart';
import 'package:provider/provider.dart';
import 'package:test/providers/visit_provider.dart';
import 'package:test/config/url.dart';

class LeadTabs extends StatefulWidget {
  @override
  _LeadTabsState createState() => _LeadTabsState();
}

class _LeadTabsState extends State<LeadTabs> {
  final _storage = FlutterSecureStorage();
  final String visitActivityKey = "influencer_visit_activity";
  late Future<List<dynamic>> _leadsFuture;
  late Future<List<dynamic>> _blocksFuture;
  final _formKey = GlobalKey<FormState>();
  final TextEditingController ihbNameController = TextEditingController();
  final TextEditingController contactController = TextEditingController();
  final TextEditingController tmtRequiredController = TextEditingController();
  final TextEditingController siteAreaController = TextEditingController();
  int? selectedBlock;
  String? selectedConstructionType;
  String? selectedSiteStatus;
  String? selectedIhbProfession;
  bool _isSubmitting = false;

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
    _leadsFuture = fetchPreviousLeads();
    _blocksFuture = fetchUserBlocks();
    _initializeVisitActivities();
  }

  Future<void> _initializeVisitActivities() async {
    try {
      String? existingActivities = await _storage.read(key: visitActivityKey);
      if (existingActivities == null) {
        await _storage.write(key: visitActivityKey, value: jsonEncode([]));
      }
    } catch (e) {
      print("Error initializing visit activities: $e");
    }
  }

  Future<List<dynamic>> fetchPreviousLeads() async {
    try {
      String? token = await _storage.read(key: 'token');
      final visitProvider = Provider.of<VisitProvider>(context, listen: false);
      String? custId = visitProvider.custId?.toString();
      print("CUST_ID from provider: $custId");

      if (token == null || custId == null) {
        throw Exception("Token or Customer ID not found");
      }

      Map<String, String> body = {'influenser_id': custId};

      final response = await http.post(
        Uri.parse('$baseUrl/show-list'),
        headers: {
          'X-App-Version': '2.1.1',
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode(body),
      );

      if (response.statusCode == 200) {
        final Map<String, dynamic> responseData = jsonDecode(response.body);
        print("PREVIUS LEAD $responseData");
        if (responseData['success'] && responseData['data']['status']) {
          return responseData['data']['data'];
        } else {
          throw Exception(responseData['message'] ?? "Failed to fetch leads");
        }
      } else {
        throw Exception("Failed to load data: ${response.reasonPhrase}");
      }
    } catch (e) {
      print("Error fetching leads: $e");
      return [];
    }
  }

  Future<List<dynamic>> fetchUserBlocks() async {
    try {
      String? token = await _storage.read(key: 'token');

      if (token == null) {
        throw Exception("Token or User ID not found");
      }

      final response = await http.post(
        Uri.parse('$baseUrl/user-blocks'),
        headers: {
          'X-App-Version': '2.1.1',
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({}),
      );

      if (response.statusCode == 200) {
        final Map<String, dynamic> responseData = jsonDecode(response.body);
        print("BLOCKS##$responseData");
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

  // New method to fetch dealer/retailer and mason based on selected block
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
        Uri.parse('$baseUrl/ihb-dealer-mason-tag'), // Update with your actual endpoint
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
        String? token = await _storage.read(key: 'token');
        final visitProvider = Provider.of<VisitProvider>(context, listen: false);
        String? custId = visitProvider.custId?.toString();

        if (token == null || custId == null) {
          throw Exception("Token, Customer ID not found");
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
          'influenser_id': custId,
          'customer_contact': contactController.text,
          'customer_name': ihbNameController.text,
          'site_status': selectedSiteStatus,
          'tmt_required': tmtRequiredController.text,
          'site_area': siteAreaController.text,
          'ihb_proffession': selectedIhbProfession,
          'contruction_type': selectedConstructionType,
          'customer_block': selectedBlock,
          'refered_by': 1,
          'tag_customer': tagCustomerValue,
          'tag_mason': tagMasonValue,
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
            setState(() {
              selectedIhbProfession = null;
              selectedConstructionType = null;
              selectedSiteStatus = null;
              selectedBlock = null;
              _selectedDealerRetailer = null;
              _selectedMason = null;
            });

            Navigator.pushReplacement(
              context,
              MaterialPageRoute(
                builder: (context) => VisitInfluencerFormNew(),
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

  Widget _buildInfoRow({
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: Colors.grey.shade50,
            borderRadius: BorderRadius.circular(6),
          ),
          child: Icon(
            icon,
            size: 14,
            color: Colors.grey.shade500,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  color: Colors.grey.shade500,
                  letterSpacing: 0.2,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Colors.black87,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: Colors.grey[50],
        body: Column(
          children: [
            Container(
              color: const Color(0xffDD2026),
              child: const TabBar(
                indicatorColor: Colors.white,
                labelColor: Colors.white,
                unselectedLabelColor: Colors.white70,
                tabs: [
                  Tab(text: 'Previous Lead'),
                  Tab(text: 'New Lead'),
                ],
              ),
            ),
            Expanded(
              child: TabBarView(
                children: [
                  // TAB 1: PREVIOUS LEAD
                  FutureBuilder<List<dynamic>>(
                    future: _leadsFuture,
                    builder: (context, snapshot) {
                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return const Center(
                          child: CircularProgressIndicator(
                            valueColor: AlwaysStoppedAnimation<Color>(Color(0xffDD2026)),
                          ),
                        );
                      } else if (snapshot.hasError) {
                        return Center(
                          child: Padding(
                            padding: const EdgeInsets.all(20.0),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.error_outline, color: Colors.red.shade400, size: 40),
                                const SizedBox(height: 12),
                                Text("Error loading leads",
                                    style: TextStyle(color: Colors.red.shade600, fontSize: 16, fontWeight: FontWeight.w600)),
                              ],
                            ),
                          ),
                        );
                      } else if (!snapshot.hasData || snapshot.data!.isEmpty) {
                        return Center(
                          child: Padding(
                            padding: const EdgeInsets.all(20.0),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 60,
                                  height: 60,
                                  decoration: BoxDecoration(
                                    color: Colors.grey.shade100,
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: Icon(
                                    FontAwesomeIcons.usersSlash,
                                    size: 24,
                                    color: Colors.grey.shade400,
                                  ),
                                ),
                                const SizedBox(height: 14),
                                Text(
                                  "No leads found.",
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.grey.shade700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      } else {
                        List<dynamic> leads = snapshot.data!;
                        return ListView.builder(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                          itemCount: leads.length,
                          itemBuilder: (context, index) {
                            var lead = leads[index];
                            return Container(
                              margin: const EdgeInsets.only(bottom: 12),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: Colors.grey.shade200),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.grey.withOpacity(0.06),
                                    blurRadius: 6,
                                    spreadRadius: 1,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                              ),
                              child: Theme(
                                data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                                child: ExpansionTile(
                                  tilePadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                                  childrenPadding: EdgeInsets.zero,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  collapsedShape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  leading: Container(
                                    width: 40,
                                    height: 40,
                                    decoration: BoxDecoration(
                                      color: const Color(0xffDD2026).withOpacity(0.08),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: const Icon(
                                      FontAwesomeIcons.solidUser,
                                      color: Color(0xffDD2026),
                                      size: 16,
                                    ),
                                  ),
                                  title: Text(
                                    lead['customer_name'] ?? 'N/A',
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.black87,
                                      letterSpacing: 0.2,
                                    ),
                                  ),
                                  subtitle: Padding(
                                    padding: const EdgeInsets.only(top: 4),
                                    child: Row(
                                      children: [
                                        Icon(Icons.phone_outlined, size: 12, color: Colors.grey.shade500),
                                        const SizedBox(width: 4),
                                        Text(
                                          lead['customer_contact'] ?? 'N/A',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            color: Colors.grey.shade600,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  trailing: Icon(
                                    Icons.keyboard_arrow_down_rounded,
                                    color: Colors.grey.shade400,
                                    size: 22,
                                  ),
                                  children: [
                                    Divider(
                                      color: Colors.grey.shade100,
                                      height: 1,
                                      indent: 14,
                                      endIndent: 14,
                                    ),
                                    Padding(
                                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Expanded(
                                                child: _buildInfoRow(
                                                  icon: FontAwesomeIcons.infoCircle,
                                                  label: "Site Status",
                                                  value: lead['site_status'] ?? 'N/A',
                                                ),
                                              ),
                                              const SizedBox(width: 12),
                                              Expanded(
                                                child: _buildInfoRow(
                                                  icon: FontAwesomeIcons.building,
                                                  label: "Block",
                                                  value: lead['zone_name'] ?? 'N/A',
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 16),
                                          Row(
                                            children: [
                                              Expanded(
                                                child: _buildInfoRow(
                                                  icon: FontAwesomeIcons.briefcase,
                                                  label: "IHB Profession",
                                                  value: lead['ihb_proffession'] ?? 'N/A',
                                                ),
                                              ),
                                              const SizedBox(width: 12),
                                              Expanded(
                                                child: _buildInfoRow(
                                                  icon: FontAwesomeIcons.hardHat,
                                                  label: "Construction Type",
                                                  value: lead['contruction_type'] ?? 'N/A',
                                                ),
                                              ),
                                            ],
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
                      }
                    },
                  ),

                  // TAB 2: NEW LEAD FORM
                  SingleChildScrollView(
                    padding: const EdgeInsets.all(16.0),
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
                            padding: const EdgeInsets.all(16.0),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _buildSectionHeader('Personal Details'),
                                TextFormField(
                                  controller: ihbNameController,
                                  decoration: _inputDecoration('IHB Name', FontAwesomeIcons.user),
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
                                const SizedBox(height: 16),
                                TextFormField(
                                  controller: contactController,
                                  decoration: _inputDecoration('Contact', FontAwesomeIcons.phone),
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
                                const SizedBox(height: 16),
                                DropdownButtonFormField2<String>(
                                  value: selectedIhbProfession,
                                  decoration: InputDecoration(
                                    labelText: 'IHB Profession',
                                    labelStyle: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w500,
                                      color: Colors.grey.shade700,
                                    ),
                                    prefixIcon: Icon(FontAwesomeIcons.briefcase, size: 18, color: Colors.grey.shade600),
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
                                    contentPadding: EdgeInsets.zero,
                                  ),
                                  isExpanded: true,
                                  hint: const Text('Select IHB Profession', style: TextStyle(fontSize: 14)),
                                  items: ihbProfessions.map((String value) {
                                    return DropdownMenuItem<String>(
                                      value: value,
                                      child: Text(value, style: const TextStyle(fontSize: 14)),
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
                                  buttonStyleData: const ButtonStyleData(
                                    height: 50,
                                    padding: EdgeInsets.only(left: 0, right: 10),
                                  ),
                                  dropdownStyleData: DropdownStyleData(
                                    maxHeight: 250,
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                  ),
                                  menuItemStyleData: const MenuItemStyleData(
                                    height: 40,
                                  ),
                                ),
                              ],
                            ),
                          ),

                          const SizedBox(height: 16),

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
                            padding: const EdgeInsets.all(16.0),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _buildSectionHeader('Site Details'),
                                DropdownButtonFormField2<String>(
                                  value: selectedConstructionType,
                                  decoration: InputDecoration(
                                    labelText: 'Construction Type',
                                    labelStyle: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w500,
                                      color: Colors.grey.shade700,
                                    ),
                                    prefixIcon: Icon(FontAwesomeIcons.hardHat, size: 18, color: Colors.grey.shade600),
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
                                    contentPadding: EdgeInsets.zero,
                                  ),
                                  isExpanded: true,
                                  hint: const Text('Select Type', style: TextStyle(fontSize: 14)),
                                  items: constructionTypes.map((String value) {
                                    return DropdownMenuItem<String>(
                                      value: value,
                                      child: Text(value, style: const TextStyle(fontSize: 14)),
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
                                  buttonStyleData: const ButtonStyleData(
                                    height: 50,
                                    padding: EdgeInsets.only(left: 0, right: 10),
                                  ),
                                  dropdownStyleData: DropdownStyleData(
                                    maxHeight: 250,
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                  ),
                                  menuItemStyleData: const MenuItemStyleData(
                                    height: 40,
                                  ),
                                ),
                                const SizedBox(height: 16),
                                FutureBuilder<List<dynamic>>(
                                  future: _blocksFuture,
                                  builder: (context, snapshot) {
                                    if (snapshot.connectionState == ConnectionState.waiting) {
                                      return const Center(
                                          child: CircularProgressIndicator(
                                        color: Color(0xffDD2026),
                                      ));
                                    } else if (snapshot.hasError) {
                                      return Center(child: Text("Error: ${snapshot.error}"));
                                    } else if (!snapshot.hasData || snapshot.data!.isEmpty) {
                                      return const Center(child: Text("No blocks found."));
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
                                          prefixIcon: Icon(FontAwesomeIcons.building, size: 18, color: Colors.grey.shade600),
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
                                          contentPadding: EdgeInsets.zero,
                                        ),
                                        isExpanded: true,
                                        hint: const Text('Select Block', style: TextStyle(fontSize: 14)),
                                        items: blocks.map((dynamic value) {
                                          return DropdownMenuItem<int?>(
                                            value: value['zone_id'] is int
                                                ? value['zone_id']
                                                : int.tryParse(value['zone_id']?.toString() ?? '0'),
                                            child: Text(value['zone_name'] ?? '', style: const TextStyle(fontSize: 14)),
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
                                        buttonStyleData: const ButtonStyleData(
                                          height: 50,
                                          padding: EdgeInsets.only(left: 0, right: 10),
                                        ),
                                        dropdownStyleData: DropdownStyleData(
                                          maxHeight: 250,
                                          decoration: BoxDecoration(
                                            borderRadius: BorderRadius.circular(8),
                                          ),
                                        ),
                                        menuItemStyleData: const MenuItemStyleData(
                                          height: 40,
                                        ),
                                      );
                                    }
                                  },
                                ),
                                
                                // Dealer/Retailer Dropdown
                                if (_dealerRetailerList.isNotEmpty || _isLoadingReferences) ...[
                                  const SizedBox(height: 16),
                                  _isLoadingReferences
                                      ? const Center(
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
                                            prefixIcon: Icon(FontAwesomeIcons.store, size: 18, color: Colors.grey.shade600),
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
                                            contentPadding: EdgeInsets.zero,
                                          ),
                                          isExpanded: true,
                                          hint: const Text('Select Dealer/Retailer', style: TextStyle(fontSize: 14)),
                                          items: _dealerRetailerList.map((Map<String, dynamic> value) {
                                            return DropdownMenuItem<Map<String, dynamic>>(
                                              value: value,
                                              child: Text(
                                                value['details'] ?? '',
                                                style: const TextStyle(fontSize: 14),
                                              ),
                                            );
                                          }).toList(),
                                          onChanged: (Map<String, dynamic>? newValue) {
                                            setState(() {
                                              _selectedDealerRetailer = newValue;
                                            });
                                          },
                                          buttonStyleData: const ButtonStyleData(
                                            height: 50,
                                            padding: EdgeInsets.only(left: 0, right: 10),
                                          ),
                                          dropdownStyleData: DropdownStyleData(
                                            maxHeight: 250,
                                            decoration: BoxDecoration(
                                              borderRadius: BorderRadius.circular(8),
                                            ),
                                          ),
                                          menuItemStyleData: const MenuItemStyleData(
                                            height: 40,
                                          ),
                                        ),
                                ],
                                
                                // Mason Dropdown
                                if (_masonList.isNotEmpty || _isLoadingReferences) ...[
                                  const SizedBox(height: 16),
                                  _isLoadingReferences
                                      ? const Center(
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
                                            prefixIcon: Icon(FontAwesomeIcons.hardHat, size: 18, color: Colors.grey.shade600),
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
                                            contentPadding: EdgeInsets.zero,
                                          ),
                                          isExpanded: true,
                                          hint: const Text('Select Mason', style: TextStyle(fontSize: 14)),
                                          items: _masonList.map((Map<String, dynamic> value) {
                                            return DropdownMenuItem<Map<String, dynamic>>(
                                              value: value,
                                              child: Text(
                                                value['details'] ?? '',
                                                style: const TextStyle(fontSize: 14),
                                              ),
                                            );
                                          }).toList(),
                                          onChanged: (Map<String, dynamic>? newValue) {
                                            setState(() {
                                              _selectedMason = newValue;
                                            });
                                          },
                                          buttonStyleData: const ButtonStyleData(
                                            height: 50,
                                            padding: EdgeInsets.only(left: 0, right: 10),
                                          ),
                                          dropdownStyleData: DropdownStyleData(
                                            maxHeight: 250,
                                            decoration: BoxDecoration(
                                              borderRadius: BorderRadius.circular(8),
                                            ),
                                          ),
                                          menuItemStyleData: const MenuItemStyleData(
                                            height: 40,
                                          ),
                                        ),
                                ],
                                
                                const SizedBox(height: 16),
                                DropdownButtonFormField2<String>(
                                  value: selectedSiteStatus,
                                  decoration: InputDecoration(
                                    labelText: 'Site Status',
                                    labelStyle: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w500,
                                      color: Colors.grey.shade700,
                                    ),
                                    prefixIcon: Icon(FontAwesomeIcons.infoCircle, size: 18, color: Colors.grey.shade600),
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
                                    contentPadding: EdgeInsets.zero,
                                  ),
                                  isExpanded: true,
                                  hint: const Text('Select Site Status', style: TextStyle(fontSize: 14)),
                                  items: siteStatuses.map((String value) {
                                    return DropdownMenuItem<String>(
                                      value: value,
                                      child: Text(value, style: const TextStyle(fontSize: 14)),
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
                                  buttonStyleData: const ButtonStyleData(
                                    height: 50,
                                    padding: EdgeInsets.only(left: 0, right: 10),
                                  ),
                                  dropdownStyleData: DropdownStyleData(
                                    maxHeight: 250,
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                  ),
                                  menuItemStyleData: const MenuItemStyleData(
                                    height: 40,
                                  ),
                                ),
                                const SizedBox(height: 16),
                                TextFormField(
                                  keyboardType: TextInputType.number,
                                  controller: tmtRequiredController,
                                  decoration: _inputDecoration('TMT Required (KG)', FontAwesomeIcons.cogs),
                                  inputFormatters: [
                                    CapitalizeInputFormatter(),
                                  ],
                                ),
                                const SizedBox(height: 16),
                                TextFormField(
                                  keyboardType: TextInputType.number,
                                  controller: siteAreaController,
                                  decoration: _inputDecoration('Site Area (sqft)', FontAwesomeIcons.mapMarkerAlt),
                                  inputFormatters: [
                                    CapitalizeInputFormatter(),
                                  ],
                                ),
                                const SizedBox(height: 24),
                                SizedBox(
                                  width: double.infinity,
                                  height: 52,
                                  child: ElevatedButton.icon(
                                    onPressed: _isSubmitting ? null : submitForm,
                                    icon: _isSubmitting
                                        ? const SizedBox(
                                            width: 20,
                                            height: 20,
                                            child: CircularProgressIndicator(
                                              color: Colors.white,
                                              strokeWidth: 2,
                                            ),
                                          )
                                        : const Icon(Icons.send, color: Colors.white, size: 20),
                                    label: _isSubmitting
                                        ? const Text("Submitting...",
                                            style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w600))
                                        : const Text("Submit",
                                            style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w600)),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: const Color(0xffDD2026),
                                      elevation: 0,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(10),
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
                  ),
                ],
              ),
            ),
          ],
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