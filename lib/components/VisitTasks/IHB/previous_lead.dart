import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:provider/provider.dart';
import 'package:test/providers/visit_provider.dart';
import 'package:test/config/url.dart';

class PreviousLead extends StatefulWidget {
  const PreviousLead({super.key});

  @override
  _PreviousLeadState createState() => _PreviousLeadState();
}

class _PreviousLeadState extends State<PreviousLead> {
  final _storage = FlutterSecureStorage();
  late Future<List<dynamic>> _leadsFuture;

  @override
  void initState() {
    super.initState();
    _leadsFuture = fetchPreviousLeads();
  }

  Future<List<dynamic>> fetchPreviousLeads() async {
    try {
      final visitProvider = Provider.of<VisitProvider>(context, listen: false);
      final custId = visitProvider.custId;
      String? token = await _storage.read(key: 'token');
      print("CUST_ID from provider ### $custId");

      if (token == null || custId == null) {
        throw Exception("Token or Customer data not found");
      }

      Map<String, String> body = {'influenser_id': custId.toString()};

      final response = await http.post(
        Uri.parse('$baseUrl/show-list'),
        headers: {
          'X-App-Version': '2.1.1',
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode(body),
      );

      if (response.statusCode == 200) {
        final Map<String, dynamic> responseData = jsonDecode(response.body);
        print("PREVIOUS LEAD $responseData");
        if (responseData['success'] && responseData['data']['status']) {
          return responseData['data']['data'];
        } else {
          throw Exception(responseData['message'] ?? "Failed to fetch leads");
        }
      } else {
        throw Exception("Failed to load data: ${response.reasonPhrase}");
      }
    } catch (e) {
      print("Error fetching leads: $e");
      return [];
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<dynamic>>(
      future: _leadsFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Center(
            child: CircularProgressIndicator(
              valueColor: AlwaysStoppedAnimation<Color>(Color(0xffDD2026)),
            ),
          );
        } else if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(20.0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.error_outline, color: Colors.red.shade400, size: 40),
                  const SizedBox(height: 12),
                  Text("Error loading leads",
                      style: TextStyle(color: Colors.red.shade600, fontSize: 16, fontWeight: FontWeight.w600)),
                ],
              ),
            ),
          );
        } else if (!snapshot.hasData || snapshot.data!.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(20.0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 60,
                    height: 60,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade100,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(
                      FontAwesomeIcons.usersSlash,
                      size: 24,
                      color: Colors.grey.shade400,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    "No leads found.",
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: Colors.grey.shade700,
                    ),
                  ),
                ],
              ),
            ),
          );
        } else {
          List<dynamic> leads = snapshot.data!;
          return ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            itemCount: leads.length,
            itemBuilder: (context, index) {
              var lead = leads[index];
              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.grey.shade200),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.grey.withOpacity(0.06),
                      blurRadius: 6,
                      spreadRadius: 1,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Theme(
                  data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                  child: ExpansionTile(
                    tilePadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    childrenPadding: EdgeInsets.zero,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    collapsedShape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    leading: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: const Color(0xffDD2026).withOpacity(0.08),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        FontAwesomeIcons.solidUser, // Updated icon name as appropriate or userAlt
                        color: Color(0xffDD2026),
                        size: 16,
                      ),
                    ),
                    title: Text(
                      lead['customer_name'] ?? 'N/A',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Colors.black87,
                        letterSpacing: 0.2,
                      ),
                    ),
                    subtitle: Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Row(
                        children: [
                          Icon(Icons.phone_outlined, size: 12, color: Colors.grey.shade500),
                          const SizedBox(width: 4),
                          Text(
                            lead['customer_contact'] ?? 'N/A',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: Colors.grey.shade600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    trailing: Icon(
                      Icons.keyboard_arrow_down_rounded,
                      color: Colors.grey.shade400,
                      size: 22,
                    ),
                    children: [
                      Divider(
                        color: Colors.grey.shade100,
                        height: 1,
                        indent: 14,
                        endIndent: 14,
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: _buildInfoRow(
                                    icon: FontAwesomeIcons.infoCircle,
                                    label: "Site Status",
                                    value: lead['site_status'] ?? 'N/A',
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: _buildInfoRow(
                                    icon: FontAwesomeIcons.building,
                                    label: "Block",
                                    value: lead['zone_name'] ?? 'N/A',
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            Row(
                              children: [
                                Expanded(
                                  child: _buildInfoRow(
                                    icon: FontAwesomeIcons.briefcase,
                                    label: "IHB Profession",
                                    value: lead['ihb_proffession'] ?? 'N/A',
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(child: Container()), // Empty spacer to match grid style
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        }
      },
    );
  }

  Widget _buildInfoRow({
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: Colors.grey.shade50,
            borderRadius: BorderRadius.circular(6),
          ),
          child: Icon(
            icon,
            size: 14,
            color: Colors.grey.shade500,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  color: Colors.grey.shade500,
                  letterSpacing: 0.2,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Colors.black87,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
