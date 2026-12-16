import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';
import 'package:youtube_player_flutter/youtube_player_flutter.dart';
import 'package:test/config/url.dart';
import 'package:test/helper/appbar_helper.dart';
import 'package:test/screens/Help/HelpVideoPlayerScreen.dart';
import 'package:test/screens/Help/ai_chat_modal.dart';

class HelpVideoLink {
  final String title;
  final String url;
  final int urlOrder;
  final String language;

  const HelpVideoLink({
    required this.title,
    required this.url,
    required this.urlOrder,
    required this.language,
  });

  factory HelpVideoLink.fromJson(Map<String, dynamic> json) {
    return HelpVideoLink(
      title: json['title']?.toString() ?? '',
      url: json['url']?.toString() ?? '',
      urlOrder: (json['url_order'] is int)
          ? json['url_order'] as int
          : int.tryParse(json['url_order']?.toString() ?? '0') ?? 0,
      language: json['language']?.toString() ?? 'English',
    );
  }

  String get youtubeId {
    final clean = url.trim();
    final converted = YoutubePlayer.convertUrlToId(clean);
    if (converted != null && converted.isNotEmpty) return converted;
    final regExp = RegExp(
      r'(?:youtu\.be\/|youtube\.com\/(?:embed\/|v\/|watch\?v=|watch\?.+&v=))([\w-]{11})',
      caseSensitive: false,
    );
    final match = regExp.firstMatch(clean);
    if (match != null && match.groupCount >= 1) {
      return match.group(1)!;
    }
    return '';
  }

  String get thumbnailUrl {
    final id = youtubeId;
    if (id.isNotEmpty) {
      return 'https://img.youtube.com/vi/$id/hqdefault.jpg';
    }
    return '';
  }

  String get description {
    final lower = title.toLowerCase();
    if (lower.contains('duty')) {
      return 'Learn how to start and end daily duty, vehicle selection, odometer verification & GPS attendance.';
    } else if (lower.contains('visit') && lower.contains('start')) {
      return 'Learn how to check in at dealer/customer location, verify GPS, and start logging interactions.';
    } else if (lower.contains('visit') && lower.contains('end')) {
      return 'Step-by-step instructions to record remarks, upload site photos, capture orders and finish visits.';
    }
    return 'Official step-by-step tutorial guide for $title ($language).';
  }

  IconData get icon {
    final lower = title.toLowerCase();
    if (lower.contains('duty')) {
      return Icons.access_time_filled_rounded;
    } else if (lower.contains('visit') && lower.contains('start')) {
      return Icons.person_pin_circle_rounded;
    } else if (lower.contains('visit') && lower.contains('end')) {
      return Icons.check_circle_outline_rounded;
    }
    return Icons.smart_display_rounded;
  }

  Color get themeColor {
    final lower = title.toLowerCase();
    if (lower.contains('duty')) {
      return const Color(0xFF3F51B5); // Indigo
    } else if (lower.contains('visit') && lower.contains('start')) {
      return const Color(0xFF0288D1); // Light Blue
    } else if (lower.contains('visit') && lower.contains('end')) {
      return const Color(0xFF00897B); // Teal
    }
    return const Color(0xFFDD2026); // Brand Red
  }
}

class HelpScreen extends StatefulWidget {
  const HelpScreen({super.key});

  @override
  State<HelpScreen> createState() => _HelpScreenState();
}

class _HelpScreenState extends State<HelpScreen> {
  static const Color _primaryRed = Color(0xffDD2026);
  static const Color _pageBg = Color(0xFFF6F7FB);
  static const Color _textPrimary = Color(0xFF1A1D26);
  static const Color _textSecondary = Color(0xFF6B7280);

  final FlutterSecureStorage _storage = const FlutterSecureStorage();

  // Initial fallback links matching server schema
  static final List<HelpVideoLink> _fallbackLinks = [
    const HelpVideoLink(
      title: 'Duty Start and end',
      url: 'https://youtu.be/HJQK_ssAdHc',
      urlOrder: 1,
      language: 'English',
    ),
    const HelpVideoLink(
      title: 'Visit start',
      url: 'https://youtu.be/I_shewLQ_xs',
      urlOrder: 2,
      language: 'English',
    ),
    const HelpVideoLink(
      title: 'Visit End',
      url: 'https://youtu.be/j-RRxA73s9c?si=horfoQJE63lswWYA',
      urlOrder: 3,
      language: 'English',
    ),
  ];

