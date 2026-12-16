import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:test/config/url.dart';
import 'dart:convert';
import 'package:url_launcher/url_launcher.dart';
import 'package:test/screens/Visits/Customer/visitCustomerForm.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter_image_compress/flutter_image_compress.dart';

// ─────────────────────────── THEME CONSTANTS ────────────────────────────────
const _kRed = Color(0xffDD2026);
const _kPageBg = Color(0xFFF4F6FA);
const _kTextDark = Color(0xFF1A1D23);
const _kTextMid = Color(0xFF5A6072);
const _kTextLight = Color(0xFF9BA3B5);
const _kGreen = Color(0xFF27AE60);
const _kBlue = Color(0xFF1A73E8);
const _kBorderLeft = 5.0;
// ─────────────────────────────────────────────────────────────────────────────

class CustomerMain extends StatefulWidget {
  @override
  _CustomerMainState createState() => _CustomerMainState();
}

class _CustomerMainState extends State<CustomerMain>
    with SingleTickerProviderStateMixin {
  List customers = [];
  List filteredCustomers = [];
  bool isLoading = true;
  TextEditingController _searchController = TextEditingController();
  final FlutterSecureStorage storage = FlutterSecureStorage();
  final ScrollController _scrollController = ScrollController();
  late AnimationController _fadeController;

  @override
  void initState() {
    super.initState();
    _fadeController = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: 400),
    );
    fetchCustomers();
    _searchController.addListener(filterCustomers);
  }

  @override
  void dispose() {
    _fadeController.dispose();
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  // ─── Location ──────────────────────────────────────────────────────────────
  Future<Position> _getCurrentLocation() async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) throw 'Location services are disabled';

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied)
        throw 'Location permissions are denied';
    }
    if (permission == LocationPermission.deniedForever)
      throw 'Location permissions are permanently denied';

    return await Geolocator.getCurrentPosition(
      desiredAccuracy: LocationAccuracy.high,
    );
  }

  // ─── Fetch Customers ───────────────────────────────────────────────────────
  Future<void> fetchCustomers() async {
    String? userId = await storage.read(key: "user_id");
    String? token = await storage.read(key: "token");

    if (userId == null || token == null) {
      _showSnack("User is not authenticated", isError: true);
      setState(() => isLoading = false);
      return;
    }

    try {
      Position position = await _getCurrentLocation();
      final url = Uri.parse("$baseUrl/get-customer-by-pjp");
      final response = await http.post(
        url,
        headers: {
          'X-App-Version': '2.1.1',
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'user_id': userId,
          'lati': position.latitude.toString(),
          'longi': position.longitude.toString(),
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        print("get-customers-by-pjp API Response: $data");

        if (data['success'] == true) {
          List allCustomers = [];
          allCustomers.addAll(data['data']['customers'] ?? []);
          allCustomers.addAll(data['data']['influencers'] ?? []);
          setState(() {
            customers = allCustomers;
            filteredCustomers = customers;
            isLoading = false;
          });
          _fadeController.forward(from: 0);
        } else {
          setState(() => isLoading = false);
          _showSnack(data['message'] ?? "Unknown error", isError: true);
        }
      } else {
        setState(() => isLoading = false);
        _showSnack("Failed to load customers", isError: true);
      }
    } catch (e) {
      setState(() => isLoading = false);
      _showSnack("Error occurred: $e", isError: true);
    }
  }

  // ─── Start Visit ───────────────────────────────────────────────────────────
  Future<void> _startVisit(String custId, String visitWith, String base64Image) async {
    try {
      visitWith = visitWith.isEmpty ? "0" : visitWith;
      Position position = await _getCurrentLocation();
      String? userId = await storage.read(key: "user_id");
      String? token = await storage.read(key: "token");

      if (userId == null || token == null) throw 'User is not authenticated';
      if (custId.isEmpty) throw 'Customer ID is required';

      Map<String, dynamic> requestBody = {
        'lati': position.latitude.toString(),
        'longi': position.longitude.toString(),
        'cust_id': custId,
        'user_id': userId,
        'visit_with': visitWith,
        'visit_type': "1",
      };

      if (base64Image.isNotEmpty) {
        requestBody['start_image'] = base64Image;
      }

      final response = await http.post(
        Uri.parse('$baseUrl/visit-start'),
        headers: {
          'X-App-Version': '2.1.1',
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
        body: jsonEncode(requestBody),
      );

      if (response.statusCode == 200) {
        print("response :");
        final data = jsonDecode(response.body);
        print("visit-start API Response: $data");
        if (data['success'] == true && data['data']['status'] == true) {
          await storage.write(
              key: "visit_id", value: data['data']['visitId'].toString());
          await storage.write(key: "isVisited", value: "true");
          await storage.write(key: "customer_id", value: custId);
          setState(() {
            int index =
                customers.indexWhere((c) => c['cust_id'].toString() == custId);
            if (index != -1) {
              customers[index]['isVisited'] = true;
              filteredCustomers = List.from(customers);
            }
          });
          _showSnack(data['message'] ?? 'Visit initiation successful', isError: false);
          return;
        } else {
          throw data['message'] ?? 'Failed to start visit';
        }
      } else if (response.statusCode == 422) {
        final data = jsonDecode(response.body);
        throw data['message'] ?? 'Validation Error';
      } else {
        throw 'Failed to start visit: ${response.statusCode}';
      }
    } catch (e) {
      _showSnack(e.toString(), isError: true);
      throw e;
    }
  }

  // ─── Phone Call ────────────────────────────────────────────────────────────
  Future<void> _makePhoneCall(String phoneNumber) async {
    final Uri phoneUri = Uri(scheme: 'tel', path: phoneNumber);
    try {
      if (await canLaunchUrl(phoneUri)) {
        await launchUrl(phoneUri);
      } else {
        throw 'Could not launch phone dialer';
      }
    } catch (e) {
      _showSnack('Error launching phone dialer: $e', isError: true);
    }
  }

  // ─── Filter ────────────────────────────────────────────────────────────────
  void filterCustomers() {
    String query = _searchController.text.toLowerCase();
    setState(() {
      filteredCustomers = customers.where((customer) {
        return customer['customer_name'].toLowerCase().contains(query) ||
            customer['customer_contact'].toString().contains(query);
      }).toList();
    });
  }

  Future<void> _refreshData() async {
    _searchController.clear();
    setState(() => isLoading = true);
    await fetchCustomers();
  }

  // ─── Fetch Team Members ────────────────────────────────────────────────────
  Future<List<Map<String, dynamic>>> fetchTeamMembers() async {
    String? token = await storage.read(key: "token");
    if (token == null) throw 'User is not authenticated';

    final response = await http.post(
      Uri.parse('$baseUrl/visit-with'),
      headers: {
        'X-App-Version': '2.1.1',
        'Authorization': 'Bearer $token',
        'Content-Type': 'application/json',
      },
      body: jsonEncode({}),
    );

    if (response.statusCode == 200) {
      final dynamic decodedData = jsonDecode(response.body);
      print(" Team Member List: $decodedData");

      if (decodedData is List) {
        return List<Map<String, dynamic>>.from(
          decodedData.map(
              (m) => Map<String, dynamic>.from(m)..['isSelected'] = false),
        );
      } else if (decodedData is Map && decodedData['success'] == true) {
        return List<Map<String, dynamic>>.from(
          decodedData['data'].map(
              (m) => Map<String, dynamic>.from(m)..['isSelected'] = false),
        );
      } else {
        throw decodedData is Map
            ? (decodedData['message'] ?? 'Failed to fetch team members')
            : 'Unexpected response format';
      }
    } else {
      throw 'Failed to fetch team members. Status: ${response.statusCode}';
    }
  }

  // ─── Snackbar Helper ──────────────────────────────────────────────────────
  void _showSnack(String msg, {required bool isError}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(
              isError ? Icons.error_outline : Icons.check_circle_outline,
              color: Colors.white,
              size: 18,
            ),
            SizedBox(width: 8),
            Expanded(child: Text(msg, style: TextStyle(fontSize: 13))),
          ],
        ),
        backgroundColor: isError ? Colors.red.shade700 : _kGreen,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        margin: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        duration: Duration(seconds: 3),
      ),
    );
  }

  // ─── Loading Overlay ──────────────────────────────────────────────────────
  void _showLoadingDialog(String message) {
    final bool isTeamSearch =
        message.toLowerCase().contains('team');

    showDialog(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black38,
      builder: (ctx) => WillPopScope(
        onWillPop: () async => false,
        child: Center(
          child: Container(
            margin: EdgeInsets.symmetric(horizontal: 32),
            padding: EdgeInsets.symmetric(horizontal: 28, vertical: 28),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: Colors.black12,
                  blurRadius: 24,
                  offset: Offset(0, 10),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // ── Spinner with icon overlay ──
                Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox(
                      width: 60,
                      height: 60,
                      child: CircularProgressIndicator(
                        strokeWidth: 3,
                        valueColor: AlwaysStoppedAnimation(
                          isTeamSearch ? Color(0xFF0D7A6B) : _kRed,
                        ),
                      ),
                    ),
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: isTeamSearch
                            ? Color(0xFF0D7A6B).withOpacity(0.08)
                            : _kRed.withOpacity(0.08),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        isTeamSearch
                            ? Icons.group_outlined
                            : Icons.hourglass_top_rounded,
                        size: 22,
                        color: isTeamSearch ? Color(0xFF0D7A6B) : _kRed,
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 20),

                // ── Title ──
                Text(
                  isTeamSearch ? 'Searching Team' : 'Please Wait',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: _kTextDark,
                    letterSpacing: 0.2,
                  ),
                ),
                SizedBox(height: 8),

                // ── Subtitle ──
                Text(
                  isTeamSearch
                      ? 'Searching for team members who are\navailable for a visit.'
                      : message,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13,
                    color: _kTextMid,
                    height: 1.6,
                  ),
                ),

                // ── Decorative dots for team search ──
                if (isTeamSearch) ...[
                  SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(3, (i) {
                      return Container(
                        margin: EdgeInsets.symmetric(horizontal: 3),
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: Color(0xFF0D7A6B).withOpacity(0.3 + i * 0.25),
                          shape: BoxShape.circle,
                        ),
                      );
                    }),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ─── Visit Type Dialog ────────────────────────────────────────────────────
  Future<String?> showVisitTypeDialog(BuildContext context) async {
    return showDialog<String>(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black45,
      builder: (ctx) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        backgroundColor: Colors.white,
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              Row(
                children: [
                  Container(
                    padding: EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: _kRed.withOpacity(0.08),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(Icons.route_rounded, color: _kRed, size: 22),
                  ),
                  SizedBox(width: 12),
                  Text(
                    'Visit Type',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: _kTextDark,
                    ),
                  ),
                ],
              ),
              SizedBox(height: 6),
              Text(
                'How would you like to visit this customer?',
                style: TextStyle(fontSize: 13, color: _kTextMid),
              ),
              SizedBox(height: 20),
              _DialogOptionButton(
                icon: Icons.person_outline_rounded,
                label: 'Visit Alone',
                sublabel: 'Go solo on this visit',
                color: _kRed,
                onTap: () => Navigator.of(ctx).pop('alone'),
              ),
              SizedBox(height: 10),
              _DialogOptionButton(
                icon: Icons.group_outlined,
                label: 'Visit With Team',
                sublabel: 'Bring team members along',
                color: Color(0xFF0D7A6B),
                onTap: () => Navigator.of(ctx).pop('team'),
              ),
              SizedBox(height: 16),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => Navigator.of(ctx).pop(null),
                  style: TextButton.styleFrom(
                    foregroundColor: _kTextLight,
                    padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  ),
                  child: Text(
                    'Cancel',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ─── Team Members Dialog ──────────────────────────────────────────────────
  Future<bool?> showTeamMembersDialog(
    BuildContext context,
    List<Map<String, dynamic>> teamMembers,
  ) async {
    return showDialog<bool>(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black45,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => Dialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          backgroundColor: Colors.white,
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Color(0xFF0D7A6B).withOpacity(0.08),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(Icons.group_outlined,
                          color: Color(0xFF0D7A6B), size: 22),
                    ),
                    SizedBox(width: 12),
                    Text(
                      'Select Team Members',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: _kTextDark,
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 6),
                Text(
                  'Choose who\'s joining this visit',
                  style: TextStyle(fontSize: 13, color: _kTextMid),
                ),
                SizedBox(height: 16),
                Container(
                  constraints: BoxConstraints(
                    maxHeight: MediaQuery.of(context).size.height * 0.4,
                  ),
                  child: teamMembers.isEmpty
                      ? Padding(
                          padding: EdgeInsets.symmetric(vertical: 24),
                          child: Center(
                            child: Text(
                              'No team members available',
                              style:
                                  TextStyle(color: _kTextLight, fontSize: 14),
                            ),
                          ),
                        )
                      : ListView.separated(
                          shrinkWrap: true,
                          itemCount: teamMembers.length,
                          separatorBuilder: (_, __) =>
                              Divider(height: 1, color: Colors.grey.shade100),
                          itemBuilder: (_, index) {
                            final member = teamMembers[index];
                            final selected = member['isSelected'] == true;
                            return InkWell(
                              borderRadius: BorderRadius.circular(10),
                              onTap: () => setDialogState(
                                  () => member['isSelected'] = !selected),
                              child: Padding(
                                padding: EdgeInsets.symmetric(
                                    vertical: 10, horizontal: 4),
                                child: Row(
                                  children: [
                                    AnimatedContainer(
                                      duration: Duration(milliseconds: 200),
                                      width: 22,
                                      height: 22,
                                      decoration: BoxDecoration(
                                        color: selected
                                            ? Color(0xFF0D7A6B)
                                            : Colors.transparent,
                                        border: Border.all(
                                          color: selected
                                              ? Color(0xFF0D7A6B)
                                              : _kTextLight,
                                          width: 2,
                                        ),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: selected
                                          ? Icon(Icons.check,
                                              size: 14, color: Colors.white)
                                          : null,
                                    ),
                                    SizedBox(width: 14),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            member['employee'] ?? 'Unknown',
                                            style: TextStyle(
                                              fontWeight: FontWeight.w600,
                                              fontSize: 14,
                                              color: _kTextDark,
                                            ),
                                          ),
                                          SizedBox(height: 2),
                                          Text(
                                            'ID: ${member['emp_id'] ?? '—'}',
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: _kTextLight,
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
                        ),
                ),
                SizedBox(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.of(ctx).pop(false),
                      style: TextButton.styleFrom(
                        foregroundColor: _kTextLight,
                        padding:
                            EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                      ),
                      child: Text('Cancel',
                          style: TextStyle(fontWeight: FontWeight.w600)),
                    ),
                    SizedBox(width: 8),
                    ElevatedButton(
                      onPressed: () => Navigator.of(ctx).pop(true),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Color(0xFF0D7A6B),
                        foregroundColor: Colors.white,
                        padding:
                            EdgeInsets.symmetric(horizontal: 24, vertical: 10),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10)),
                        elevation: 0,
                      ),
                      child: Text('Confirm',
                          style: TextStyle(fontWeight: FontWeight.w600)),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ─── Image Preview Dialog ──────────────────────────────────────────────────
  Future<String?> showImagePreviewDialog(BuildContext context) async {
    final ImagePicker picker = ImagePicker();
    XFile? image;
    bool isLoadingImage = false;

    return showDialog<String>(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black45,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => Dialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          backgroundColor: Colors.white,
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: _kRed.withOpacity(0.08),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(Icons.camera_alt_outlined, color: _kRed, size: 22),
                    ),
                    SizedBox(width: 12),
                    Text(
                      'Capture Photo',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: _kTextDark,
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 16),
                Container(
                  height: 200,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade50,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.grey.shade200, width: 2),
                  ),
                  child: isLoadingImage
                      ? Center(
                          child: CircularProgressIndicator(
                            color: _kRed,
                          ),
                        )
                      : image == null
                          ? Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.image_outlined, size: 40, color: Colors.grey.shade400),
                                  SizedBox(height: 8),
                                  Text('No image selected', style: TextStyle(color: Colors.grey.shade500, fontSize: 13)),
                                ],
                              ),
                            )
                          : ClipRRect(
                              borderRadius: BorderRadius.circular(10),
                              child: Image.file(
                                File(image!.path),
                                fit: BoxFit.cover,
                              ),
                            ),
                ),
                SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: isLoadingImage
                        ? null
                        : () async {
                            setDialogState(() {
                              isLoadingImage = true;
                            });
                            final XFile? photo = await picker.pickImage(
                              source: ImageSource.camera,
                              imageQuality: 50,
                            );
                            setDialogState(() {
                              if (photo != null) {
                                image = photo;
                              }
                              isLoadingImage = false;
                            });
                          },
                    icon: Icon(image == null ? Icons.camera_alt : Icons.refresh, size: 18, color: _kRed),
                    label: Text(
                      image == null ? 'Take Photo' : 'Retake Photo',
                      style: TextStyle(color: _kRed, fontWeight: FontWeight.w600),
                    ),
                    style: OutlinedButton.styleFrom(
                      padding: EdgeInsets.symmetric(vertical: 12),
                      side: BorderSide(color: _kRed.withOpacity(0.5)),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                ),
                SizedBox(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.of(ctx).pop(null),
                      style: TextButton.styleFrom(
                        foregroundColor: _kTextLight,
                        padding: EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                      ),
                      child: Text('Cancel', style: TextStyle(fontWeight: FontWeight.w600)),
                    ),
                    SizedBox(width: 8),
                    ElevatedButton(
                      onPressed: () async {
                        if (image == null) {
                          Navigator.of(ctx).pop("");
                        } else {
                          int quality = 80;
                          Uint8List? compressedBytes = await FlutterImageCompress.compressWithFile(
                            image!.path,
                            minWidth: 800,
                            minHeight: 800,
                            quality: quality,
                          );

                          while (compressedBytes != null && compressedBytes.length > 200 * 1024 && quality > 10) {
                            quality -= 10;
                            compressedBytes = await FlutterImageCompress.compressWithFile(
                              image!.path,
                              minWidth: 800,
                              minHeight: 800,
                              quality: quality,
                            );
                          }

                          final bytes = compressedBytes ?? await image!.readAsBytes();
                          final String base64Image = base64Encode(bytes);
                          Navigator.of(ctx).pop(base64Image);
                        }
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _kGreen,
                        foregroundColor: Colors.white,
                        disabledBackgroundColor: Colors.grey.shade300,
                        padding: EdgeInsets.symmetric(horizontal: 24, vertical: 10),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        elevation: 0,
                      ),
                      child: Text('OK', style: TextStyle(fontWeight: FontWeight.w600)),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ─── Visit Flow ────────────────────────────────────────────────────────────
  Future<void> _handleVisitFlow(Map customer) async {
    try {
      String? visitType = await showVisitTypeDialog(context);
      if (visitType == null) return;

      String visitWith = "0";

      if (visitType == 'team') {
        _showLoadingDialog('Loading team members…');
        try {
          List<Map<String, dynamic>> fetchedTeamMembers =
              await fetchTeamMembers();
          Navigator.of(context).pop();

          bool? confirmed =
              await showTeamMembersDialog(context, fetchedTeamMembers);
          if (confirmed != true) return;

          var selectedMembers =
              fetchedTeamMembers.where((m) => m['isSelected'] == true).toList();
          visitWith = selectedMembers
              .map((m) {
                var uid = m['user_id'];
                return uid == null ? '' : uid.toString().trim();
              })
              .where((id) => id.isNotEmpty)
              .join(',');
        } catch (e) {
          Navigator.of(context).pop();
          _showSnack('Error loading team members: $e', isError: true);
          return;
        }
      }

      final String? base64Image = await showImagePreviewDialog(context);

      if (base64Image == null) {
        return;
      }

      _showLoadingDialog('Starting visit…');
      await _startVisit(
        customer['cust_id']?.toString()?.trim() ?? '',
        visitWith,
        base64Image,
      );
      Navigator.of(context).pop();

      await storage.write(key: "isCustomerVisited", value: "1");
      await storage.write(
          key: "customer_block", value: customer['customer_block'].toString());

      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(
          builder: (_) => VisitCustomerForm(),
        ),
        (Route<dynamic> route) => false,
      );
    } catch (e) {
      Navigator.of(context, rootNavigator: true).pop();
    }
  }

  // ─── BUILD ─────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Container(
      color: _kPageBg,
      child: Column(
        children: [
          // ── Search Bar ──
          Padding(
            padding: EdgeInsets.fromLTRB(16, 14, 16, 10),
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.06),
                    blurRadius: 10,
                    offset: Offset(0, 3),
                  ),
                ],
              ),
              child: TextField(
                controller: _searchController,
                style: TextStyle(
                  fontSize: 14,
                  color: _kTextDark,
                  fontWeight: FontWeight.w500,
                ),
                decoration: InputDecoration(
                  hintText: 'Search by name or phone…',
                  hintStyle: TextStyle(
                    color: _kTextLight,
                    fontSize: 14,
                    fontWeight: FontWeight.w400,
                  ),
                  prefixIcon:
                      Icon(Icons.search_rounded, color: _kTextLight, size: 22),
                  suffixIcon: _searchController.text.isNotEmpty
                      ? IconButton(
                          icon: Icon(Icons.close_rounded,
                              color: _kTextLight, size: 18),
                          onPressed: () {
                            _searchController.clear();
                            filterCustomers();
                          },
                        )
                      : null,
                  border: InputBorder.none,
                  contentPadding:
                      EdgeInsets.symmetric(vertical: 14, horizontal: 4),
                ),
              ),
            ),
          ),

          // ── Count Badge ──
          if (!isLoading && filteredCustomers.isNotEmpty)
            Padding(
              padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Row(
                children: [
                  Text(
                    '${filteredCustomers.length} customer${filteredCustomers.length != 1 ? 's' : ''}',
                    style: TextStyle(
                      fontSize: 12,
                      color: _kTextLight,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),

          // ── List ──
          Expanded(
            child: isLoading
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          width: 36,
                          height: 36,
                          child: CircularProgressIndicator(
                            strokeWidth: 3,
                            valueColor: AlwaysStoppedAnimation(_kRed),
                          ),
                        ),
                        SizedBox(height: 14),
                        Text(
                          'Loading customers…',
                          style: TextStyle(
                            fontSize: 13,
                            color: _kTextMid,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  )
                : RefreshIndicator(
                    onRefresh: _refreshData,
                    color: _kRed,
                    backgroundColor: Colors.white,
                    strokeWidth: 2.5,
                    child: filteredCustomers.isEmpty
                        ? SingleChildScrollView(
                            physics: AlwaysScrollableScrollPhysics(),
                            child: SizedBox(
                              height: MediaQuery.of(context).size.height * 0.55,
                              child: Center(
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Container(
                                      padding: EdgeInsets.all(24),
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        shape: BoxShape.circle,
                                        boxShadow: [
                                          BoxShadow(
                                            color:
                                                Colors.black.withOpacity(0.06),
                                            blurRadius: 16,
                                            offset: Offset(0, 4),
                                          ),
                                        ],
                                      ),
                                      child: Icon(
                                        Icons.person_search_outlined,
                                        size: 48,
                                        color: _kTextLight,
                                      ),
                                    ),
                                    SizedBox(height: 20),
                                    Text(
                                      'No customers found',
                                      style: TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.w700,
                                        color: _kTextDark,
                                      ),
                                    ),
                                    SizedBox(height: 6),
                                  ],
                                ),
                              ),
                            ),
                          )
                        : FadeTransition(
                            opacity: _fadeController,
                            child: ListView.builder(
                              controller: _scrollController,
                              physics: AlwaysScrollableScrollPhysics(),
                              padding: EdgeInsets.fromLTRB(16, 0, 16, 24),
                              itemCount: filteredCustomers.length,
                              itemBuilder: (context, index) {
                                final customer = filteredCustomers[index];
                                final isVisited = customer['isVisited'] == true;
                                return _CustomerCard(
                                  customer: customer,
                                  isVisited: isVisited,
                                  onCall: () => _makePhoneCall(
                                      customer['customer_contact']),
                                  onVisit: () => _handleVisitFlow(customer),
                                );
                              },
                            ),
                          ),
                  ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────── CUSTOMER CARD ───────────────────────────────────
class _CustomerCard extends StatefulWidget {
  final Map customer;
  final bool isVisited;
  final VoidCallback onCall;
  final VoidCallback onVisit;

  const _CustomerCard({
    required this.customer,
    required this.isVisited,
    required this.onCall,
    required this.onVisit,
  });

  @override
  State<_CustomerCard> createState() => _CustomerCardState();
}

class _CustomerCardState extends State<_CustomerCard>
    with SingleTickerProviderStateMixin {
  bool _expanded = false;
  late AnimationController _ac;
  late Animation<double> _expandAnim;

  @override
  void initState() {
    super.initState();
    _ac =
        AnimationController(vsync: this, duration: Duration(milliseconds: 250));
    _expandAnim = CurvedAnimation(parent: _ac, curve: Curves.easeInOut);
  }

  @override
  void dispose() {
    _ac.dispose();
    super.dispose();
  }

  void _toggle() {
    setState(() => _expanded = !_expanded);
    _expanded ? _ac.forward() : _ac.reverse();
  }

  String _initials(String name) {
    final parts = name.trim().split(' ');
    if (parts.length >= 2) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    } else if (parts.isNotEmpty && parts[0].isNotEmpty) {
      return parts[0][0].toUpperCase();
    }
    return '?';
  }

  @override
  Widget build(BuildContext context) {
    final customer = widget.customer;
    final isVisited = widget.isVisited;
    final initials = _initials(customer['customer_name'] ?? '');

    return Padding(
      padding: EdgeInsets.only(bottom: 10),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        elevation: 0,
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.07),
                blurRadius: 12,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Stack(
              children: [
                // ── Card Body ──
                Padding(
                  padding: EdgeInsets.only(left: _kBorderLeft),
                  child: Column(
                    children: [
                      // ── Header Row (tap to expand) ──
                      InkWell(
                        onTap: _toggle,
                        child: Padding(
                          padding: EdgeInsets.symmetric(
                              horizontal: 14, vertical: 14),
                          child: Row(
                            children: [
                              // Avatar
                              Container(
                                width: 44,
                                height: 44,
                                decoration: BoxDecoration(
                                  color: isVisited
                                      ? Colors.grey.shade100
                                      : _kRed.withOpacity(0.08),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Center(
                                  child: Text(
                                    initials,
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      color: isVisited ? _kTextLight : _kRed,
                                    ),
                                  ),
                                ),
                              ),
                              SizedBox(width: 12),
                              // Info
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            customer['customer_name'] ?? '',
                                            style: TextStyle(
                                              fontWeight: FontWeight.w700,
                                              fontSize: 14,
                                              color: _kTextDark,
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                        if (isVisited) ...[
                                          SizedBox(width: 6),
                                          Container(
                                            padding: EdgeInsets.symmetric(
                                                horizontal: 8, vertical: 3),
                                            decoration: BoxDecoration(
                                              color: _kGreen.withOpacity(0.10),
                                              borderRadius:
                                                  BorderRadius.circular(20),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(Icons.check_circle_rounded,
                                                    size: 11, color: _kGreen),
                                                SizedBox(width: 4),
                                                Text(
                                                  'Visited',
                                                  style: TextStyle(
                                                    fontSize: 10,
                                                    fontWeight: FontWeight.w600,
                                                    color: _kGreen,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                    SizedBox(height: 4),
                                    Row(
                                      children: [
                                        Icon(Icons.phone_outlined,
                                            size: 12, color: _kTextLight),
                                        SizedBox(width: 4),
                                        Text(
                                          '${customer['customer_contact'] ?? '—'}',
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: _kTextMid,
                                          ),
                                        ),
                                        SizedBox(width: 8),
                                        Container(
                                          padding: EdgeInsets.symmetric(
                                              horizontal: 7, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: _kPageBg,
                                            borderRadius:
                                                BorderRadius.circular(4),
                                          ),
                                          child: Text(
                                            '${customer['customer_type'] ?? ''}',
                                            style: TextStyle(
                                              fontSize: 10,
                                              fontWeight: FontWeight.w600,
                                              color: _kTextMid,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              // Expand arrow
                              AnimatedRotation(
                                turns: _expanded ? 0.5 : 0,
                                duration: Duration(milliseconds: 250),
                                child: Icon(
                                  Icons.keyboard_arrow_down_rounded,
                                  color: _kTextLight,
                                  size: 22,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                      // ── Expanded Actions ──
                      SizeTransition(
                        sizeFactor: _expandAnim,
                        child: Column(
                          children: [
                            Divider(
                              height: 1,
                              thickness: 1,
                              color: Colors.grey.shade100,
                            ),
                            Padding(
                              padding: EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 12),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: _ActionButton(
                                      icon: Icons.phone_rounded,
                                      label: 'Call',
                                      color: _kBlue,
                                      bgColor: _kBlue.withOpacity(0.08),
                                      onTap: widget.onCall,
                                    ),
                                  ),
                                  SizedBox(width: 10),
                                  Expanded(
                                    child: _ActionButton(
                                      icon: isVisited
                                          ? Icons.check_circle_rounded
                                          : Icons.directions_walk_rounded,
                                      label:
                                          isVisited ? 'Visited' : 'Start Visit',
                                      color: isVisited ? _kTextLight : _kGreen,
                                      bgColor: isVisited
                                          ? Colors.grey.shade100
                                          : _kGreen.withOpacity(0.08),
                                      onTap: isVisited ? null : widget.onVisit,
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

                // ── Red Left Border ──
                Positioned(
                  top: 0,
                  bottom: 0,
                  left: 0,
                  child: Container(
                    width: _kBorderLeft,
                    decoration: BoxDecoration(
                      color: _kRed,
                      borderRadius: BorderRadius.only(
                        topLeft: Radius.circular(12),
                        bottomLeft: Radius.circular(12),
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

// ─────────────────────────── ACTION BUTTON ───────────────────────────────────
class _ActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final Color bgColor;
  final VoidCallback? onTap;

  const _ActionButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.bgColor,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: bgColor,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: 11),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 16, color: color),
              SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────── DIALOG OPTION BUTTON ────────────────────────────
class _DialogOptionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final String sublabel;
  final Color color;
  final VoidCallback onTap;

  const _DialogOptionButton({
    required this.icon,
    required this.label,
    required this.sublabel,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color.withOpacity(0.06),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              Container(
                padding: EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, color: color, size: 20),
              ),
              SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: _kTextDark,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      sublabel,
                      style: TextStyle(fontSize: 12, color: _kTextMid),
                    ),
                  ],
                ),
              ),
              Icon(Icons.arrow_forward_ios_rounded,
                  size: 14, color: _kTextLight),
            ],
          ),
        ),
      ),
    );
  }
}