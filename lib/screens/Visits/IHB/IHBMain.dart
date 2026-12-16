import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:test/config/url.dart';
import 'package:test/screens/Visits/IHB/selfIHB.dart';
import 'package:test/screens/Visits/IHB/visitIHBFormNew.dart';
import 'dart:convert';
import 'package:url_launcher/url_launcher.dart';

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

class IHBMain extends StatefulWidget {
  @override
  _IHBMainState createState() => _IHBMainState();
}

class _IHBMainState extends State<IHBMain> with SingleTickerProviderStateMixin {
  List ihbList = [];
  List filteredIHBList = [];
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
    fetchIHBList();
    _searchController.addListener(filterIHBList);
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

  // ─── Fetch IHB List ───────────────────────────────────────────────────────
  Future<void> fetchIHBList() async {
    String? userId = await storage.read(key: "user_id");
    String? token = await storage.read(key: "token");

    if (userId == null || token == null) {
      _showSnack("User is not authenticated", isError: true);
      setState(() => isLoading = false);
      return;
    }

    try {
      Position position = await _getCurrentLocation();
      final url = Uri.parse("$baseUrl/ihb-list-new");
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
        print('IHB list response: $data');
        if (data['success'] == true) {
          setState(() {
            ihbList = data['data'] ?? [];
            filteredIHBList = ihbList;
            isLoading = false;
          });
          _fadeController.forward(from: 0);
        } else {
          setState(() => isLoading = false);
          _showSnack(data['message'] ?? "Unknown error", isError: true);
        }
      } else {
        setState(() => isLoading = false);
        _showSnack("Failed to load IHB list", isError: true);
      }
    } catch (e) {
      setState(() => isLoading = false);
      _showSnack("Error occurred: $e", isError: true);
    }
  }

  // ─── Start Visit ───────────────────────────────────────────────────────────
  Future<void> _startVisit(String custId, String visitWith) async {
    try {
      visitWith = visitWith.isEmpty ? "0" : visitWith;
      Position position = await _getCurrentLocation();
      String? userId = await storage.read(key: "user_id");
      String? token = await storage.read(key: "token");

      if (userId == null || token == null) throw 'User is not authenticated';
      if (custId.isEmpty) throw 'Customer ID is required';

      final response = await http.post(
        Uri.parse('$baseUrl/visit-start'),
        headers: {
          'X-App-Version': '2.1.1',
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'lati': position.latitude.toString(),
          'longi': position.longitude.toString(),
          'cust_id': custId,
          'user_id': userId,
          'visit_with': visitWith,
          'visit_type': "1",
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['success'] == true && data['data']['status'] == true) {
          await storage.write(
              key: "visit_id", value: data['data']['visitId'].toString());
          await storage.write(key: "isVisited", value: "true");
          await storage.write(key: "cust_id", value: custId);
          await storage.write(key: "isCustomerVisited", value: "3");
          await storage.write(
              key: "customer_block",
              value: data['data']['customer_block']?.toString() ?? "");

          setState(() {
            int index =
                ihbList.indexWhere((c) => c['cust_id'].toString() == custId);
            if (index != -1) {
              ihbList[index]['isVisited'] = true;
              filteredIHBList = List.from(ihbList);
            }
          });
          _showSnack(data['message'], isError: false);
          return;
        } else {
          throw data['message'] ?? 'Failed to start visit';
        }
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
  void filterIHBList() {
    String query = _searchController.text.toLowerCase();
    setState(() {
      filteredIHBList = ihbList.where((ihb) {
        return ihb['customer_name'].toLowerCase().contains(query) ||
            ihb['customer_contact'].toString().contains(query);
      }).toList();
    });
  }

  Future<void> _refreshData() async {
    _searchController.clear();
    setState(() => isLoading = true);
    await fetchIHBList();
  }

  // ─── Fetch Team Members ────────────────────────────────────────────────────
  Future<List<Map<String, dynamic>>> fetchTeamMembers() async {
    String? userId = await storage.read(key: "user_id");
    String? token = await storage.read(key: "token");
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
        // Fix: Cast each map to Map<String, dynamic> explicitly
        List<dynamic> rawData = data['data'];
        return rawData.map<Map<String, dynamic>>((item) {
          Map<String, dynamic> member = {};
          member['employee'] = item['employee']?.toString() ?? '';
          member['emp_id'] = item['emp_id']?.toString() ?? '';
          member['user_id'] = item['user_id']?.toString() ?? '';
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
                'How would you like to visit this IHB?',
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

  // ─── Status Label Builder ─────────────────────────────────────────────────
  Widget _buildStatusLabel(dynamic ihb) {
    var convertedVal = ihb['converted_val'];
    bool isConverted =
        convertedVal == 1 || convertedVal == "1" || convertedVal == true;

    var closedVal = ihb['closed_val'];
    bool isClosed = closedVal == 1 || closedVal == "1" || closedVal == true;

    List<Widget> labels = [];

    if (isConverted) {
      labels.add(Container(
        padding: EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(
          color: Colors.green,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          'Converted',
          style: TextStyle(
            color: Colors.white,
            fontSize: 10,
            fontWeight: FontWeight.w600,
          ),
        ),
      ));
    }

    if (isClosed) {
      labels.add(Container(
        padding: EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(
          color: Colors.red,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          'Closed',
          style: TextStyle(
            color: Colors.white,
            fontSize: 10,
            fontWeight: FontWeight.w600,
          ),
        ),
      ));
    }

    if (labels.isEmpty) {
      return SizedBox.shrink();
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: labels
          .map((label) => Padding(
                padding: EdgeInsets.only(right: 4),
                child: label,
              ))
          .toList(),
    );
  }

  // ─── Visit Flow ────────────────────────────────────────────────────────────
  Future<void> _handleVisitFlow(Map ihb) async {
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

      _showLoadingDialog('Starting visit…');
      await _startVisit(
        ihb['cust_id']?.toString()?.trim() ?? '',
        visitWith,
      );
      Navigator.of(context).pop();

      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => VisitIHBFormNew()),
        (Route<dynamic> route) => false,
      );
    } catch (e) {
      Navigator.of(context, rootNavigator: true).pop();
    }
  }

  // ─── BUILD ─────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        color: _kPageBg,
        // color: Colors.green,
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
                    prefixIcon: Icon(Icons.search_rounded,
                        color: _kTextLight, size: 22),
                    suffixIcon: _searchController.text.isNotEmpty
                        ? IconButton(
                            icon: Icon(Icons.close_rounded,
                                color: _kTextLight, size: 18),
                            onPressed: () {
                              _searchController.clear();
                              filterIHBList();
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
            if (!isLoading && filteredIHBList.isNotEmpty)
              Padding(
                padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Row(
                  children: [
                    Text(
                      '${filteredIHBList.length} IHB${filteredIHBList.length != 1 ? 's' : ''}',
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
                            'Loading IHBs…',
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
                      child: filteredIHBList.isEmpty
                          ? SingleChildScrollView(
                              physics: AlwaysScrollableScrollPhysics(),
                              child: SizedBox(
                                height:
                                    MediaQuery.of(context).size.height * 0.55,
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
                                              color: Colors.black
                                                  .withOpacity(0.06),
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
                                        'No IHBs found',
                                        style: TextStyle(
                                          fontSize: 18,
                                          fontWeight: FontWeight.w700,
                                          color: _kTextDark,
                                        ),
                                      ),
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
                                itemCount: filteredIHBList.length,
                                itemBuilder: (context, index) {
                                  final ihb = filteredIHBList[index];
                                  final isVisited = ihb['isVisited'] == true;
                                  return _IHBCard(
                                    ihb: ihb,
                                    isVisited: isVisited,
                                    statusLabel: _buildStatusLabel(ihb),
                                    onCall: () =>
                                        _makePhoneCall(ihb['customer_contact']),
                                    onClose: () {
                                      _showCloseConfirmationDialog(ihb);
                                    },
                                    onVisit: () => _handleVisitFlow(ihb),
                                  );
                                },
                              ),
                            ),
                    ),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => SelfIHB()),
          );
        },
        backgroundColor: _kRed,
        child: Icon(Icons.add, color: Colors.white),
        tooltip: 'Add Self IHB',
        elevation: 4,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
      ),
    );
  }

  Future<void> _closeVisitAPI(Map ihb) async {
    _showLoadingDialog('Closing visit...');
    try {
      String? userId = await storage.read(key: "user_id");
      String? token = await storage.read(key: "token");

      if (userId == null || token == null) {
        Navigator.of(context).pop();
        _showSnack("User is not authenticated", isError: true);
        return;
      }

      final url = Uri.parse("$baseUrl/ihb-status-change");
      final response = await http.post(
        url,
        headers: {
          'X-App-Version': '2.1.1',
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'ihb_id': ihb['cust_id'].toString(),
          'converted_val': 0.toString(),
          'closed_val': 1.toString(),
          'created_by': userId,
        }),
      );

      Navigator.of(context).pop();

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        print("data of close visit : $data");
        if (data['success'] == true || data['status'] == true || data['success'] == "true") {
          _showSnack(data['message'] ?? 'Visit closed successfully', isError: false);
          _refreshData();
        } else {
          _showSnack(data['message'] ?? "Failed to close visit", isError: true);
        }
      } else {
        _showSnack("Failed to close visit", isError: true);
      }
    } catch (e) {
      Navigator.of(context).pop();
      _showSnack("Error occurred: $e", isError: true);
    }
  }

  void _showCloseConfirmationDialog(Map ihb) {
    showDialog(
      context: context,
      barrierColor: Colors.black54,
      barrierDismissible: true,
      builder: (BuildContext context) {
        return Dialog(
          backgroundColor: Colors.transparent,
          elevation: 0,
          insetPadding: const EdgeInsets.all(24),
          child: Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.grey.shade200),
              boxShadow: [
                BoxShadow(
                  color: Colors.grey.withOpacity(0.1),
                  blurRadius: 10,
                  spreadRadius: 2,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Container(
                      width: 3,
                      height: 16,
                      decoration: BoxDecoration(
                        color: const Color(0xffDD2026),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Close Visit',
                        style: TextStyle(
                          color: Colors.black87,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.3,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Do you want to close this visit?',
                      style: TextStyle(
                        color: Colors.grey.shade700,
                        fontSize: 13,
                        fontWeight: FontWeight.w400,
                        height: 1.5,
                      ),
                      textAlign: TextAlign.left,
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _buildModalActionButton(
                      text: 'Cancel',
                      color: const Color.fromARGB(255, 197, 76, 67),
                      onPressed: () {
                        Navigator.pop(context);
                      },
                    ),
                    _buildModalActionButton(
                      text: 'Close Visit',
                      color: const Color.fromARGB(255, 22, 126, 26),
                      onPressed: () {
                        Navigator.pop(context);
                        _closeVisitAPI(ihb);
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildModalActionButton({
    required String text,
    required Color color,
    required VoidCallback onPressed,
  }) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: ElevatedButton(
          onPressed: onPressed,
          style: ElevatedButton.styleFrom(
            backgroundColor: color,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            elevation: 0,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                text,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────── IHB CARD ───────────────────────────────────
class _IHBCard extends StatefulWidget {
  final Map ihb;
  final bool isVisited;
  final Widget statusLabel;
  final VoidCallback onCall;
  final VoidCallback onClose;
  final VoidCallback onVisit;

  const _IHBCard({
    required this.ihb,
    required this.isVisited,
    required this.statusLabel,
    required this.onCall,
    required this.onClose,
    required this.onVisit,
  });

  @override
  State<_IHBCard> createState() => _IHBCardState();
}

class _IHBCardState extends State<_IHBCard>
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
    final ihb = widget.ihb;
    final isVisited = widget.isVisited;
    final initials = _initials(ihb['customer_name'] ?? '');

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
                                            ihb['customer_name'] ?? '',
                                            style: TextStyle(
                                              fontWeight: FontWeight.w700,
                                              fontSize: 14,
                                              color: _kTextDark,
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                        if (widget.statusLabel is! SizedBox)
                                          Padding(
                                            padding: EdgeInsets.only(right: 4),
                                            child: widget.statusLabel,
                                          ),
                                        if (isVisited) ...[
                                          SizedBox(width: 4),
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
                                          '${ihb['customer_contact'] ?? '—'}',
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
                                      icon: Icons.call,
                                      label: 'Call',
                                      color: _kBlue,
                                      bgColor: _kBlue.withOpacity(0.08),
                                      onTap: widget.onCall,
                                    ),
                                  ),
                                  SizedBox(width: 10),
                                  Expanded(
                                    child: _ActionButton(
                                      icon: Icons.close_rounded,
                                      label: 'Close',
                                      color: _kRed,
                                      bgColor: _kRed.withOpacity(0.08),
                                      onTap: widget.onClose,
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
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: 8, horizontal: 2),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 14, color: color),
              SizedBox(width: 4),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: color,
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