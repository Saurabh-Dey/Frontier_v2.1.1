import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:intl/intl.dart';
import 'package:test/config/url.dart';

class _C {
  static const brand         = Color(0xFFDD2026);
  static const bg            = Color(0xFFF6F7FB);
  static const textPrimary   = Color(0xFF1C1F2E);
  static const textSecondary = Color(0xFF8A8FA8);
  static const surface       = Color(0xFFFFFFFF);
}

class IHBHistory extends StatefulWidget {
  @override
  _IHBHistoryState createState() => _IHBHistoryState();
}

class _IHBHistoryState extends State<IHBHistory> {
  final _storage = FlutterSecureStorage();
  List<dynamic> _historyData = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _fetchHistoryData();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Refresh when returning to this tab
    _fetchHistoryData();
  }

  Future<void> _fetchHistoryData() async {
    setState(() => _isLoading = true);
    try {
      String? token = await _storage.read(key: 'token');
      // String? custId = await _storage.read(key: 'cust_id');
      if (token == null) {
        throw Exception("Token not found");
      }

      final response = await http.post(
        Uri.parse('$baseUrl/ihb-history'),
        headers: {
          'X-App-Version': '2.1.1',
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({}),
      );

      if (response.statusCode == 200) {
        final Map<String, dynamic> responseData = jsonDecode(response.body);
        if (responseData['success']) {
          setState(() {
            _historyData = responseData['data'] ?? [];
            _isLoading = false;
          });
        } else {
          throw Exception(responseData['message'] ?? "Failed to fetch history");
        }
      } else {
        throw Exception("Failed to load data: ${response.reasonPhrase}");
      }
    } catch (e) {
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Error loading history: $e")),
      );
    }
  }

  String _formatDate(String rawDate) {
    try {
      final datePart = rawDate.split(" - ").first;
      final date = DateTime.parse(datePart);
      return DateFormat('dd-MM-yyyy').format(date);
    } catch (e) {
      return "Invalid date";
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _C.bg,
      body: _isLoading
          ? Center(child: CircularProgressIndicator(color: _C.brand))
          : _historyData.isEmpty
              ? Center(
                  child: Text(
                    "No history available",
                    style: TextStyle(color: _C.textSecondary, fontSize: 16),
                  ),
                )
              : RefreshIndicator(
                  color: _C.brand,
                  onRefresh: _fetchHistoryData,
                  child: ListView.builder(
                    physics: AlwaysScrollableScrollPhysics(),
                    padding: EdgeInsets.symmetric(vertical: 16),
                    itemCount: _historyData.length,
                    itemBuilder: (context, index) {
                      final item = _historyData[index];
                      return Container(
                        margin: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        decoration: BoxDecoration(
                          color: _C.surface,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: Colors.grey.withOpacity(0.15)),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.02),
                              blurRadius: 10,
                              offset: Offset(0, 4),
                            )
                          ],
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(16.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    padding: EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: _C.brand.withOpacity(0.1),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Icon(Icons.history_rounded, color: _C.brand, size: 22),
                                  ),
                                  SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          item['userName'] ?? 'Unknown User',
                                          style: TextStyle(
                                            color: _C.textPrimary,
                                            fontWeight: FontWeight.w700,
                                            fontSize: 16,
                                          ),
                                        ),
                                        SizedBox(height: 4),
                                        Text(
                                          _formatDate(item['visitDate'] ?? ''),
                                          style: TextStyle(
                                            color: _C.textSecondary,
                                            fontSize: 13,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              if (item['visitRemarks'] != null && item['visitRemarks'].toString().trim().isNotEmpty) ...[
                                SizedBox(height: 16),
                                Container(
                                  width: double.infinity,
                                  padding: EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: _C.bg,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        "REMARKS",
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: _C.textSecondary,
                                          fontWeight: FontWeight.w700,
                                          letterSpacing: 0.8,
                                        ),
                                      ),
                                      SizedBox(height: 6),
                                      Text(
                                        item['visitRemarks'] ?? '',
                                        style: TextStyle(
                                          color: _C.textPrimary,
                                          fontSize: 14,
                                          height: 1.4,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
    );
  }
}
