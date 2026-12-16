import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:dropdown_button2/dropdown_button2.dart';
import 'package:test/helper/location_service.dart';
import 'package:test/config/url.dart';

class _C {
  static const brand         = Color(0xFFDD2026);
  static const bg            = Color(0xFFF6F7FB);
  static const textPrimary   = Color(0xFF1C1F2E);
  static const textSecondary = Color(0xFF8A8FA8);
  static const surface       = Color(0xFFFFFFFF);
}

class IHBDetailsForm extends StatefulWidget {
  final VoidCallback onSuccess;
  const IHBDetailsForm({required this.onSuccess});

  @override
  _IHBDetailsFormState createState() => _IHBDetailsFormState();
}

class _IHBDetailsFormState extends State<IHBDetailsForm> {
  final _storage = FlutterSecureStorage();
  final _formKey = GlobalKey<FormState>();
  final TextEditingController ihbNameController     = TextEditingController();
  final TextEditingController contactController     = TextEditingController();
  final TextEditingController tmtRequiredController = TextEditingController();
  final TextEditingController siteAreaController    = TextEditingController();

  // ── Search controllers for DropdownButton2 ──
  final TextEditingController _professionSearchController     = TextEditingController();
  final TextEditingController _constructionSearchController   = TextEditingController();
  final TextEditingController _blockSearchController          = TextEditingController();
  final TextEditingController _gpsSearchController            = TextEditingController();
  final TextEditingController _brandSearchController          = TextEditingController();
  final TextEditingController _siteStatusSearchController     = TextEditingController();
  final TextEditingController _dealerRetailerSearchController = TextEditingController();
  final TextEditingController _masonSearchController          = TextEditingController();

  List<dynamic> _gpsList = [];
  int?    _selectedGpsId;
  int?    selectedBlock;
  int?    _selectedBrandId;
  String? _selectedProfession;
  String? _selectedConstructionType;
  String? _selectedSiteStatus;
  bool    _isSubmitting  = false;
  late Future<List<dynamic>> _blocksFuture;
  List<Map<String, dynamic>> _brands = [];
  bool _isLoadingGps = false;

  // ── References state ──
  // We store selected IDs separately so we can resolve them to list-object
  // references after the list loads, fixing the Map identity equality bug.
  List<Map<String, dynamic>> _dealerRetailerList  = [];
  List<Map<String, dynamic>> _masonList           = [];
  bool                       _isLoadingReferences = false;

  // These are the ACTUAL selected objects from the lists (same reference).
  Map<String, dynamic>? _selectedDealerRetailer;
  Map<String, dynamic>? _selectedMason;

  // IDs used to pre-select once lists load (from /ihb-visit response).
  int? _preselectedTagCustomerId;
  int? _preselectedTagMasonId;

  // ── Fetched (pre-fill) display values from /ihb-visit ──
  String? _fetchedProfession;
  String? _fetchedConstructionType;
  String? _fetchedSiteStatus;
  String? _fetchedBlockName;
  String? _fetchedGpsName;
  String? _fetchedBrandName;
  String? _fetchedTagCustomerName;
  String? _fetchedTagMasonName;

  final List<String> _professionOptions = [
    'Engineer', 'Doctor', 'Businessman', 'Professor', 'Advocate',
    'Teacher', 'Service Holder', 'Farmer', 'Army', 'Nurse', 'Other',
  ];

  final List<String> _constructionTypeOptions = [
    'Residential', 'Commercial', 'Industrial', 'Institutional',
    'Infrastructural', 'Educational', 'Assembly', 'Storage',
  ];

  final List<String> _siteStatusOptions = [
    'Layout', 'Excavation', 'Foundation', 'Tie Beam', 'Plinth Level',
    'GF Lintel Level', 'GF Slab Level', 'FF Lintel Level', 'FF Slab Level',
    'SF Lintel Level', 'Planning', 'Ongoing Construction',
    'Near Completion', 'Completed', 'Other',
  ];

  // ─────────────────────────────────────────────────────────────────────────
  // Lifecycle
  // ─────────────────────────────────────────────────────────────────────────

  @override
  void initState() {
    super.initState();
    _blocksFuture = fetchUserBlocks();
    _initFormData();
  }

