import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:provider/provider.dart';
import 'package:test/providers/visit_provider.dart';
import 'package:test/config/url.dart';

class Payments extends StatefulWidget {
  @override
  _PaymentsState createState() => _PaymentsState();
}

class _PaymentsState extends State<Payments> {
  final _storage = FlutterSecureStorage();
  bool _isLoading = true;
  List<Map<String, dynamic>> _payments = [];
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    fetchPayments();
  }

  Future<void> fetchPayments() async {
    try {
      final visitProvider = Provider.of<VisitProvider>(context, listen: false);
      final custId = visitProvider.custId;
      String? token = await _storage.read(key: "token");

      if (token == null || custId == null) {
        setState(() {
          _errorMessage = "Token or Customer data is missing.";
          _isLoading = false;
        });
        return;
      }

      final response = await http.post(
        Uri.parse("$baseUrl/payment-list"),
        headers: {
          'X-App-Version': '2.1.1',
          "Content-Type": "application/json",
          "Authorization": "Bearer $token",
        },
        body: json.encode({"cust_id": custId}),
      );

      if (response.statusCode == 200) {
        final Map<String, dynamic> data = json.decode(response.body);

        print("payment response ## $data");
        if (data["success"] == true) {
          final paymentData = data["data"];
          if (paymentData.isEmpty) {
            setState(() {
              _errorMessage = "No payments found for this customer.";
              _isLoading = false;
            });
          } else {
            setState(() {
              _payments = List<Map<String, dynamic>>.from(paymentData);
              _isLoading = false;
            });
          }
        } else {
          setState(() {
            _errorMessage = data["message"];
            _isLoading = false;
          });
        }
      } else {
        setState(() {
          _errorMessage = "Failed to fetch payments. Please try again.";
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
      body: _isLoading
          ? Center(
              child: CircularProgressIndicator(
              color: Color(0xffDD2026),
            ))
          : _errorMessage != null
              ? Center(
                  child: Text(
                    _errorMessage!,
                    style: TextStyle(color: Colors.red, fontSize: 18),
                  ),
                )
              : SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Container(
                    width: 380, // Table stretches across full width
                    child: SingleChildScrollView(
                      child: DataTable(
                        headingRowColor: MaterialStateColor.resolveWith(
                          (states) => Colors.grey,
                        ),
                        headingRowHeight: 40, // Reduced header height
                        dataRowHeight: 40, // Adjust row height if needed
                        columns: const [
                          DataColumn(
                            label: Text(
                              "Date",
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                          ),
                          DataColumn(
                            label: Text(
                              "Amount",
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                          ),
                          DataColumn(
                            label: Text(
                              "Pay by",
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ],
                        rows: _payments
                            .map(
                              (payment) => DataRow(
                                cells: [
                                  DataCell(
                                    Text(
                                      payment['payment_date'],
                                      style: TextStyle(color: Colors.grey[900]),
                                    ),
                                  ),
                                  DataCell(
                                    Text(
                                      "₹${payment['payamount']}",
                                      style: TextStyle(
                                          fontWeight: FontWeight.normal),
                                    ),
                                  ),
                                  DataCell(
                                    Text(
                                      payment['payment_type'],
                                      style: TextStyle(color: Colors.grey[900]),
                                    ),
                                  ),
                                ],
                              ),
                            )
                            .toList(),
                      ),
                    ),
                  ),
                ),
    );
  }
}
