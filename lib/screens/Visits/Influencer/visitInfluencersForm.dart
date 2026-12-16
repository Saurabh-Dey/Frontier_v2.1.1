import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:geolocator/geolocator.dart';
import 'package:test/screens/Visits/Influencer/InfluencerTask.dart';
import 'package:test/screens/Visits/Influencer/LeadTabs.dart';
import 'package:test/widgets/custom_drawer.dart';
import 'dart:convert';
import '../../../config/url.dart';

class VisitInfluencersForm extends StatefulWidget {
  @override
  _VisitInfluencersFormState createState() => _VisitInfluencersFormState();
}

class _VisitInfluencersFormState extends State<VisitInfluencersForm> {
  final FlutterSecureStorage storage = FlutterSecureStorage();
  final String visitActivityKey = "influencer_visit_activity";
  final TextEditingController _notesController = TextEditingController();
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  bool isLoading = true;
  bool isEndingVisit = false;
  String? errorMessage;
  Map<String, dynamic>? visitData;
  bool isGpUpdated = false;
  String? selectedGps;
  List<String> visitActivities = [];
  bool _remarksError = false;
  String _remarksErrorMessage = '** Remarks are required to end the visit';
  bool _isExpanded = false;
  bool isUpdating = false;

  @override
  void initState() {
    super.initState();
    fetchVisitData();
    _loadVisitActivities();
    _initializeVisitActivities();
  }

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _initializeVisitActivities() async {
    try {
      String? existingActivities = await storage.read(key: visitActivityKey);
      if (existingActivities == null) {
        await storage.write(key: visitActivityKey, value: jsonEncode([]));
      }
    } catch (e) {
      print("Error initializing visit activities: $e");
    }
  }

  Future<void> _loadVisitActivities() async {
    try {
      String? activitiesJson = await storage.read(key: visitActivityKey);
      if (activitiesJson != null) {
        setState(() {
          visitActivities = List<String>.from(jsonDecode(activitiesJson));
        });
      } else {
        await storage.write(key: visitActivityKey, value: jsonEncode([]));
        setState(() {
          visitActivities = [];
        });
      }
    } catch (e) {
      await storage.write(key: visitActivityKey, value: jsonEncode([]));
      setState(() {
        visitActivities = [];
      });
    }
  }

