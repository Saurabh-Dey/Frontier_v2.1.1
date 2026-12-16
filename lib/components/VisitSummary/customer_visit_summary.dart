import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:excel/excel.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:test/config/url.dart';

class CustomerVisitSummary extends StatefulWidget {
  final String? yrMo;

  const CustomerVisitSummary({super.key, this.yrMo});

  @override
  _CustomerVisitSummaryState createState() => _CustomerVisitSummaryState();
}

class _CustomerVisitSummaryState extends State<CustomerVisitSummary> {
  final FlutterSecureStorage _secureStorage = FlutterSecureStorage();
  List<Map<String, dynamic>> customerVisits = [];
  String message = '';
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    _fetchCustomerVisitDetails();
  }

  Future<void> _fetchCustomerVisitDetails() async {
    String? token = await _secureStorage.read(key: 'token');
    String? userId = await _secureStorage.read(key: 'user_id');

    if (token != null && userId != null) {
      final url = Uri.parse("$baseUrl/visit-summary");

      final headers = {
        'Authorization': 'Bearer $token',
        'Content-Type': 'application/json',
        'X-App-Version': '2.1.1',
      };

      final body = json.encode({
        'type': 1.toString(),
        if (widget.yrMo != null) 'yrMo': widget.yrMo,
      });
      print('CustomerVisitSummary - yrMo received from Dashboard: ${widget.yrMo}');

      try {
        final response = await http.post(url, headers: headers, body: body);

        if (response.statusCode == 200) {
          final data = json.decode(response.body);

          print("RESPONSE OF Customer visit summary ####$data");

          if (data['success'] == true && data['data'] != null) {
            setState(() {
              customerVisits =
                  List<Map<String, dynamic>>.from(data['data']['visits'] ?? []);
              message = data['message'] ?? 'Data fetched successfully';
            });
          } else {
            setState(() {
              message = data['message'] ?? 'Unknown error occurred';
            });
          }
        } else {
          setState(() {
            message = 'Failed to fetch customer visit details.';
          });
        }
      } catch (error) {
        setState(() {
          message = 'Error: $error';
        });
      } finally {
        setState(() {
          isLoading = false;
        });
      }
    } else {
      setState(() {
        message = 'Token or User ID is missing.';
        isLoading = false;
      });
    }
  }

  Future<void> _exportToExcel() async {
    if (customerVisits.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("No data available to export!")),
      );
      return;
    }

    // Request storage permission
    var status = await Permission.manageExternalStorage.request();
    if (!status.isGranted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Storage permission denied!")),
      );
      return;
    }

    var excel = Excel.createExcel();
    Sheet sheetObject =
        excel.sheets[excel.getDefaultSheet()]!; // Get the default sheet

    // Add Headers
    List<TextCellValue> headers = [
      TextCellValue("S.No."),
      TextCellValue("User Name"),
      TextCellValue("Firm Name"),
      TextCellValue("Customer Name"),
      TextCellValue("Customer Type"),
      TextCellValue("District"),
      TextCellValue("Zone"),
      TextCellValue("GP"),
      TextCellValue("Date"),
      TextCellValue("Visit Start"),
      TextCellValue("Visit End"),
      TextCellValue("Visit Summary"),
      TextCellValue("Visit Remarks"),
    ];
    sheetObject.appendRow(headers);

    // Add Data Rows
    for (int i = 0; i < customerVisits.length; i++) {
      Map<String, dynamic> visit = customerVisits[i];
      sheetObject.appendRow([
        TextCellValue((i + 1).toString()),
        TextCellValue(visit['user_name'] ?? "N/A"),
        TextCellValue(visit['firm_name'] ?? "N/A"),
        TextCellValue(visit['customer_name'] ?? "N/A"),
        TextCellValue(visit['customer_type'] ?? "N/A"),
        TextCellValue(visit['district'] ?? "N/A"),
        TextCellValue(visit['zone'] ?? "N/A"),
        TextCellValue(visit['gp'] ?? "N/A"),
        TextCellValue(visit['visit_date'] ?? "N/A"),
        TextCellValue(visit['visit_start'] ?? "N/A"),
        TextCellValue(visit['visit_end'] ?? "N/A"),
        TextCellValue(visit['visit_summary'] ?? "N/A"),
        TextCellValue(visit['visit_remarks'] ?? "N/A"),
      ]);
    }

    // Get Downloads directory
    Directory? downloadsDir = Directory("/storage/emulated/0/Download");

    if (!downloadsDir.existsSync()) {
      downloadsDir.createSync(recursive: true);
    }

    String filePath = "${downloadsDir.path}/CustomerVisitSummary.xlsx";
    File file = File(filePath)
      ..createSync(recursive: true)
      ..writeAsBytesSync(excel.encode()!);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text("File saved at: $filePath"),
        backgroundColor: Colors.green,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade50,
      appBar: AppBar(
        elevation: 0,
        centerTitle: true,
        iconTheme: const IconThemeData(color: Colors.white),
        title: const Text(
          "Customer Visit Summary",
          style: TextStyle(
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.3,
          ),
        ),
        backgroundColor: const Color(0xFFDD2026),
      ),
      body: isLoading
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const CircularProgressIndicator(
                    color: Color(0xFFDD2026),
                    strokeWidth: 3,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Loading visit summary...',
                    style: TextStyle(
                      color: Colors.grey.shade600,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            )
          : customerVisits.isEmpty
              ? Center(
                  child: Card(
                    elevation: 2,
                    shadowColor: Colors.black12,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                      side: BorderSide(color: Colors.grey.shade200),
                    ),
                    margin: const EdgeInsets.all(24),
                    child: Padding(
                      padding: const EdgeInsets.all(30),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.summarize_outlined,
                            size: 48,
                            color: Colors.grey.shade400,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            message.isNotEmpty
                                ? "No Summary Details Available"
                                : "No Summary Details Available",
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w500,
                              color: Colors.grey.shade600,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  ),
                )
              : SingleChildScrollView(
                  scrollDirection: Axis.vertical,
                  child: Padding(
                    padding: const EdgeInsets.all(6),
                    child: Card(
                      elevation: 2,
                      shadowColor: Colors.black12,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                        side: BorderSide(color: Colors.grey.shade200),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: DataTable(
                            headingRowColor: WidgetStateColor.resolveWith(
                                (states) =>
                                    const Color(0xFFDD2026).withOpacity(0.08)),
                            columnSpacing: 20.0,
                            dataRowMinHeight: 52,
                            dataRowMaxHeight: 64,
                            headingRowHeight: 56,
                            columns: const [
                              DataColumn(
                                  label: Text("S.No.",
                                      style: TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 13,
                                          color: Color(0xFFDD2026)))),
                              DataColumn(
                                  label: Text("User Name",
                                      style: TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 13,
                                          color: Color(0xFFDD2026)))),
                              DataColumn(
                                  label: Text("Firm Name",
                                      style: TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 13,
                                          color: Color(0xFFDD2026)))),
                              DataColumn(
                                  label: Text("Customer Name",
                                      style: TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 13,
                                          color: Color(0xFFDD2026)))),
                              DataColumn(
                                  label: Text("Customer Type",
                                      style: TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 13,
                                          color: Color(0xFFDD2026)))),
                              DataColumn(
                                  label: Text("District",
                                      style: TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 13,
                                          color: Color(0xFFDD2026)))),
                              DataColumn(
                                  label: Text("Zone",
                                      style: TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 13,
                                          color: Color(0xFFDD2026)))),
                              DataColumn(
                                  label: Text("GP",
                                      style: TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 13,
                                          color: Color(0xFFDD2026)))),
                              DataColumn(
                                  label: Text("Date",
                                      style: TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 13,
                                          color: Color(0xFFDD2026)))),
                              DataColumn(
                                  label: Text("Visit Start",
                                      style: TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 13,
                                          color: Color(0xFFDD2026)))),
                              DataColumn(
                                  label: Text("Visit End",
                                      style: TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 13,
                                          color: Color(0xFFDD2026)))),
                              DataColumn(
                                  label: Text("Visit Summary",
                                      style: TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 13,
                                          color: Color(0xFFDD2026)))),
                              DataColumn(
                                  label: Text("Visit Remarks",
                                      style: TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 13,
                                          color: Color(0xFFDD2026)))),
                            ],
                            rows: customerVisits.asMap().entries.map((entry) {
                              int index = entry.key + 1;
                              Map<String, dynamic> visit = entry.value;
                              return DataRow(
                                color: WidgetStateColor.resolveWith(
                                  (states) => index % 2 == 0
                                      ? Colors.grey.shade50
                                      : Colors.white,
                                ),
                                cells: [
                                  DataCell(Text(index.toString(),
                                      style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 13,
                                          color: Colors.black87))),
                                  DataCell(Text(visit['user_name'] ?? "N/A",
                                      style: const TextStyle(fontSize: 13))),
                                  DataCell(Text(visit['firm_name'] ?? "N/A",
                                      style: const TextStyle(fontSize: 13))),
                                  DataCell(Text(visit['customer_name'] ?? "N/A",
                                      style: const TextStyle(fontSize: 13))),
                                  DataCell(Text(visit['customer_type'] ?? "N/A",
                                      style: const TextStyle(fontSize: 13))),
                                  DataCell(Text(visit['district'] ?? "N/A",
                                      style: const TextStyle(fontSize: 13))),
                                  DataCell(Text(visit['zone'] ?? "N/A",
                                      style: const TextStyle(fontSize: 13))),
                                  DataCell(Text(visit['gp'] ?? "N/A",
                                      style: const TextStyle(fontSize: 13))),
                                  DataCell(Text(visit['visit_date'] ?? "N/A",
                                      style: const TextStyle(fontSize: 13))),
                                  DataCell(Text(visit['visit_start'] ?? "N/A",
                                      style: const TextStyle(fontSize: 13))),
                                  DataCell(Text(visit['visit_end'] ?? "N/A",
                                      style: const TextStyle(fontSize: 13))),
                                  DataCell(Text(visit['visit_summary'] ?? "N/A",
                                      style: const TextStyle(fontSize: 13))),
                                  DataCell(Text(visit['visit_remarks'] ?? "N/A",
                                      style: const TextStyle(fontSize: 13))),
                                ],
                              );
                            }).toList(),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
      floatingActionButton: customerVisits.isNotEmpty
          ? FloatingActionButton(
              onPressed: _exportToExcel,
              backgroundColor: const Color(0xFFDD2026),
              elevation: 2,
              child: const Icon(Icons.download_outlined, color: Colors.white),
            )
          : null,
    );
  }
}




