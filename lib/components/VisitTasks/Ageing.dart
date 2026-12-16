import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:provider/provider.dart';
import 'package:test/providers/visit_provider.dart';
import 'package:test/config/url.dart';

class Ageing extends StatefulWidget {
  @override
  _AgeingState createState() => _AgeingState();
}

class _AgeingState extends State<Ageing> {
  final FlutterSecureStorage _storage = FlutterSecureStorage();
  bool _isLoading = true;
  String? _errorMessage;
  Map<String, dynamic>? _outstandingData;

  // Add search controller and filtered list
  final TextEditingController _searchController = TextEditingController();
  List<Map<String, dynamic>> _filteredDealerDues = [];

  @override
  void initState() {
    super.initState();
    _fetchOutstandingData();
    // Add listener for search functionality
    _searchController.addListener(_filterDealerDues);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  // Add search filter function
  void _filterDealerDues() {
    if (_outstandingData == null) return;

    setState(() {
      if (_searchController.text.isEmpty) {
        _filteredDealerDues = List<Map<String, dynamic>>.from(
            _outstandingData!["dealerDues"] ?? []);
      } else {
        _filteredDealerDues = List<Map<String, dynamic>>.from(
                _outstandingData!["dealerDues"] ?? [])
            .where((dealer) => dealer["customer_name"]
                .toString()
                .toLowerCase()
                .contains(_searchController.text.toLowerCase()))
            .toList();
      }
    });
  }

  Future<void> _fetchOutstandingData() async {
    try {
      final visitProvider = Provider.of<VisitProvider>(context, listen: false);
      final custId = visitProvider.custId;
      String? token = await _storage.read(key: 'token');

      if (token == null || custId == null) {
        setState(() {
          _errorMessage = "Authentication or customer data missing!";
          _isLoading = false;
        });
        return;
      }

      Uri url = Uri.parse("$baseUrl/outstanding");
      final response = await http.post(
        url,
        headers: {
          'X-App-Version': '2.1.1',
          "Authorization": "Bearer $token",
          "Content-Type": "application/json",
        },
        body: jsonEncode({"customerId": custId}),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        setState(() {
          _outstandingData = data['outstanding'];
          // Initialize filtered list with all dealer dues
          _filteredDealerDues = List<Map<String, dynamic>>.from(
              _outstandingData!["dealerDues"] ?? []);
          _isLoading = false;
        });
      } else {
        setState(() {
          _errorMessage = "Failed to fetch data!";
          _isLoading = false;
        });
      }
    } catch (e) {
      setState(() {
        _errorMessage = "An error occurred: $e";
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F5),
      body: _isLoading
          ? Center(
              child: CircularProgressIndicator(
              valueColor: AlwaysStoppedAnimation<Color>(Color(0xffDD2026)),
            ))
          : _errorMessage != null
              ? Center(
                  child: Text(_errorMessage!,
                      style: TextStyle(color: Colors.red, fontSize: 18)))
              : _outstandingData != null
                  ? _buildOutstandingList()
                  : Center(
                      child: Text("No Data Available",
                          style: TextStyle(fontSize: 18))),
    );
  }

  Widget _buildOutstandingList() {
    return SingleChildScrollView(
      padding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Total Dues Card
          _buildTotalDuesCard(),

          SizedBox(height: 14),

          // Search Field
          _buildSearchField(),

          SizedBox(height: 14),

          // Breakdown Data Card
          _buildBreakdownCard(),

          SizedBox(height: 14),

          // Dealer Dues Title
          _buildSectionHeader("Dealer Dues"),
          SizedBox(height: 8),

          // Dealer Dues List
          _filteredDealerDues.isNotEmpty
              ? ListView.builder(
                  shrinkWrap: true,
                  physics: NeverScrollableScrollPhysics(),
                  itemCount: _filteredDealerDues.length,
                  itemBuilder: (context, index) {
                    return _buildDealerCard(_filteredDealerDues[index]);
                  },
                )
              : Center(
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
                            Icons.receipt_long_rounded,
                            size: 28,
                            color: Colors.grey.shade400,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          _searchController.text.isEmpty
                              ? "No Dealer Dues Available"
                              : "No matching dealers found",
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: Colors.grey.shade700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
        ],
      ),
    );
  }

  Widget _buildTotalDuesCard() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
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
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: const Color(0xffDD2026).withOpacity(0.08),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(
              Icons.account_balance_wallet_rounded,
              size: 20,
              color: Color(0xffDD2026),
            ),
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Total Dues',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  color: Colors.grey.shade600,
                  letterSpacing: 0.3,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '₹${_outstandingData!["totalDues"]}',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: Color(0xffDD2026),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 4),
      child: Row(
        children: [
          Container(
            width: 3,
            height: 14,
            decoration: BoxDecoration(
              color: const Color(0xffDD2026),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            title,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: Colors.grey.shade700,
              letterSpacing: 0.3,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchField() {
    return Container(
      decoration: BoxDecoration(
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.06),
            spreadRadius: 1,
            blurRadius: 6,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Card(
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(
            color: Colors.grey.shade200,
            width: 1,
          ),
        ),
        color: Colors.white,
        child: AnimatedContainer(
          duration: Duration(milliseconds: 300),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            color: Colors.white,
          ),
          child: TextField(
            controller: _searchController,
            cursorColor: const Color(0xffDD2026),
            style: TextStyle(
              fontSize: 14,
              color: Colors.black87,
            ),
            decoration: InputDecoration(
              hintText: 'Search customer...',
              hintStyle: TextStyle(
                color: Colors.grey.shade400,
                fontSize: 14,
              ),
              prefixIcon: Icon(
                Icons.search,
                color: Colors.grey.shade400,
                size: 20,
              ),
              suffixIcon: _searchController.text.isNotEmpty
                  ? Container(
                      margin: EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.grey.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: IconButton(
                        icon: Icon(
                          Icons.clear_rounded,
                          size: 16,
                          color: Colors.grey.shade600,
                        ),
                        padding: EdgeInsets.zero,
                        constraints: BoxConstraints(),
                        onPressed: () {
                          _searchController.clear();
                          _filterDealerDues();
                          HapticFeedback.lightImpact();
                        },
                      ),
                    )
                  : null,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide.none,
              ),
              contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              fillColor: Colors.white,
              filled: true,
            ),
            onChanged: (value) {
              setState(() {
                _filterDealerDues();
              });
              HapticFeedback.selectionClick();
            },
          ),
        ),
      ),
    );
  }

  Widget _buildBreakdownCard() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionHeader("Breakdown"),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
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
          child: Column(
            children: [
              _buildDataRow(
                  "Upto 30 Days", _outstandingData!["Upto 30 Days"].toString()),
              Divider(color: Colors.grey.shade100, height: 16),
              _buildDataRow(
                  "31 to 45 Days", _outstandingData!["31 to 45 Days"].toString()),
              Divider(color: Colors.grey.shade100, height: 16),
              _buildDataRow(
                  "46 to 60 Days", _outstandingData!["46 to 60 Days"].toString()),
              Divider(color: Colors.grey.shade100, height: 16),
              _buildDataRow(
                  "61 to 90 Days", _outstandingData!["61 to 90 Days"].toString()),
              Divider(color: Colors.grey.shade100, height: 16),
              _buildDataRow("More than 90 Days",
                  _outstandingData!["More than 90 Days"].toString(), isLast: true),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildDealerCard(Map<String, dynamic> dealer) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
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
      child: Padding(
        padding: const EdgeInsets.all(14.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 3,
                  height: 14,
                  decoration: BoxDecoration(
                    color: Colors.orange.shade400,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    dealer["customer_name"] ?? "No Name",
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: Colors.black87,
                      letterSpacing: 0.2,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _buildDataRow("Upto 30 Days", dealer["dues1"]?.toString() ?? "0"),
            Divider(color: Colors.grey.shade100, height: 12),
            _buildDataRow("31 to 45 Days", dealer["dues2"]?.toString() ?? "0"),
            Divider(color: Colors.grey.shade100, height: 12),
            _buildDataRow("46 to 60 Days", dealer["dues3"]?.toString() ?? "0"),
            Divider(color: Colors.grey.shade100, height: 12),
            _buildDataRow("61 to 90 Days", dealer["dues4"]?.toString() ?? "0"),
            Divider(color: Colors.grey.shade100, height: 12),
            _buildDataRow(
                "More than 90 Days", dealer["dues5"]?.toString() ?? "0"),
            Divider(color: Colors.grey.shade200, height: 16),
            _buildDataRow("Total Dues", dealer["totalDues"]?.toString() ?? "0",
                isTotal: true, isLast: true),
          ],
        ),
      ),
    );
  }

  Widget _buildDataRow(String label, String value, {bool isTotal = false, bool isLast = false}) {
    return Padding(
      padding: EdgeInsets.only(bottom: isLast ? 0 : 4.0, top: 2.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: isTotal ? FontWeight.w600 : FontWeight.w500,
                color: isTotal ? Colors.black87 : Colors.grey.shade600,
              )),
          Text("₹$value",
              style: TextStyle(
                fontSize: 12,
                fontWeight: isTotal ? FontWeight.w700 : FontWeight.w600,
                color: isTotal ? const Color(0xffDD2026) : Colors.black87,
              )),
        ],
      ),
    );
  }
}
