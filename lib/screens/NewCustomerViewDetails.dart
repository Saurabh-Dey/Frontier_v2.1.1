import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:test/config/url.dart';

// ─────────────────────────────────────────────────────────────────────────────
// --- Theme Constants ---
// ─────────────────────────────────────────────────────────────────────────────
const _kRed = Color(0xffDD2026);
const _kPageBg = Color(0xFFF4F6FA);
const _kTextDark = Color(0xFF1A1D23);
const _kTextMid = Color(0xFF5A6072);
const _kTextLight = Color(0xFF9BA3B5);
const _kBorderLeft = 5.0;

class NewCustomerViewDetails extends StatelessWidget {
  final int prospectId;

  const NewCustomerViewDetails({
    super.key,
    required this.prospectId,
    required String customerId, // Kept for compatibility if used in routing
  });

  final FlutterSecureStorage _secureStorage = const FlutterSecureStorage();

  Future<String?> _fetchToken() async {
    return await _secureStorage.read(key: 'token');
  }

  Future<Map<String, dynamic>> fetchNewCustomerDetails() async {
    final token = await _fetchToken();

    if (token == null) {
      throw Exception('Token not found. Please log in again.');
    }

    final response = await http.post(
      Uri.parse('$baseUrl/new-cust-details'),
      body: jsonEncode({'prospect_id': prospectId}),
      headers: {
        'X-App-Version': '2.1.1',
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
    );

    if (response.statusCode == 200) {
      final responseData = json.decode(response.body);
      if (responseData['success'] == true) {
        return responseData['data'];
      } else {
        throw Exception(
            responseData['message'] ?? 'Failed to fetch customer details.');
      }
    } else {
      throw Exception(
          'Failed to fetch customer details. HTTP status: ${response.statusCode}');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _kPageBg,
      appBar: AppBar(
        title: const Text('View Details'),
        centerTitle: true,
        backgroundColor: _kRed,
        elevation: 0,
        foregroundColor: Colors.white,
        titleTextStyle: const TextStyle(
          color: Colors.white,
          fontSize: 16,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.3,
        ),
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: FutureBuilder<Map<String, dynamic>>(
        future: fetchNewCustomerDetails(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(color: _kRed),
            );
          } else if (snapshot.hasError) {
            return Center(
              child: _EmptyState(
                icon: Icons.error_outline_rounded,
                message: 'Error: ${snapshot.error}',
              ),
            );
          } else if (snapshot.hasData) {
            final customerDetails = snapshot.data!['data'];
            final discussionDetails = snapshot.data!['details'];
            final currentBrands = {
              'TMT': customerDetails['tmt'] ?? 'N/A',
              'Cement': customerDetails['cement'] ?? 'N/A'
            };

            final custId = customerDetails['cust_id'] is String
                ? int.tryParse(customerDetails['cust_id']) ?? 0
                : customerDetails['cust_id'] as int? ?? 0;

            final displayFields = {
              'customer_firm': ['Firm Name', Icons.business],
              'customer_name': ['Proprietor Name', Icons.person],
              'contact': ['Contact', Icons.phone],
              'customer_block': ['Block', Icons.location_on],
              'customer_gp': ['GP/MC', Icons.location_on],
              'cust_type': ['Type', Icons.category],
              'status': ['Status', Icons.info],
            };

            return SingleChildScrollView(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // --- Customer Details Card ---
                  _ModernCard(
                    title: 'Customer Details',
                    icon: Icons.business_center_rounded,
                    children: [
                      ...displayFields.entries.map((entry) {
                        final key = entry.key;
                        final label = entry.value[0] as String;
                        final icon = entry.value[1] as IconData;
                        final value = customerDetails[key]?.toString() ?? 'N/A';

                        return _InfoRow(label: label, value: value, icon: icon);
                      }),
                    ],
                  ),

                  const SizedBox(height: 20),

                  // --- Current Brands Card ---
                  if (custId < 3) ...[
                    _ModernCard(
                      title: 'Current Brands',
                      icon: Icons.branding_watermark_rounded,
                      children: [
                        ...currentBrands.entries.map((entry) {
                          return _InfoRow(
                            label: entry.key,
                            value: entry.value,
                            icon: Icons.label_important_outline_rounded,
                          );
                        }),
                      ],
                    ),
                    const SizedBox(height: 24),
                  ],

                  // --- Discussion Header ---
                  Row(
                    children: [
                      Container(
                        width: 4,
                        height: 20,
                        decoration: BoxDecoration(
                          color: _kRed,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      const SizedBox(width: 10),
                      const Text(
                        'Discussion History',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: _kTextDark,
                        ),
                      ),
                      const Spacer(),
                      if (discussionDetails.isNotEmpty)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: _kRed.withOpacity(0.08),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            '${discussionDetails.length} Entries',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: _kRed,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // --- Discussion List ---
                  if (discussionDetails.isNotEmpty)
                    ListView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: discussionDetails.length,
                      itemBuilder: (context, index) {
                        final discussion = discussionDetails[index];
                        return _DiscussionCard(discussion: discussion);
                      },
                    )
                  else
                    const _EmptyState(
                      icon: Icons.mode_comment_outlined,
                      message: 'No discussion details available',
                    ),
                ],
              ),
            );
          } else {
            return const Center(
              child: _EmptyState(
                icon: Icons.cloud_off_rounded,
                message: 'No data available.',
              ),
            );
          }
        },
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// --- Helper Custom Widgets ---
// ─────────────────────────────────────────────────────────────────────────────

class _ModernCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final List<Widget> children;

  const _ModernCard({
    required this.title,
    required this.icon,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Stack(
          children: [
            Padding(
              padding: const EdgeInsets.only(left: _kBorderLeft),
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: _kRed.withOpacity(0.08),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(icon, color: _kRed, size: 20),
                        ),
                        const SizedBox(width: 12),
                        Text(
                          title,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: _kTextDark,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    ...children,
                  ],
                ),
              ),
            ),
            Positioned(
              top: 0,
              bottom: 0,
              left: 0,
              child: Container(
                width: _kBorderLeft,
                decoration: const BoxDecoration(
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
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;

  const _InfoRow({required this.label, required this.value, required this.icon});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: _kTextLight),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 12,
                    color: _kTextMid,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 14,
                    color: _kTextDark,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DiscussionCard extends StatelessWidget {
  final Map discussion;

  const _DiscussionCard({required this.discussion});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade100),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.history_edu_rounded, size: 16, color: _kRed),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Discussion',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                    color: _kRed.withOpacity(0.8),
                  ),
                ),
              ),
              Text(
                discussion['dis_date'] ?? 'N/A',
                style: const TextStyle(fontSize: 11, color: _kTextLight),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            discussion['discussion'] ?? 'N/A',
            style: const TextStyle(
              fontSize: 14,
              color: _kTextDark,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: _kPageBg,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                const Icon(Icons.event_repeat_rounded, size: 14, color: _kTextMid),
                const SizedBox(width: 8),
                const Text(
                  'Next Visit: ',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: _kTextMid,
                  ),
                ),
                Text(
                  discussion['next_visit'] ?? 'N/A',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: _kTextDark,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final IconData icon;
  final String message;

  const _EmptyState({required this.icon, required this.message});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 40),
      child: Column(
        children: [
          Icon(icon, size: 48, color: _kTextLight.withOpacity(0.5)),
          const SizedBox(height: 16),
          Text(
            message,
            style: const TextStyle(
              fontSize: 14,
              color: _kTextLight,
              fontStyle: FontStyle.italic,
            ),
          ),
        ],
      ),
    );
  }
}