  /// Loads /ihb-visit data, populates all fields, then sequentially kicks off
  /// GPS and reference loading with the correct tag IDs already extracted.
  /// Everything is awaited in order so there is zero race condition.
  Future<void> _initFormData() async {
    final data = await fetchIhbVisitData();
    if (!mounted) return;
    if (data.isEmpty || data['data'] == null) return;

    final dynamic rawData = data['data'];
    late Map<String, dynamic> ihbData;
    if (rawData is List) {
      if (rawData.isEmpty) return;
      ihbData = rawData[0] as Map<String, dynamic>;
    } else if (rawData is Map) {
      ihbData = rawData as Map<String, dynamic>;
    } else {
      return;
    }

    // ── Extract tag IDs BEFORE setState so they are ready for fetchReferences ──
    final rawTagCustomer = ihbData['tag_customer'];
    final rawTagMason    = ihbData['tag_mason'];
    final int? tagCustomerId =
        (rawTagCustomer != null && rawTagCustomer.toString() != '0')
            ? int.tryParse(rawTagCustomer.toString())
            : null;
    final int? tagMasonId =
        (rawTagMason != null && rawTagMason.toString() != '0')
            ? int.tryParse(rawTagMason.toString())
            : null;

    final String? tagCustomerName = ihbData['tag_customer_name']?.toString();
    final String? tagMasonName    = ihbData['tag_mason_name']?.toString();

    // ── Brands: extract from response BEFORE setState so matching is clean ──
    final List<Map<String, dynamic>> brandList =
        data['oher_brand'] != null
            ? List<Map<String, dynamic>>.from(data['oher_brand'])
            : <Map<String, dynamic>>[];
    final int? parsedObr = ihbData['obr'] != null
        ? int.tryParse(ihbData['obr'].toString())
        : null;
    // Prefer the brand whose other_brand_id matches obr; fall back to first
    Map<String, dynamic>? matchedBrand;
    if (parsedObr != null) {
      final idx = brandList.indexWhere((b) => b['other_brand_id'] == parsedObr);
      matchedBrand = idx != -1 ? brandList[idx] : (brandList.isNotEmpty ? brandList.first : null);
    } else if (brandList.isNotEmpty) {
      matchedBrand = brandList.first;
    }

    // ── Single setState — every field set atomically, no ordering issues ──
    setState(() {
      ihbNameController.text     = ihbData['customer_name']?.toString()    ?? '';
      contactController.text     = ihbData['customer_contact']?.toString() ?? '';
      _fetchedProfession         = ihbData['ihb_proffession']?.toString();
      _fetchedConstructionType   = ihbData['contruction_type']?.toString();
      _fetchedSiteStatus         = ihbData['site_status']?.toString();
      _fetchedBlockName          = ihbData['zone_name']?.toString();
      _fetchedGpsName            = ihbData['gp_name']?.toString();
      tmtRequiredController.text = ihbData['tmt_required']?.toString() ?? '';
      siteAreaController.text    = ihbData['site_area']?.toString()    ?? '';
      selectedBlock              = ihbData['zone_id'];

      // Store tag IDs so manual block-change flow can also read them
      _preselectedTagCustomerId = tagCustomerId;
      _preselectedTagMasonId    = tagMasonId;
      _fetchedTagCustomerName   = tagCustomerName;
      _fetchedTagMasonName      = tagMasonName;

      // ── Brands: populate list + pre-select matched brand ──
      _brands           = brandList;
      _selectedBrandId  = matchedBrand?['other_brand_id'];
      _fetchedBrandName = matchedBrand?['brand_name']?.toString();

      // ── Profession ──
      final apiProfession = ihbData['ihb_proffession']?.toString() ?? '';
      _selectedProfession = (apiProfession.isNotEmpty &&
              _professionOptions.contains(apiProfession))
          ? apiProfession
          : _professionOptions.first;

      // ── Construction type ──
      final apiConstructionType = ihbData['contruction_type']?.toString() ?? '';
      _selectedConstructionType = (apiConstructionType.isNotEmpty &&
              _constructionTypeOptions.contains(apiConstructionType))
          ? apiConstructionType
          : _constructionTypeOptions.first;

      // ── Site status ──
      final apiSiteStatus = ihbData['site_status']?.toString() ?? '';
      _selectedSiteStatus = (apiSiteStatus.isNotEmpty &&
              _siteStatusOptions.contains(apiSiteStatus))
          ? apiSiteStatus
          : _siteStatusOptions.first;
    });

    // ── Now fire GPS + references AFTER setState has flushed ──
    // Both receive the tag IDs as explicit arguments — no reliance on
    // instance fields that might not be visible yet to the async functions.
    if (ihbData['zone_id'] != null) {
      final int zoneId = ihbData['zone_id'] as int;
      _loadGpsForBlock(zoneId);
      await fetchReferences(
        zoneId,
        applyPreselection: true,
        tagCustomerId: tagCustomerId,
        tagMasonId: tagMasonId,
      );
    }
  }

  @override
  void dispose() {
    ihbNameController.dispose();
    contactController.dispose();
    tmtRequiredController.dispose();
    siteAreaController.dispose();
    _professionSearchController.dispose();
    _constructionSearchController.dispose();
    _blockSearchController.dispose();
    _gpsSearchController.dispose();
    _brandSearchController.dispose();
    _siteStatusSearchController.dispose();
    _dealerRetailerSearchController.dispose();
    _masonSearchController.dispose();
    super.dispose();
  }

  // ─────────────────────────────────────────────────────────────────────────
  // API methods
  // ─────────────────────────────────────────────────────────────────────────

  void _loadGpsForBlock(int blockId) {
    setState(() {
      _isLoadingGps  = true;
      _gpsList       = [];
      _selectedGpsId = null;
    });
    fetchGpsData(blockId).then((gpsData) {
      setState(() {
        _gpsList      = gpsData;
        _isLoadingGps = false;
        if (_gpsList.isNotEmpty) _selectedGpsId = _gpsList.first['gp_id'];
      });
    }).catchError((error) {
      setState(() => _isLoadingGps = false);
      print("Error loading GPS data: $error");
    });
  }

