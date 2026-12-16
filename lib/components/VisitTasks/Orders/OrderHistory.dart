import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:test/providers/visit_provider.dart';
import 'package:test/config/url.dart';

class OrderHistory extends StatefulWidget {
  const OrderHistory({super.key});

  @override
  _OrderHistoryState createState() => _OrderHistoryState();
}

class _OrderHistoryState extends State<OrderHistory> {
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
      final visitProvider = Provider.of<VisitProvider>(context, listen: false);
      final custId = visitProvider.custId;
      String? userId = await storage.read(key: "user_id");
      String? token = await storage.read(key: "token");

      if (userId == null || token == null || custId == null) {
        setState(() {
          errorMessage = "User authentication or Customer data is missing.";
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
            {'user_id': userId, 'cust_id': custId, 'orderTakingType': "1"}),
      );

      if (response.statusCode == 200) {
        final responseData = jsonDecode(response.body);

        if (responseData['success'] == true) {
          final ordersData = responseData['data']['data'];
          print("ordersDATa ##$ordersData");

          if (ordersData.isEmpty) {
            print("if true runs ##");
            setState(() {
              errorMessage = "No order history found.";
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
            errorMessage =
                responseData['message'] ?? "Failed to fetch order history.";
            isLoading = false;
          });
        }
      } else {
        setState(() {
          errorMessage =
              "Failed to fetch order history. Status code: ${response.statusCode}";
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

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10.0),
      color: Colors.grey[200],
      child: isLoading
          ? const Center(
              child: CircularProgressIndicator(
              color: Color(0xffDD2026),
            ))
          : errorMessage != null
              ? Center(
                  child: Text(
                    errorMessage!,
                    style: const TextStyle(color: Colors.red, fontSize: 16),
                  ),
                )
              : ListView.builder(
                  itemCount: orders.length,
                  itemBuilder: (context, index) {
                    final order = orders[index];
                    final orderTypeDetails = getOrderTypeDetails(
                        order['order_taken_type']?.toString());

                    return Card(
                      margin: const EdgeInsets.symmetric(
                          vertical: 10, horizontal: 5),
                      elevation: 4,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(15.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              order['customer_name'] ?? "N/A",
                              style: const TextStyle(
                                  fontSize: 14,
                                  color: Colors.black54,
                                  fontWeight: FontWeight.bold),
                            ),
                            Text(
                              order['customer_type'] ?? "N/A",
                              style: const TextStyle(
                                  fontSize: 14,
                                  color: Colors.black54,
                                  fontWeight: FontWeight.bold),
                            ),
                            // Date and Order Type in same row
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  DateFormat('yyyy-MM-dd').format(
                                      DateTime.parse(order['created_at'])),
                                  style: const TextStyle(),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: orderTypeDetails['color']
                                        .withOpacity(0.1),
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
                            const SizedBox(height: 8),
                            const Divider(
                              height: 20,
                              color: Color(0xffDD2026),
                            ),
                            const Text(
                              "Order Details",
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                                color: Colors.black87,
                              ),
                            ),
                            const SizedBox(height: 8),
                            ListView.builder(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              itemCount: order['all_orders'].length,
                              itemBuilder: (context, subIndex) {
                                final item = order['all_orders'][subIndex];
                                final isTotal =
                                    item['name']?.toString().toLowerCase() ==
                                        'total';

                                return Padding(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 2.0),
                                  child: Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        item['name'] ?? "Unknown",
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: isTotal
                                              ? FontWeight.bold
                                              : FontWeight.normal,
                                          color: isTotal
                                              ? Colors.black87
                                              : Colors.black,
                                        ),
                                      ),
                                      Text(
                                        isTotal
                                            ? "${item['qty']} TO"
                                            : "${item['qty']} TO",
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: isTotal
                                              ? FontWeight.bold
                                              : FontWeight.normal,
                                          color: isTotal
                                              ? Colors.black87
                                              : Colors.black,
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                            const Divider(
                              height: 20,
                              color: Color(0xffDD2026),
                            ),
                            const Text(
                              "Status",
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                                color: Colors.black87,
                              ),
                            ),
                            Table(
                              border: TableBorder.all(color: Colors.black26),
                              children: [
                                const TableRow(
                                  children: [
                                    TableCell(
                                      child: Padding(
                                        padding: EdgeInsets.all(8.0),
                                        child: Text(
                                          "Dealer Approved",
                                          style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                    ),
                                    TableCell(
                                      child: Padding(
                                        padding: EdgeInsets.all(8.0),
                                        child: Text(
                                          "Org. Approved",
                                          style: TextStyle(
                                              fontWeight: FontWeight.bold),
                                        ),
                                      ),
                                    ),
                                    TableCell(
                                      child: Padding(
                                        padding: EdgeInsets.all(8.0),
                                        child: Text(
                                          "Status",
                                          style: TextStyle(
                                              fontWeight: FontWeight.bold),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                TableRow(
                                  children: [
                                    TableCell(
                                      child: Padding(
                                        padding: const EdgeInsets.all(8.0),
                                        child: Center(
                                          child: Text(
                                            order['dealer_status'] == "Approved"
                                                ? "Yes"
                                                : "No",
                                            style: TextStyle(
                                              color: order['dealer_status'] ==
                                                      "Approved"
                                                  ? Colors.green
                                                  : Colors.red,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    TableCell(
                                      child: Padding(
                                        padding: const EdgeInsets.all(8.0),
                                        child: Center(
                                          child: Text(
                                            order['org_status'] == "Approved"
                                                ? "Yes"
                                                : "No",
                                            style: TextStyle(
                                              color: order['org_status'] ==
                                                      "Approved"
                                                  ? Colors.green
                                                  : Colors.red,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    TableCell(
                                      child: Padding(
                                        padding: const EdgeInsets.all(8.0),
                                        child: Center(
                                          child: Text(order['status'] ?? "N/A"),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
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
