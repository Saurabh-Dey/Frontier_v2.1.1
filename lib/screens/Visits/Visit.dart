import 'dart:convert';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import '../../config/url.dart';
import 'package:test/screens/NewCustomerVisitDetails.dart';
import 'package:test/screens/Visits/Customer/visitCustomerForm.dart';
import 'package:test/screens/Visits/IHB/IHBMain.dart';
import 'package:test/screens/Visits/IHB/visitIHBFormNew.dart';
import 'package:test/screens/Visits/Influencer/visitInfluencerFormNew.dart';
import 'package:test/screens/Visits/Prospective/ProspectiveMain.dart';
import 'Customer/CustomerMain.dart';
import 'Influencer/InfluencerMain.dart';
import 'package:test/screens/Help/ai_chat_modal.dart';

class _C {
  static const brand = Color(0xFFDD2026);
  static const brandDeep = Color(0xFFAA1519);
  static const bg = Color(0xFFF6F7FB);
  static const textPrimary = Color(0xFF1C1F2E);
  static const textSecondary = Color(0xFF8A8FA8);
  static const blue = Color(0xFF3B82F6);
  static const purple = Color(0xFF8B5CF6);
  static const green = Color(0xFF10B981);
  static const amber = Color(0xFFF59E0B);
}

class _CardItem {
  final String label;
  final String subtitle;
  final IconData icon;
  final Color fill;
  final Widget Function(BuildContext context) destination;

  const _CardItem({
    required this.label,
    required this.subtitle,
    required this.icon,
    required this.fill,
    required this.destination,
  });
}

final List<_CardItem> _cards = [
  _CardItem(
    label: 'Customers',
    subtitle: 'Manage customer visits',
    icon: Icons.people_alt_outlined,
    fill: const Color(0xFF3B82F6),
    destination: (context) => Scaffold(
      backgroundColor: Colors.grey.shade50,
      appBar: AppBar(
        title: const Text('Customers',
            style: TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.3)),
        centerTitle: true,
        backgroundColor: const Color(0xFFDD2026),
        foregroundColor: Colors.white,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        actions: [
          IconButton(
            icon: const Icon(Icons.support_agent_rounded, size: 24),
            tooltip: 'Customer Visit Help',
            onPressed: () => AIChatModal.show(context,
                initialPrompt: 'How to start Customer visit?'),
          ),
        ],
      ),
      body: CustomerMain(),
    ),
  ),
  _CardItem(
    label: 'Influencers',
    subtitle: 'Track influencer visits',
    icon: Icons.record_voice_over_outlined,
    fill: const Color(0xFF10B981),
    destination: (context) => Scaffold(
      backgroundColor: Colors.grey.shade50,
      appBar: AppBar(
        title: const Text('Influencers',
            style: TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.3)),
        centerTitle: true,
        backgroundColor: const Color(0xFFDD2026),
        foregroundColor: Colors.white,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        actions: [
          IconButton(
            icon: const Icon(Icons.support_agent_rounded, size: 24),
            tooltip: 'Influencer Visit Help',
            onPressed: () => AIChatModal.show(context,
                initialPrompt: 'How to start Influencer visit?'),
          ),
        ],
      ),
      body: InfluencerMain(),
    ),
  ),
  _CardItem(
    label: 'IHB',
    subtitle: 'In-home buyer visits',
    icon: Icons.home_outlined,
    fill: const Color(0xFFF59E0B),
    destination: (context) => Scaffold(
      backgroundColor: Colors.grey.shade50,
      appBar: AppBar(
        title: const Text('IHB',
            style: TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.3)),
        centerTitle: true,
        backgroundColor: const Color(0xFFDD2026),
        foregroundColor: Colors.white,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        actions: [
          IconButton(
            icon: const Icon(Icons.support_agent_rounded, size: 24),
            tooltip: 'IHB Visit Help',
            onPressed: () => AIChatModal.show(context,
                initialPrompt: 'How to start IHB visit?'),
          ),
        ],
      ),
      body: IHBMain(),
    ),
  ),
  _CardItem(
    label: 'Prospective',
    subtitle: 'Prospective customer visits',
    icon: Icons.person_add_alt_outlined,
    fill: const Color(0xFFDD2026),
    destination: (context) => Scaffold(
      backgroundColor: Colors.grey.shade50,
      appBar: AppBar(
        title: const Text('Prospective',
            style: TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.3)),
        centerTitle: true,
        backgroundColor: const Color(0xFFDD2026),
        foregroundColor: Colors.white,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        actions: [
          IconButton(
            icon: const Icon(Icons.support_agent_rounded, size: 24),
            tooltip: 'Prospective Visit Help',
            onPressed: () => AIChatModal.show(context,
                initialPrompt: 'How to start Prospective visit?'),
          ),
        ],
      ),
      body: ProspectiveMain(),
    ),
  ),
];

