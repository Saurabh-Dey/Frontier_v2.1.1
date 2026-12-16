import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:shimmer/shimmer.dart';
import 'package:test/screens/GiftDistribution/gift_allocation_screen.dart';
import 'package:test/screens/GiftDistribution/gift_details_screen.dart';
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

class GiftDistributionScreen extends StatefulWidget {
  const GiftDistributionScreen({super.key});

  @override
  _GiftDistributionScreenState createState() => _GiftDistributionScreenState();
}

class _GiftDistributionScreenState extends State<GiftDistributionScreen>
    with SingleTickerProviderStateMixin {
  final storage = const FlutterSecureStorage();
  bool isLoading = true;
  String errorMessage = '';
  List<dynamic> giftData = [];
  List<dynamic> filteredGiftData = [];
  TextEditingController searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  
  late AnimationController _fadeController;
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _fadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );
    fetchGiftData();
    searchController.addListener(_filterGifts);
  }

  @override
  void dispose() {
    _fadeController.dispose();
    searchController.dispose();
    _searchFocusNode.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> fetchGiftData() async {
    try {
      final userId = await storage.read(key: 'user_id');
      final token = await storage.read(key: 'token');

      if (userId == null || token == null) {
        setState(() {
          errorMessage = 'Authentication required. Please login again.';
          isLoading = false;
        });
        return;
      }

      const apiUrl = '$baseUrl/fetch-gift-details';
      final response = await http.post(
        Uri.parse(apiUrl),
        headers: {
          'X-App-Version': '2.1.1',
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({'user_id': userId}),
      );

      final responseData = jsonDecode(response.body);
      print("gift details response $responseData");

      if (responseData['success'] == true) {
        setState(() {
          giftData = responseData['data'];
          filteredGiftData = List.from(giftData);
          isLoading = false;
        });
        _fadeController.forward(from: 0);
      } else {
        setState(() {
          errorMessage = responseData['message'] ?? 'Failed to load gift data';
          isLoading = false;
        });
      }
    } catch (e) {
      setState(() {
        errorMessage = 'Network error. Please try again later.';
        isLoading = false;
      });
    }
  }

  void _filterGifts() {
    final query = searchController.text.toLowerCase();
    setState(() {
      filteredGiftData = query.isEmpty
          ? List.from(giftData)
          : giftData.where((gift) {
              final name = gift['achiver_name']?.toString().toLowerCase() ?? '';
              final contact =
                  gift['achiver_contact']?.toString().toLowerCase() ?? '';
              return name.contains(query) || contact.contains(query);
            }).toList();
    });
  }
  
  Future<void> _refreshData() async {
    searchController.clear();
    setState(() => isLoading = true);
    await fetchGiftData();
  }

  void _allocateGift(int giftId) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => GiftAllocationScreen(giftId: giftId),
      ),
    ).then((value) {
      if (value == true) {
        fetchGiftData();
      }
    });
  }

  // ─── SEARCH BAR ────────────────────────────────────────────────────────────
  Widget _buildSearchBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.06),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: TextField(
          controller: searchController,
          focusNode: _searchFocusNode,
          style: const TextStyle(
            fontSize: 14,
            color: _kTextDark,
            fontWeight: FontWeight.w500,
          ),
          decoration: InputDecoration(
            hintText: 'Search achiever...',
            hintStyle: const TextStyle(
              color: _kTextLight,
              fontSize: 14,
              fontWeight: FontWeight.w400,
            ),
            prefixIcon: const Icon(Icons.search_rounded, color: _kTextLight, size: 22),
            suffixIcon: searchController.text.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.close_rounded, color: _kTextLight, size: 18),
                    onPressed: () {
                      searchController.clear();
                      _filterGifts();
                      _searchFocusNode.unfocus();
                    },
                  )
                : null,
            border: InputBorder.none,
            contentPadding: const EdgeInsets.symmetric(vertical: 14, horizontal: 4),
          ),
        ),
      ),
    );
  }

  // ─── SHIMMER ───────────────────────────────────────────────────────────────
  Widget _buildShimmerLoading() {
    return Column(
      children: [
        _buildSearchBar(),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            itemCount: 6,
            itemBuilder: (context, index) => _buildShimmerCard(),
          ),
        ),
      ],
    );
  }

  Widget _buildShimmerCard() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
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
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Shimmer.fromColors(
              baseColor: Colors.grey.shade300,
              highlightColor: Colors.grey.shade100,
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: double.infinity,
                          height: 14,
                          color: Colors.white,
                        ),
                        const SizedBox(height: 8),
                        Container(
                          width: 150,
                          height: 12,
                          color: Colors.white,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Container(
                    width: 22,
                    height: 22,
                    color: Colors.white,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ─── ERROR & EMPTY STATE ───────────────────────────────────────────────────
  Widget _buildErrorView() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.error_outline_rounded,
            size: 48,
            color: Colors.red.shade400,
          ),
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: Text(
              errorMessage,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 16,
                color: Colors.grey.shade700,
              ),
            ),
          ),
          const SizedBox(height: 24),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: _kRed,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            ),
            onPressed: _refreshData,
            child: const Text(
              'Retry',
              style: TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.55,
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.06),
                      blurRadius: 16,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.card_giftcard_rounded,
                  size: 48,
                  color: _kTextLight,
                ),
              ),
              const SizedBox(height: 20),
              const Text(
                'No achievers found',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: _kTextDark,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Try adjusting your search',
                style: TextStyle(
                  fontSize: 14,
                  color: _kTextMid,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ─── BUILD ─────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _kPageBg,
      appBar: AppBar(
        title: const Text(
          'Gift Distribution',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w600,
            fontSize: 16,
            letterSpacing: 0.3,
          ),
        ),
        centerTitle: true,
        backgroundColor: _kRed,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: isLoading
          ? _buildShimmerLoading()
          : errorMessage.isNotEmpty
              ? _buildErrorView()
              : Column(
                  children: [
                    _buildSearchBar(),
                    // ── Count Badge ──
                    if (filteredGiftData.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                        child: Row(
                          children: [
                            Text(
                              '${filteredGiftData.length} achiever${filteredGiftData.length != 1 ? 's' : ''}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: _kTextLight,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    Expanded(
                      child: RefreshIndicator(
                        onRefresh: _refreshData,
                        color: _kRed,
                        backgroundColor: Colors.white,
                        strokeWidth: 2.5,
                        child: filteredGiftData.isEmpty
                            ? _buildEmptyState()
                            : FadeTransition(
                                opacity: _fadeController,
                                child: ListView.builder(
                                  controller: _scrollController,
                                  physics: const AlwaysScrollableScrollPhysics(),
                                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                                  itemCount: filteredGiftData.length,
                                  itemBuilder: (context, index) {
                                    final item = filteredGiftData[index];
                                    return _GiftCard(
                                      gift: item,
                                      onAllocate: () => _allocateGift(item['g_id']),
                                      onShowMore: () {
                                        Navigator.push(
                                          context,
                                          MaterialPageRoute(
                                            builder: (context) => GiftDetailsScreen(
                                              giftId: item['g_id'],
                                            ),
                                          ),
                                        );
                                      },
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

// ─────────────────────────── GIFT CARD ───────────────────────────────────
class _GiftCard extends StatefulWidget {
  final Map<String, dynamic> gift;
  final VoidCallback onAllocate;
  final VoidCallback onShowMore;

  const _GiftCard({
    required this.gift,
    required this.onAllocate,
    required this.onShowMore,
  });

  @override
  State<_GiftCard> createState() => _GiftCardState();
}

class _GiftCardState extends State<_GiftCard>
    with SingleTickerProviderStateMixin {
  bool _expanded = false;
  late AnimationController _ac;
  late Animation<double> _expandAnim;

  @override
  void initState() {
    super.initState();
    _ac = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 250));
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

  Widget _buildDetailRow(String label, String value, {Color? valueColor}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 12,
                color: _kTextMid,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 12,
                color: valueColor ?? _kTextDark,
                fontWeight: valueColor != null ? FontWeight.w600 : FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final gift = widget.gift;
    final isAllocated = gift['is_allorted'] == '1';
    final initials = _initials(gift['achiver_name']?.toString() ?? '');

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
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
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Stack(
              children: [
                // ── Card Body ──
                Padding(
                  padding: const EdgeInsets.only(left: _kBorderLeft),
                  child: Column(
                    children: [
                      // ── Header Row (tap to expand) ──
                      InkWell(
                        onTap: _toggle,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 14),
                          child: Row(
                            children: [
                              // Avatar
                              Container(
                                width: 44,
                                height: 44,
                                decoration: BoxDecoration(
                                  color: isAllocated
                                      ? _kGreen.withOpacity(0.08)
                                      : _kRed.withOpacity(0.08),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Center(
                                  child: Text(
                                    initials,
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      color: isAllocated ? _kGreen : _kRed,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              // Info
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            gift['achiver_name']?.toString() ?? 'Unknown Achiever',
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w700,
                                              fontSize: 14,
                                              color: _kTextDark,
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                        if (isAllocated) ...[
                                          const SizedBox(width: 6),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 8, vertical: 3),
                                            decoration: BoxDecoration(
                                              color: _kGreen.withOpacity(0.10),
                                              borderRadius: BorderRadius.circular(20),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                const Icon(Icons.check_circle_rounded,
                                                    size: 11, color: _kGreen),
                                                const SizedBox(width: 4),
                                                const Text(
                                                  'Allotted',
                                                  style: TextStyle(
                                                    fontSize: 10,
                                                    fontWeight: FontWeight.w600,
                                                    color: _kGreen,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ] else ...[
                                          const SizedBox(width: 6),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 8, vertical: 3),
                                            decoration: BoxDecoration(
                                              color: Colors.orange.withOpacity(0.10),
                                              borderRadius: BorderRadius.circular(20),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                const Icon(Icons.pending_actions_rounded,
                                                    size: 11, color: Colors.orange),
                                                const SizedBox(width: 4),
                                                const Text(
                                                  'Pending',
                                                  style: TextStyle(
                                                    fontSize: 10,
                                                    fontWeight: FontWeight.w600,
                                                    color: Colors.orange,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Row(
                                      children: [
                                        const Icon(Icons.phone_outlined,
                                            size: 12, color: _kTextLight),
                                        const SizedBox(width: 4),
                                        Text(
                                          '${gift['achiver_contact']?.toString() ?? '—'}',
                                          style: const TextStyle(
                                            fontSize: 12,
                                            color: _kTextMid,
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 7, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: _kPageBg,
                                            borderRadius: BorderRadius.circular(4),
                                          ),
                                          child: Text(
                                            '${gift['achiver_type'] == '0' ? 'Regular' : 'Special'}',
                                            style: const TextStyle(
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
                                duration: const Duration(milliseconds: 250),
                                child: const Icon(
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
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 12),
                              child: Column(
                                children: [
                                  _buildDetailRow('Dealer Name', gift['dealer_name']?.toString() ?? '—'),
                                  _buildDetailRow('Dealer Contact', gift['dealer_contact']?.toString() ?? '—'),
                                  _buildDetailRow('Gift Item', gift['gift_item']?.toString() ?? '—'),
                                  _buildDetailRow('Financial Year', gift['fin_year']?.toString() ?? '—'),
                                  const SizedBox(height: 12),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: _ActionButton(
                                          icon: isAllocated
                                              ? Icons.visibility_rounded
                                              : Icons.card_giftcard_rounded,
                                          label: isAllocated ? 'Show More' : 'Allot Gift',
                                          color: isAllocated ? _kBlue : _kRed,
                                          bgColor: isAllocated
                                              ? _kBlue.withOpacity(0.08)
                                              : _kRed.withOpacity(0.08),
                                          onTap: isAllocated ? widget.onShowMore : widget.onAllocate,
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
                    ],
                  ),
                ),

                // ── Red/Green Left Border ──
                Positioned(
                  top: 0,
                  bottom: 0,
                  left: 0,
                  child: Container(
                    width: _kBorderLeft,
                    decoration: BoxDecoration(
                      color: isAllocated ? _kGreen : _kRed,
                      borderRadius: const BorderRadius.only(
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
          padding: const EdgeInsets.symmetric(vertical: 11),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 16, color: color),
              const SizedBox(width: 6),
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
