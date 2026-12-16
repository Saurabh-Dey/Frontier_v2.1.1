import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:geolocator/geolocator.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:test/screens/NewCustomerViewDetails.dart';
import 'package:test/screens/NewCustomerVisitDetails.dart';
import 'package:test/screens/NewCustomerVisitForm.dart';
import 'package:test/screens/NewInfluencersVisitForm.dart';
import 'package:test/config/url.dart';

class NewCustomerList extends StatefulWidget {
  @override
  _NewCustomerListState createState() => _NewCustomerListState();
}

class _NewCustomerListState extends State<NewCustomerList>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final _storage = FlutterSecureStorage();

  List<Map<String, dynamic>> customers = [];
  List<Map<String, dynamic>> influencers = [];
  List<Map<String, dynamic>> filteredCustomers = [];
  List<Map<String, dynamic>> filteredInfluencers = [];
  List<dynamic> teamMembers = [];
  bool isLoading = true;
  String searchQuery = "";

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    fetchData();
  }

  Future<void> fetchData() async {
    try {
      final token = await _storage.read(key: 'token');
      final userId = await _storage.read(key: 'user_id');
      print("USER_ID $userId");

      if (token != null && userId != null) {
        final response = await http.post(
          Uri.parse('$baseUrl/view-new-customer-list'),
          headers: {
          'X-App-Version': '2.1.1',
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json', // important for JSON payload
          },
          body: json.encode({'user_id': userId}), // pass userId as JSON
        );

        if (response.statusCode == 200) {
          final responseData = json.decode(response.body);
          print("newCustomerList response ## $responseData");

          if (responseData['success'] && responseData['data']['status']) {
            setState(() {
              customers = List<Map<String, dynamic>>.from(
                  responseData['data']['customers']);
              influencers = List<Map<String, dynamic>>.from(
                  responseData['data']['influencerss']);
              filteredCustomers = customers;
              filteredInfluencers = influencers;
              isLoading = false;
            });
          } else {
            showError(responseData['message']);
          }
        } else {
          showError('Failed to fetch data.');
        }
      } else {
        showError('Token or user ID is missing.');
      }
    } catch (error) {
      showError(error.toString());
    }
  }

  void showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
    setState(() {
      isLoading = false;
    });
  }

  void filterData(String query) {
    setState(() {
      searchQuery = query;
      filteredCustomers = customers.where((customer) {
        final name = customer['customer_name']?.toLowerCase() ?? '';
        final contact = customer['contact']?.toLowerCase() ?? '';
        final custType = customer['cust_type']?.toLowerCase() ?? '';
        return name.contains(query.toLowerCase()) ||
            contact.contains(query.toLowerCase()) ||
            custType.contains(query.toLowerCase());
      }).toList();

      filteredInfluencers = influencers.where((influencer) {
        final name = influencer['customer_name']?.toLowerCase() ?? '';
        final contact = influencer['contact']?.toLowerCase() ?? '';
        final custType = influencer['cust_type']?.toLowerCase() ?? '';
        return name.contains(query.toLowerCase()) ||
            contact.contains(query.toLowerCase()) ||
            custType.contains(query.toLowerCase());
      }).toList();
    });
  }

  // New method to get current location
  Future<Position> _getCurrentLocation() async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      throw 'Location services are disabled';
    }

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        throw 'Location permissions are denied';
      }
    }

    if (permission == LocationPermission.deniedForever) {
      throw 'Location permissions are permanently denied';
    }

    return await Geolocator.getCurrentPosition();
  }

  // New method to start a visit
  Future<String?> _startVisit(String prospectId, String visitWith) async {
    try {
      visitWith = visitWith.isEmpty ? "0" : visitWith;
      print("VISIT WITH ## $visitWith");

      Position position = await _getCurrentLocation();
      String? userId = await _storage.read(key: "user_id");
      String? token = await _storage.read(key: "token");

      if (userId == null || token == null) {
        throw 'User is not authenticated';
      }

      if (prospectId.isEmpty) {
        throw 'Prospect ID is required';
      }

      final response = await http.post(
        Uri.parse('$baseUrl/visit-start'),
        headers: {
          'X-App-Version': '2.1.1',
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode(
          {
            'lati': position.latitude.toString(),
            'longi': position.longitude.toString(),
            'cust_id': prospectId,
            'user_id': userId,
            'visit_with': visitWith,
            'visit_type': 2
          },
        ),
      );

      print('Request body###: ${jsonEncode({
            'lati': position.latitude.toString(),
            'longi': position.longitude.toString(),
            'cust_id': prospectId,
            'user_id': userId,
            'visit_with': visitWith,
            'visit_type': 2
          })}');

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        print('API Response visit start##: $data');

        if (data['success'] == true && data['data']['status'] == true) {
          final rawVisitId = data['data']['visit_id'] ??
              data['data']['visitId'] ??
              data['data']['id'];

          await _storage.write(
            key: "isVisited",
            value: "true",
          );

          // Show success message in a Snackbar
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(data['message']),
              backgroundColor: Colors.green,
              duration: Duration(seconds: 3),
            ),
          );
          return rawVisitId?.toString();
        } else {
          throw data['message'] ?? 'Failed to start visit';
        }
      } else {
        print('Response body: ${response.body}');
        throw 'Failed to start visit: ${response.statusCode}';
      }
    } catch (e) {
      print('Error in _startVisit: $e');

      // Show error message in a Snackbar
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString()),
          backgroundColor: Colors.red,
          duration: Duration(seconds: 3),
        ),
      );
      throw e;
    }
  }

  // New method to show visit confirmation dialog with team members selection
  Future<bool?> showVisitConfirmationDialog(BuildContext context) async {
    // Fetch team members first
    try {
      String? userId = await _storage.read(key: "user_id");
      String? token = await _storage.read(key: "token");

      if (userId == null || token == null) {
        throw 'User is not authenticated';
      }

      final response = await http.post(
        Uri.parse('$baseUrl/visit-with'),
        headers: {
          'X-App-Version': '2.1.1',
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'user_id': userId,
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['success'] == true) {
          teamMembers = data['data']
              .map((member) => {
                    ...member,
                    'isSelected': false,
                  })
              .toList();
        } else {
          throw data['message'] ?? 'Failed to fetch team members';
        }
      } else {
        throw 'Failed to fetch team members';
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: Colors.red,
          content: Text('$e'),
        ),
      );
      return false;
    }

    // Show the dialog after fetching team members
    return showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return Container(
          child: AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16.0), // Rounded corners
            ),
            backgroundColor: Colors.white,
            title: Text(
              'Confirmation',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Colors.black87,
              ),
            ),
            content: StatefulBuilder(
              builder: (BuildContext context, StateSetter setState) {
                return Container(
                  width: MediaQuery.of(context).size.width *
                      0.8, // 80% of screen width
                  height: MediaQuery.of(context).size.height *
                      0.6, // 60% of screen height
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        Colors.white,
                        Colors.grey[200]!
                      ], // Subtle gradient
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                    ),
                    borderRadius: BorderRadius.circular(16.0),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Are you sure you wish to visit this prospect?',
                        style: TextStyle(
                          fontSize: 16,
                          color: Colors.black87,
                        ),
                      ),
                      SizedBox(height: 16),
                      Text(
                        'Visit with',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: Colors.black87,
                        ),
                      ),
                      Expanded(
                        child: teamMembers.isEmpty
                            ? Center(
                                child: Text(
                                  'No team member available now',
                                  style: TextStyle(
                                    color: Colors.grey,
                                    fontSize: 14,
                                  ),
                                ),
                              )
                            : ListView.builder(
                                shrinkWrap: true,
                                itemCount: teamMembers.length,
                                itemBuilder: (context, index) {
                                  final member = teamMembers[index];
                                  return CheckboxListTile(
                                    title: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          member['employee'],
                                          style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            color: Colors.black87,
                                          ),
                                        ),
                                        Text(
                                          '${member['emp_id'] ?? 'No ID'}',
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: Colors.grey[600],
                                          ),
                                        ),
                                      ],
                                    ),
                                    activeColor: Colors.teal,
                                    checkColor: Colors.white,
                                    value: member['isSelected'],
                                    onChanged: (bool? value) {
                                      setState(() {
                                        member['isSelected'] = value;
                                      });
                                    },
                                    controlAffinity:
                                        ListTileControlAffinity.leading,
                                  );
                                },
                              ),
                      ),
                    ],
                  ),
                );
              },
            ),
            actionsPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text(
                  'Cancel',
                  style: TextStyle(
                    color: Colors.redAccent,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              TextButton(
                onPressed: () {
                  List<Map<String, dynamic>> selectedMembers = teamMembers
                      .where((member) => member['isSelected'] == true)
                      .map((member) => {
                            'user_id': member['user_id'],
                            'employee': member['employee'],
                            'emp_id': member['emp_id']
                          })
                      .toList();

                  print('Selected members: $selectedMembers');
                  Navigator.of(context).pop(true);
                },
                child: const Text(
                  'Yes',
                  style: TextStyle(
                    color: Colors.teal,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget buildSearchBar() {
    return Padding(
      padding: const EdgeInsets.all(10.0),
      child: TextField(
        decoration: InputDecoration(
          hintText: 'Search by name, contact, or cust. type',
          filled: true,
          fillColor: Colors.white,
          contentPadding: EdgeInsets.symmetric(vertical: 16.0),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(30.0), // Rounded corners
            borderSide: BorderSide(color: Colors.black), // Black border
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(30.0),
            borderSide: BorderSide(color: Colors.black),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(30.0),
            borderSide: BorderSide(color: Colors.black, width: 2),
          ),
          prefixIcon: Icon(Icons.search, color: Colors.black),
        ),
        onChanged: filterData,
      ),
    );
  }

  Widget buildList(List<Map<String, dynamic>> data, bool isCustomers) {
    return ListView.builder(
      itemCount: data.length,
      itemBuilder: (context, index) {
        final item = data[index];
        return Card(
          // margin: EdgeInsets.symmetric(vertical: 8, horizontal: 16),
          margin: EdgeInsets.fromLTRB(12.0, 5, 12, 5),
          elevation: 8.0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15.0),
          ),
          child: Theme(
            data: ThemeData(dividerColor: Colors.transparent),
            child: ExpansionTile(
              title: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item['customer_firm'] ?? 'N/A',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  Text(
                    'Contact: ${item['contact'] ?? 'N/A'}',
                    style: TextStyle(fontSize: 14),
                  ),
                  Text(
                    '${item['cust_type'] ?? 'N/A'}',
                    style: TextStyle(fontSize: 14, color: Colors.grey[600]),
                  ),
                ],
              ),
              children: [
                Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      ElevatedButton(
                        onPressed: () async {
                          try {
                            // Show confirmation dialog and get result
                            bool? confirmed =
                                await showVisitConfirmationDialog(context);

                            if (confirmed == true) {
                              // Show loading indicator
                              showDialog(
                                context: context,
                                barrierDismissible: false,
                                builder: (BuildContext context) {
                                  return Center(
                                    child: CircularProgressIndicator(
                                      color: Color(0xffDD2026),
                                    ),
                                  );
                                },
                              );

                              // Get selected team members
                              var selectedMembers = teamMembers
                                  .where(
                                      (member) => member['isSelected'] == true)
                                  .toList();

                              String visitWith = selectedMembers
                                  .map((member) {
                                    var userId = member['user_id'];
                                    if (userId == null) return '';
                                    return userId.toString().trim();
                                  })
                                  .where((id) => id.isNotEmpty)
                                  .join(',');

                              print('Selected members: $selectedMembers');
                              print('Visit with string: $visitWith');

                              final visitId = await _startVisit(
                                item['prospective_id']?.toString()?.trim() ??
                                    '',
                                visitWith,
                              );

                              // Hide loading indicator
                              Navigator.of(context).pop();

                              // Save data to storage
                              await _storage.write(
                                key: "prospect_id",
                                value: item['prospective_id'].toString(),
                              );

                              await _storage.write(
                                key: "isCustomerVisited",
                                value: "4",
                              );

                              // Navigate to appropriate form based on tab
                              if (isCustomers) {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (context) =>
                                        NewCustomerVisitDetails(
                                      prospectId: item['prospective_id'],
                                      visitId: visitId,
                                    ),
                                  ),
                                );
                              } else {
                                // Navigate to visit form for influencers
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (context) =>
                                        NewCustomerVisitDetails(
                                      prospectId: item['prospective_id'],
                                      visitId: visitId,
                                    ),
                                  ),
                                );
                              }
                            }
                          } catch (e) {
                            // Hide loading indicator if still showing
                            Navigator.of(context, rootNavigator: true).pop();

                            // Show error message
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                backgroundColor: Colors.red,
                                content: Text('$e'),
                              ),
                            );
                          }
                        },
                        child: Text(
                          'Visit',
                          style: TextStyle(color: Colors.green),
                        ),
                      ),
                      ElevatedButton(
                        onPressed: () {
                          // Navigate to View Details screen
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => NewCustomerViewDetails(
                                prospectId: item['prospective_id'],
                                customerId: '',
                              ),
                            ),
                          );
                        },
                        child: Text(
                          'View Details',
                          style: TextStyle(color: Colors.blue),
                        ),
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

  Widget buildTabButton() {
    return Positioned(
      bottom: 16,
      right: 16,
      child: FloatingActionButton(
        onPressed: () async {
          if (_tabController.index == 0) {
            final shouldRefresh = await Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => NewCustomerVisitForm()),
            );

            if (shouldRefresh == true) {
              fetchData(); // This will refresh your data
            }
          } else {
            final shouldRefresh = await Navigator.push(
              context,
              MaterialPageRoute(
                  builder: (context) => NewInfluencersVisitForm()),
            );

            if (shouldRefresh == true) {
              fetchData(); // This will refresh your data for influencers too
            }
          }
        },
        backgroundColor: Color(0xffDD2026),
        child: SvgPicture.asset(
          'assets/user-plus.svg',
          height: 24.0,
          width: 24.0,
          color: Colors.white,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Prospective Customers',
          style: TextStyle(color: Colors.white),
        ),
        centerTitle: true,
        backgroundColor: Color(0xffDD2026),
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () {
            Navigator.pop(context);
          },
        ),
        bottom: TabBar(
          controller: _tabController,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          indicatorColor: Colors.white,
          tabs: [
            Tab(
              icon: Icon(Icons.person_outline_rounded, color: Colors.white),
              text: 'Customers',
            ),
            Tab(
              icon: Icon(Icons.group_outlined, color: Colors.white),
              text: 'Influencers',
            ),
          ],
        ),
      ),
      body: isLoading
          ? Center(
              child: CircularProgressIndicator(
              color: Color(0xffDD2026),
            ))
          : Container(
              color: Colors.green,
              child: Stack(
                children: [
                  Column(
                    children: [
                      buildSearchBar(),
                      Expanded(
                        child: TabBarView(
                          controller: _tabController,
                          children: [
                            buildList(filteredCustomers, true),
                            buildList(filteredInfluencers, false),
                          ],
                        ),
                      ),
                    ],
                  ),
                  buildTabButton(),
                ],
              ),
            ),
    );
  }
}