// ─────────────────────────────────────────────
//  VisitMain
// ─────────────────────────────────────────────
class VisitMain extends StatefulWidget {
  @override
  _VisitMainState createState() => _VisitMainState();
}

class _VisitMainState extends State<VisitMain> {
  final _storage = const FlutterSecureStorage();
  bool _isChecking = true;

  @override
  void initState() {
    super.initState();
    _checkVisitStatus();

    SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
    ));
  }

  Future<void> _checkVisitStatus() async {
    final token = await _storage.read(key: 'token');

    // No credentials — stop loading and show the grid
    if (token == null) {
      if (mounted) setState(() => _isChecking = false);
      return;
    }

    try {
      final url = Uri.parse("$baseUrl/fetch-visit-data");
      final response = await http.post(
        url,
        headers: {
          'X-App-Version': '2.1.1',
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      );

      if (!mounted) return;

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        print("/fetch-visit-data response in VISIT.dart file Visit check response: $data");

        if (data['success'] == true && data['data']['status'] == true) {
          final screenType = data['data']['customer_screen_type'];

          if (screenType == 1) {
            Navigator.pushReplacement(
                context, MaterialPageRoute(builder: (_) => VisitCustomerForm()));
            return;
          } else if (screenType == 2) {
            Navigator.pushReplacement(context,
                MaterialPageRoute(builder: (_) => VisitInfluencerFormNew()));
            return;
          } else if (screenType == 3) {
            Navigator.pushReplacement(
                context, MaterialPageRoute(builder: (_) => VisitIHBFormNew()));
            return;
          } else if (screenType == 4) {
            // ✅ Read cust_id and visit_id directly from API response instead of secure storage
            final custData = data['data']['data'];
            final custId = custData != null && custData['cust_id'] != null
                ? custData['cust_id'] as int
                : null;
            final visitId =
                data['data']['visit_id'] ?? data['data']['visitId'];
            if (custId != null) {
              Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(
                      builder: (_) => NewCustomerVisitDetails(
                            prospectId: custId,
                            visitId: visitId?.toString(),
                          )));
              return;
            }
          }
        }
      }
    } catch (e) {
      print("Error checking visit status: $e");
    }

    // API done but no navigation triggered — show the grid
    if (mounted) setState(() => _isChecking = false);
  }

  // ── Pure full-screen Cupertino loader (no AppBar, no category UI) ──
  Widget _buildLoader() {
    return Scaffold(
      backgroundColor: Colors.grey.shade50,
      body: const Center(
        child: CupertinoActivityIndicator(
          radius: 20,
          color: Color(0xFFDD2026),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isChecking) return _buildLoader();

    return Scaffold(
      backgroundColor: Colors.grey.shade50,
      appBar: AppBar(
        title: const Text('Visit Category',
            style: TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.3)),
        centerTitle: true,
        backgroundColor: const Color(0xFFDD2026),
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        actions: [
          IconButton(
            icon: const Icon(Icons.support_agent_rounded, size: 24),
            tooltip: 'Visit Help',
            onPressed: () => AIChatModal.show(context,
                initialPrompt: 'How to start a visit?'),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
              child: Text(
                'Tap to select visit type.',
                style: TextStyle(
                  color: Colors.grey.shade600,
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  letterSpacing: 0.2,
                ),
              ),
            ),
            Expanded(
              child: GridView.count(
                crossAxisCount: 2,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 1.0,
                physics: const BouncingScrollPhysics(),
                children: _cards
                    .map((card) => _CategoryCard(
                          item: card,
                          onTap: () {
                            HapticFeedback.selectionClick();
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                  builder: (_) => card.destination(context)),
                            );
                          },
                        ))
                    .toList(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  Category card
// ─────────────────────────────────────────────
class _CategoryCard extends StatelessWidget {
  final _CardItem item;
  final VoidCallback onTap;

  const _CategoryCard({required this.item, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Colors.white,
      elevation: 2,
      shadowColor: Colors.black12,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 16, 14, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: item.fill.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(item.icon, color: item.fill, size: 24),
              ),
              const Spacer(),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.label,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Container(
                    height: 3,
                    width: 32,
                    decoration: BoxDecoration(
                      color: const Color(0xFFDD2026),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                item.subtitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  color: Colors.grey.shade600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}