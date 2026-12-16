import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:test/config/url.dart';

class OfflineOrdersHistory extends StatefulWidget {
  const OfflineOrdersHistory({super.key});

  @override
  _OfflineOrdersHistoryState createState() => _OfflineOrdersHistoryState();
}

class _OfflineOrdersHistoryState extends State<OfflineOrdersHistory> {
  final storage = const FlutterSecureStorage();
  bool isLoading = true;
  String? errorMessage;
  List<dynamic> orders = [];

  @override
  void initState() {
    super.initState();
    fetchOrderHistory();
  }

  Future<void> fetchOrderHistory() async {
    setState(() {
      isLoading = true;
      errorMessage = null;
    });

    try {
      String? token = await storage.read(key: "token");

      if (token == null) {
        setState(() {
          errorMessage = "User authentication data is missing.";
          isLoading = false;
        });
        return;
      }

      final url = Uri.parse("$baseUrl/orders-history");
      final response = await http.post(
        url,
        headers: {
          'X-App-Version': '2.1.1',
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode(
            {'cust_id': 0, 'orderTakingType': "2"}),
      );

      if (response.statusCode == 200) {
        final responseData = jsonDecode(response.body);

        if (responseData['success'] == true) {
          final ordersData = responseData['data']['data'];
          print("OFFLINE order history response $ordersData");

          if (ordersData.isEmpty) {
            setState(() {
              errorMessage = "No offline order history found.";
              isLoading = false;
            });
          } else {
            setState(() {
              orders = ordersData;
              isLoading = false;
            });
          }
        } else {
          setState(() {
            errorMessage = responseData['message'] ??
                "Failed to fetch offline order history.";
            isLoading = false;
          });
        }
      } else {
        setState(() {
          errorMessage =
              "Failed to fetch offline order history. Status code: ${response.statusCode}";
          isLoading = false;
        });
      }
    } catch (e) {
      setState(() {
        errorMessage = "An error occurred: $e";
        isLoading = false;
      });
    }
  }

  // Helper method to get order type display text and color
  Map<String, dynamic> getOrderTypeDetails(String? orderTakenType) {
    switch (orderTakenType?.toLowerCase()) {
      case 'remote visit':
        return {'text': 'Remote Visit', 'color': Colors.blue};
      case 'on visit':
        return {'text': 'On Visit', 'color': Colors.green};
      default:
        return {'text': orderTakenType ?? 'Unknown Type', 'color': Colors.grey};
    }
  }

  Widget _buildTableHeaderCell(String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0, horizontal: 4.0),
      child: Center(
        child: Text(
          text,
          style: const TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 12,
            color: Colors.black54,
          ),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }

  Widget _buildTableCell(String text, Color color) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10.0, horizontal: 4.0),
      child: Center(
        child: Text(
          text,
          style: TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 13,
            color: color,
          ),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xFFF4F6F8),
      child: isLoading
          ? const Center(
              child: CircularProgressIndicator(
                color: Color(0xffDD2026),
              ),
            )
          : errorMessage != null
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.error_outline, color: Colors.red, size: 50),
                      const SizedBox(height: 10),
                      Text(
                        errorMessage!,
                        style: const TextStyle(color: Colors.red, fontSize: 16),
                      ),
                    ],
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 10.0),
                  itemCount: orders.length,
                  itemBuilder: (context, index) {
                    final order = orders[index];
                    final orderTypeDetails = getOrderTypeDetails(
                        order['order_taken_type']?.toString());

                    return Card(
                      margin: const EdgeInsets.only(bottom: 12.0),
                      elevation: 2.0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: BorderSide(color: Colors.grey.shade200, width: 1),
                      ),
                      color: Colors.white,
                      shadowColor: Colors.black12,
                      child: Padding(
                        padding: const EdgeInsets.all(16.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        order['customer_name'] ?? "N/A",
                                        style: const TextStyle(
                                          fontSize: 16.0,
                                          fontWeight: FontWeight.w700,
                                          color: Colors.black87,
                                          height: 1.2,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        order['customer_type'] ?? "N/A",
                                        style: TextStyle(
                                          fontSize: 14.0,
                                          color: Colors.grey[600],
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: orderTypeDetails['color'].withOpacity(0.1),
                                    border: Border.all(
                                      color: orderTypeDetails['color'],
                                      width: 1,
                                    ),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                    orderTypeDetails['text'],
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: orderTypeDetails['color'],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Icon(Icons.calendar_month, size: 16, color: Colors.grey[600]),
                                const SizedBox(width: 6),
                                Text(
                                  DateFormat('yyyy-MM-dd').format(
                                      DateTime.parse(order['created_at'])),
                                  style: TextStyle(
                                    fontSize: 13.0,
                                    color: Colors.grey[600],
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            const Divider(height: 1, color: Color(0xFFEEEEEE)),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                const Icon(Icons.receipt_long, size: 18, color: Color(0xffDD2026)),
                                const SizedBox(width: 8),
                                const Text(
                                  "Order Details",
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 15,
                                    color: Colors.black87,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Container(
                              decoration: BoxDecoration(
                                color: const Color(0xFFF9FAFB),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: Colors.grey.shade200),
                              ),
                              padding: const EdgeInsets.all(12),
                              child: ListView.builder(
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                                itemCount: order['all_orders'].length,
                                itemBuilder: (context, subIndex) {
                                  final item = order['all_orders'][subIndex];
                                  final isTotal = item['name']?.toString().toLowerCase() == 'total';

                                  return Padding(
                                    padding: const EdgeInsets.symmetric(vertical: 4.0),
                                    child: Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Expanded(
                                          child: Text(
                                            item['name'] ?? "Unknown",
                                            style: TextStyle(
                                              fontSize: 14,
                                              fontWeight: isTotal ? FontWeight.w700 : FontWeight.w500,
                                              color: isTotal ? Colors.black87 : Colors.black87,
                                            ),
                                          ),
                                        ),
                                        Text(
                                          "${item['qty']} TO",
                                          style: TextStyle(
                                            fontSize: 14,
                                            fontWeight: isTotal ? FontWeight.w700 : FontWeight.w600,
                                            color: isTotal ? const Color(0xffDD2026) : Colors.black54,
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              ),
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                const Icon(Icons.info_outline, size: 18, color: Color(0xffDD2026)),
                                const SizedBox(width: 8),
                                const Text(
                                  "Status",
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 15,
                                    color: Colors.black87,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Container(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: Colors.grey.shade200),
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: Table(
                                  columnWidths: const {
                                    0: FlexColumnWidth(1),
                                    1: FlexColumnWidth(1),
                                    2: FlexColumnWidth(1),
                                  },
                                  border: TableBorder(
                                    horizontalInside: BorderSide(color: Colors.grey.shade200),
                                    verticalInside: BorderSide(color: Colors.grey.shade200),
                                  ),
                                  children: [
                                    TableRow(
                                      decoration: const BoxDecoration(color: Color(0xFFF9FAFB)),
                                      children: [
                                        _buildTableHeaderCell("Dealer"),
                                        _buildTableHeaderCell("Org."),
                                        _buildTableHeaderCell("Status"),
                                      ],
                                    ),
                                    TableRow(
                                      children: [
                                        _buildTableCell(
                                          order['dealer_status'] == "Approved" ? "Yes" : "No",
                                          order['dealer_status'] == "Approved" ? Colors.green : Colors.red,
                                        ),
                                        _buildTableCell(
                                          order['org_status'] == "Approved" ? "Yes" : "No",
                                          order['org_status'] == "Approved" ? Colors.green : Colors.red,
                                        ),
                                        _buildTableCell(
                                          order['status'] ?? "N/A",
                                          Colors.black87,
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
    );
  }
}
