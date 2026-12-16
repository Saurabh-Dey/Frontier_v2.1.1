import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:geolocator/geolocator.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:test/screens/NewCustomerViewDetails.dart';
import 'package:test/screens/NewCustomerVisitDetails.dart';
import 'package:test/screens/NewCustomerVisitForm.dart';
import 'package:test/screens/NewInfluencersVisitForm.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:test/config/url.dart';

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

class ProspectiveMain extends StatefulWidget {
  @override
  _ProspectiveMainState createState() => _ProspectiveMainState();
}

class _ProspectiveMainState extends State<ProspectiveMain>
    with TickerProviderStateMixin {
  late TabController _tabController;
  final _storage = FlutterSecureStorage();
  late AnimationController _fadeController;
  final ScrollController _scrollController = ScrollController();
  final TextEditingController _searchController = TextEditingController();

  List<Map<String, dynamic>> customers = [];
  List<Map<String, dynamic>> influencers = [];
  List<Map<String, dynamic>> filteredCustomers = [];
  List<Map<String, dynamic>> filteredInfluencers = [];
  List<Map<String, dynamic>> teamMembers = [];
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _fadeController = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: 400),
    );
    _searchController.addListener(filterData);
    fetchData();
  }

  @override
  void dispose() {
    _fadeController.dispose();
    _searchController.dispose();
    _scrollController.dispose();
    _tabController.dispose();
    super.dispose();
  }

  Future<void> fetchData() async {
    try {
      final token = await _storage.read(key: 'token');
      final userId = await _storage.read(key: 'user_id');

      if (token != null && userId != null) {
        final response = await http.post(
          Uri.parse('$baseUrl/view-new-customer-list'),
          headers: {
            'X-App-Version': '2.1.1',
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
          },
          body: json.encode({'user_id': userId}),
        );

        if (response.statusCode == 200) {
          final responseData = json.decode(response.body);
          print("responseData for prospective main: $responseData");

          if (responseData['success'] && responseData['data']['status']) {
            setState(() {
              // ── FIX: Cast each element to Map<String, dynamic> ──
              customers = (responseData['data']['customers'] as List)
                  .map((e) => Map<String, dynamic>.from(e as Map))
                  .toList();
              influencers = (responseData['data']['influencerss'] as List)
                  .map((e) => Map<String, dynamic>.from(e as Map))
                  .toList();
              filteredCustomers = customers;
              filteredInfluencers = influencers;
              isLoading = false;
            });
            _fadeController.forward(from: 0);
          } else {
            showError(responseData['message']);
          }
        } else {
          showError('Failed to fetch data.');
        }
      } else {
        showError('Token or user ID is missing.');
      }
    } catch (error) {
      showError(error.toString());
    }
  }

  void showError(String message) {
    _showSnack(message, isError: true);
    setState(() {
      isLoading = false;
    });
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

  // ─── Start Visit ───────────────────────────────────────────────────────────
  Future<String?> _startVisit(String prospectId, String visitWith, String base64Image) async {
    try {
      visitWith = visitWith.isEmpty ? "0" : visitWith;
      Position position = await _getCurrentLocation();
      String? userId = await _storage.read(key: "user_id");
      String? token = await _storage.read(key: "token");

      if (userId == null || token == null) throw 'User is not authenticated';
      if (prospectId.isEmpty) throw 'Prospect ID is required';

      Map<String, dynamic> requestBody = {
        'lati': position.latitude.toString(),
        'longi': position.longitude.toString(),
        'cust_id': prospectId,
        'user_id': userId,
        'visit_with': visitWith,
        'visit_type': 2,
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
        final data = jsonDecode(response.body);
        if (data['success'] == true && data['data']['status'] == true) {
          final rawVisitId = data['data']['visit_id'] ??
              data['data']['visitId'] ??
              data['data']['id'];

          await _storage.write(key: "isVisited", value: "true");

          setState(() {
            // Update visited status in both lists if needed
          });

          _showSnack(data['message'] ?? 'Visit initiation successful', isError: false);
          return rawVisitId?.toString();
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

  // ─── Fetch Team Members ────────────────────────────────────────────────────
  Future<List<Map<String, dynamic>>> fetchTeamMembers() async {
    String? userId = await _storage.read(key: "user_id");
    String? token = await _storage.read(key: "token");
    if (userId == null || token == null) throw 'User is not authenticated';

    final response = await http.post(
      Uri.parse('$baseUrl/visit-with'),
      headers: {
        'X-App-Version': '2.1.1',
        'Authorization': 'Bearer $token',
        'Content-Type': 'application/json',
      },
      body: jsonEncode({'user_id': userId}),
    );

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      if (data['success'] == true) {
        // ── FIX: Explicitly cast each map element to Map<String, dynamic> ──
        return (data['data'] as List).map((m) {
          final member = Map<String, dynamic>.from(m as Map);
          member['isSelected'] = false;
          return member;
        }).toList();
      } else {
        throw data['message'] ?? 'Failed to fetch team members';
      }
    } else {
      throw 'Failed to fetch team members. Status: ${response.statusCode}';
    }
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
                'How would you like to visit this prospect?',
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
                  child: image == null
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
                    onPressed: () async {
                      final XFile? photo = await picker.pickImage(
                        source: ImageSource.camera,
                        imageQuality: 50,
                      );
                      if (photo != null) {
                        setDialogState(() {
                          image = photo;
                        });
                      }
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
  Future<void> _handleVisitFlow(Map item, bool isCustomer) async {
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
      print("item for prospective main: **##${item['prospective_id']}");
      final visitId = await _startVisit(
        item['prospective_id']?.toString()?.trim() ?? '',
        visitWith,
        base64Image,
      );
      Navigator.of(context).pop();

      await _storage.write(key: "isCustomerVisited", value: "4");

      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(
          builder: (context) => NewCustomerVisitDetails(
            prospectId: item['prospective_id'],
            visitId: visitId,
          ),
        ),
        (route) => false,
      );
    } catch (e) {
      Navigator.of(context, rootNavigator: true).pop();
    }
  }

  // ─── Filter ────────────────────────────────────────────────────────────────
  void filterData() {
    String query = _searchController.text.toLowerCase();
    setState(() {
      filteredCustomers = customers.where((customer) {
        final name = customer['customer_name']?.toLowerCase() ?? '';
        final contact = customer['contact']?.toLowerCase() ?? '';
        final firm = customer['customer_firm']?.toLowerCase() ?? '';
        return name.contains(query) ||
            contact.contains(query) ||
            firm.contains(query);
      }).toList();

      filteredInfluencers = influencers.where((influencer) {
        final name = influencer['customer_name']?.toLowerCase() ?? '';
        final contact = influencer['contact']?.toLowerCase() ?? '';
        final firm = influencer['customer_firm']?.toLowerCase() ?? '';
        return name.contains(query) ||
            contact.contains(query) ||
            firm.contains(query);
      }).toList();
    });
  }

  Future<void> _refreshData() async {
    _searchController.clear();
    setState(() => isLoading = true);
    await fetchData();
  }

  // ─── Search Bar ────────────────────────────────────────────────────────────
  Widget buildSearchBar() {
    return Padding(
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
            hintText: 'Search by name, firm, or phone…',
            hintStyle: TextStyle(
              color: _kTextLight,
              fontSize: 14,
              fontWeight: FontWeight.w400,
            ),
            prefixIcon:
                Icon(Icons.search_rounded, color: _kTextLight, size: 22),
            suffixIcon: _searchController.text.isNotEmpty
                ? IconButton(
                    icon:
                        Icon(Icons.close_rounded, color: _kTextLight, size: 18),
                    onPressed: () {
                      _searchController.clear();
                      filterData();
                    },
                  )
                : null,
            border: InputBorder.none,
            contentPadding: EdgeInsets.symmetric(vertical: 14, horizontal: 4),
          ),
        ),
      ),
    );
  }

  // ─── Build List ────────────────────────────────────────────────────────────
  Widget buildList(List<Map<String, dynamic>> data, bool isCustomers) {
    if (data.isEmpty) {
      return Center(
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
                    color: Colors.black.withOpacity(0.06),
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
              'No ${isCustomers ? 'customers' : 'influencers'} found',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: _kTextDark,
              ),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      controller: _scrollController,
      physics: AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(16, 0, 16, 24),
      itemCount: data.length,
      itemBuilder: (context, index) {
        final item = data[index];
        return _ProspectCard(
          item: item,
          isCustomer: isCustomers,
          onViewDetails: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => NewCustomerViewDetails(
                  prospectId: item['prospective_id'],
                  customerId: '',
                ),
              ),
            );
          },
          onVisit: () => _handleVisitFlow(item, isCustomers),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        color: _kPageBg,
        child: Column(
          children: [
            // ── Custom Tab Bar ──
            Container(
              color: Colors.white,
              child: TabBar(
                controller: _tabController,
                labelColor: _kRed,
                unselectedLabelColor: _kTextMid,
                indicatorColor: _kRed,
                indicatorWeight: 3,
                labelStyle: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
                unselectedLabelStyle: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                ),
                tabs: const [
                  Tab(text: 'Customers'),
                  Tab(text: 'Influencers'),
                ],
              ),
            ),

            // ── Search Bar ──
            buildSearchBar(),

            // ── Count Badge ──
            if (!isLoading)
              Padding(
                padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Row(
                  children: [
                    Text(
                      _tabController.index == 0
                          ? '${filteredCustomers.length} customer${filteredCustomers.length != 1 ? 's' : ''}'
                          : '${filteredInfluencers.length} influencer${filteredInfluencers.length != 1 ? 's' : ''}',
                      style: TextStyle(
                        fontSize: 12,
                        color: _kTextLight,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),

            // ── Tab Content ──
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
                            'Loading prospects…',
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
                      child: FadeTransition(
                        opacity: _fadeController,
                        child: TabBarView(
                          controller: _tabController,
                          children: [
                            buildList(filteredCustomers, true),
                            buildList(filteredInfluencers, false),
                          ],
                        ),
                      ),
                    ),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () async {
          final shouldRefresh = await Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => _tabController.index == 0
                  ? NewCustomerVisitForm()
                  : NewInfluencersVisitForm(),
            ),
          );
          if (shouldRefresh == true) {
            fetchData();
          }
        },
        backgroundColor: _kRed,
        child: SvgPicture.asset(
          'assets/user-plus.svg',
          height: 24,
          width: 24,
          color: Colors.white,
        ),
        elevation: 4,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
      ),
    );
  }
}

