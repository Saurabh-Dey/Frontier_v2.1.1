import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:test/screens/EmployeeDetails/user_details.dart';
import 'dart:convert';
import '../config/url.dart';

class GPSSelectionScreen extends StatefulWidget {
  final Map<String, dynamic>? userData;
  final dynamic pjpId;

  const GPSSelectionScreen({
    super.key,
    required this.userData,
    required this.pjpId,
  });

  @override
  _GPSSelectionScreenState createState() => _GPSSelectionScreenState();
}

class _GPSSelectionScreenState extends State<GPSSelectionScreen> {
  bool _isLoading = false;
  List<dynamic> _zones = [];
  List<dynamic> _gpDetails = [];
  String _date = '';
  Map<String, bool> _selectedGps = {};
  Map<String, bool> _tempSelectedGps = {};
  String? _empId;

  // Function to make the POST API call
  Future<void> _makePostRequest() async {
    final String? pjpId = widget.pjpId?.toString();
    print("### pjpId ## in GPSSelectionScreen $pjpId");
    if (pjpId == null) {
      print('Error: PJP ID is missing');
      return;
    }

    // Get the token from secure storage
    const storage = FlutterSecureStorage();
    final token = await storage.read(key: 'token');
    if (token == null) {
      print('Error: Token is missing');
      return;
    }

    final url = Uri.parse('$baseUrl/add-more-pjp');

    // Prepare the body of the request
    final body = json.encode({
      'pjp_id': pjpId,
    });

    // Set headers for the request
    final headers = {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $token',
      'X-App-Version': '2.1.1',

    };

    setState(() {
      _isLoading = true;
    });

    try {
      final response = await http.post(
        url,
        headers: headers,
        body: body);

      if (response.statusCode == 200) {
        final data = json.decode(response.body);

        print("RESPONSE DATA for add more pjp _makePostRequest ## $data");
        if (data['success'] == true) {
          setState(() {
            // Fetch emp_id from response data and store it
            _empId = data['data']['emp_id'].toString(); // Store emp_id
            _gpDetails = data['data']['data']['gp_details'];
            _date = data['data']['date'];
            _isLoading = false;
            // Initialize _selectedGps with existing GP details
            _selectedGps = {for (var item in _gpDetails) item['gp_name']: true};
          });

          print("GP_DETAILS ### $_gpDetails");
          print("SELECTED_GP_DETAILS ### $_selectedGps");
        } else {
          setState(() {
            _isLoading = false;
          });
          print('Failed to fetch details: ${data['message']}');
          ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Failed to fetch GPS details')));
        }
      } else {
        setState(() {
          _isLoading = false;
        });
        print('Failed to add PJP: ${response.statusCode}');
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Failed to add PJP details')));
      }
    } catch (e) {
      setState(() {
        _isLoading = false;
      });
      print('Error: $e');
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('An error occurred while making the request')));
    }
  }

  // Function to fetch token and make the POST API call for "fetch blocks with gps"
  Future<void> _fetchZones() async {
    const storage = FlutterSecureStorage();
    final token = await storage.read(key: 'token');
    final userId = await storage.read(key: 'user_id');

    if (token == null || userId == null) {
      print('Error: Missing token or user ID');
      return;
    }

    final url = Uri.parse('$baseUrl/fetchblock');

    final body = json.encode({'user_id': userId});
    final headers = {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $token',
    };

    setState(() {
      _isLoading = true;
    });

    try {
      final response = await http.post(url, headers: headers, body: body);
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true) {
          setState(() {
            _zones = data['data'];
            _isLoading = false;

            // Initialize _tempSelectedGps with the same state as _selectedGps when zones are fetched
            _tempSelectedGps = Map.from(_selectedGps);
          });
        } else {
          setState(() {
            _isLoading = false;
          });
          print('Failed to fetch zones: ${data['message']}');
        }
      } else {
        setState(() {
          _isLoading = false;
        });
        print('Failed to fetch zones: ${response.statusCode}');
      }
    } catch (e) {
      setState(() {
        _isLoading = false;
      });
      print('Error: $e');
    }
  }

  void _showZoneModal() {
    // Reset temporary selection to current selection before opening modal
    _tempSelectedGps = Map.from(_selectedGps);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (context) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setModalState) {
            return DraggableScrollableSheet(
              expand: false,
              initialChildSize: 0.7,
              maxChildSize: 0.95,
              minChildSize: 0.5,
              builder: (_, controller) {
                return Column(
                  children: [
                    Expanded(
                      child: SingleChildScrollView(
                        controller: controller,
                        child: Padding(
                          padding: const EdgeInsets.all(16.0),
                          child: Column(
                            children: [
                              const Text(
                                'Select GP Names',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 10),
                              ..._zones.map((zone) {
                                return ExpansionTile(
                                  leading: const Icon(
                                    Icons.location_on,
                                    color: Color(0xffDD2026),
                                  ),
                                  title: Text(
                                    zone['zone_name'],
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  children: [
                                    ...zone['gps'].map<Widget>((gp) {
                                      return ListTile(
                                        title: Text(gp['gp_name']),
                                        trailing: Checkbox(
                                          activeColor: const Color(0xffDD2026),
                                          value:
                                              _tempSelectedGps[gp['gp_name']] ??
                                                  false,
                                          onChanged: (bool? value) {
                                            setModalState(() {
                                              _tempSelectedGps[gp['gp_name']] =
                                                  value!;
                                            });
                                          },
                                        ),
                                      );
                                    }).toList(),
                                  ],
                                );
                              }),
                            ],
                          ),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: ElevatedButton(
                        onPressed: () {
                          // Find and append newly selected GP details
                          List<dynamic> newlySelectedGpDetails = [];

                          // Iterate through _tempSelectedGps
                          _tempSelectedGps.forEach((gpName, isSelected) {
                            if (isSelected &&
                                !_selectedGps.containsKey(gpName)) {
                              // Find the GP details for the newly selected GP
                              final gpDetail = _zones
                                  .expand((zone) => zone['gps'])
                                  .firstWhere((gp) => gp['gp_name'] == gpName,
                                      orElse: () => null);

                              if (gpDetail != null) {
                                // Append the new GP detail to _gpDetails
                                _gpDetails.add(gpDetail);
                                newlySelectedGpDetails.add(gpDetail);
                              }
                            }
                          });

                          // Update the main _selectedGps with the temporary selection
                          setState(() {
                            _selectedGps = Map.from(_tempSelectedGps);
                          });

                          // Print newly added GP details for debugging
                          print(
                              "Newly Added GP Details: $newlySelectedGpDetails");

                          Navigator.pop(context); // Close the modal
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.black,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 30, vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        child: const Text(
                          'Add',
                          style: TextStyle(
                            fontSize: 16,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            );
          },
        );
      },
    );
  }

// with confirmation dialog code (added on 18.12.24    18_33_pm)
  Future<void> _approveSelection() async {
    // Show confirmation dialog
    bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Confirmation'),
          content: const Text('Are you sure you want to approve? '),
          actions: <Widget>[
            TextButton(
              child: const Text('Cancel',
                  style: TextStyle(color: Color.fromARGB(255, 197, 76, 67))),
              onPressed: () {
                Navigator.of(context).pop(false);
              },
            ),
            TextButton(
              style: TextButton.styleFrom(
                backgroundColor: Colors.transparent,
              ),
              child: const Text(
                'Approve',
                style: TextStyle(color: Color.fromARGB(255, 22, 126, 26)),
              ),
              onPressed: () {
                Navigator.of(context).pop(true);
              },
            ),
          ],
        );
      },
    );

    // Only proceed if user confirmed
    if (confirmed != true) return;

    // Rest of the existing _approveSelection method remains the same
    final String? pjpId = widget.pjpId?.toString();

    if (pjpId == null) {
      print('Error: PJP ID is missing');
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('PJP ID is missing')),
      );
      return;
    }

    List<String> selectedGpIds = [];
    List<dynamic> selectedGpDetails = [];

    _selectedGps.forEach((gpName, isSelected) {
      if (isSelected) {
        final gpDetail = _gpDetails.firstWhere((gp) => gp['gp_name'] == gpName,
            orElse: () => null);

        if (gpDetail != null) {
          selectedGpIds.add(gpDetail['gp_id'].toString());
          selectedGpDetails.add(gpDetail);
        }
      }
    });

    String gpIdsString = selectedGpIds.join(',');
    print('Approved GP IDs: $gpIdsString');
    print('Approved GP Details: $selectedGpDetails');

    const storage = FlutterSecureStorage();
    final token = await storage.read(key: 'token');
    if (token == null) {
      print('Error: Token is missing');
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Authentication token is missing')),
      );
      return;
    }

    final url = Uri.parse('$baseUrl/approved-pjp');

    final body = json.encode({
      'pjp_id': pjpId,
      'pjp_data': gpIdsString,
    });

    final headers = {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $token',
    };

    setState(() {
      _isLoading = true;
    });

    try {
      final response = await http.post(
        url,
        headers: headers,
        body: body);

      if (response.statusCode == 200) {
        final data = json.decode(response.body);

        setState(() {
          _isLoading = false;
        });

        if (data['success'] == true) {
          final status = data['data']['status'];
          final message = data['message'] ?? 'Operation completed';

          if (status == true) {
            // Now navigate to the next screen and pass the emp_id as userId
            print('Emp ID: $_empId'); // Display the emp_id
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(
                builder: (context) => UserDetails(
                  userId:
                      _empId!, // Pass the emp_id to the next screen as userId
                ),
              ),
            );
          } else {
            // Handle unsuccessful status
            print('Failed to approve PJP: $message');
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(message),
                backgroundColor: Colors.red,
              ),
            );
          }
        } else {
          print('Failed to approve PJP: ${data['message']}');
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(data['message']),
              backgroundColor: Colors.red,
            ),
          );
        }
      } else {
        setState(() {
          _isLoading = false;
        });
        print('Failed to approve PJP: ${response.statusCode}');
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Failed to approve PJP'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      setState(() {
        _isLoading = false;
      });
      print('Error: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('An error occurred while making the request'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  void initState() {
    super.initState();
    _makePostRequest();
    _fetchZones();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        iconTheme: const IconThemeData(color: Colors.white),
        centerTitle: true,
        title: const Text(
          'Team Pjp',
          style: TextStyle(color: Colors.white),
        ),
        backgroundColor: const Color(0xffDD2026),
        elevation: 4,
      ),
      body: Center(
        child: _isLoading
            ? const CircularProgressIndicator(
                valueColor: AlwaysStoppedAnimation<Color>(Color(0xffDD2026)),
              )
            : Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Display the Date at the top
                    Text(
                      'Date: $_date',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Card showing all GP names with checkboxes - Now with scrollable content
                    Expanded(
                      child: Card(
                        elevation: 4,
                        margin: const EdgeInsets.symmetric(vertical: 8.0),
                        // color: Colors.amber,
                        child: Padding(
                          padding: const EdgeInsets.all(12.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Selected GPS Names:',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 8),
                              // Scrollable list of selected GP names
                              Expanded(
                                child: ListView.builder(
                                  itemCount: _selectedGps.entries
                                      .where((entry) => entry.value)
                                      .length,
                                  itemBuilder: (context, index) {
                                    final entry = _selectedGps.entries
                                        .where((entry) => entry.value)
                                        .elementAt(index);

                                    return Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Expanded(
                                          child: Text(
                                            entry.key,
                                            style:
                                                const TextStyle(fontSize: 16),
                                          ),
                                        ),
                                        Checkbox(
                                          activeColor: const Color(
                                              0xffDD2026), // Selected color
                                          checkColor:
                                              Colors.white, // Checkmark color
                                          side: const BorderSide(
                                              color: Color(0xffDD2026)),
                                          value: true,
                                          onChanged: (bool? value) {
                                            setState(() {
                                              _selectedGps[entry.key] = value!;
                                            });
                                          },
                                        ),
                                      ],
                                    );
                                  },
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    // Approved button
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 16.0),
                      child: Center(
                        child: ElevatedButton(
                          onPressed: _approveSelection,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.black, // Button color
                            padding: const EdgeInsets.symmetric(
                                horizontal: 30, vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          child: const Text(
                            'Approved',
                            style: TextStyle(
                              fontSize: 16,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
      ),
      floatingActionButton: Padding(
        padding: const EdgeInsets.only(
            bottom: 16.0, right: 16.0), // Position at bottom-right corner
        child: Tooltip(
          message: "Add more PJP", // Tooltip text
          child: FloatingActionButton(
            onPressed: _showZoneModal,
            backgroundColor: Colors.green, // Set button color to green
            shape: const CircleBorder(), // Ensures a circular button
            child: const Icon(Icons.add, color: Colors.white),
          ),
        ),
      ),
    );
  }
}