  List<HelpVideoLink> _links = _fallbackLinks;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _fetchLinks();
  }

  Future<void> _fetchLinks() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final token = await _storage.read(key: "token");
      final uri = Uri.parse("$baseUrl/fetch-links");
      debugPrint('[HelpScreen] Fetching links from: $uri');

      final response = await http.get(
        uri,
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
          if (token != null && token.isNotEmpty)
            'Authorization': 'Bearer $token',
        },
      ).timeout(const Duration(seconds: 8));

      debugPrint('[HelpScreen] Response statusCode: ${response.statusCode}');

      if (response.statusCode == 200) {
        final Map<String, dynamic> body = jsonDecode(response.body);
        debugPrint('[HelpScreen] Response body: $body');
        if (body['success'] == true && body['data'] is List) {
          final List rawList = body['data'];
          final parsed = rawList
              .map((e) => HelpVideoLink.fromJson(e as Map<String, dynamic>))
              .toList();
          parsed.sort((a, b) => a.urlOrder.compareTo(b.urlOrder));

          if (mounted) {
            setState(() {
              _links = parsed;
              _isLoading = false;
            });
          }
          return;
        }
      }

      if (mounted) {
        debugPrint('[HelpScreen] Request unsuccessful: ${response.statusCode} - ${response.body}');
        setState(() {
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint('[HelpScreen] Error fetching links: $e');
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  void _playVideo(BuildContext context, HelpVideoLink link) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => HelpVideoPlayerScreen(
          title: link.title,
          description: link.description,
          videoUrl: link.url,
        ),
      ),
    );
  }

  Future<void> _openExternalLink(BuildContext context, String url) async {
    try {
      final uri = Uri.parse(url);
      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (!launched && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open YouTube link')),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error opening YouTube: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _pageBg,
      appBar: myAppBar('Help Desk'),
      body: RefreshIndicator(
        color: _primaryRed,
        onRefresh: _fetchLinks,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 18.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ─── Header Banner: Help Desk ──────────────────────────────────
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      _primaryRed,
                      _primaryRed.withValues(alpha: 0.85),
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: _primaryRed.withValues(alpha: 0.25),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.2),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.support_agent_rounded,
                        color: Colors.white,
                        size: 32,
                      ),
                    ),
                    const SizedBox(width: 16),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Help Desk',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.3,
                            ),
                          ),
                          SizedBox(height: 4),
                          Text(
                            'Tap any tutorial below to watch step-by-step video guide',
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              // ─── AI Help Assistant Banner ──────────────────────────────────
              Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.red.shade200, width: 1.2),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.04),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => AIChatModal.show(context),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              color: _primaryRed.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: const Icon(
                              Icons.auto_awesome_rounded,
                              color: _primaryRed,
                              size: 26,
                            ),
                          ),
                          const SizedBox(width: 14),
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        'Frontier AI Chat Assistant',
                                        style: TextStyle(
                                          fontSize: 14.5,
                                          fontWeight: FontWeight.bold,
                                          color: _textPrimary,
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    SizedBox(width: 6),
                                    Icon(Icons.stars_rounded,
                                        size: 16, color: _primaryRed),
                                  ],
                                ),
                                SizedBox(height: 3),
                                Text(
                                  'Ask anything: how to order, end duty, start duty & create meetings',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: _textSecondary,
                                    height: 1.3,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Icon(
                            Icons.arrow_forward_ios_rounded,
                            size: 14,
                            color: _primaryRed,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 22),

              // ─── Video Tutorials Section ───────────────────────────────────
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Flexible(
                    child: Text(
                      'Video Tutorials',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: _textPrimary,
                        letterSpacing: 0.2,
                      ),
                    ),
                  ),
                  if (_isLoading)
                    const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: _primaryRed,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 4),
              const Text(
                'Watch live video walkthroughs for duty, customer visits, and app workflows.',
                style: TextStyle(
                  fontSize: 12,
                  color: _textSecondary,
                ),
              ),
              const SizedBox(height: 12),

              // ─── Dynamic Tutorial Cards List ───────────────────────────────
              ListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: _links.length,
                itemBuilder: (context, index) {
                  final link = _links[index];
                  return _buildVideoCard(context, link);
                },
              ),

              const SizedBox(height: 20),

              // ─── Frequently Asked Questions ────────────────────────────────
              const Text(
                'Frequently Asked Questions',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: _textPrimary,
                  letterSpacing: 0.2,
                ),
              ),
              const SizedBox(height: 12),

              _buildFaqCard(
                icon: Icons.access_time_filled_rounded,
                iconColor: Colors.blue,
                title: 'How do I start and end duty?',
                description:
                    'Ensure location permissions are enabled. Click "Start Duty" on the dashboard, enter your vehicle details, and capture the odometer reading. When your shift concludes, navigate to End Duty to submit your closing metrics.',
              ),
              _buildFaqCard(
                icon: Icons.location_on_rounded,
                iconColor: Colors.green,
                title: 'How does offline location sync work?',
                description:
                    'When working in offline areas, your GPS coordinates are securely cached on your device. Once network is restored, tap "Sync Locations" from the drawer menu to upload pending records.',
              ),

              const SizedBox(height: 20),

              // ─── Help Desk Contact Support ─────────────────────────────────
              const Text(
                'Help Desk Contact Support',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: _textPrimary,
                  letterSpacing: 0.2,
                ),
              ),
              const SizedBox(height: 12),

              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.grey.shade200),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.03),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    _buildContactRow(
                      icon: Icons.email_outlined,
                      label: 'Help Desk Email',
                      value: 'it.ho@shakambharigroup.in',
                    ),
                    const Divider(height: 20),
                    _buildContactRow(
                      icon: Icons.phone_outlined,
                      label: 'Frontier Support',
                      value: '9147763620, 9147763618',
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 30),
            ],
          ),
        ),
      ),
    );
  }

  // ─── Dynamic Video Tutorial Card ───────────────────────────────────────────
  Widget _buildVideoCard(BuildContext context, HelpVideoLink link) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          splashColor: link.themeColor.withValues(alpha: 0.08),
          onTap: () => _playVideo(context, link),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ─── YouTube Thumbnail with Play Button Overlay ─────────────
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: SizedBox(
                    width: 86,
                    height: 64,
                    child: Stack(
                      alignment: Alignment.center,
                      fit: StackFit.expand,
                      children: [
                        if (link.thumbnailUrl.isNotEmpty)
                          Image.network(
                            link.thumbnailUrl,
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stackTrace) =>
                                Container(
                              color: link.themeColor.withValues(alpha: 0.12),
                              child: Center(
                                child: Icon(
                                  link.icon,
                                  color: link.themeColor,
                                  size: 28,
                                ),
                              ),
                            ),
                          )
                        else
                          Container(
                            color: link.themeColor.withValues(alpha: 0.12),
                            child: Center(
                              child: Icon(
                                link.icon,
                                color: link.themeColor,
                                size: 28,
                              ),
                            ),
                          ),

                        // Dark gradient backdrop for play button contrast
                        Container(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                Colors.transparent,
                                Colors.black.withValues(alpha: 0.4),
                              ],
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                            ),
                          ),
                        ),

                        // Play circle
                        Center(
                          child: Container(
                            width: 28,
                            height: 28,
                            decoration: BoxDecoration(
                              color: const Color(0xFFFF0000), // YouTube Red
                              shape: BoxShape.circle,
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.35),
                                  blurRadius: 4,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: const Icon(
                              Icons.play_arrow_rounded,
                              color: Colors.white,
                              size: 18,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(width: 10),

                // ─── Video Details ──────────────────────────────────────────
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Badge row: Language & YouTube
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: Colors.grey.shade100,
                              borderRadius: BorderRadius.circular(4),
                              border: Border.all(color: Colors.grey.shade300),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.language_rounded,
                                    size: 11, color: Colors.grey.shade700),
                                const SizedBox(width: 3),
                                Text(
                                  link.language,
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.grey.shade800,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 5, vertical: 2),
                            decoration: BoxDecoration(
                              color: Colors.red.shade50,
                              borderRadius: BorderRadius.circular(4),
                              border: Border.all(color: Colors.red.shade100),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.smart_display_rounded,
                                    size: 10, color: Colors.red.shade700),
                                const SizedBox(width: 2),
                                Text(
                                  'YouTube',
                                  style: TextStyle(
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.red.shade700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),

                      // Title
                      Text(
                        link.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: _textPrimary,
                        ),
                      ),
                      const SizedBox(height: 3),

                      // Description
                      Text(
                        link.description,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: _textSecondary,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),

                // ─── External YouTube Open Button ────────────────────────────
                Padding(
                  padding: const EdgeInsets.only(top: 4, left: 4),
                  child: InkWell(
                    onTap: () => _openExternalLink(context, link.url),
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      padding: const EdgeInsets.all(7),
                      decoration: BoxDecoration(
                        color: Colors.red.shade50,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.red.shade100),
                      ),
                      child: const Icon(
                        Icons.open_in_new_rounded,
                        size: 16,
                        color: _primaryRed,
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

  Widget _buildFaqCard({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String description,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Theme(
        data: ThemeData(dividerColor: Colors.transparent),
        child: ExpansionTile(
          leading: Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: iconColor.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: iconColor, size: 20),
          ),
          title: Text(
            title,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: _textPrimary,
            ),
          ),
          childrenPadding:
              const EdgeInsets.only(left: 16, right: 16, bottom: 14),
          children: [
            Text(
              description,
              style: const TextStyle(
                fontSize: 13,
                color: _textSecondary,
                height: 1.45,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildContactRow({
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Row(
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: _primaryRed.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(8),
          ),
          child: const Icon(
            Icons.headset_mic_rounded,
            color: _primaryRed,
            size: 18,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontSize: 11,
                  color: _textSecondary,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 13,
                  color: _textPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