// ─────────────────────────── PROSPECT CARD ───────────────────────────────────
class _ProspectCard extends StatefulWidget {
  final Map item;
  final bool isCustomer;
  final VoidCallback onViewDetails;
  final VoidCallback onVisit;

  const _ProspectCard({
    required this.item,
    required this.isCustomer,
    required this.onViewDetails,
    required this.onVisit,
  });

  @override
  State<_ProspectCard> createState() => _ProspectCardState();
}

class _ProspectCardState extends State<_ProspectCard>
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
    if (name.isEmpty) return '?';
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
    final item = widget.item;
    final initials =
        _initials(item['customer_name'] ?? item['customer_firm'] ?? '');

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
                                  color: _kRed.withOpacity(0.08),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Center(
                                  child: Text(
                                    initials,
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      color: _kRed,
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
                                            item['customer_firm'] ?? 'N/A',
                                            style: TextStyle(
                                              fontWeight: FontWeight.w700,
                                              fontSize: 14,
                                              color: _kTextDark,
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                        Container(
                                          padding: EdgeInsets.symmetric(
                                              horizontal: 8, vertical: 3),
                                          decoration: BoxDecoration(
                                            color: _kPageBg,
                                            borderRadius:
                                                BorderRadius.circular(20),
                                          ),
                                          child: Text(
                                            item['cust_type'] ?? 'N/A',
                                            style: TextStyle(
                                              fontSize: 10,
                                              fontWeight: FontWeight.w600,
                                              color: _kTextMid,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    SizedBox(height: 4),
                                    Row(
                                      children: [
                                        Icon(Icons.person_outline,
                                            size: 12, color: _kTextLight),
                                        SizedBox(width: 4),
                                        Expanded(
                                          child: Text(
                                            item['customer_name'] ?? 'N/A',
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: _kTextMid,
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ],
                                    ),
                                    SizedBox(height: 2),
                                    Row(
                                      children: [
                                        Icon(Icons.phone_outlined,
                                            size: 12, color: _kTextLight),
                                        SizedBox(width: 4),
                                        Text(
                                          item['contact'] ?? 'N/A',
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: _kTextMid,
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
                                      icon: Icons.visibility_rounded,
                                      label: 'View Details',
                                      color: _kBlue,
                                      bgColor: _kBlue.withOpacity(0.08),
                                      onTap: widget.onViewDetails,
                                    ),
                                  ),
                                  SizedBox(width: 10),
                                  Expanded(
                                    child: _ActionButton(
                                      icon: Icons.directions_walk_rounded,
                                      label: 'Start Visit',
                                      color: _kGreen,
                                      bgColor: _kGreen.withOpacity(0.08),
                                      onTap: widget.onVisit,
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