  /// Fetches dealer/retailer + mason list for [zoneId].
  ///
  /// [tagCustomerId] and [tagMasonId] are passed EXPLICITLY from [_initFormData]
  /// to avoid the race condition where the async function reads instance fields
  /// that setState() has not yet flushed. For manual block-change calls, omit
  /// these params (they default to null) and pass [applyPreselection] = false.
  ///
  /// After the list loads, the selected value is resolved to the SAME Map object
  /// instance that lives inside the list, which is required for
  /// DropdownButtonFormField2 value equality to work correctly.
  Future<void> fetchReferences(
    int zoneId, {
    bool applyPreselection = false,
    int? tagCustomerId,
    int? tagMasonId,
  }) async {
    setState(() {
      _isLoadingReferences    = true;
      _dealerRetailerList     = [];
      _masonList              = [];
      _selectedDealerRetailer = null;
      _selectedMason          = null;
    });

    // Use explicitly passed IDs when available (initial load path).
    // Fall back to instance fields for any other caller.
    final int? resolvedCustomerId = tagCustomerId ?? _preselectedTagCustomerId;
    final int? resolvedMasonId    = tagMasonId    ?? _preselectedTagMasonId;

    try {
      String? token = await _storage.read(key: 'token');
      if (token == null) throw Exception("Token not found");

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
        final responseData = jsonDecode(response.body) as Map<String, dynamic>;
        print("REFERENCES##$responseData");
        if (responseData['success']) {
          final dealers = List<Map<String, dynamic>>.from(
              responseData['data']['dealer_retailer'] ?? []);
          final masons = List<Map<String, dynamic>>.from(
              responseData['data']['mason'] ?? []);

          Map<String, dynamic>? preDealer;
          Map<String, dynamic>? preMason;

          if (applyPreselection) {
            // Resolve to the SAME object reference from the loaded list so
            // DropdownButtonFormField2's == check passes correctly.
            if (resolvedCustomerId != null) {
              final idx = dealers.indexWhere(
                  (d) => d['cust_id']?.toString() == resolvedCustomerId.toString());
              if (idx != -1) preDealer = dealers[idx];
            }
            if (resolvedMasonId != null) {
              final idx = masons.indexWhere(
                  (m) => m['cust_id']?.toString() == resolvedMasonId.toString());
              if (idx != -1) preMason = masons[idx];
            }
          }

          setState(() {
            _dealerRetailerList     = dealers;
            _masonList              = masons;
            _selectedDealerRetailer = preDealer;
            _selectedMason          = preMason;
          });
        } else {
          throw Exception(
              responseData['message'] ?? "Failed to fetch references");
        }
      } else {
        throw Exception("Failed to load data: ${response.reasonPhrase}");
      }
    } catch (e) {
      print("Error fetching references: $e");
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Error loading references: $e")),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoadingReferences = false);
    }
  }

  Future<List<dynamic>> fetchGpsData(int zoneId) async {
    try {
      String? token = await _storage.read(key: 'token');
      if (token == null) throw Exception("Token not found");

      final response = await http.post(
        Uri.parse('$baseUrl/fetch-gps'),
        headers: {
          'X-App-Version': '2.1.1',
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({'customer_block': zoneId.toString()}),
      );

      if (response.statusCode == 200) {
        final responseData = jsonDecode(response.body) as Map<String, dynamic>;
        print("response gps $responseData");
        if (responseData['success']) return responseData['data']['data'];
        throw Exception(
            responseData['message'] ?? "Failed to fetch GPS data");
      } else {
        throw Exception(
            "Failed to load GPS data: ${response.reasonPhrase}");
      }
    } catch (e) {
      print("Error fetching GPS data: $e");
      return [];
    }
  }

  Future<List<dynamic>> fetchUserBlocks() async {
    try {
      String? token = await _storage.read(key: 'token');
      if (token == null) throw Exception("Token not found");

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
        final responseData = jsonDecode(response.body) as Map<String, dynamic>;
        print("response block $responseData");
        if (responseData['success']) return responseData['data'];
        throw Exception(
            responseData['message'] ?? "Failed to fetch blocks");
      } else {
        throw Exception("Failed to load data: ${response.reasonPhrase}");
      }
    } catch (e) {
      print("Error fetching blocks: $e");
      return [];
    }
  }

  Future<Map<String, dynamic>> fetchIhbVisitData() async {
    print("fetchIhbVisitData ###");
    try {
      String? token = await _storage.read(key: 'token');
      if (token == null) throw Exception("Token not found");

      final response = await http.post(
        Uri.parse('$baseUrl/ihb-visit'),
        headers: {
          'X-App-Version': '2.1.1',
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({}),
      );

      if (response.statusCode == 200) {
        final responseData = jsonDecode(response.body) as Map<String, dynamic>;
        print("response IHB - visit $responseData");
        if (responseData['success']) {
          // Do NOT call setState here — _initFormData owns all state mutations
          // so that every field is set atomically with no ordering issues.
          return responseData['data'];
        } else {
          throw Exception(
              responseData['message'] ?? "Failed to fetch IHB visit data");
        }
      } else {
        throw Exception("Failed to load data: ${response.reasonPhrase}");
      }
    } catch (e) {
      print("Error fetching IHB visit data: $e");
      return {};
    }
  }

  Future<void> submitForm() async {
    if (_formKey.currentState!.validate()) {
      setState(() => _isSubmitting = true);
      try {
        Position position = await getLocation();
        String? token = await _storage.read(key: 'token');
        if (token == null) throw Exception("Token not found");

        // Send the currently selected cust_id, or 0 if nothing selected.
        // This correctly reflects any update the user made in the dropdowns.
        dynamic tagCustomerValue =
            (_selectedDealerRetailer != null &&
                    _selectedDealerRetailer!['cust_id'] != null &&
                    _selectedDealerRetailer!['cust_id']
                        .toString()
                        .isNotEmpty)
                ? _selectedDealerRetailer!['cust_id']
                : 0;

        dynamic tagMasonValue =
            (_selectedMason != null &&
                    _selectedMason!['cust_id'] != null &&
                    _selectedMason!['cust_id'].toString().isNotEmpty)
                ? _selectedMason!['cust_id']
                : 0;

        final response = await http.post(
          Uri.parse('$baseUrl/ihb-update'),
          headers: {
            'X-App-Version': '2.1.1',
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $token',
          },
          body: jsonEncode({
            'customer_contact': contactController.text,
            'customer_name':    ihbNameController.text,
            's_status':         _selectedSiteStatus,
            'tmt_required':     tmtRequiredController.text,
            'site_area':        siteAreaController.text,
            'ihb_proffession':  _selectedProfession,
            'c_type':           _selectedConstructionType,
            'other_brand':      _selectedBrandId,
            'gps':              _selectedGpsId,
            'lati':             position.latitude,
            'longi':            position.longitude,
            'tag_customer':     tagCustomerValue,
            'tag_mason':        tagMasonValue,
          }),
        );

        if (response.statusCode == 200) {
          final responseData = jsonDecode(response.body);
          if (responseData['success']) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content:         Text(responseData['message']),
                backgroundColor: Colors.green,
              ),
            );
            widget.onSuccess();
          } else {
            throw Exception(responseData['message'] ?? "Failed to update");
          }
        } else {
          throw Exception(
              "Failed to submit data: ${response.reasonPhrase}");
        }
      } catch (e) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text("Error: $e")));
      } finally {
        setState(() => _isSubmitting = false);
      }
    }
  }

  // ─────────────────────────────────────────────────────────────────────────
  // UI helpers
  // ─────────────────────────────────────────────────────────────────────────

  InputDecoration _inputDecoration(String label, IconData icon,
      {String? hintText}) {
    return InputDecoration(
      labelText:      label,
      hintText:       hintText,
      labelStyle:     TextStyle(color: _C.textSecondary, fontSize: 13),
      prefixIcon:     Icon(icon, size: 18, color: _C.brand.withOpacity(0.8)),
      filled:         true,
      fillColor:      _C.bg.withOpacity(0.5),
      contentPadding: EdgeInsets.zero,
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Colors.grey.withOpacity(0.15)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: _C.brand, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Colors.red.shade300),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Colors.red.shade400, width: 1.5),
      ),
    );
  }

  InputDecoration _textFieldDecoration(String label, IconData icon) {
    return InputDecoration(
      labelText:      label,
      labelStyle:     TextStyle(color: _C.textSecondary, fontSize: 13),
      prefixIcon:     Icon(icon, size: 18, color: _C.brand.withOpacity(0.8)),
      filled:         true,
      fillColor:      _C.bg.withOpacity(0.5),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Colors.grey.withOpacity(0.15)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: _C.brand, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Colors.red.shade300),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Colors.red.shade400, width: 1.5),
      ),
    );
  }

  ButtonStyleData get _buttonStyle =>
      ButtonStyleData(height: 56, padding: const EdgeInsets.only(right: 10));

  DropdownStyleData get _dropdownStyle => DropdownStyleData(
        maxHeight: 300,
        decoration:
            BoxDecoration(borderRadius: BorderRadius.circular(12)),
      );

  MenuItemStyleData get _menuItemStyle =>
      const MenuItemStyleData(height: 48);

  Widget _searchWidget(
      TextEditingController controller, String hint) {
    return Container(
      height:  50,
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
      child: TextFormField(
        controller: controller,
        decoration: InputDecoration(
          isDense:        true,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          hintText:  hint,
          hintStyle: const TextStyle(fontSize: 12),
          border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8)),
        ),
      ),
    );
  }

  Widget _buildFetchedValueDisplay(String? label, String? value) {
    if (value == null || value.isEmpty) return const SizedBox();
    return Container(
      padding:    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      margin:     const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color:        _C.bg,
        borderRadius: BorderRadius.circular(6),
        border:       Border.all(color: Colors.grey.withOpacity(0.1)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            "$label: ",
            style: TextStyle(
                fontSize:   12,
                color:      _C.textSecondary,
                fontWeight: FontWeight.w500),
          ),
          Text(
            value,
            style: const TextStyle(
                fontSize:   13,
                fontWeight: FontWeight.w600,
                color:      _C.brand),
          ),
        ],
      ),
    );
  }

  Widget _buildCardSection({
    required String  title,
    required String? currentValue,
    required Widget  dropdown,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color:        _C.surface,
        borderRadius: BorderRadius.circular(16),
        border:       Border.all(color: Colors.grey.withOpacity(0.15)),
        boxShadow: [
          BoxShadow(
            color:      Colors.black.withOpacity(0.02),
            blurRadius: 10,
            offset:     const Offset(0, 4),
          ),
        ],
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Container(
              width:  4,
              height: 16,
              decoration: BoxDecoration(
                  color:        _C.brand,
                  borderRadius: BorderRadius.circular(2)),
            ),
            const SizedBox(width: 8),
            Text(title,
                style: TextStyle(
                    fontSize:   15,
                    fontWeight: FontWeight.w700,
                    color:      _C.textPrimary)),
          ]),
          const SizedBox(height: 16),
          if (currentValue != null && currentValue.isNotEmpty)
            _buildFetchedValueDisplay("Current Value", currentValue),
          dropdown,
        ],
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────────────────
  // Individual dropdown builders
  // ─────────────────────────────────────────────────────────────────────────

  Widget _buildProfessionDropdown() {
    return DropdownButtonFormField2<String>(
      value:      _selectedProfession,
      isExpanded: true,
      decoration: _inputDecoration(
          'Update Profession', FontAwesomeIcons.briefcase),
      hint:  const Text('Select Profession'),
      items: _professionOptions
          .map((v) =>
              DropdownMenuItem<String>(value: v, child: Text(v)))
          .toList(),
      onChanged: (v) => setState(() => _selectedProfession = v),
      buttonStyleData:   _buttonStyle,
      dropdownStyleData: _dropdownStyle,
      menuItemStyleData: _menuItemStyle,
      dropdownSearchData: DropdownSearchData(
        searchController:        _professionSearchController,
        searchInnerWidgetHeight: 50,
        searchInnerWidget: _searchWidget(
            _professionSearchController, 'Search profession...'),
        searchMatchFn: (item, q) => item.value
            .toString()
            .toLowerCase()
            .contains(q.toLowerCase()),
      ),
      onMenuStateChange: (open) {
        if (!open) _professionSearchController.clear();
      },
    );
  }

  Widget _buildConstructionTypeDropdown() {
    return DropdownButtonFormField2<String>(
      value:      _selectedConstructionType,
      isExpanded: true,
      decoration:
          _inputDecoration('Update Type', FontAwesomeIcons.building),
      hint:  const Text('Select Construction Type'),
      items: _constructionTypeOptions
          .map((v) =>
              DropdownMenuItem<String>(value: v, child: Text(v)))
          .toList(),
      onChanged: (v) => setState(() => _selectedConstructionType = v),
      buttonStyleData:   _buttonStyle,
      dropdownStyleData: _dropdownStyle,
      menuItemStyleData: _menuItemStyle,
      dropdownSearchData: DropdownSearchData(
        searchController:        _constructionSearchController,
        searchInnerWidgetHeight: 50,
        searchInnerWidget: _searchWidget(
            _constructionSearchController, 'Search construction type...'),
        searchMatchFn: (item, q) => item.value
            .toString()
            .toLowerCase()
            .contains(q.toLowerCase()),
      ),
      onMenuStateChange: (open) {
        if (!open) _constructionSearchController.clear();
      },
    );
  }

  Widget _buildSiteStatusDropdown() {
    return DropdownButtonFormField2<String>(
      value:      _selectedSiteStatus,
      isExpanded: true,
      decoration:
          _inputDecoration('Update Status', FontAwesomeIcons.infoCircle),
      hint:  const Text('Select Site Status'),
      items: _siteStatusOptions
          .map((v) =>
              DropdownMenuItem<String>(value: v, child: Text(v)))
          .toList(),
      onChanged: (v) => setState(() => _selectedSiteStatus = v),
      buttonStyleData:   _buttonStyle,
      dropdownStyleData: _dropdownStyle,
      menuItemStyleData: _menuItemStyle,
      dropdownSearchData: DropdownSearchData(
        searchController:        _siteStatusSearchController,
        searchInnerWidgetHeight: 50,
        searchInnerWidget: _searchWidget(
            _siteStatusSearchController, 'Search site status...'),
        searchMatchFn: (item, q) => item.value
            .toString()
            .toLowerCase()
            .contains(q.toLowerCase()),
      ),
      onMenuStateChange: (open) {
        if (!open) _siteStatusSearchController.clear();
      },
    );
  }

  Widget _buildBlockDropdown(List<dynamic> blocks) {
    return DropdownButtonFormField2<int?>(
      value:      selectedBlock,
      isExpanded: true,
      decoration:
          _inputDecoration('Update Block', FontAwesomeIcons.building),
      hint:  const Text('Select Block'),
      items: blocks
          .map((v) => DropdownMenuItem<int?>(
                value: v['zone_id'],
                child: Text(v['zone_name'] ?? ''),
              ))
          .toList(),
      onChanged: (v) {
        setState(() {
          selectedBlock  = v;
          _selectedGpsId = null;
        });
        if (v != null) {
          _loadGpsForBlock(v);
          // User manually changed block → no preselection for references
          fetchReferences(v, applyPreselection: false);
        }
      },
      validator: (v) => v == null ? 'Please select a Block' : null,
      buttonStyleData:   _buttonStyle,
      dropdownStyleData: _dropdownStyle,
      menuItemStyleData: _menuItemStyle,
      dropdownSearchData: DropdownSearchData(
        searchController:        _blockSearchController,
        searchInnerWidgetHeight: 50,
        searchInnerWidget:
            _searchWidget(_blockSearchController, 'Search block...'),
        searchMatchFn: (item, q) {
          final name = blocks.firstWhere(
            (b) => b['zone_id'] == item.value,
            orElse: () => {'zone_name': ''},
          )['zone_name'] ?? '';
          return name
              .toString()
              .toLowerCase()
              .contains(q.toLowerCase());
        },
      ),
      onMenuStateChange: (open) {
        if (!open) _blockSearchController.clear();
      },
    );
  }

  Widget _buildGpsDropdown() {
    if (_isLoadingGps) {
      return Center(
          child: CircularProgressIndicator(color: _C.brand));
    }
    return DropdownButtonFormField2<int?>(
      value:      _selectedGpsId,
      isExpanded: true,
      decoration: _inputDecoration(
        'Update GP/MC',
        FontAwesomeIcons.mapMarkerAlt,
        hintText:
            _gpsList.isEmpty ? 'Select a block first' : 'Select GPS',
      ),
      hint:  const Text('Select GPS'),
      items: _gpsList.isNotEmpty
          ? _gpsList
              .map((gps) => DropdownMenuItem<int?>(
                    value: gps['gp_id'],
                    child: Text(gps['gp_name'] ?? 'Unknown GPS'),
                  ))
              .toList()
          : [
              const DropdownMenuItem<int?>(
                  value: null, child: Text('No GPS available'))
            ],
      onChanged: _gpsList.isNotEmpty
          ? (v) => setState(() => _selectedGpsId = v)
          : null,
      validator: (v) => (v == null && _gpsList.isNotEmpty)
          ? 'Please select a GPS'
          : null,
      buttonStyleData:   _buttonStyle,
      dropdownStyleData: _dropdownStyle,
      menuItemStyleData: _menuItemStyle,
      dropdownSearchData: DropdownSearchData(
        searchController:        _gpsSearchController,
        searchInnerWidgetHeight: 50,
        searchInnerWidget:
            _searchWidget(_gpsSearchController, 'Search GP/MC...'),
        searchMatchFn: (item, q) {
          final name = _gpsList.firstWhere(
            (g) => g['gp_id'] == item.value,
            orElse: () => {'gp_name': ''},
          )['gp_name'] ?? '';
          return name
              .toString()
              .toLowerCase()
              .contains(q.toLowerCase());
        },
      ),
      onMenuStateChange: (open) {
        if (!open) _gpsSearchController.clear();
      },
    );
  }

  Widget _buildBrandDropdown() {
    return DropdownButtonFormField2<int?>(
      value:      _selectedBrandId,
      isExpanded: true,
      decoration:
          _inputDecoration('Update Brand', FontAwesomeIcons.tag),
      hint:  const Text('Select Brand'),
      items: _brands.isNotEmpty
          ? _brands
              .map((b) => DropdownMenuItem<int?>(
                    value: b['other_brand_id'],
                    child: Text(b['brand_name'] ?? ''),
                  ))
              .toList()
          : [
              const DropdownMenuItem<int?>(
                  value: null, child: Text('No brands available'))
            ],
      onChanged: _brands.isNotEmpty
          ? (v) => setState(() => _selectedBrandId = v)
          : null,
      validator: (v) =>
          (v == null && _brands.isNotEmpty) ? 'Please select a Brand' : null,
      buttonStyleData:   _buttonStyle,
      dropdownStyleData: _dropdownStyle,
      menuItemStyleData: _menuItemStyle,
      dropdownSearchData: DropdownSearchData(
        searchController:        _brandSearchController,
        searchInnerWidgetHeight: 50,
        searchInnerWidget:
            _searchWidget(_brandSearchController, 'Search brand...'),
        searchMatchFn: (item, q) {
          final name = _brands.firstWhere(
            (b) => b['other_brand_id'] == item.value,
            orElse: () => {'brand_name': ''},
          )['brand_name'] ?? '';
          return name
              .toString()
              .toLowerCase()
              .contains(q.toLowerCase());
        },
      ),
      onMenuStateChange: (open) {
        if (!open) _brandSearchController.clear();
      },
    );
  }

  // ── KEY FIX for dealer/retailer dropdown ──
  // valueToString is used internally by DropdownButtonFormField2 to compare
  // items. By providing a custom equality check via the items' value directly,
  // we ensure the pre-selected object (which IS the same reference from the
  // list) matches correctly. The real fix is in fetchReferences() above where
  // we use indexWhere + list[idx] instead of firstWhere which created a copy.
  Widget _buildDealerRetailerDropdown() {
    return DropdownButtonFormField2<Map<String, dynamic>>(
      value:      _selectedDealerRetailer,
      isExpanded: true,
      decoration: _inputDecoration(
          'Dealer / Retailer', FontAwesomeIcons.store),
      hint: const Text('Select Dealer / Retailer'),
      items: _dealerRetailerList
          .map((item) => DropdownMenuItem<Map<String, dynamic>>(
                value: item,
                child: Text(item['details'] ?? '',
                    style: const TextStyle(fontSize: 14)),
              ))
          .toList(),
      onChanged: (v) => setState(() => _selectedDealerRetailer = v),
      buttonStyleData:   _buttonStyle,
      dropdownStyleData: _dropdownStyle,
      menuItemStyleData: _menuItemStyle,
      dropdownSearchData: DropdownSearchData(
        searchController:        _dealerRetailerSearchController,
        searchInnerWidgetHeight: 50,
        searchInnerWidget: _searchWidget(
            _dealerRetailerSearchController,
            'Search dealer/retailer...'),
        searchMatchFn: (item, q) =>
            (item.value?['details']?.toString() ?? '')
                .toLowerCase()
                .contains(q.toLowerCase()),
      ),
      onMenuStateChange: (open) {
        if (!open) _dealerRetailerSearchController.clear();
      },
    );
  }

  // ── KEY FIX for mason dropdown — same approach ──
  Widget _buildMasonDropdown() {
    return DropdownButtonFormField2<Map<String, dynamic>>(
      value:      _selectedMason,
      isExpanded: true,
      decoration: _inputDecoration('Mason', FontAwesomeIcons.hardHat),
      hint:       const Text('Select Mason'),
      items: _masonList
          .map((item) => DropdownMenuItem<Map<String, dynamic>>(
                value: item,
                child: Text(item['details'] ?? '',
                    style: const TextStyle(fontSize: 14)),
              ))
          .toList(),
      onChanged: (v) => setState(() => _selectedMason = v),
      buttonStyleData:   _buttonStyle,
      dropdownStyleData: _dropdownStyle,
      menuItemStyleData: _menuItemStyle,
      dropdownSearchData: DropdownSearchData(
        searchController:        _masonSearchController,
        searchInnerWidgetHeight: 50,
        searchInnerWidget: _searchWidget(
            _masonSearchController, 'Search mason...'),
        searchMatchFn: (item, q) =>
            (item.value?['details']?.toString() ?? '')
                .toLowerCase()
                .contains(q.toLowerCase()),
      ),
      onMenuStateChange: (open) {
        if (!open) _masonSearchController.clear();
      },
    );
  }

  // ─────────────────────────────────────────────────────────────────────────
  // References section card
  // ─────────────────────────────────────────────────────────────────────────

  Widget _buildReferencesSection() {
    if (selectedBlock == null &&
        _dealerRetailerList.isEmpty &&
        _masonList.isEmpty &&
        !_isLoadingReferences) {
      if ((_fetchedTagCustomerName == null || _fetchedTagCustomerName!.isEmpty) &&
          (_fetchedTagMasonName == null || _fetchedTagMasonName!.isEmpty)) {
        return const SizedBox();
      }
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color:        _C.surface,
        borderRadius: BorderRadius.circular(16),
        border:       Border.all(color: Colors.grey.withOpacity(0.15)),
        boxShadow: [
          BoxShadow(
            color:      Colors.black.withOpacity(0.02),
            blurRadius: 10,
            offset:     const Offset(0, 4),
          ),
        ],
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Container(
              width:  4,
              height: 16,
              decoration: BoxDecoration(
                  color:        _C.brand,
                  borderRadius: BorderRadius.circular(2)),
            ),
            const SizedBox(width: 8),
            Text("References",
                style: TextStyle(
                    fontSize:   15,
                    fontWeight: FontWeight.w700,
                    color:      _C.textPrimary)),
          ]),
          const SizedBox(height: 16),

          if (_isLoadingReferences)
            Center(
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(vertical: 12),
                child: CircularProgressIndicator(
                    color: _C.brand, strokeWidth: 2),
              ),
            )
          else ...[
            // ── Dealer / Retailer ──
            if (_fetchedTagCustomerName != null && _fetchedTagCustomerName!.isNotEmpty)
              _buildFetchedValueDisplay("Current Dealer", _fetchedTagCustomerName),
            if (_dealerRetailerList.isNotEmpty) ...[
              _buildDealerRetailerDropdown(),
              const SizedBox(height: 16),
            ] else if (_fetchedTagCustomerName != null && _fetchedTagCustomerName!.isNotEmpty) ...[
              const SizedBox(height: 16),
            ],

            // ── Mason ──
            if (_fetchedTagMasonName != null && _fetchedTagMasonName!.isNotEmpty)
              _buildFetchedValueDisplay("Current Mason", _fetchedTagMasonName),
            if (_masonList.isNotEmpty) ...[
              _buildMasonDropdown(),
            ],

            if (_dealerRetailerList.isEmpty && _masonList.isEmpty &&
                (_fetchedTagCustomerName == null || _fetchedTagCustomerName!.isEmpty) &&
                (_fetchedTagMasonName == null || _fetchedTagMasonName!.isEmpty))
              Padding(
                padding:
                    const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  'No dealer/retailer or mason found for this block.',
                  style: TextStyle(
                      fontSize: 13, color: _C.textSecondary),
                ),
              ),
          ],
        ],
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────────────────
  // Build
  // ─────────────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Form(
          key: _formKey,
          child: Column(
            children: [
              // ── IHB Name ──
              TextFormField(
                controller: ihbNameController,
                decoration: _textFieldDecoration(
                    'IHB Name', FontAwesomeIcons.user),
                validator: (v) => (v == null || v.isEmpty)
                    ? 'Please enter IHB Name'
                    : null,
              ),
              const SizedBox(height: 16),

              // ── Contact ──
              TextFormField(
                controller:   contactController,
                keyboardType: TextInputType.phone,
                decoration:
                    _textFieldDecoration('Contact', FontAwesomeIcons.phone),
                validator: (v) {
                  if (v == null || v.isEmpty)
                    return 'Please enter Contact';
                  if (!RegExp(r'^[0-9]{10}$').hasMatch(v))
                    return 'Contact must be exactly 10 digits';
                  return null;
                },
              ),
              const SizedBox(height: 16),

              // ── Profession ──
              _buildCardSection(
                title:        "Profession",
                currentValue: _fetchedProfession,
                dropdown:     _buildProfessionDropdown(),
              ),

              // ── Construction Type ──
              _buildCardSection(
                title:        "Construction Type",
                currentValue: _fetchedConstructionType,
                dropdown:     _buildConstructionTypeDropdown(),
              ),

              // ── Location Details ──
              _buildCardSection(
                title: "Location Details",
                currentValue: _fetchedGpsName != null
                    ? "$_fetchedBlockName - $_fetchedGpsName"
                    : _fetchedBlockName,
                dropdown: Column(children: [
                  FutureBuilder<List<dynamic>>(
                    future: _blocksFuture,
                    builder: (context, snapshot) {
                      if (snapshot.connectionState ==
                          ConnectionState.waiting) {
                        return Center(
                            child: CircularProgressIndicator(
                                color: _C.brand));
                      } else if (snapshot.hasError) {
                        return Center(
                            child:
                                Text("Error: ${snapshot.error}"));
                      } else if (!snapshot.hasData ||
                          snapshot.data!.isEmpty) {
                        return DropdownButtonFormField2<int?>(
                          value:     null,
                          decoration: _inputDecoration(
                              'Block', FontAwesomeIcons.building),
                          items: [
                            const DropdownMenuItem<int?>(
                                value: null,
                                child: Text('No blocks available'))
                          ],
                          onChanged:         null,
                          buttonStyleData:   _buttonStyle,
                          dropdownStyleData: _dropdownStyle,
                          menuItemStyleData: _menuItemStyle,
                        );
                      } else {
                        return _buildBlockDropdown(snapshot.data!);
                      }
                    },
                  ),
                  const SizedBox(height: 16),
                  _buildGpsDropdown(),
                ]),
              ),

              // ── References (Dealer/Retailer + Mason) ──
              _buildReferencesSection(),

              // ── Brand Information ──
              _buildCardSection(
                title:        "Brand Information",
                currentValue: _fetchedBrandName,
                dropdown:     _buildBrandDropdown(),
              ),

              // ── Site Status ──
              _buildCardSection(
                title:        "Site Status",
                currentValue: _fetchedSiteStatus,
                dropdown:     _buildSiteStatusDropdown(),
              ),
              const SizedBox(height: 8),

              // ── TMT Required ──
              TextFormField(
                controller: tmtRequiredController,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: _textFieldDecoration(
                    'TMT Required (KG)', FontAwesomeIcons.cogs),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Please enter TMT Required';
                  }
                  if (value.trim().length < 3) {
                    return 'Minimum 3 digits required';
                  }
                  if (value.trim().startsWith('0')) {
                    return 'Invalid Value';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),

              // ── Site Area ──
              TextFormField(
                controller: siteAreaController,
                decoration: _textFieldDecoration(
                    'Site Area (sqft)', FontAwesomeIcons.mapMarkerAlt),
              ),
              const SizedBox(height: 24),

              // ── Submit ──
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _isSubmitting ? null : submitForm,
                  icon: _isSubmitting
                      ? const SizedBox(
                          width:  20,
                          height: 20,
                          child:  CircularProgressIndicator(
                              color: Colors.white, strokeWidth: 2.5),
                        )
                      : const Icon(Icons.send_rounded,
                          color: Colors.white, size: 20),
                  label: Text(
                    _isSubmitting ? "Updating..." : "Update Details",
                    style: const TextStyle(
                      color:         Colors.white,
                      fontSize:      16,
                      fontWeight:    FontWeight.w600,
                      letterSpacing: 0.5,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _C.brand,
                    foregroundColor: Colors.white,
                    padding:
                        const EdgeInsets.symmetric(vertical: 16),
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}