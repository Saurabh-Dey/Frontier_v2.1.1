import 'package:flutter/material.dart';
import 'package:dropdown_button2/dropdown_button2.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:intl/intl.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:test/config/url.dart';

class AddMeeting extends StatefulWidget {
  const AddMeeting({super.key});

  @override
  State<AddMeeting> createState() => _AddMeetingState();
}

class _AddMeetingState extends State<AddMeeting>
    with SingleTickerProviderStateMixin {
  String? selectedMeetingType;
  int? selectedMeetingTypeId;
  DateTime? selectedDateTime;
  Map<String, dynamic>? selectedDealer;
  final TextEditingController locationController = TextEditingController();
  final FlutterSecureStorage _secureStorage = const FlutterSecureStorage();

  List<Map<String, dynamic>> allDealers = [];
  List<Map<String, dynamic>> filteredDealers = [];
  List<Map<String, dynamic>> allMeetingTypes = [];
  List<Map<String, dynamic>> filteredMeetingTypes = [];
  bool isLoading = false;
  bool isLoadingMeetingTypes = false;
  String? errorMessage;
  TextEditingController searchController = TextEditingController();
  String filterType = 'All';

  // Customer related state variables
  int? selectedMeetingActualId;
  List<Map<String, dynamic>> existingCustomers = [];
  List<Map<String, dynamic>> prospectiveCustomers = [];
  List<Map<String, dynamic>> selectedCustomers = [];
  bool isLoadingAllCustomers = false;

  // NEW: Search controller for customer modal
  TextEditingController customerSearchController = TextEditingController();

  // NEW: Tab controller for customer modal
  late TabController _tabController;
  int _currentTabIndex = 0;

  String meetingEventType = 'Meetings';

  @override
  void initState() {
    super.initState();
    // Initialize tab controller
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(() {
      setState(() {
        _currentTabIndex = _tabController.index;
      });
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      fetchDealersAndMeetingTypes();
    });
  }

  @override
  void dispose() {
    locationController.dispose();
    searchController.dispose();
    customerSearchController.dispose();
    _tabController.dispose(); // Dispose tab controller
    super.dispose();
  }

  // MODIFIED: Multi-select customer modal with TAB VIEW
  void _showMultiSelectCustomerModal(BuildContext context) {
    if (isLoadingAllCustomers) {
      showModalBottomSheet(
        context: context,
        backgroundColor: Colors.transparent,
        builder: (context) => Container(
          height: MediaQuery.of(context).size.height * 0.5,
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.only(
              topLeft: Radius.circular(20),
              topRight: Radius.circular(20),
            ),
          ),
          child: const Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                CircularProgressIndicator(),
                SizedBox(height: 20),
                Text('Loading customers...'),
              ],
            ),
          ),
        ),
      );
      return;
    }

    // Create a temporary list to track selections in the modal
    List<Map<String, dynamic>> tempSelectedCustomers =
        List.from(selectedCustomers);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            // Helper function to get filtered customers based on search and current tab
            List<Map<String, dynamic>> getCurrentTabCustomers() {
              final searchTerm =
                  customerSearchController.text.trim().toLowerCase();

              if (_currentTabIndex == 0) {
                // Existing customers tab
                if (searchTerm.isEmpty) {
                  return existingCustomers;
                }
                return existingCustomers.where((customer) {
                  final name =
                      customer['customer_name']?.toString().toLowerCase() ?? '';
                  final contact =
                      customer['contact']?.toString().toLowerCase() ?? '';
                  return name.contains(searchTerm) ||
                      contact.contains(searchTerm);
                }).toList();
              } else {
                // Prospective customers tab
                if (searchTerm.isEmpty) {
                  return prospectiveCustomers;
                }
                return prospectiveCustomers.where((customer) {
                  final name =
                      customer['customer_name']?.toString().toLowerCase() ?? '';
                  final contact =
                      customer['contact']?.toString().toLowerCase() ?? '';
                  return name.contains(searchTerm) ||
                      contact.contains(searchTerm);
                }).toList();
              }
            }

            final currentTabCustomers = getCurrentTabCustomers();

            return Container(
              height: MediaQuery.of(context).size.height * 0.85,
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(20),
                  topRight: Radius.circular(20),
                ),
              ),
              child: Column(
                children: [
                  // Modal Header
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: const BorderRadius.only(
                        topLeft: Radius.circular(20),
                        topRight: Radius.circular(20),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.05),
                          blurRadius: 5,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Column(
                      children: [
                        Container(
                          width: 40,
                          height: 4,
                          decoration: BoxDecoration(
                            color: Colors.grey[300],
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Select Customers',
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            IconButton(
                              onPressed: () => Navigator.pop(context),
                              icon: const Icon(Icons.close),
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),

                        // Search Bar for customers
                        Container(
                          margin: const EdgeInsets.only(top: 10),
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          decoration: BoxDecoration(
                            color: Colors.grey[100],
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.search, color: Colors.grey),
                              const SizedBox(width: 8),
                              Expanded(
                                child: TextField(
                                  controller: customerSearchController,
                                  decoration: InputDecoration(
                                    hintText: 'Search by name or contact...',
                                    border: InputBorder.none,
                                    contentPadding: const EdgeInsets.symmetric(
                                        vertical: 12),
                                  ),
                                  onChanged: (value) {
                                    setModalState(() {});
                                  },
                                ),
                              ),
                              if (customerSearchController.text.isNotEmpty)
                                IconButton(
                                  icon: const Icon(Icons.clear, size: 20),
                                  onPressed: () {
                                    setModalState(() {
                                      customerSearchController.clear();
                                    });
                                  },
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints(),
                                ),
                            ],
                          ),
                        ),

                        // Selected count
                        Container(
                          margin: const EdgeInsets.only(top: 10),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.blue.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.check_circle,
                                size: 18,
                                color: Colors.blue,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                '${tempSelectedCustomers.length} selected',
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500,
                                  color: Colors.blue,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  // NEW: Tab Bar
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.05),
                          blurRadius: 5,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: TabBar(
                      controller: _tabController,
                      labelColor: Colors.red,
                      unselectedLabelColor: Colors.grey[600],
                      indicatorColor: Colors.red,
                      indicatorWeight: 3,
                      indicatorSize: TabBarIndicatorSize.label,
                      labelStyle: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                      ),
                      unselectedLabelStyle: const TextStyle(
                        fontWeight: FontWeight.w500,
                        fontSize: 14,
                      ),
                      tabs: [
                        Tab(
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.store_rounded,
                                size: 18,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'Existing (${existingCustomers.length})',
                              ),
                            ],
                          ),
                        ),
                        Tab(
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.person_add_rounded,
                                size: 18,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'Prospective (${prospectiveCustomers.length})',
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  // Results count for search
                  if (customerSearchController.text.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 20, vertical: 8),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Found ${currentTabCustomers.length} ${_currentTabIndex == 0 ? 'existing' : 'prospective'} customers',
                            style: TextStyle(
                              fontSize: 14,
                              color: Colors.grey[600],
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          TextButton(
                            onPressed: () {
                              setModalState(() {
                                customerSearchController.clear();
                              });
                            },
                            child: const Text('Clear search'),
                            style: TextButton.styleFrom(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 8),
                            ),
                          ),
                        ],
                      ),
                    ),

                  // Customer List in Tab View
                  Expanded(
                    child: TabBarView(
                      controller: _tabController,
                      children: [
                        // Existing Customers Tab
                        _buildCustomerTabContent(
                          currentCustomers: _currentTabIndex == 0
                              ? currentTabCustomers
                              : existingCustomers,
                          tempSelectedCustomers: tempSelectedCustomers,
                          setModalState: setModalState,
                          customerType: 'existing',
                          emptyMessage: 'No existing customers found',
                        ),

                        // Prospective Customers Tab
                        _buildCustomerTabContent(
                          currentCustomers: _currentTabIndex == 1
                              ? currentTabCustomers
                              : prospectiveCustomers,
                          tempSelectedCustomers: tempSelectedCustomers,
                          setModalState: setModalState,
                          customerType: 'prospective',
                          emptyMessage: 'No prospective customers found',
                        ),
                      ],
                    ),
                  ),

                  // Bottom Action Buttons
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.05),
                          blurRadius: 5,
                          offset: const Offset(0, -2),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () {
                              setModalState(() {
                                tempSelectedCustomers.clear();
                              });
                            },
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 15),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            child: const Text('Clear All'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          flex: 2,
                          child: ElevatedButton(
                            onPressed: () {
                              setState(() {
                                selectedCustomers = tempSelectedCustomers;
                              });
                              Navigator.pop(context);
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.red,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 15),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            child: Text(
                              'Confirm (${tempSelectedCustomers.length})',
                              style:
                                  const TextStyle(fontWeight: FontWeight.w600),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  // Helper widget for tab content
  Widget _buildCustomerTabContent({
    required List<Map<String, dynamic>> currentCustomers,
    required List<Map<String, dynamic>> tempSelectedCustomers,
    required Function setModalState,
    required String customerType,
    required String emptyMessage,
  }) {
    if (currentCustomers.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 40),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              customerType == 'existing'
                  ? Icons.store_rounded
                  : Icons.person_add_rounded,
              size: 60,
              color: Colors.grey[300],
            ),
            const SizedBox(height: 16),
            Text(
              customerSearchController.text.isNotEmpty
                  ? emptyMessage
                  : 'No ${customerType} customers available',
              style: const TextStyle(
                fontSize: 16,
                color: Colors.grey,
              ),
            ),
            if (customerSearchController.text.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: TextButton(
                  onPressed: () {
                    setModalState(() {
                      customerSearchController.clear();
                    });
                  },
                  child: const Text('Clear search'),
                ),
              ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: currentCustomers.length,
      itemBuilder: (context, index) {
        final customer = currentCustomers[index];
        final isSelected = tempSelectedCustomers.any(
          (c) => c['id'] == customer['id'] && c['type'] == customer['type'],
        );
        return _buildCustomerCheckboxItem(
          customer,
          isSelected,
          (bool? value) {
            setModalState(() {
              if (value == true) {
                tempSelectedCustomers.add(customer);
              } else {
                tempSelectedCustomers.removeWhere(
                  (c) =>
                      c['id'] == customer['id'] &&
                      c['type'] == customer['type'],
                );
              }
            });
          },
        );
      },
    );
  }

  // Helper widget for checkbox items
  Widget _buildCustomerCheckboxItem(
    Map<String, dynamic> customer,
    bool isSelected,
    Function(bool?) onChanged,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        onTap: () => onChanged(!isSelected),
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: isSelected ? Colors.red.withOpacity(0.05) : Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isSelected ? Colors.red : Colors.grey.withOpacity(0.2),
              width: isSelected ? 2 : 1,
            ),
          ),
          child: Row(
            children: [
              Checkbox(
                value: isSelected,
                onChanged: onChanged,
                activeColor: Colors.red,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      customer['customer_name'],
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    // Display contact number if available
                    if (customer['contact'] != null &&
                        customer['contact'].toString().isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Row(
                          children: [
                            Icon(Icons.phone,
                                size: 14, color: Colors.grey[600]),
                            const SizedBox(width: 4),
                            Text(
                              customer['contact'].toString(),
                              style: TextStyle(
                                fontSize: 13,
                                color: Colors.grey[600],
                              ),
                            ),
                          ],
                        ),
                      ),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: customer['type'] == 'existing'
                                ? Colors.blue.withOpacity(0.1)
                                : Colors.orange.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            customer['type'] == 'existing'
                                ? 'Existing'
                                : 'Prospective',
                            style: TextStyle(
                              fontSize: 11,
                              color: customer['type'] == 'existing'
                                  ? Colors.blue[700]
                                  : Colors.orange[700],
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),

                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> fetchAllCustomers() async {
    setState(() {
      isLoadingAllCustomers = true;
      errorMessage = null;
    });

    try {
      final String? token = await _secureStorage.read(key: 'token');
      final String? userId = await _secureStorage.read(key: 'user_id');

      if (token == null || userId == null) {
        setState(() {
          isLoadingAllCustomers = false;
          errorMessage = 'Please login again. Token or user ID not found.';
        });
        return;
      }

      if (selectedMeetingActualId == null) {
        setState(() {
          isLoadingAllCustomers = false;
          errorMessage = 'Please select a meeting type first.';
        });
        return;
      }

      final response = await http.post(
        Uri.parse('$baseUrl/fetch-all-customer'),
        headers: {
          'X-App-Version': '2.1.1',
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({
          'user_id': userId,
          'customer_type': selectedMeetingActualId,
        }),
      );

      if (response.statusCode == 200) {
        final Map<String, dynamic> data = jsonDecode(response.body);
        print('fetch-all-customer: $data');

        if (data['success'] == true) {
          final Map<String, dynamic> responseData = data['data'];

          setState(() {
            // Process existing customers
            existingCustomers =
                (responseData['existing'] as List).map((customer) {
              return {
                'customer_name': customer['customer_name'],
                'id': customer['cust_id'].toString(),
                'type': 'existing',
                'contact': customer['customer_contact']?.toString() ?? '',
              };
            }).toList();

            // Process prospective customers
            prospectiveCustomers =
                (responseData['prospective'] as List).map((customer) {
              return {
                'customer_name': customer['customer_name'],
                'id': customer['prospective_id'].toString(),
                'type': 'prospective',
                'contact': customer['customer_contact']?.toString() ?? '',
              };
            }).toList();

            isLoadingAllCustomers = false;
          });
        } else {
          setState(() {
            isLoadingAllCustomers = false;
            errorMessage = data['message'] ?? 'Failed to fetch customers';
          });
        }
      } else {
        setState(() {
          isLoadingAllCustomers = false;
          errorMessage =
              'Failed to load customers. Status code: ${response.statusCode}';
        });
      }
    } catch (e) {
      setState(() {
        isLoadingAllCustomers = false;
        errorMessage = 'Error: $e';
      });
    }
  }

  Future<void> fetchDealersAndMeetingTypes() async {
    setState(() {
      isLoading = true;
      isLoadingMeetingTypes = true;
      errorMessage = null;
    });

    try {
      final String? token = await _secureStorage.read(key: 'token');
      final String? userId = await _secureStorage.read(key: 'user_id');

      if (token == null || userId == null) {
        setState(() {
          isLoading = false;
          isLoadingMeetingTypes = false;
          errorMessage = 'Please login again. Token or user ID not found.';
        });
        return;
      }

      final response = await http.post(
        Uri.parse('$baseUrl/fetch-dealer'),
        headers: {
          'X-App-Version': '2.1.1',
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({
          'user_id': userId,
        }),
      );

      if (response.statusCode == 200) {
        final Map<String, dynamic> data = jsonDecode(response.body);
        print('fetch-dealer $data');

        if (data['success'] == true) {
          final Map<String, dynamic> responseData = data['data'];
          final List<dynamic> dealerData = responseData['fetchCustomer'];
          final List<dynamic> meetingTypeData = responseData['meetingType'];

          setState(() {
            allDealers = dealerData.map((dealer) {
              return {
                'cust_id': dealer['cust_id'].toString(),
                'name': dealer['customer_name'],
                'contactNo': dealer['customer_contact'],
                'zone_name': dealer['zone_name'],
                'customer_type': dealer['customer_type'],
              };
            }).toList();
            filteredDealers = List.from(allDealers);

            allMeetingTypes = meetingTypeData.map((meetingType) {
              return {
                'me_id': meetingType['me_id'],
                'me_name': meetingType['me_name'],
                'meeting_type': meetingType['meeting_type'],
                'actual_id': meetingType['actual_id'],
              };
            }).toList();

            _filterMeetingTypes();

            isLoading = false;
            isLoadingMeetingTypes = false;
          });
        } else {
          setState(() {
            isLoading = false;
            isLoadingMeetingTypes = false;
            errorMessage = data['message'] ?? 'Failed to fetch data';
          });
        }
      } else {
        setState(() {
          isLoading = false;
          isLoadingMeetingTypes = false;
          errorMessage =
              'Failed to load data. Status code: ${response.statusCode}';
        });
      }
    } catch (e) {
      setState(() {
        isLoading = false;
        isLoadingMeetingTypes = false;
        errorMessage = 'Error: $e';
      });
    }
  }

  void _filterMeetingTypes() {
    setState(() {
      if (meetingEventType == 'Meetings') {
        filteredMeetingTypes = allMeetingTypes
            .where((type) => type['meeting_type'] == '1')
            .toList();
      } else {
        filteredMeetingTypes = allMeetingTypes
            .where((type) => type['meeting_type'] == '2')
            .toList();
      }

      if (selectedMeetingType != null) {
        final isStillAvailable = filteredMeetingTypes
            .any((type) => type['me_name'] == selectedMeetingType);
        if (!isStillAvailable) {
          selectedMeetingType = null;
          selectedMeetingTypeId = null;
          selectedMeetingActualId = null;
          existingCustomers.clear();
          prospectiveCustomers.clear();
          selectedCustomers.clear();
        }
      }
    });
  }

  void _applyFilters() {
    setState(() {
      List<Map<String, dynamic>> result = List.from(allDealers);

      if (filterType != 'All') {
        result = result
            .where((dealer) => dealer['customer_type'] == filterType)
            .toList();
      }

      final searchTerm = searchController.text.trim().toLowerCase();
      if (searchTerm.isNotEmpty) {
        result = result.where((dealer) {
          final name = dealer['name'].toString().toLowerCase();
          final contact = dealer['contactNo'].toString().toLowerCase();
          return name.contains(searchTerm) || contact.contains(searchTerm);
        }).toList();
      }

      filteredDealers = result;
    });
  }

  Future<void> _selectDateTime(BuildContext context) async {
    final DateTime? pickedDate = await showDatePicker(
      context: context,
      initialDate: selectedDateTime ?? DateTime.now(),
      firstDate: DateTime.now(),
      lastDate: DateTime(2100),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme.light(
              primary: Theme.of(context).primaryColor,
              onPrimary: Colors.white,
              surface: Colors.white,
              onSurface: Colors.black,
            ),
          ),
          child: child!,
        );
      },
    );

    if (pickedDate != null) {
      final TimeOfDay? pickedTime = await showTimePicker(
        context: context,
        initialTime: TimeOfDay.fromDateTime(selectedDateTime ?? DateTime.now()),
        builder: (context, child) {
          return Theme(
            data: Theme.of(context).copyWith(
              colorScheme: ColorScheme.light(
                primary: Theme.of(context).primaryColor,
                onPrimary: Colors.white,
                surface: Colors.white,
                onSurface: Colors.black,
              ),
            ),
            child: child!,
          );
        },
      );

      if (pickedTime != null) {
        setState(() {
          selectedDateTime = DateTime(
            pickedDate.year,
            pickedDate.month,
            pickedDate.day,
            pickedTime.hour,
            pickedTime.minute,
          );
        });
      }
    }
  }

  // NEW: Function to show success/failure modal

  void _showSubmissionModal(BuildContext context,
      {required bool success, String? message}) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return Dialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Icon
                Container(
                  width: 80,
                  height: 80,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: success
                        ? Colors.green.withOpacity(0.1)
                        : Colors.red.withOpacity(0.1),
                  ),
                  child: Icon(
                    success ? Icons.check_circle_rounded : Icons.error_rounded,
                    size: 50,
                    color: success ? Colors.green : Colors.red,
                  ),
                ),
                const SizedBox(height: 20),

                // Title
                Text(
                  success
                      ? '${meetingEventType == 'Meetings' ? 'Meeting' : 'Event'} Saved!'
                      : 'Submission Failed',
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 10),

                // Message
                Text(
                  message ??
                      (success
                          ? 'Your ${meetingEventType.toLowerCase()} has been successfully scheduled.'
                          : 'Failed to save ${meetingEventType.toLowerCase()} data.'),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 16,
                    color: Colors.grey[600],
                  ),
                ),
                const SizedBox(height: 30),

                // Action Button
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    onPressed: () {
                      if (success) {
                        // Close the dialog first
                        Navigator.of(context).pop();

                        // Reset form
                        setState(() {
                          selectedMeetingType = null;
                          selectedMeetingTypeId = null;
                          selectedMeetingActualId = null;
                          selectedDateTime = null;
                          selectedDealer = null;
                          locationController.clear();
                          selectedCustomers.clear();
                          existingCustomers.clear();
                          prospectiveCustomers.clear();
                        });

                        // Navigate back to Meeting screen with success result
                        // This uses the root navigator context
                        Navigator.of(context).pop(true);
                      } else {
                        // Just close the dialog on failure
                        Navigator.of(context).pop();
                      }
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: success ? Colors.green : Colors.red,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: Text(
                      success ? 'Done' : 'Try Again',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // NEW: Function to show loading modal
  void _showLoadingModal(BuildContext context) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return Dialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          child: Padding(
            padding: const EdgeInsets.all(32.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 60,
                  height: 60,
                  child: CircularProgressIndicator(
                    strokeWidth: 4,
                    valueColor: AlwaysStoppedAnimation<Color>(Colors.red),
                  ),
                ),
                const SizedBox(height: 20),
                const Text(
                  'Saving Data...',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'Please wait while we save your ${meetingEventType.toLowerCase()}',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
                    color: Colors.grey[600],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _saveMeetingData() async {
    if (selectedMeetingType == null ||
        selectedDateTime == null ||
        selectedDealer == null ||
        locationController.text.isEmpty ||
        (meetingEventType == 'Meetings' && selectedCustomers.isEmpty)) {
      _showSubmissionModal(
        context,
        success: false,
        message: 'Please fill in all required fields',
      );
      return;
    }

    // Show loading modal
    _showLoadingModal(context);

    try {
      final String? token = await _secureStorage.read(key: 'token');
      final String? userId = await _secureStorage.read(key: 'user_id');

      if (token == null || userId == null) {
        Navigator.of(context).pop(); // Close loading modal
        _showSubmissionModal(
          context,
          success: false,
          message: 'Please login again to continue',
        );
        return;
      }

      // Prepare meeting attendees array
      List<Map<String, dynamic>> meetingAttendies = [];

      for (var customer in selectedCustomers) {
        meetingAttendies.add({
          "inf_id": customer['id'],
          "inf_type": customer['type'] == 'existing' ? 1 : 2
        });
      }

      // Prepare form data
      Map<String, dynamic> formData = {
        "meeting_date": DateFormat('yyyy-MM-dd').format(selectedDateTime!),
        "meeting_type": selectedMeetingTypeId.toString(),
        "created_by": userId,
        "start_time": DateFormat('HH:mm').format(selectedDateTime!),
        "customer_id": selectedDealer!['cust_id'],
        "meeting_place": locationController.text,
        "meeting_attendies": meetingAttendies
      };

      print('===== Form Data to Send =====');
      print(jsonEncode(formData));
      print('=============================');

      // Make API call
      final response = await http.post(
        Uri.parse('$baseUrl/save-customer-data'),
        headers: {
          'X-App-Version': '2.1.1',
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode(formData),
      );

      Navigator.of(context).pop(); // Close loading modal

      if (response.statusCode == 200) {
        final Map<String, dynamic> responseData = jsonDecode(response.body);
        print('API Response: $responseData');

        if (responseData['success'] == true) {
          // Show success modal
          _showSubmissionModal(
            context,
            success: true,
            message: responseData['message'] ??
                '${meetingEventType == 'Meetings' ? 'Meeting' : 'Event'} scheduled successfully!',
          );
        } else {
          // Show error modal
          _showSubmissionModal(
            context,
            success: false,
            message: responseData['message'] ?? 'Failed to save data',
          );
        }
      } else {
        // Show HTTP error modal
        _showSubmissionModal(
          context,
          success: false,
          message: 'Server error: ${response.statusCode}. Please try again.',
        );
      }
    } catch (e) {
      Navigator.of(context).pop(); // Close loading modal if still open

      // Show exception error modal
      _showSubmissionModal(
        context,
        success: false,
        message: 'Network error: $e',
      );
    }
  }

  void _showDealerSelectionModal(BuildContext context) {
    if (isLoading) {
      showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (BuildContext context) {
          return Container(
            height: MediaQuery.of(context).size.height * 0.5,
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(20),
                topRight: Radius.circular(20),
              ),
            ),
            child: const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 20),
                  Text('Loading dealers...'),
                ],
              ),
            ),
          );
        },
      );
      return;
    }

    if (errorMessage != null) {
      showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (BuildContext context) {
          return Container(
            height: MediaQuery.of(context).size.height * 0.5,
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(20),
                topRight: Radius.circular(20),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.error_outline,
                    color: Colors.red,
                    size: 50,
                  ),
                  const SizedBox(height: 20),
                  Text(
                    errorMessage!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 16,
                      color: Colors.red,
                    ),
                  ),
                  const SizedBox(height: 30),
                  ElevatedButton(
                    onPressed: () {
                      Navigator.pop(context);
                      fetchDealersAndMeetingTypes();
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.red,
                      foregroundColor: Colors.white,
                    ),
                    child: const Text('Retry'),
                  ),
                ],
              ),
            ),
          );
        },
      );
      return;
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Container(
              height: MediaQuery.of(context).size.height * 0.85,
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(20),
                  topRight: Radius.circular(20),
                ),
              ),
              child: Column(
                children: [
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: const BorderRadius.only(
                        topLeft: Radius.circular(20),
                        topRight: Radius.circular(20),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.05),
                          blurRadius: 5,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Column(
                      children: [
                        Container(
                          width: 40,
                          height: 4,
                          decoration: BoxDecoration(
                            color: Colors.grey[300],
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Select Dealer/Retailer',
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            IconButton(
                              onPressed: () => Navigator.pop(context),
                              icon: const Icon(Icons.close),
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(),
                            ),
                          ],
                        ),
                        Container(
                          margin: const EdgeInsets.only(top: 10),
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          decoration: BoxDecoration(
                            color: Colors.grey[100],
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: TextField(
                            controller: searchController,
                            decoration: InputDecoration(
                              hintText: 'Search by name or contact...',
                              border: InputBorder.none,
                              icon: const Icon(Icons.search),
                              suffixIcon: IconButton(
                                icon: const Icon(Icons.clear),
                                onPressed: () {
                                  setModalState(() {
                                    searchController.clear();
                                    _applyFilters();
                                  });
                                },
                              ),
                            ),
                            onChanged: (value) {
                              _applyFilters();
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 20, vertical: 10),
                    child: Row(
                      children: [
                        _buildFilterChip(
                          'All',
                          filterType == 'All',
                          () {
                            setModalState(() {
                              filterType = 'All';
                              _applyFilters();
                            });
                          },
                        ),
                        const SizedBox(width: 10),
                        _buildFilterChip(
                          'Dealer',
                          filterType == 'Dealer',
                          () {
                            setModalState(() {
                              filterType = 'Dealer';
                              _applyFilters();
                            });
                          },
                        ),
                        const SizedBox(width: 10),
                        _buildFilterChip(
                          'Retailer',
                          filterType == 'Retailer',
                          () {
                            setModalState(() {
                              filterType = 'Retailer';
                              _applyFilters();
                            });
                          },
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '${filteredDealers.length} dealers found',
                          style: TextStyle(
                            fontSize: 14,
                            color: Colors.grey[600],
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        if (searchController.text.isNotEmpty ||
                            filterType != 'All')
                          TextButton.icon(
                            onPressed: () {
                              setModalState(() {
                                searchController.clear();
                                filterType = 'All';
                                _applyFilters();
                              });
                            },
                            icon: const Icon(Icons.filter_alt_off, size: 16),
                            label: const Text('Clear filters'),
                            style: TextButton.styleFrom(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 8),
                            ),
                          ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: filteredDealers.isEmpty
                        ? _buildEmptyState()
                        : ListView.builder(
                            padding: const EdgeInsets.all(16),
                            itemCount: filteredDealers.length,
                            itemBuilder: (context, index) {
                              final dealer = filteredDealers[index];
                              final isSelected = selectedDealer?['cust_id'] ==
                                  dealer['cust_id'];

                              return Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: InkWell(
                                  onTap: () {
                                    setState(() {
                                      selectedDealer = dealer;
                                      if (meetingEventType == 'Meetings') {
                                        locationController.text =
                                            '${dealer['name']}\n${dealer['contactNo']}\n${dealer['zone_name']}';
                                      } else {
                                        locationController.clear();
                                      }
                                    });
                                    Navigator.pop(context);
                                  },
                                  borderRadius: BorderRadius.circular(12),
                                  child: Container(
                                    padding: const EdgeInsets.all(16),
                                    decoration: BoxDecoration(
                                      color: isSelected
                                          ? Colors.green.withOpacity(0.1)
                                          : Colors.white,
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: isSelected
                                            ? Colors.green
                                            : Colors.grey.withOpacity(0.2),
                                        width: isSelected ? 2 : 1,
                                      ),
                                      boxShadow: [
                                        BoxShadow(
                                          color: Colors.black.withOpacity(0.05),
                                          blurRadius: 5,
                                          offset: const Offset(0, 2),
                                        ),
                                      ],
                                    ),
                                    child: Row(
                                      children: [
                                        Container(
                                          width: 50,
                                          height: 50,
                                          decoration: BoxDecoration(
                                            color: dealer['customer_type'] ==
                                                    'Dealer'
                                                ? Colors.blue.withOpacity(0.1)
                                                : Colors.orange
                                                    .withOpacity(0.1),
                                            borderRadius:
                                                BorderRadius.circular(10),
                                          ),
                                          child: Icon(
                                            Icons.store_rounded,
                                            color: dealer['customer_type'] ==
                                                    'Dealer'
                                                ? Colors.blue
                                                : Colors.orange,
                                            size: 24,
                                          ),
                                        ),
                                        const SizedBox(width: 16),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                dealer['name'],
                                                style: const TextStyle(
                                                  fontSize: 16,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                              const SizedBox(height: 4),
                                              Row(
                                                children: [
                                                  Icon(
                                                    Icons.phone_rounded,
                                                    size: 14,
                                                    color: Colors.grey[600],
                                                  ),
                                                  const SizedBox(width: 4),
                                                  Text(
                                                    dealer['contactNo'],
                                                    style: TextStyle(
                                                      fontSize: 14,
                                                      color: Colors.grey[600],
                                                    ),
                                                  ),
                                                ],
                                              ),
                                              const SizedBox(height: 2),
                                              Row(
                                                children: [
                                                  Icon(
                                                    Icons.location_on_rounded,
                                                    size: 14,
                                                    color: Colors.grey[600],
                                                  ),
                                                  const SizedBox(width: 4),
                                                  Expanded(
                                                    child: Text(
                                                      dealer['zone_name'],
                                                      style: TextStyle(
                                                        fontSize: 14,
                                                        color: Colors.grey[600],
                                                      ),
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                    ),
                                                  ),
                                                  const SizedBox(width: 8),
                                                  Container(
                                                    padding: const EdgeInsets
                                                        .symmetric(
                                                      horizontal: 8,
                                                      vertical: 2,
                                                    ),
                                                    decoration: BoxDecoration(
                                                      color:
                                                          dealer['customer_type'] ==
                                                                  'Dealer'
                                                              ? Colors.blue
                                                                  .withOpacity(
                                                                      0.1)
                                                              : Colors.orange
                                                                  .withOpacity(
                                                                      0.1),
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                              4),
                                                    ),
                                                    child: Text(
                                                      dealer['customer_type'],
                                                      style: TextStyle(
                                                        fontSize: 12,
                                                        color:
                                                            dealer['customer_type'] ==
                                                                    'Dealer'
                                                                ? Colors
                                                                    .blue[700]
                                                                : Colors.orange[
                                                                    700],
                                                        fontWeight:
                                                            FontWeight.w500,
                                                      ),
                                                    ),
                                                  ),

                                                ],
                                              ),
                                            ],
                                          ),
                                        ),
                                        if (isSelected)
                                          Icon(
                                            Icons.check_circle_rounded,
                                            color: Colors.green,
                                            size: 24,
                                          ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: () {
                          fetchDealersAndMeetingTypes().then((_) {
                            searchController.clear();
                            filterType = 'All';
                            _applyFilters();
                          });
                        },
                        icon: const Icon(Icons.refresh),
                        label: const Text('Refresh List'),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 15),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildFilterChip(String label, bool isSelected, VoidCallback onTap) {
    return FilterChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (bool value) {
        onTap();
      },
      backgroundColor:
          isSelected ? Colors.red.withOpacity(0.1) : Colors.grey[100],
      selectedColor: Colors.red.withOpacity(0.2),
      labelStyle: TextStyle(
        color: isSelected ? Colors.red : Colors.grey[700],
      ),
      checkmarkColor: Colors.red,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.search_off_rounded,
            size: 60,
            color: Colors.grey[300],
          ),
          const SizedBox(height: 20),
          Text(
            searchController.text.isNotEmpty
                ? 'No dealers found for "${searchController.text}"'
                : filterType != 'All'
                    ? 'No $filterType found'
                    : 'No dealers available',
            style: TextStyle(
              fontSize: 16,
              color: Colors.grey[500],
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 10),
          if (searchController.text.isNotEmpty || filterType != 'All')
            TextButton(
              onPressed: () {
                setState(() {
                  searchController.clear();
                  filterType = 'All';
                  _applyFilters();
                });
              },
              child: const Text('Clear filters'),
            ),
        ],
      ),
    );
  }

  void _clearSelection() {
    setState(() {
      selectedDealer = null;
      locationController.clear();
    });
  }

  Widget _buildIconContainer({
    required IconData icon,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Icon(
        icon,
        color: color,
        size: 20,
      ),
    );
  }

  Widget _buildRadioButtonGroup() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          _buildIconContainer(
            icon: Icons.category_rounded,
            color: Colors.purple,
          ),
          const SizedBox(width: 8),
          Text(
            'Type',
            style: TextStyle(
              fontSize: 12,
              color: Colors.grey[600],
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Row(
              children: [
                Expanded(
                  child: InkWell(
                    onTap: () {
                      setState(() {
                        meetingEventType = 'Meetings';
                        _filterMeetingTypes();
                        if (selectedDealer != null) {
                          locationController.text =
                              '${selectedDealer!['name']}\n${selectedDealer!['contactNo']}\n${selectedDealer!['zone_name']}';
                        }
                      });
                    },
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: meetingEventType == 'Meetings'
                            ? Colors.red.withOpacity(0.1)
                            : Colors.grey[50],
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: meetingEventType == 'Meetings'
                              ? Colors.red
                              : Colors.grey.withOpacity(0.3),
                          width: meetingEventType == 'Meetings' ? 2 : 1,
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 18,
                            height: 18,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: meetingEventType == 'Meetings'
                                    ? Colors.red
                                    : Colors.grey[400]!,
                                width: 2,
                              ),
                            ),
                            child: meetingEventType == 'Meetings'
                                ? Container(
                                    margin: const EdgeInsets.all(2.5),
                                    decoration: const BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: Colors.red,
                                    ),
                                  )
                                : null,
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              'Meeting',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                                color: meetingEventType == 'Meetings'
                                    ? Colors.red
                                    : Colors.grey[700],
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: InkWell(
                    onTap: () {
                      setState(() {
                        meetingEventType = 'Events';
                        _filterMeetingTypes();
                        if (selectedDealer != null) {
                          locationController.clear();
                        }
                      });
                    },
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: meetingEventType == 'Events'
                            ? Colors.red.withOpacity(0.1)
                            : Colors.grey[50],
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: meetingEventType == 'Events'
                              ? Colors.red
                              : Colors.grey.withOpacity(0.3),
                          width: meetingEventType == 'Events' ? 2 : 1,
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 18,
                            height: 18,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: meetingEventType == 'Events'
                                    ? Colors.red
                                    : Colors.grey[400]!,
                                width: 2,
                              ),
                            ),
                            child: meetingEventType == 'Events'
                                ? Container(
                                    margin: const EdgeInsets.all(2.5),
                                    decoration: const BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: Colors.red,
                                    ),
                                  )
                                : null,
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              'Event',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                                color: meetingEventType == 'Events'
                                    ? Colors.red
                                    : Colors.grey[700],
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        elevation: 0,
        backgroundColor: const Color(0xFFDD2026),
        foregroundColor: Colors.white,
        title: const Text(
          'Schedule Meeting/Event',
          style: TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 16,
            letterSpacing: 0.3
          ),
        ),
        centerTitle: true
      ),
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(20.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Create New ${meetingEventType == 'Meetings' ? 'Meeting' : 'Event'}',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Fill in the details below to schedule a ${meetingEventType.toLowerCase().substring(0, meetingEventType.length - 1)}',
                style: TextStyle(
                  fontSize: 15,
                  color: Colors.grey[600],
                ),
              ),
              const SizedBox(height: 10),
              _buildRadioButtonGroup(),
              const SizedBox(height: 20),
              Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.05),
                      blurRadius: 10,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton2<String>(
                    isExpanded: true,
                    hint: Row(
                      children: [
                        _buildIconContainer(
                          icon: Icons.groups_rounded,
                          color: Colors.purple,
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                '${meetingEventType == 'Meetings' ? 'Meeting' : 'Event'} Type',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.grey[600],
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                isLoadingMeetingTypes
                                    ? 'Loading ...'
                                    : filteredMeetingTypes.isEmpty
                                        ? 'No ${meetingEventType.toLowerCase()} types available'
                                        : 'Select ${meetingEventType.substring(0, meetingEventType.length - 1)} Type',
                                style: TextStyle(
                                  fontSize: 14,
                                  color: isLoadingMeetingTypes
                                      ? Colors.blue
                                      : filteredMeetingTypes.isEmpty
                                          ? Colors.orange
                                          : Colors.grey[400],
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (isLoadingMeetingTypes)
                          Padding(
                            padding: const EdgeInsets.only(left: 8),
                            child: SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                    Colors.purple),
                              ),
                            ),
                          ),
                      ],
                    ),
                    items: filteredMeetingTypes
                        .map((Map<String, dynamic> meetingType) =>
                            DropdownMenuItem<String>(
                              value: meetingType['me_name'],
                              child: Row(
                                children: [
                                  _buildIconContainer(
                                    icon: Icons.groups_rounded,
                                    color: Colors.purple,
                                  ),
                                  const SizedBox(width: 16),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Text(
                                          '${meetingEventType == 'Meetings' ? 'Meeting' : 'Event'} Type',
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: Colors.grey[600],
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                meetingType['me_name'],
                                                style: const TextStyle(
                                                  fontSize: 16,
                                                  fontWeight: FontWeight.w500,
                                                  color: Colors.black87,
                                                ),
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            Container(
                                              padding: const EdgeInsets.symmetric(
                                                  horizontal: 8, vertical: 2),
                                              decoration: BoxDecoration(
                                                color: meetingType['meeting_type'] == '1'
                                                    ? Colors.blue.withOpacity(0.1)
                                                    : Colors.green.withOpacity(0.1),
                                                borderRadius: BorderRadius.circular(4),
                                              ),
                                              child: Text(
                                                meetingType['meeting_type'] == '1'
                                                    ? 'Meeting'
                                                    : 'Event',
                                                style: TextStyle(
                                                  fontSize: 10,
                                                  color: meetingType['meeting_type'] == '1'
                                                      ? Colors.blue[700]
                                                      : Colors.green[700],
                                                  fontWeight: FontWeight.w500,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ))
                        .toList(),
                    value: selectedMeetingType,
                    onChanged: filteredMeetingTypes.isEmpty
                        ? null
                        : (String? value) {
                            if (value != null) {
                              final selectedType =
                                  filteredMeetingTypes.firstWhere(
                                      (type) => type['me_name'] == value);
                              setState(() {
                                selectedMeetingType = value;
                                selectedMeetingTypeId = selectedType['me_id'];
                                selectedMeetingActualId =
                                    selectedType['actual_id'];
                                if (selectedMeetingActualId != null) {
                                  fetchAllCustomers();
                                }
                              });
                            }
                          },
                    buttonStyleData: ButtonStyleData(
                      height: 70,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    dropdownStyleData: DropdownStyleData(
                      maxHeight: 300,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        color: Colors.white,
                      ),
                      elevation: 8,
                      offset: const Offset(0, -5),
                    ),
                    menuItemStyleData: const MenuItemStyleData(
                      height: 70,
                      padding: EdgeInsets.symmetric(horizontal: 16),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              InkWell(
                onTap: () => _selectDateTime(context),
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.05),
                        blurRadius: 10,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      _buildIconContainer(
                        icon: Icons.calendar_today_rounded,
                        color: Colors.blue,
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Date & Time',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.grey[600],
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              selectedDateTime != null
                                  ? DateFormat('MMM dd, yyyy - hh:mm a')
                                      .format(selectedDateTime!)
                                  : 'Select date and time',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                                color: selectedDateTime != null
                                    ? Colors.black87
                                    : Colors.grey[400],
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        Icons.arrow_forward_ios_rounded,
                        size: 16,
                        color: Colors.grey[400],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
              if (selectedDealer != null)
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.05),
                        blurRadius: 10,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          _buildIconContainer(
                            icon: Icons.store_rounded,
                            color: selectedDealer!['customer_type'] == 'Dealer'
                                ? Colors.blue
                                : Colors.orange,
                          ),
                          const SizedBox(width: 12),
                          Text(
                            'Dealer/Retailer',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey[600],
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const Spacer(),
                          IconButton(
                            onPressed: _clearSelection,
                            icon: const Icon(Icons.close),
                            color: Colors.red,
                            iconSize: 20,
                            padding: const EdgeInsets.all(8),
                            constraints: const BoxConstraints(),
                            style: IconButton.styleFrom(
                              backgroundColor: Colors.red.withOpacity(0.1),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        selectedDealer!['name'],
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: Colors.black87,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Icon(
                            Icons.phone_rounded,
                            size: 16,
                            color: Colors.grey[600],
                          ),
                          const SizedBox(width: 6),
                          Text(
                            selectedDealer!['contactNo'],
                            style: TextStyle(
                              fontSize: 14,
                              color: Colors.grey[700],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Icon(
                            Icons.location_on_rounded,
                            size: 16,
                            color: Colors.grey[600],
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              selectedDealer!['zone_name'],
                              style: TextStyle(
                                fontSize: 14,
                                color: Colors.grey[700],
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color:
                                  selectedDealer!['customer_type'] == 'Dealer'
                                      ? Colors.blue.withOpacity(0.1)
                                      : Colors.orange.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(5),
                            ),
                            child: Text(
                              selectedDealer!['customer_type'],
                              style: TextStyle(
                                fontSize: 12,
                                color:
                                    selectedDealer!['customer_type'] == 'Dealer'
                                        ? Colors.blue[700]
                                        : Colors.orange[700],
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),

                        ],
                      ),
                    ],
                  ),
                )
              else
                InkWell(
                  onTap: () => _showDealerSelectionModal(context),
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.05),
                          blurRadius: 10,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        _buildIconContainer(
                          icon: Icons.store_rounded,
                          color: Colors.green,
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Dealer/Retailer',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.grey[600],
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                isLoading
                                    ? 'Loading dealers...'
                                    : allDealers.isEmpty
                                        ? 'No dealers available'
                                        : 'Select dealer/retailer',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500,
                                  color: isLoading
                                      ? Colors.blue
                                      : allDealers.isEmpty
                                          ? Colors.orange
                                          : Colors.grey[400],
                                ),
                              ),
                            ],
                          ),
                        ),
                        isLoading
                            ? SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  valueColor:
                                      AlwaysStoppedAnimation<Color>(Colors.red),
                                ),
                              )
                            : Icon(
                                Icons.arrow_forward_ios_rounded,
                                size: 16,
                                color: Colors.grey[400],
                              ),
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: 20),
              if (selectedDealer != null)
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.05),
                        blurRadius: 10,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildIconContainer(
                        icon: Icons.place_rounded,
                        color: Colors.orange,
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Location/Place',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.grey[600],
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(height: 4),
                            TextField(
                              controller: locationController,
                              maxLines: 4,
                              minLines: 1,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w500,
                                color: Colors.black87,
                              ),
                              decoration: InputDecoration(
                                hintText: 'Edit location or place details',
                                hintStyle: TextStyle(
                                  color: Colors.grey[400],
                                  fontSize: 16,
                                  fontWeight: FontWeight.w500,
                                ),
                                border: InputBorder.none,
                                enabledBorder: InputBorder.none,
                                focusedBorder: InputBorder.none,
                                isDense: true,
                                contentPadding: EdgeInsets.zero,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              if (selectedDealer != null && meetingEventType == 'Meetings') const SizedBox(height: 20),
              // Multi-Select Customers Section
              if (meetingEventType == 'Meetings')
                InkWell(
                  onTap: () => _showMultiSelectCustomerModal(context),
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.05),
                        blurRadius: 10,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          _buildIconContainer(
                            icon: Icons.people_rounded,
                            color: Colors.purple,
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Select Influencers',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.grey[600],
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                if (selectedCustomers.isEmpty) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    'Tap to select Influencer',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w500,
                                      color: Colors.grey[400],
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          Icon(
                            Icons.arrow_forward_ios_rounded,
                            size: 16,
                            color: Colors.grey[400],
                          ),
                        ],
                      ),
                      if (selectedCustomers.isNotEmpty) ...[
                        const SizedBox(height: 16),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: selectedCustomers.map((customer) {
                            return Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: customer['type'] == 'existing'
                                    ? Colors.blue.withOpacity(0.1)
                                    : Colors.orange.withOpacity(0.1),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: customer['type'] == 'existing'
                                      ? Colors.blue.withOpacity(0.3)
                                      : Colors.orange.withOpacity(0.3),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    customer['customer_name'],
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w500,
                                      color: customer['type'] == 'existing'
                                          ? Colors.blue[700]
                                          : Colors.orange[700],
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  GestureDetector(
                                    onTap: () {
                                      setState(() {
                                        selectedCustomers.removeWhere(
                                          (c) =>
                                              c['id'] == customer['id'] &&
                                              c['type'] == customer['type'],
                                        );
                                      });
                                    },
                                    child: Icon(
                                      Icons.close,
                                      size: 16,
                                      color: customer['type'] == 'existing'
                                          ? Colors.blue[700]
                                          : Colors.orange[700],
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }).toList(),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 32),
              SizedBox(
                width: double.infinity,
                height: 56,
                child: ElevatedButton(
                  onPressed:
                      _saveMeetingData, // MODIFIED: Call the new API function
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFDD2026),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    shadowColor: Colors.blue.withOpacity(0.3),
                  ),
                  child: Text(
                    meetingEventType == 'Meetings'
                        ? 'Schedule Meeting'
                        : 'Schedule Event',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
