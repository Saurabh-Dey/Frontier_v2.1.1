import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';

import 'package:test/config/url.dart';

class Pjp extends StatefulWidget {
  const Pjp({super.key});

  @override
  _PjpState createState() => _PjpState();
}

class _PjpState extends State<Pjp> {
  Map<String, List<String>> pjpData = {};
  bool isLoading = true;

  Future<void> fetchPjpData() async {
    const storage = FlutterSecureStorage();
    String? token = await storage.read(key: 'token');
    String? userId = await storage.read(key: 'user_id');

    if (token == null || userId == null) {
      setState(() {
        isLoading = false;
      });
      _showErrorDialog('Authentication Error', 'User credentials are missing.');
      return;
    }

    final url = Uri.parse('$baseUrl/showingpjps');
    final headers = {
      'Authorization': 'Bearer $token',
      'Content-Type': 'application/json',
      'X-App-Version': '2.1.1',
    };
    final body = json.encode({'user_id': userId});

    try {
      final response = await http.post(url, headers: headers, body: body);

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true && data['data'] != null) {
          setState(() {
            isLoading = false;
            pjpData = _processPjpData(data['data']);
          });
        } else {
          _showErrorDialog(
              'Data Error', data['message'] ?? 'Unexpected error.');
        }
      } else {
        setState(() {
          isLoading = false;
        });
        _showErrorDialog(
          'Network Error',
          'Failed to load PJP data. Status Code: ${response.statusCode}',
        );
      }
    } catch (e) {
      setState(() {
        isLoading = false;
      });
      _showErrorDialog('Error', 'An error occurred: $e');
    }
  }

  Map<String, List<String>> _processPjpData(List<dynamic> data) {
    Map<String, List<String>> formattedData = {};
    for (var item in data) {
      String date = item['pjp_date'] ?? 'Unknown Date';
      List<String> gpsNames = List<String>.from(item['gps_names'] ?? []);
      formattedData[date] = gpsNames;
    }
    return formattedData;
  }

  void _showErrorDialog(String title, String message) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    fetchPjpData();
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: Theme.of(context).copyWith(
        dividerColor: Colors.transparent,
      ),
      child: Scaffold(
        appBar: AppBar(
          title: const Text(
            'PJP (Pre Journey Plan)',
            style: TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 16,
              letterSpacing: 0.3,
              color: Colors.white,
            ),
          ),
          backgroundColor: const Color(0xFFDD2026),
          foregroundColor: Colors.white,
          elevation: 0,
          centerTitle: true,
          iconTheme: const IconThemeData(
            color: Colors.white,
          ),
        ),
        body: Padding(
          padding: const EdgeInsets.all(8.0),
          child: isLoading
              ? const Center(
                  child: CircularProgressIndicator(
                    valueColor:
                        AlwaysStoppedAnimation<Color>(Color(0xffDD2026)),
                  ),
                )
              : pjpData.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.calendar_today_outlined,
                            size: 80,
                            color: Colors.grey.withOpacity(0.5),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            'No PJP added yet',
                            style: TextStyle(
                              fontSize: 18,
                              color: Colors.grey[600],
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Tap the + button to get started',
                            style: TextStyle(
                              fontSize: 14,
                              color: Colors.grey[500],
                            ),
                          ),
                        ],
                      ),
                    )
                  : ListView(
                      children: pjpData.keys.map((date) {
                        return Card(
                          margin: const EdgeInsets.symmetric(
                            vertical: 8,
                            horizontal: 4,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          elevation: 2,
                          shadowColor: Colors.black.withOpacity(0.2),
                          child: ExpansionTile(
                            title: Text(
                              date,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                              ),
                            ),
                            leading: Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: const Color(0xffDD2026).withOpacity(0.1),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Icon(
                                Icons.calendar_today,
                                color: Color(0xffDD2026),
                                size: 20,
                              ),
                            ),
                            trailing: const Icon(
                              Icons.expand_more,
                              color: Color(0xffDD2026),
                            ),
                            tilePadding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 8,
                            ),
                            children: pjpData[date]!.map((gpsName) {
                              return Container(
                                decoration: BoxDecoration(
                                  border: Border(
                                    top: BorderSide(
                                      color: Colors.grey.withOpacity(0.1),
                                    ),
                                  ),
                                ),
                                child: ListTile(
                                  leading: const Icon(
                                    Icons.location_on,
                                    color: Color(0xffDD2026),
                                    size: 20,
                                  ),
                                  title: Text(
                                    gpsName,
                                    style: const TextStyle(
                                      fontSize: 14,
                                    ),
                                  ),
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 4,
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        );
                      }).toList(),
                    ),
        ),
        floatingActionButton: FloatingActionButton(
          onPressed: () async {
            // await Navigator.pushNamed(context, 'addPjp');
            await Navigator.pushNamed(context, 'AddPJPBlockwise');
            fetchPjpData();
          },
          // backgroundColor: const Color(0xFFDD2026),
          backgroundColor: Colors.black,
          foregroundColor: Colors.white,
          elevation: 6,
          child: const Icon(Icons.add, size: 28),
        ),
        floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
      ),
    );
  }
}