  Future<void> fetchVisitData() async {
    try {
      String? custId = await storage.read(key: "cust_id");
      String? token = await storage.read(key: "token");
      String? userId = await storage.read(key: "user_id");

      if (custId == null || token == null || userId == null) {
        setState(() {
          errorMessage = "Authentication data missing.";
          isLoading = false;
        });
        return;
      }

      final url = Uri.parse("$baseUrl/fetch-visit-data");
      final response = await http.post(
        url,
        headers: {
          'X-App-Version': '2.1.1',
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'cust_id': custId,
          'user_id': userId,
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['success'] == true && data['data']['status'] == true) {
          setState(() {
            visitData = data['data']['data'];
            isGpUpdated = data['data']['isGpUpdated'] ?? false;
            isLoading = false;
          });
        } else {
          setState(() {
            errorMessage = data['message'] ?? "Unknown error occurred.";
            isLoading = false;
          });
        }
      } else {
        setState(() {
          errorMessage = "Failed to fetch data. Please try again.";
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

  Future<void> updateVisitData() async {
    setState(() {
      isUpdating = true;
    });

    try {
      Position position = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.high);
      double lati = position.latitude;
      double longi = position.longitude;

      String? custId = await storage.read(key: "cust_id");
      String? token = await storage.read(key: "token");
      String? userId = await storage.read(key: "user_id");
      String? visitId = await storage.read(key: "visit_id");

      if (custId == null || token == null || userId == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Authentication data missing.")),
        );
        return;
      }

      String? gp_id = selectedGps;

      final url = Uri.parse("$baseUrl/update-visit-data");
      final response = await http.post(
        url,
        headers: {
          'X-App-Version': '2.1.1',
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'cust_id': custId,
          'user_id': userId,
          'lati': lati,
          'longi': longi,
          'customer_gps': gp_id,
          'visit_id': visitId,
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['success'] == true) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(data['message']),
              backgroundColor: Colors.green,
            ),
          );
          setState(() {
            isGpUpdated = true;
          });
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(data['message'] ?? "Update failed."),
              backgroundColor: Colors.red,
            ),
          );
        }
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Failed to update data."),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("An error occurred: $e"),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      setState(() {
        isUpdating = false;
      });
    }
  }

  Future<void> _showConfirmationDialog() async {
    await _loadVisitActivities();
    _notesController.clear();
    setState(() {
      _remarksError = false;
    });

    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext dialogContext) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setDialogState) {
            return AlertDialog(
              title: Text('Confirmation'),
              content: SingleChildScrollView(
                child: Form(
                  key: _formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (visitActivities.isNotEmpty) ...[
                        Text(
                          'Activities performed during visit:',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                        SizedBox(height: 8),
                        ...visitActivities
                            .map((activity) => Padding(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 4),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Icon(
                                        Icons.check_circle,
                                        color: Colors.green,
                                        size: 20,
                                      ),
                                      SizedBox(width: 8),
                                      Expanded(child: Text(activity)),
                                    ],
                                  ),
                                ))
                            .toList(),
                      ] else ...[
                        Text(
                          'No predefined activities recorded for this visit',
                          style: TextStyle(color: Colors.red),
                        ),
                      ],
                      SizedBox(height: 16),
                      Text(
                        'Add Remarks about the visit:',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      SizedBox(height: 8),
                      Container(
                        decoration: BoxDecoration(
                          border: Border.all(
                            color: _remarksError ? Colors.red : Colors.grey,
                          ),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: TextFormField(
                          controller: _notesController,
                          maxLines: 4,
                          decoration: InputDecoration(
                            hintText: 'Enter visit Remarks here...',
                            contentPadding: EdgeInsets.all(8),
                            border: InputBorder.none,
                            errorStyle:
                                TextStyle(height: 0), // Hide default error
                          ),
                          onChanged: (value) {
                            if (_remarksError && value.trim().isNotEmpty) {
                              setDialogState(() {
                                _remarksError = false;
                              });
                            }
                          },
                        ),
                      ),
                      if (_remarksError)
                        Padding(
                          padding: EdgeInsets.only(top: 4),
                          child: Text(
                            _remarksErrorMessage,
                            style: TextStyle(
                              color: Colors.red,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              actions: <Widget>[
                TextButton(
                  onPressed: () {
                    Navigator.of(context).pop();
                  },
                  child: Text(
                    'Cancel',
                    style: TextStyle(color: Color.fromARGB(255, 197, 76, 67)),
                  ),
                ),
                TextButton(
                  onPressed: () {
                    if (_notesController.text.trim().isEmpty) {
                      setDialogState(() {
                        _remarksError = true;
                      });
                    } else {
                      Navigator.of(context).pop();
                      endVisit();
                    }
                  },
                  child: Text(
                    'End Visit',
                    style: TextStyle(color: Color.fromARGB(255, 22, 126, 26)),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> endVisit() async {
    setState(() {
      isEndingVisit = true;
    });
    try {
      String? token = await storage.read(key: "token");
      String? userId = await storage.read(key: "user_id");
      String? visitId = await storage.read(key: "visit_id");

      if (token == null || userId == null || visitId == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Authentication data missing.")),
        );
        return;
      }

      Position position = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.high);
      double lati = position.latitude;
      double longi = position.longitude;

      final url = Uri.parse("$baseUrl/visit-end");

      final response = await http.post(
        url,
        headers: {
          'X-App-Version': '2.1.1',
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'user_id': userId,
          'lati': lati,
          'longi': longi,
          'visitId': int.parse(visitId),
          'remarks': _notesController.text.trim(),
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);

        print("end data ## $data");
        if (data['success'] == true && data['data']['status'] == true) {
          print("Visit activities before clearing: $visitActivities");
          await storage.delete(key: visitActivityKey);

          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(data['message']),
              backgroundColor: Colors.green,
            ),
          );
          await storage.delete(key: "visit_id");
          await storage.delete(key: "isVisited");
          await storage.delete(key: "isCustomerVisited");
          Navigator.pushReplacementNamed(context, 'Dashboard');
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(data['message'] ?? "Visit could not be ended."),
              backgroundColor: Colors.red,
            ),
          );
        }
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Failed to end visit. Please try again."),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("Something went wrong! Please try again. "),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      setState(() {
        isEndingVisit = false;
      });
    }
  }

  Future<void> showUpdateConfirmationDialog() async {
    bool? confirmUpdate = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Confirmation'),
        content: Text('Are you sure you want to update the visit data?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(
              'Cancel',
              style: TextStyle(color: Color.fromARGB(255, 197, 76, 67)),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(
              'Confirm',
              style: TextStyle(color: Color.fromARGB(255, 22, 126, 26)),
            ),
          ),
        ],
      ),
    );

    if (confirmUpdate == true) {
      await updateVisitData();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Visit Influencers',
          style: TextStyle(color: Colors.white),
        ),
        backgroundColor: Color(0xffDD2026),
        iconTheme: IconThemeData(color: Colors.white),
      ),
      drawer: const CustomDrawer(),
      body: SingleChildScrollView(
        child: isLoading
            ? Center(
                child: CircularProgressIndicator(
                  color: Color(0xffDD2026),
                ),
              )
            : errorMessage != null
                ? Center(child: Text(errorMessage!))
                : Container(
                    child: Padding(
                      padding: EdgeInsets.all(5.0),
                      child: SingleChildScrollView(
                        child: Column(
                          children: [
                            GestureDetector(
                              onTap: () {
                                setState(() {
                                  _isExpanded = !_isExpanded;
                                });
                              },
                              child: Card(
                                elevation: 8.0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10.0),
                                ),
                                child: Padding(
                                  padding: EdgeInsets.all(10.0),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          Expanded(
                                            child: Text(
                                              visitData?['customer_name'] ??
                                                  'N/A',
                                              style: TextStyle(
                                                fontSize: 16.0,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ),
                                          Icon(
                                            _isExpanded
                                                ? Icons.keyboard_arrow_up
                                                : Icons.keyboard_arrow_down,
                                            size: 30,
                                          ),
                                        ],
                                      ),
                                      if (_isExpanded) ...[
                                        SizedBox(height: 16.0),
                                        Row(
                                          children: [
                                            Text(
                                              "CUST ID: ",
                                              style: TextStyle(
                                                  fontSize: 16.0,
                                                  color: Colors.grey[700]),
                                            ),
                                            Text(
                                              visitData?['cust_erp_id'] ??
                                                  'N/A',
                                              style: TextStyle(
                                                  fontSize: 16.0,
                                                  color: Colors.black),
                                            ),
                                          ],
                                        ),
                                        SizedBox(height: 8.0),
                                        Row(
                                          children: [
                                            Text(
                                              "Contact: ",
                                              style: TextStyle(
                                                  fontSize: 16.0,
                                                  color: Colors.grey[700]),
                                            ),
                                            Text(
                                              visitData?['customer_contact'] ??
                                                  'N/A',
                                              style: TextStyle(
                                                  fontSize: 16.0,
                                                  color: Colors.black),
                                            ),
                                          ],
                                        ),
                                        SizedBox(height: 16.0),
                                        Align(
                                          alignment: Alignment.centerRight,
                                          child: Container(
                                            decoration: BoxDecoration(
                                              color: Colors.red,
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                            ),
                                            child: isEndingVisit
                                                ? Padding(
                                                    padding: EdgeInsets.all(8),
                                                    child: SizedBox(
                                                      width: 24,
                                                      height: 24,
                                                      child:
                                                          CircularProgressIndicator(
                                                        strokeWidth: 3,
                                                        color: Colors.white,
                                                      ),
                                                    ),
                                                  )
                                                : IconButton(
                                                    icon: Icon(
                                                      Icons.exit_to_app,
                                                      color: Colors.white,
                                                      size: 24,
                                                    ),
                                                    onPressed:
                                                        _showConfirmationDialog,
                                                    tooltip: 'End Visit',
                                                  ),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            SizedBox(height: 2.0),
                            Padding(
                              padding: EdgeInsets.all(5.0),
                              child: Card(
                                elevation: 8.0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(15.0),
                                ),
                                child: Container(
                                  width: double.infinity,
                                  child: Padding(
                                    padding: EdgeInsets.all(8.0),
                                    child: isGpUpdated
                                        ? Container(
                                            height: 550,
                                            child: LeadTabs(),
                                          )
                                        : InfluencerTask(
                                            selectedGps: selectedGps,
                                            onGpsSelected: (newValue) {
                                              setState(() {
                                                selectedGps = newValue;
                                              });
                                            },
                                            onUpdatePressed:
                                                showUpdateConfirmationDialog,
                                            isUpdating: isUpdating,
                                          ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
      ),
    );
  }
}





