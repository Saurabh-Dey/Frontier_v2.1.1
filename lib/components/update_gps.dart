import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:geolocator/geolocator.dart';
import 'package:dropdown_button2/dropdown_button2.dart';
import 'package:test/screens/Visits/Customer/visitCustomerForm.dart';
import 'package:provider/provider.dart';
import 'package:test/providers/visit_provider.dart';
import '../config/url.dart';

class UpdateGps extends StatefulWidget {
  @override
  _UpdateGpsState createState() => _UpdateGpsState();
}

class _UpdateGpsState extends State<UpdateGps> with TickerProviderStateMixin {
  final FlutterSecureStorage storage = FlutterSecureStorage();

  bool isLoading = true;
  String? errorMessage;
  List<Map<String, dynamic>> gpsData = [];
  List<Map<String, dynamic>> filteredGpsData = [];
  String? selectedGps;
  List<Map<String, dynamic>> selectedParents = [];
  Map<String, dynamic>? get selectedCustomer =>
      selectedParents.isNotEmpty ? selectedParents.first : null;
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
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat(reverse: true);

    _fadeAnimation = CurvedAnimation(
      parent: _fadeController,
      curve: Curves.easeOut,
    );
    _pulseAnimation = Tween<double>(begin: 0.85, end: 1.0).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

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
        print("fetch gps data onload response $data");
        if (data['success'] == true && data['data']['status'] == true) {
          setState(() {
            gpsData = List<Map<String, dynamic>>.from(data['data']['data']);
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
    if (selectedParents.isEmpty) {
      _showSnackBar("Please choose at least one parent dealer.", isError: true);
      return;
    }

    setState(() => isUpdating = true);

    try {
      Position position = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.high);

      // Get values from VisitProvider
      final visitProvider = Provider.of<VisitProvider>(context, listen: false);
      final custId = visitProvider.custId;
      final visitId = visitProvider.visitId;
      final parentId =
          selectedParents.isNotEmpty ? selectedParents.first['cust_id'] : null;
      final custErpId = selectedParents.isNotEmpty
          ? selectedParents.first['cust_erp_id']
          : null;

      String? token = await storage.read(key: "token");
      String? userId = await storage.read(key: "user_id");

      if (custId == null || token == null || userId == null || visitId == null) {
        print("custId ## $custId");
        print("parentId ## $parentId");
        print("token ##$token");
        print("userId $userId");
        print("visitId $visitId");
        _showSnackBar("Authentication or Visit data missing.", isError: true);
        return;
      }

      final url = Uri.parse("$baseUrl/update-visit-data");

      // Format parent as array of objects { cust_id, parentId }
      final List<Map<String, dynamic>> parentList = selectedParents.map((p) {
        return {
          'cust_id': custId,
          'parentId': p['cust_id'],
        };
      }).toList();

      final Map<String, dynamic> requestBody = {
        'cust_id': custId,
        'user_id': userId,
        'lati': position.latitude,
        'longi': position.longitude,
        'customer_gps': selectedGps,
        'customer_pin_code': pincode,
        'visit_id': visitId,
        'parent': parentList,
      };

      if (parentId != null) {
        requestBody['parentId'] = parentId;
      }

      if (custErpId != null) {
        requestBody['cust_erp_id'] = custErpId;
      }

      print("update-visit-data requestBody: ${jsonEncode(requestBody)}");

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
        print("update visit data response $data");
        _showSnackBar(
          data['message'] ?? "Update successful.",
          isError: data['success'] != true,
        );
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

    setState(() {
      isSearching = true;
    });

    try {
      String? token = await storage.read(key: "token");
      if (token == null) {
        _showSnackBar("Missing authentication data.", isError: true);
        setState(() => isSearching = false);
        return;
      }

      final url = Uri.parse("$baseUrl/search-customer");
      final response = await http.post(
        url,
        headers: {
          'X-App-Version': '2.1.1',
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'searchText': searchText,
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        print("search customer response $data");
        if (data['success'] == true) {
          final List customers = data['data'] ?? [];
          _showCustomerModal(customers);
        } else {
          _showSnackBar(data['message'] ?? "No customers found.", isError: true);
        }
      } else {
        _showSnackBar("Failed to search customers. Status: ${response.statusCode}", isError: true);
      }
    } catch (e) {
      _showSnackBar("An error occurred: $e", isError: true);
    } finally {
      setState(() {
        isSearching = false;
      });
    }
  }

  void _showCustomerModal(List customers) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext modalContext) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setModalState) {
            return Container(
              height: MediaQuery.of(context).size.height * 0.75,
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(24),
                  topRight: Radius.circular(24),
                ),
              ),
              child: Column(
                children: [
                  // Handle bar
                  Container(
                    margin: const EdgeInsets.only(top: 12, bottom: 8),
                    width: 48,
                    height: 5,
                    decoration: BoxDecoration(
                      color: Colors.grey[300],
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  // Header
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 10, 16, 14),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFFF3F3),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Icon(
                                Icons.people_alt_rounded,
                                color: Color(0xFFDD2026),
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: 10),
                            const Text(
                              'Search Results',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF1A1A2E),
                                letterSpacing: 0.3,
                              ),
                            ),
                            if (selectedParents.isNotEmpty) ...[
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFDD2026).withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  '${selectedParents.length} selected',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFFDD2026),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        IconButton(
                          icon: Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: Colors.grey[100],
                              shape: BoxShape.circle,
                            ),
                            child: Icon(Icons.close_rounded,
                                size: 20, color: Colors.grey[600]),
                          ),
                          onPressed: () => Navigator.of(context).pop(),
                          splashRadius: 24,
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 1, thickness: 1, color: Color(0xFFF0F0F0)),

                  // List Content
                  Expanded(
                    child: customers.isEmpty
                        ? Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.search_off_rounded,
                                    size: 64, color: Colors.grey[300]),
                                const SizedBox(height: 16),
                                Text(
                                  "No customers found",
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.grey[600],
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  "Try adjusting your search criteria",
                                  style: TextStyle(
                                      fontSize: 13, color: Colors.grey[400]),
                                ),
                              ],
                            ),
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 12),
                            physics: const BouncingScrollPhysics(),
                            itemCount: customers.length,
                            itemBuilder: (context, index) {
                              final cust = customers[index];
                              final String name =
                                  cust['customer_name']?.toString() ?? 'Unknown';
                              final String initial =
                                  name.isNotEmpty ? name[0].toUpperCase() : '?';
                              final bool isSelected = selectedParents.any((p) =>
                                  p['cust_id'].toString() ==
                                  cust['cust_id'].toString());

                              return Container(
                                margin: const EdgeInsets.only(bottom: 10),
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? const Color(0xFFFFF9F9)
                                      : Colors.white,
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: isSelected
                                        ? const Color(0xFFDD2026)
                                        : Colors.grey.shade200,
                                    width: isSelected ? 1.5 : 1,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.grey.withOpacity(0.05),
                                      blurRadius: 10,
                                      offset: const Offset(0, 4),
                                    ),
                                  ],
                                ),
                                child: Material(
                                  color: Colors.transparent,
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(16),
                                    onTap: () {
                                      setState(() {
                                        if (isSelected) {
                                          selectedParents.removeWhere((p) =>
                                              p['cust_id'].toString() ==
                                              cust['cust_id'].toString());
                                        } else {
                                          selectedParents.add(cust);
                                        }
                                      });
                                      setModalState(() {});
                                    },
                                    child: Padding(
                                      padding: const EdgeInsets.all(14.0),
                                      child: Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.center,
                                        children: [
                                          // Selection indicator
                                          Container(
                                            width: 22,
                                            height: 22,
                                            margin:
                                                const EdgeInsets.only(right: 12),
                                            decoration: BoxDecoration(
                                              color: isSelected
                                                  ? const Color(0xFFDD2026)
                                                  : Colors.white,
                                              shape: BoxShape.circle,
                                              border: Border.all(
                                                color: isSelected
                                                    ? const Color(0xFFDD2026)
                                                    : Colors.grey.shade400,
                                                width: 1.5,
                                              ),
                                            ),
                                            child: isSelected
                                                ? const Icon(Icons.check,
                                                    size: 14,
                                                    color: Colors.white)
                                                : null,
                                          ),

                                          // Avatar
                                          Container(
                                            width: 42,
                                            height: 42,
                                            decoration: BoxDecoration(
                                              gradient: const LinearGradient(
                                                colors: [
                                                  Color(0xFFDD2026),
                                                  Color(0xFFFF4A4F)
                                                ],
                                                begin: Alignment.topLeft,
                                                end: Alignment.bottomRight,
                                              ),
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                            ),
                                            child: Center(
                                              child: Text(
                                                initial,
                                                style: const TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 16,
                                                  fontWeight: FontWeight.bold,
                                                ),
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 12),

                                          // Details
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  name,
                                                  style: const TextStyle(
                                                    fontWeight: FontWeight.w700,
                                                    fontSize: 14.5,
                                                    color: Color(0xFF1A1A2E),
                                                  ),
                                                ),
                                                if (cust['customer_contact'] !=
                                                        null &&
                                                    cust['customer_contact']
                                                        .toString()
                                                        .isNotEmpty) ...[
                                                  const SizedBox(height: 3),
                                                  Row(
                                                    children: [
                                                      Icon(
                                                          Icons
                                                              .phone_android_rounded,
                                                          size: 13,
                                                          color:
                                                              Colors.grey[500]),
                                                      const SizedBox(width: 4),
                                                      Text(
                                                        cust['customer_contact']
                                                            .toString(),
                                                        style: TextStyle(
                                                          color:
                                                              Colors.grey[600],
                                                          fontSize: 12,
                                                          fontWeight:
                                                              FontWeight.w500,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ],
                                                const SizedBox(height: 6),
                                                Container(
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                          horizontal: 7,
                                                          vertical: 3),
                                                  decoration: BoxDecoration(
                                                    color: Colors.grey[100],
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            6),
                                                  ),
                                                  child: Row(
                                                    mainAxisSize:
                                                        MainAxisSize.min,
                                                    children: [
                                                      Icon(
                                                          Icons
                                                              .location_on_rounded,
                                                          size: 11,
                                                          color:
                                                              Colors.grey[600]),
                                                      const SizedBox(width: 4),
                                                      Flexible(
                                                        child: Text(
                                                          "${cust['district_name'] ?? ''}${cust['state_name'] != null ? ', ' + cust['state_name'].toString() : ''}",
                                                          style: TextStyle(
                                                            color: Colors
                                                                .grey[700],
                                                            fontSize: 11,
                                                            fontWeight:
                                                                FontWeight.w500,
                                                          ),
                                                          maxLines: 1,
                                                          overflow: TextOverflow
                                                              .ellipsis,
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
                            },
                          ),
                  ),

                  // Bottom Action Button
                  Container(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.04),
                          blurRadius: 8,
                          offset: const Offset(0, -3),
                        ),
                      ],
                    ),
                    child: SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ElevatedButton(
                        onPressed: () => Navigator.of(context).pop(),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFDD2026),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          elevation: 0,
                        ),
                        child: Text(
                          selectedParents.isNotEmpty
                              ? 'Done (${selectedParents.length} Selected)'
                              : 'Close',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _showSnackBar(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(
              isError ? Icons.error_outline : Icons.check_circle_outline,
              color: Colors.white,
              size: 20,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w500,
                  fontSize: 14,
                ),
              ),
            ),
          ],
        ),
        backgroundColor:
            isError ? const Color(0xFFE53935) : const Color(0xFFDD2026),
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        elevation: 6,
        duration: const Duration(seconds: 3),
      ),
    );
  }

  Future<void> _showConfirmationDialog() async {
    if (pincodeController.text.trim().length != 6) {
      _showSnackBar("Please enter a valid 6-digit PINCODE.", isError: true);
      return;
    }
    if (selectedParents.isEmpty) {
      _showSnackBar("Please choose at least one parent dealer.", isError: true);
      return;
    }

    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black.withOpacity(0.45),
      builder: (BuildContext context) {
        return Dialog(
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
                // Icon
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF3F3),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(
                    Icons.location_on_outlined,
                    color: Color(0xFFDD2026),
                    size: 26,
                  ),
                ),

                const SizedBox(height: 16),

                // Title
                const Text(
                  'Update Location?',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF1A1A2E),
                  ),
                ),

                const SizedBox(height: 8),

                // Subtitle
                Text(
                  'This will update your PIN code, tagged parent dealer(s) (${selectedParents.length} selected)${selectedGps != null ? ', Gram Panchayat,' : ''} and capture your current GPS.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13,
                    color: Colors.grey[600],
                    height: 1.5,
                  ),
                ),

                const SizedBox(height: 24),

                // Actions
                Row(
                  children: [
                    Expanded(
                      child: TextButton(
                        onPressed: () => Navigator.of(context).pop(false),
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 13),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                            side: BorderSide(color: Colors.grey.shade200),
                          ),
                        ),
                        child: Text(
                          'Cancel',
                          style: TextStyle(
                            color: Colors.grey[600],
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () => Navigator.of(context).pop(true),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFDD2026),
                          padding: const EdgeInsets.symmetric(vertical: 13),
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: const Text(
                          'Confirm',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );

    if (result == true) {
      await updateVisitData();
      if (!isUpdating && mounted) {
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (context) => VisitCustomerForm()),
          (route) => false,
        );
      }
    }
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
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFFDD2026), Color(0xFFFF4A4F)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.grey.withOpacity(0.3),
                      blurRadius: 20,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: const Icon(Icons.location_searching_rounded,
                    color: Colors.white, size: 28),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'Fetching locations...',
              style: TextStyle(
                color: Colors.grey[600],
                fontSize: 14,
                fontWeight: FontWeight.w500,
                letterSpacing: 0.3,
              ),
            ),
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
                decoration: BoxDecoration(
                  color: const Color(0xFFF5F5F5),
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.location_off_rounded,
                    color: Colors.grey[600], size: 40),
              ),
              const SizedBox(height: 20),
              Text(
                'Something went wrong',
                style: TextStyle(
                  color: Colors.grey[800],
                  fontWeight: FontWeight.w700,
                  fontSize: 17,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                errorMessage!,
                style: TextStyle(
                  color: Colors.grey[500],
                  fontSize: 13.5,
                  height: 1.5,
                ),
                textAlign: TextAlign.center,
              ),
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
                  padding:
                      const EdgeInsets.symmetric(horizontal: 28, vertical: 12),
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

    final bool canUpdate = pincodeController.text.trim().length == 6 &&
        selectedParents.isNotEmpty &&
        !isUpdating;

    return FadeTransition(
      opacity: _fadeAnimation,
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 4.0, vertical: 8.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Selection Card ────────────────────────────────────────
            Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.grey.withOpacity(0.12)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.04),
                    blurRadius: 16,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // ── Header: Location & Tagging Details ──
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(9),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFF3F3),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(
                            Icons.edit_location_alt_rounded,
                            color: Color(0xFFDD2026),
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Location & Tagging Details',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF1A1A2E),
                                  letterSpacing: 0.2,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Update PIN code, parent dealer, and optional GP',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: Colors.grey[500],
                                  fontWeight: FontWeight.w400,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 16),
                    Divider(height: 1, color: Colors.grey.shade200),
                    const SizedBox(height: 18),

                    // ── 1. Choose PIN (Mandatory) ──────────────────────
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 3.5,
                              height: 16,
                              decoration: BoxDecoration(
                                color: const Color(0xFFDD2026),
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                            const SizedBox(width: 8),
                            const Text(
                              'Enter PIN',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF1A1A2E),
                                letterSpacing: 0.2,
                              ),
                            ),
                          ],
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: const Color(0xFFDD2026).withOpacity(0.08),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: const Color(0xFFDD2026).withOpacity(0.2)),
                          ),
                          child: const Text(
                            'Mandatory',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFFDD2026),
                              letterSpacing: 0.3,
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 10),

                    // Pincode Input Field
                    TextField(
                      controller: pincodeController,
                      keyboardType: TextInputType.number,
                      maxLength: 6,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(6),
                      ],
                      onChanged: (value) {
                        setState(() {});
                      },
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF1A1A2E),
                        letterSpacing: 1.0,
                      ),
                      decoration: InputDecoration(
                        hintText: 'Enter 6-digit PIN code',
                        hintStyle: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w400,
                          color: Colors.grey[400],
                          letterSpacing: 0,
                        ),
                        counterText: '',
                        prefixIcon: Icon(
                          Icons.pin_drop_rounded,
                          color: pincodeController.text.trim().length == 6
                              ? const Color(0xFFDD2026)
                              : Colors.grey[400],
                          size: 20,
                        ),
                        suffixIcon: pincodeController.text.trim().length == 6
                            ? Container(
                                margin: const EdgeInsets.all(10),
                                padding: const EdgeInsets.all(2),
                                decoration: const BoxDecoration(
                                  color: Color(0xFF27AE60),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.check_rounded,
                                  color: Colors.white,
                                  size: 14,
                                ),
                              )
                            : null,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: Colors.grey.shade300),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(
                            color: pincodeController.text.isNotEmpty && pincodeController.text.trim().length < 6
                                ? Colors.red.shade300
                                : Colors.grey.shade300,
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: Color(0xFFDD2026), width: 1.5),
                        ),
                        filled: true,
                        fillColor: const Color(0xFFFAFAFC),
                      ),
                    ),
                    if (pincodeController.text.isNotEmpty && pincodeController.text.trim().length < 6)
                      Padding(
                        padding: const EdgeInsets.only(top: 6, left: 4),
                        child: Row(
                          children: [
                            Icon(Icons.info_outline_rounded, size: 13, color: Colors.red[600]),
                            const SizedBox(width: 4),
                            Text(
                              'Pincode must be 6 digits',
                              style: TextStyle(
                                color: Colors.red[600],
                                fontSize: 11.5,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),

                    const SizedBox(height: 18),

                    // ── 2. Choose Parent (Mandatory) ───────────────────
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 3.5,
                              height: 16,
                              decoration: BoxDecoration(
                                color: const Color(0xFFDD2026),
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                            const SizedBox(width: 8),
                            const Text(
                              'Choose Parent',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF1A1A2E),
                                letterSpacing: 0.2,
                              ),
                            ),
                          ],
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: const Color(0xFFDD2026).withOpacity(0.08),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: const Color(0xFFDD2026).withOpacity(0.2)),
                          ),
                          child: const Text(
                            'Mandatory',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFFDD2026),
                              letterSpacing: 0.3,
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 10),

                    // Search Row
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: searchController,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                              color: Color(0xFF1A1A2E),
                            ),
                            onSubmitted: (val) {
                              if (!isSearching && val.trim().isNotEmpty) {
                                searchCustomer(val);
                              }
                            },
                            decoration: InputDecoration(
                              hintText: 'Search Tagged Dist. / Dealer',
                              hintStyle: TextStyle(
                                fontSize: 13,
                                color: Colors.grey[400],
                              ),
                              prefixIcon: Icon(
                                Icons.storefront_rounded,
                                size: 20,
                                color: Colors.grey[400],
                              ),
                              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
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
                                borderSide: const BorderSide(color: Color(0xFFDD2026), width: 1.5),
                              ),
                              filled: true,
                              fillColor: const Color(0xFFFAFAFC),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        InkWell(
                          onTap: isSearching
                              ? null
                              : () {
                                  searchCustomer(searchController.text);
                                },
                          borderRadius: BorderRadius.circular(12),
                          child: Container(
                            height: 48,
                            width: 48,
                            decoration: BoxDecoration(
                              gradient: isSearching
                                  ? null
                                  : const LinearGradient(
                                      colors: [Color(0xFFDD2026), Color(0xFFFF4A4F)],
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                    ),
                              color: isSearching ? Colors.grey.shade300 : null,
                              borderRadius: BorderRadius.circular(12),
                              boxShadow: isSearching
                                  ? null
                                  : [
                                      BoxShadow(
                                        color: const Color(0xFFDD2026).withOpacity(0.3),
                                        blurRadius: 8,
                                        offset: const Offset(0, 3),
                                      ),
                                    ],
                            ),
                            child: isSearching
                                ? const Padding(
                                    padding: EdgeInsets.all(14.0),
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Icon(
                                    Icons.search_rounded,
                                    color: Colors.white,
                                    size: 22,
                                  ),
                          ),
                        ),
                      ],
                    ),

                    // Selected Parents List
                    if (selectedParents.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              Text(
                                'Selected Parents',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.grey[800],
                                ),
                              ),
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color:
                                      const Color(0xFFDD2026).withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  '${selectedParents.length}',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFFDD2026),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          GestureDetector(
                            onTap: () {
                              setState(() {
                                selectedParents.clear();
                              });
                            },
                            child: const Text(
                              'Clear All',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFFDD2026),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      ListView.separated(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: selectedParents.length,
                        separatorBuilder: (context, idx) =>
                            const SizedBox(height: 8),
                        itemBuilder: (context, idx) {
                          final parent = selectedParents[idx];
                          final String pName =
                              parent['customer_name']?.toString() ??
                                  'Unknown Customer';
                          final String? pType =
                              parent['customer_type']?.toString();
                          final String pDist =
                              parent['district_name']?.toString() ?? '';
                          final String pState =
                              parent['state_name']?.toString() ?? '';

                          return Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFFF7F7),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                  color: const Color(0xFFDD2026)
                                      .withOpacity(0.25)),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 38,
                                  height: 38,
                                  decoration: BoxDecoration(
                                    gradient: const LinearGradient(
                                      colors: [
                                        Color(0xFFDD2026),
                                        Color(0xFFFF4A4F)
                                      ],
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                    ),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: const Center(
                                    child: Icon(
                                      Icons.business_rounded,
                                      size: 20,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        pName,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 13.5,
                                          color: Color(0xFF1A1A2E),
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Row(
                                        children: [
                                          if (pType != null &&
                                              pType.isNotEmpty) ...[
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 6,
                                                      vertical: 1.5),
                                              decoration: BoxDecoration(
                                                color: const Color(0xFFDD2026)
                                                    .withOpacity(0.08),
                                                borderRadius:
                                                    BorderRadius.circular(4),
                                              ),
                                              child: Text(
                                                pType,
                                                style: const TextStyle(
                                                  color: Color(0xFFDD2026),
                                                  fontSize: 10.5,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 6),
                                          ],
                                          Flexible(
                                            child: Text(
                                              "$pDist${pState.isNotEmpty ? ', ' + pState : ''}",
                                              style: TextStyle(
                                                color: Colors.grey[600],
                                                fontSize: 11.5,
                                              ),
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                                GestureDetector(
                                  onTap: () {
                                    setState(() {
                                      selectedParents.removeAt(idx);
                                    });
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.all(5),
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                          color: Colors.grey.shade300),
                                    ),
                                    child: Icon(
                                      Icons.close_rounded,
                                      size: 16,
                                      color: Colors.grey[600],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ],

                    const SizedBox(height: 18),

                    // ── 3. Choose GP (Optional) ────────────────────────
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 3.5,
                              height: 16,
                              decoration: BoxDecoration(
                                color: const Color(0xFFDD2026),
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                            const SizedBox(width: 8),
                            const Text(
                              'Choose GP',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF1A1A2E),
                                letterSpacing: 0.2,
                              ),
                            ),
                          ],
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: Colors.grey.shade100,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: Colors.grey.shade300),
                          ),
                          child: Text(
                            'Optional',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: Colors.grey[600],
                              letterSpacing: 0.3,
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 10),

                    // Dropdown
                    DropdownButtonHideUnderline(
                      child: DropdownButton2<String>(
                        isExpanded: true,
                        hint: Row(
                          children: [
                            Icon(Icons.location_city_rounded,
                                size: 18, color: Colors.grey[400]),
                            const SizedBox(width: 8),
                            Text(
                              'Select Gram Panchayat (Optional)...',
                              style: TextStyle(
                                fontSize: 13.5,
                                color: Colors.grey[400],
                              ),
                            ),
                          ],
                        ),
                        items: filteredGpsData.map((gps) {
                          return DropdownMenuItem<String>(
                            value: gps['gp_id'].toString(),
                            child: Row(
                              children: [
                                Container(
                                  width: 30,
                                  height: 30,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFF5F6F9),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Icon(
                                    Icons.location_city_rounded,
                                    size: 16,
                                    color: Colors.grey[600],
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    gps['gp_name'],
                                    style: const TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w500,
                                      color: Color(0xFF1A1A2E),
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          );
                        }).toList(),
                        value: selectedGps,
                        onChanged: (String? newValue) {
                          setState(() => selectedGps = newValue);
                        },
                        buttonStyleData: ButtonStyleData(
                          height: 52,
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: selectedGps != null
                                  ? const Color(0xFFDD2026)
                                  : Colors.grey.shade300,
                              width: selectedGps != null ? 1.5 : 1,
                            ),
                            color: const Color(0xFFFAFAFC),
                          ),
                          elevation: 0,
                        ),
                        iconStyleData: IconStyleData(
                          icon: Icon(
                            Icons.keyboard_arrow_down_rounded,
                            size: 22,
                            color: selectedGps != null
                                ? const Color(0xFFDD2026)
                                : Colors.grey[400],
                          ),
                          iconSize: 22,
                        ),
                        dropdownStyleData: DropdownStyleData(
                          maxHeight: 260,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(16),
                            color: Colors.white,
                            boxShadow: [
                              BoxShadow(
                                color: Colors.grey.withOpacity(0.2),
                                blurRadius: 20,
                                offset: const Offset(0, 8),
                              ),
                            ],
                          ),
                          offset: const Offset(0, -4),
                          scrollbarTheme: ScrollbarThemeData(
                            radius: const Radius.circular(40),
                            thickness: MaterialStateProperty.all(5),
                            thumbVisibility: MaterialStateProperty.all(true),
                            thumbColor:
                                MaterialStateProperty.all(Colors.grey.shade400),
                          ),
                        ),
                        menuItemStyleData: const MenuItemStyleData(
                          height: 48,
                          padding: EdgeInsets.symmetric(horizontal: 12),
                        ),
                      ),
                    ),

                    // Selected badge
                    if (selectedGps != null) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF4F6FA),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: Colors.grey.shade300),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.check_circle_rounded,
                                size: 16, color: Color(0xFF27AE60)),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Selected GP: ${gpsData.firstWhere((g) => g['gp_id'].toString() == selectedGps, orElse: () => {
                                      'gp_name': 'Unknown'
                                    })['gp_name']}',
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  color: Color(0xFF1A1A2E),
                                  fontWeight: FontWeight.w600,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            GestureDetector(
                              onTap: () {
                                setState(() {
                                  selectedGps = null;
                                });
                              },
                              child: Icon(Icons.close_rounded,
                                  size: 18, color: Colors.grey[600]),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),

            const SizedBox(height: 14),

            // ── GPS Info Card ─────────────────────────────────────────
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFF8F9FD),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFE8ECF4)),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE8F5E9),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.my_location_rounded,
                      size: 20,
                      color: Color(0xFF27AE60),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Text(
                              'Live GPS Capture',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF1A1A2E),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                              decoration: BoxDecoration(
                                color: const Color(0xFF27AE60).withOpacity(0.12),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: const Text(
                                'AUTO',
                                style: TextStyle(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF27AE60),
                                  letterSpacing: 0.3,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Your device GPS coordinates will be captured on update',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: Colors.grey[600],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            // ── Update Button ─────────────────────────────────────────
            AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              width: double.infinity,
              height: 54,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                gradient: canUpdate
                    ? const LinearGradient(
                        colors: [Color(0xFFDD2026), Color(0xFFFF4A4F)],
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                      )
                    : null,
                color: !canUpdate ? Colors.grey.shade300 : null,
                boxShadow: canUpdate
                    ? [
                        BoxShadow(
                          color: const Color(0xFFDD2026).withOpacity(0.35),
                          blurRadius: 14,
                          offset: const Offset(0, 5),
                        ),
                      ]
                    : [],
              ),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: isUpdating
                      ? null
                      : () {
                          if (pincodeController.text.trim().length != 6) {
                            _showSnackBar(
                                "Please enter a valid 6-digit PINCODE.",
                                isError: true);
                            return;
                          }
                          if (selectedParents.isEmpty) {
                            _showSnackBar(
                                "Please choose at least one parent dealer.",
                                isError: true);
                            return;
                          }
                          _showConfirmationDialog();
                        },
                  borderRadius: BorderRadius.circular(14),
                  splashColor: Colors.white.withOpacity(0.2),
                  child: Center(
                    child: isUpdating
                        ? Row(
                            mainAxisSize: MainAxisSize.min,
                            children: const [
                              SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.5,
                                  color: Colors.white,
                                ),
                              ),
                              SizedBox(width: 12),
                              Text(
                                'Updating Location...',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          )
                        : Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.check_circle_outline_rounded,
                                color: canUpdate
                                    ? Colors.white
                                    : Colors.grey[500],
                                size: 20,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                'Update Location',
                                style: TextStyle(
                                  color: canUpdate
                                      ? Colors.white
                                      : Colors.grey[500],
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.3,
                                ),
                              ),
                            ],
                          ),
                  ),
                ),
              ),
            ),

            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }
}
