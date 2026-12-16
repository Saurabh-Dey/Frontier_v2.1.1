import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:geolocator/geolocator.dart';
import 'package:dropdown_button2/dropdown_button2.dart';
import 'package:provider/provider.dart';
import 'package:test/providers/visit_provider.dart';
import 'package:test/screens/Visits/Influencer/visitInfluencerFormNew.dart';
import '../../../config/url.dart';

class InfluencerTask extends StatefulWidget {
  final String? selectedGps;
  final Function(String?)? onGpsSelected;
  final VoidCallback? onUpdatePressed;
  final bool? isUpdating;

  const InfluencerTask({
    Key? key,
    this.selectedGps,
    this.onGpsSelected,
    this.onUpdatePressed,
    this.isUpdating,
  }) : super(key: key);

  @override
  _InfluencerTaskState createState() => _InfluencerTaskState();
}

class _InfluencerTaskState extends State<InfluencerTask>
    with TickerProviderStateMixin {
  final FlutterSecureStorage storage = FlutterSecureStorage();

  bool isLoading = true;
  String? errorMessage;
  List<Map<String, dynamic>> gpsData = [];
  List<Map<String, dynamic>> filteredGpsData = [];
  String? selectedGps;
  Map<String, dynamic>? selectedCustomer;
  bool isUpdating = false;
  bool isSearching = false;
  final TextEditingController searchController = TextEditingController();
  final TextEditingController pincodeController = TextEditingController();

  late AnimationController _fadeController;
  late AnimationController _pulseController;
  late Animation<double> _fadeAnimation;
  late Animation<double> _pulseAnimation;

  @override
  void initState() {
    super.initState();
    _fadeController = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 600));
    _pulseController = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 1500))
      ..repeat(reverse: true);
    _fadeAnimation =
        CurvedAnimation(parent: _fadeController, curve: Curves.easeOut);
    _pulseAnimation = Tween<double>(begin: 0.85, end: 1.0).animate(
        CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut));
    fetchGpsData();
  }

  @override
  void dispose() {
    searchController.dispose();
    pincodeController.dispose();
    _fadeController.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  Future<void> fetchGpsData() async {
    try {
      String? token = await storage.read(key: "token");
      if (token == null) {
        setState(() {
          errorMessage = "Missing authentication data.";
          isLoading = false;
        });
        return;
      }
      final url = Uri.parse("$baseUrl/fetch-gps");
      final response = await http.post(url,
          headers: {
            'X-App-Version': '2.1.1',
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
          },
          body: jsonEncode({}));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        print("InfluencerTask fetch-gps: $data");
        if (data['success'] == true && data['data']['status'] == true) {
          setState(() {
            gpsData =
                List<Map<String, dynamic>>.from(data['data']['data']);
            filteredGpsData = List<Map<String, dynamic>>.from(gpsData);
            isLoading = false;
          });
          _fadeController.forward();
        } else {
          setState(() {
            errorMessage = data['message'] ?? "Failed to fetch GPS data.";
            isLoading = false;
          });
        }
      } else {
        setState(() {
          errorMessage =
              "Failed to fetch GPS data. Status: ${response.statusCode}";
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

  Future<void> updateVisitData() async {
    final String pincode = pincodeController.text.trim();
    if (pincode.isEmpty) {
      _showSnackBar("Please enter PINCODE.", isError: true);
      return;
    }
    if (pincode.length != 6) {
      _showSnackBar("Please enter a valid 6-digit PINCODE.", isError: true);
      return;
    }
    setState(() => isUpdating = true);
    try {
      Position position = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.high);
      final visitProvider = Provider.of<VisitProvider>(context, listen: false);
      final custId = visitProvider.custId;
      final visitId = visitProvider.visitId;
      final parentId =
          selectedCustomer != null ? selectedCustomer!['cust_id'] : null;
      final custErpId =
          selectedCustomer != null ? selectedCustomer!['cust_erp_id'] : null;
      String? token = await storage.read(key: "token");
      String? userId = await storage.read(key: "user_id");
      if (custId == null || token == null || userId == null || visitId == null) {
        _showSnackBar("Authentication or Visit data missing.", isError: true);
        setState(() => isUpdating = false);
        return;
      }
      final url = Uri.parse("$baseUrl/update-visit-data");
      final Map<String, dynamic> requestBody = {
        'cust_id': custId,
        'parentId': parentId,
        'user_id': userId,
        'lati': position.latitude,
        'longi': position.longitude,
        'customer_gps': selectedGps,
        'customer_pin_code': pincode,
        'visit_id': visitId,
      };
      if (custErpId != null) requestBody['cust_erp_id'] = custErpId;
      print(
          "InfluencerTask update-visit-data requestBody: ${jsonEncode(requestBody)}");
      final response = await http.post(url,
          headers: {
            'X-App-Version': '2.1.1',
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
          },
          body: jsonEncode(requestBody));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        print("InfluencerTask update-visit-data response: $data");
        _showSnackBar(data['message'] ?? "Update successful.",
            isError: data['success'] != true);
        if (data['success'] == true && mounted) {
          Navigator.pushAndRemoveUntil(
            context,
            MaterialPageRoute(
                builder: (context) => const VisitInfluencerFormNew()),
            (route) => false,
          );
        }
      } else {
        _showSnackBar("Failed to update data.", isError: true);
      }
    } catch (e) {
      _showSnackBar("An error occurred: $e", isError: true);
    } finally {
      setState(() => isUpdating = false);
    }
  }

  Future<void> searchCustomer(String searchText) async {
    if (searchText.trim().isEmpty) {
      _showSnackBar("Please enter a search term.", isError: true);
      return;
    }
    setState(() => isSearching = true);
    try {
      String? token = await storage.read(key: "token");
      if (token == null) {
        _showSnackBar("Missing authentication data.", isError: true);
        setState(() => isSearching = false);
        return;
      }
      final url = Uri.parse("$baseUrl/search-customer");
      final response = await http.post(url,
          headers: {
            'X-App-Version': '2.1.1',
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
          },
          body: jsonEncode({'searchText': searchText}));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        print("InfluencerTask search-customer: $data");
        if (data['success'] == true) {
          _showCustomerModal(data['data'] ?? []);
        } else {
          _showSnackBar(data['message'] ?? "No customers found.",
              isError: true);
        }
      } else {
        _showSnackBar(
            "Failed to search. Status: ${response.statusCode}",
            isError: true);
      }
    } catch (e) {
      _showSnackBar("An error occurred: $e", isError: true);
    } finally {
      setState(() => isSearching = false);
    }
  }

  void _showCustomerModal(List customers) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        height: MediaQuery.of(ctx).size.height * 0.75,
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius:
              BorderRadius.only(topLeft: Radius.circular(24), topRight: Radius.circular(24)),
        ),
        child: Column(
          children: [
            Container(
              margin: const EdgeInsets.only(top: 12, bottom: 8),
              width: 48, height: 5,
              decoration: BoxDecoration(
                  color: Colors.grey[300],
                  borderRadius: BorderRadius.circular(10)),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 10, 16, 16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                          color: const Color(0xFFFFF3F3),
                          borderRadius: BorderRadius.circular(10)),
                      child: const Icon(Icons.people_alt_rounded,
                          color: Color(0xFFDD2026), size: 20),
                    ),
                    const SizedBox(width: 12),
                    const Text('Search Results',
                        style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF1A1A2E),
                            letterSpacing: 0.3)),
                  ]),
                  IconButton(
                    icon: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                          color: Colors.grey[100], shape: BoxShape.circle),
                      child: Icon(Icons.close_rounded,
                          size: 20, color: Colors.grey[600]),
                    ),
                    onPressed: () => Navigator.of(ctx).pop(),
                    splashRadius: 24,
                  ),
                ],
              ),
            ),
            const Divider(height: 1, thickness: 1, color: Color(0xFFF0F0F0)),
            Expanded(
              child: customers.isEmpty
                  ? Center(
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Icon(Icons.search_off_rounded,
                          size: 64, color: Colors.grey[300]),
                      const SizedBox(height: 16),
                      Text("No customers found",
                          style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: Colors.grey[600])),
                      const SizedBox(height: 8),
                      Text("Try adjusting your search criteria",
                          style: TextStyle(fontSize: 13, color: Colors.grey[400])),
                    ]))
                  : ListView.builder(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 12),
                      physics: const BouncingScrollPhysics(),
                      itemCount: customers.length,
                      itemBuilder: (ctx, i) {
                        final cust = customers[i];
                        final name =
                            cust['customer_name']?.toString() ?? 'Unknown';
                        final initial =
                            name.isNotEmpty ? name[0].toUpperCase() : '?';
                        return Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: Colors.grey.shade200),
                            boxShadow: [
                              BoxShadow(
                                  color: Colors.grey.withOpacity(0.05),
                                  blurRadius: 10,
                                  offset: const Offset(0, 4))
                            ],
                          ),
                          child: Material(
                            color: Colors.transparent,
                            child: InkWell(
                              borderRadius: BorderRadius.circular(16),
                              onTap: () {
                                setState(() => selectedCustomer = cust);
                                Navigator.of(ctx).pop();
                              },
                              child: Padding(
                                padding: const EdgeInsets.all(16),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Container(
                                      width: 46, height: 46,
                                      decoration: BoxDecoration(
                                        gradient: const LinearGradient(
                                            colors: [Color(0xFFDD2026), Color(0xFFFF4A4F)],
                                            begin: Alignment.topLeft,
                                            end: Alignment.bottomRight),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Center(
                                          child: Text(initial,
                                              style: const TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 18,
                                                  fontWeight: FontWeight.bold))),
                                    ),
                                    const SizedBox(width: 16),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(name,
                                              style: const TextStyle(
                                                  fontWeight: FontWeight.w700,
                                                  fontSize: 16,
                                                  color: Color(0xFF1A1A2E))),
                                          if (cust['customer_contact'] != null &&
                                              cust['customer_contact']
                                                  .toString()
                                                  .isNotEmpty) ...[
                                            const SizedBox(height: 4),
                                            Row(children: [
                                              Icon(Icons.phone_android_rounded,
                                                  size: 14, color: Colors.grey[500]),
                                              const SizedBox(width: 4),
                                              Text(cust['customer_contact'].toString(),
                                                  style: TextStyle(
                                                      color: Colors.grey[600],
                                                      fontSize: 13,
                                                      fontWeight: FontWeight.w500)),
                                            ]),
                                          ],
                                          const SizedBox(height: 8),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 8, vertical: 4),
                                            decoration: BoxDecoration(
                                                color: Colors.grey[100],
                                                borderRadius: BorderRadius.circular(6)),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(Icons.location_on_rounded,
                                                    size: 12, color: Colors.grey[600]),
                                                const SizedBox(width: 4),
                                                Flexible(
                                                  child: Text(
                                                    "${cust['district_name'] ?? ''}, ${cust['state_name'] ?? ''}",
                                                    style: TextStyle(
                                                        color: Colors.grey[700],
                                                        fontSize: 11.5,
                                                        fontWeight: FontWeight.w500),
                                                    maxLines: 1,
                                                    overflow: TextOverflow.ellipsis,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        );
                      }),
            ),
          ],
        ),
      ),
    );
  }

  void _showSnackBar(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Row(children: [
        Icon(isError ? Icons.error_outline : Icons.check_circle_outline,
            color: Colors.white, size: 20),
        const SizedBox(width: 10),
        Expanded(
            child: Text(message,
                style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w500,
                    fontSize: 14))),
      ]),
      backgroundColor:
          isError ? const Color(0xFFE53935) : const Color(0xFFDD2026),
      behavior: SnackBarBehavior.floating,
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      elevation: 6,
      duration: const Duration(seconds: 3),
    ));
  }

  Future<void> _showConfirmationDialog() async {
    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black.withOpacity(0.45),
      builder: (ctx) => Dialog(
        backgroundColor: Colors.white,
        insetPadding: const EdgeInsets.symmetric(horizontal: 28),
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        elevation: 8,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 28, 24, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 52, height: 52,
                decoration: BoxDecoration(
                    color: const Color(0xFFFFF3F3),
                    borderRadius: BorderRadius.circular(14)),
                child: const Icon(Icons.location_on_outlined,
                    color: Color(0xFFDD2026), size: 26),
              ),
              const SizedBox(height: 16),
              const Text('Update Location?',
                  style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF1A1A2E))),
              const SizedBox(height: 8),
              Text(
                selectedGps != null
                    ? 'This will update the Gram Panchayat, PINCODE, and capture your current GPS.'
                    : 'This will update your PINCODE and capture your current GPS.',
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 13, color: Colors.grey[500], height: 1.5),
              ),
              const SizedBox(height: 24),
              Row(children: [
                Expanded(
                  child: TextButton(
                    onPressed: () => Navigator.of(ctx).pop(false),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: BorderSide(color: Colors.grey.shade200)),
                    ),
                    child: Text('Cancel',
                        style: TextStyle(
                            color: Colors.grey[600],
                            fontWeight: FontWeight.w600,
                            fontSize: 14)),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton(
                    onPressed: () => Navigator.of(ctx).pop(true),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFDD2026),
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                    child: const Text('Confirm',
                        style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                            fontSize: 14)),
                  ),
                ),
              ]),
            ],
          ),
        ),
      ),
    );
    if (result == true) await updateVisitData();
  }

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ScaleTransition(
              scale: _pulseAnimation,
              child: Container(
                width: 64, height: 64,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                      colors: [Color(0xFFDD2026), Color(0xFFFF4A4F)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight),
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(color: Colors.grey.withOpacity(0.3),
                        blurRadius: 20, offset: const Offset(0, 6))
                  ],
                ),
                child: const Icon(Icons.location_searching_rounded,
                    color: Colors.white, size: 28),
              ),
            ),
            const SizedBox(height: 20),
            Text('Fetching locations...',
                style: TextStyle(
                    color: Colors.grey[600],
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    letterSpacing: 0.3)),
          ],
        ),
      );
    }

    if (errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: const BoxDecoration(
                    color: Color(0xFFF5F5F5), shape: BoxShape.circle),
                child: Icon(Icons.location_off_rounded,
                    color: Colors.grey[600], size: 40),
              ),
              const SizedBox(height: 20),
              Text('Something went wrong',
                  style: TextStyle(
                      color: Colors.grey[800],
                      fontWeight: FontWeight.w700,
                      fontSize: 17)),
              const SizedBox(height: 8),
              Text(errorMessage!,
                  style: TextStyle(
                      color: Colors.grey[500], fontSize: 13.5, height: 1.5),
                  textAlign: TextAlign.center),
              const SizedBox(height: 24),
              ElevatedButton.icon(
                onPressed: () {
                  setState(() {
                    isLoading = true;
                    errorMessage = null;
                  });
                  fetchGpsData();
                },
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('Retry'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFDD2026),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                      horizontal: 28, vertical: 12),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                  elevation: 0,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return FadeTransition(
      opacity: _fadeAnimation,
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Header Card ───────────────────────────────────────────
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                    colors: [Color(0xFF616161), Color(0xFFBDBDBD)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight),
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(color: Colors.grey.withOpacity(0.3),
                      blurRadius: 20, offset: const Offset(0, 8))
                ],
              ),
              child: Row(children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(14)),
                  child: const Icon(Icons.edit_location_alt_rounded,
                      color: Colors.white, size: 26),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Update GP / MC',
                          style: TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.2)),
                      const SizedBox(height: 3),
                      Text('Select and update your Gram Panchayat',
                          style: TextStyle(
                              color: Colors.white.withOpacity(0.75),
                              fontSize: 12.5)),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(20)),
                  child: Row(children: [
                    const Icon(Icons.circle, size: 7, color: Colors.white70),
                    const SizedBox(width: 5),
                    Text('${gpsData.length} GP',
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w600)),
                  ]),
                ),
              ]),
            ),

            const SizedBox(height: 20),

            // ── Selection Card ─────────────────────────────────────────
            Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(color: Colors.grey.withOpacity(0.1),
                      blurRadius: 16, offset: const Offset(0, 4))
                ],
              ),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Section label
                    Row(children: [
                      Container(
                        width: 3, height: 16,
                        decoration: BoxDecoration(
                            color: const Color(0xFFDD2026),
                            borderRadius: BorderRadius.circular(4)),
                      ),
                      const SizedBox(width: 8),
                      Text('Choose GP Location (Optional)',
                          style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: Colors.grey[800],
                              letterSpacing: 0.2)),
                    ]),

                    const SizedBox(height: 14),

                    // Search Row
                    Row(children: [
                      Expanded(
                        child: TextField(
                          controller: searchController,
                          decoration: InputDecoration(
                            hintText: 'Tagged Dist. / Dealer',
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 12),
                            border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide(color: Colors.grey.shade300)),
                            enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide(color: Colors.grey.shade300)),
                            focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: const BorderSide(color: Color(0xFFDD2026))),
                            filled: true,
                            fillColor: const Color(0xFFFAFAFA),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      InkWell(
                        onTap: isSearching
                            ? null
                            : () => searchCustomer(searchController.text),
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          height: 48, width: 48,
                          decoration: BoxDecoration(
                            color: isSearching
                                ? Colors.grey.shade400
                                : const Color(0xFFDD2026),
                            borderRadius: BorderRadius.circular(12),
                            boxShadow: isSearching
                                ? null
                                : [
                                    BoxShadow(
                                        color: const Color(0xFFDD2026).withOpacity(0.3),
                                        blurRadius: 8,
                                        offset: const Offset(0, 4))
                                  ],
                          ),
                          child: isSearching
                              ? const Padding(
                                  padding: EdgeInsets.all(14),
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2, color: Colors.white))
                              : const Icon(Icons.search_rounded,
                                  color: Colors.white, size: 22),
                        ),
                      ),
                    ]),

                    const SizedBox(height: 14),

                    // Dropdown
                    DropdownButtonHideUnderline(
                      child: DropdownButton2<String>(
                        isExpanded: true,
                        hint: Row(children: [
                          Icon(Icons.location_on_rounded,
                              size: 18, color: Colors.grey[400]),
                          const SizedBox(width: 8),
                          Text('Select GP (Optional)...',
                              style: TextStyle(
                                  fontSize: 14, color: Colors.grey[400])),
                        ]),
                        items: filteredGpsData.map((gps) {
                          return DropdownMenuItem<String>(
                            value: gps['gp_id'].toString(),
                            child: Row(children: [
                              Container(
                                width: 32, height: 32,
                                decoration: BoxDecoration(
                                    color: const Color(0xFFF5F5F5),
                                    borderRadius: BorderRadius.circular(8)),
                                child: Icon(Icons.location_city_rounded,
                                    size: 16, color: Colors.grey[600]),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(gps['gp_name'],
                                    style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w500,
                                        color: Color(0xFF1A1A2E)),
                                    overflow: TextOverflow.ellipsis),
                              ),
                            ]),
                          );
                        }).toList(),
                        value: selectedGps,
                        onChanged: (v) => setState(() => selectedGps = v),
                        buttonStyleData: ButtonStyleData(
                          height: 54,
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                                color: Colors.grey.shade300,
                                width: selectedGps != null ? 1.5 : 1),
                            color: selectedGps != null
                                ? const Color(0xFFFAFAFA)
                                : Colors.grey.shade50,
                          ),
                          elevation: 0,
                        ),
                        iconStyleData: IconStyleData(
                          icon: Icon(Icons.keyboard_arrow_down_rounded,
                              size: 22,
                              color: selectedGps != null
                                  ? const Color(0xFFDD2026)
                                  : Colors.grey[400]),
                          iconSize: 22,
                        ),
                        dropdownStyleData: DropdownStyleData(
                          maxHeight: 260,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(16),
                            color: Colors.white,
                            boxShadow: [
                              BoxShadow(color: Colors.grey.withOpacity(0.2),
                                  blurRadius: 20, offset: const Offset(0, 8))
                            ],
                          ),
                          offset: const Offset(0, -4),
                          scrollbarTheme: ScrollbarThemeData(
                            radius: const Radius.circular(40),
                            thickness: MaterialStateProperty.all(5),
                            thumbVisibility: MaterialStateProperty.all(true),
                            thumbColor: MaterialStateProperty.all(Colors.grey.shade400),
                          ),
                        ),
                        menuItemStyleData: const MenuItemStyleData(
                            height: 52,
                            padding: EdgeInsets.symmetric(horizontal: 12)),
                      ),
                    ),

                    // Selected GP badge
                    if (selectedGps != null) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 9),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF5F5F5),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: Colors.grey.shade300),
                        ),
                        child: Row(children: [
                          Icon(Icons.check_circle_outline_rounded,
                              size: 16, color: Colors.grey[600]),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Selected GP: ${gpsData.firstWhere((g) => g['gp_id'].toString() == selectedGps, orElse: () => {'gp_name': 'Unknown'})['gp_name']}',
                              style: TextStyle(
                                  fontSize: 13,
                                  color: Colors.grey[600],
                                  fontWeight: FontWeight.w500),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          InkWell(
                            onTap: () => setState(() => selectedGps = null),
                            child: Icon(Icons.close_rounded,
                                size: 18, color: Colors.grey[600]),
                          ),
                        ]),
                      ),
                    ],

                    const SizedBox(height: 16),

                    // PINCODE label
                    Row(children: [
                      Container(
                        width: 3, height: 16,
                        decoration: BoxDecoration(
                            color: const Color(0xFFDD2026),
                            borderRadius: BorderRadius.circular(4)),
                      ),
                      const SizedBox(width: 8),
                      Text('PINCODE *',
                          style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: Colors.grey[800],
                              letterSpacing: 0.2)),
                    ]),

                    const SizedBox(height: 10),

                    // Pincode field
                    TextField(
                      controller: pincodeController,
                      keyboardType: TextInputType.number,
                      maxLength: 6,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(6),
                      ],
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        hintText: 'Enter 6-digit PINCODE',
                        counterText: '',
                        prefixIcon: Icon(Icons.pin_drop_rounded,
                            color: pincodeController.text.trim().length == 6
                                ? const Color(0xFFDD2026)
                                : Colors.grey[400],
                            size: 20),
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 14),
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(color: Colors.grey.shade300)),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(
                              color: pincodeController.text.isNotEmpty &&
                                      pincodeController.text.trim().length < 6
                                  ? Colors.red.shade300
                                  : Colors.grey.shade300),
                        ),
                        focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(
                                color: Color(0xFFDD2026), width: 1.5)),
                        filled: true,
                        fillColor: const Color(0xFFFAFAFA),
                      ),
                    ),
                    if (pincodeController.text.isNotEmpty &&
                        pincodeController.text.trim().length < 6)
                      Padding(
                        padding: const EdgeInsets.only(top: 4, left: 4),
                        child: Text('Pincode must be 6 digits',
                            style: TextStyle(
                                color: Colors.red[600],
                                fontSize: 12,
                                fontWeight: FontWeight.w500)),
                      ),

                    // Selected Customer Card
                    if (selectedCustomer != null) ...[
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFF8F8),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                              color: const Color(0xFFDD2026).withOpacity(0.3)),
                        ),
                        child: Row(children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                                color: const Color(0xFFDD2026).withOpacity(0.1),
                                shape: BoxShape.circle),
                            child: const Icon(Icons.person_pin_circle_rounded,
                                size: 20, color: Color(0xFFDD2026)),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  selectedCustomer!['customer_name']
                                          ?.toString() ??
                                      'Unknown Customer',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 14,
                                      color: Color(0xFF1A1A2E)),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  "${selectedCustomer!['customer_type']?.toString().isNotEmpty == true ? selectedCustomer!['customer_type'].toString() + ' • ' : ''}${selectedCustomer!['district_name'] ?? ''}, ${selectedCustomer!['state_name'] ?? ''}",
                                  style: TextStyle(
                                      color: Colors.grey[700], fontSize: 12),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            icon: Icon(Icons.close_rounded,
                                size: 18, color: Colors.grey[500]),
                            onPressed: () =>
                                setState(() => selectedCustomer = null),
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(),
                          ),
                        ]),
                      ),
                    ],
                  ],
                ),
              ),
            ),

            const SizedBox(height: 16),

            // ── GPS Info Card ──────────────────────────────────────────
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                  color: const Color(0xFFF8F9FA),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.grey.shade200)),
              child: Row(children: [
                Container(
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                      color: const Color(0xFFF5F5F5),
                      borderRadius: BorderRadius.circular(10)),
                  child: Icon(Icons.my_location_rounded,
                      size: 18, color: Colors.grey[600]),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Live GPS Capture',
                          style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF1A1A2E))),
                      const SizedBox(height: 2),
                      Text('Your device location will be recorded on update',
                          style: TextStyle(
                              fontSize: 11.5, color: Colors.grey[500])),
                    ],
                  ),
                ),
              ]),
            ),

            const SizedBox(height: 24),

            // ── Update Button ──────────────────────────────────────────
            AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              width: double.infinity,
              height: 56,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                gradient:
                    pincodeController.text.trim().length == 6 && !isUpdating
                        ? const LinearGradient(
                            colors: [Color(0xFFDD2026), Color(0xFFFF4A4F)],
                            begin: Alignment.centerLeft,
                            end: Alignment.centerRight)
                        : null,
                color:
                    pincodeController.text.trim().length != 6 || isUpdating
                        ? Colors.grey.shade300
                        : null,
                boxShadow:
                    pincodeController.text.trim().length == 6 && !isUpdating
                        ? [
                            BoxShadow(
                                color: Colors.grey.withOpacity(0.3),
                                blurRadius: 16,
                                offset: const Offset(0, 6))
                          ]
                        : [],
              ),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: isUpdating ||
                          pincodeController.text.trim().length != 6
                      ? null
                      : _showConfirmationDialog,
                  borderRadius: BorderRadius.circular(16),
                  splashColor: Colors.white.withOpacity(0.2),
                  child: Center(
                    child: isUpdating
                        ? Row(mainAxisSize: MainAxisSize.min, children: [
                            const SizedBox(
                              width: 20, height: 20,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2.5, color: Colors.white),
                            ),
                            const SizedBox(width: 12),
                            Text('Updating...',
                                style: TextStyle(
                                    color: Colors.grey[600],
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600)),
                          ])
                        : Row(mainAxisSize: MainAxisSize.min, children: [
                            Icon(Icons.update_rounded,
                                color: pincodeController.text.trim().length == 6
                                    ? Colors.white
                                    : Colors.grey[500],
                                size: 20),
                            const SizedBox(width: 10),
                            Text('Update Location',
                                style: TextStyle(
                                    color: pincodeController.text.trim().length == 6
                                        ? Colors.white
                                        : Colors.grey[500],
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 0.4)),
                          ]),
                  ),
                ),
              ),
            ),

            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}
