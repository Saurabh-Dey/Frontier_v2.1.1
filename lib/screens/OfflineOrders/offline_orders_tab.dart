import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:dropdown_button2/dropdown_button2.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:geolocator/geolocator.dart';
import 'package:test/config/url.dart';
import 'package:test/helper/location_service.dart';

class OfflineOrdersTab extends StatefulWidget {
  const OfflineOrdersTab({super.key});

  @override
  State<OfflineOrdersTab> createState() => _OfflineOrdersTabState();
}

class _OfflineOrdersTabState extends State<OfflineOrdersTab> {
  final FlutterSecureStorage storage = FlutterSecureStorage();
  final String visitActivityKey = "visit_activity";
  final List<String> customerTypes = ["Dealer", "Retailer"];
  String? selectedCustomerType;
  List<dynamic> customers = [];
  dynamic selectedCustomer;
  bool isLoadingCustomers = false;
  TextEditingController customerSearchController = TextEditingController();

  bool isLoading = true;
  bool isButtonLoading = false;
  String? errorMessage;
  List<dynamic> materials = [];
  Map<String, TextEditingController> controllers = {};

  @override
  void initState() {
    super.initState();
    fetchMaterials();
  }

  @override
  void dispose() {
    customerSearchController.dispose();
    super.dispose();
  }

  double calculateTotalQuantity() {
    return materials.fold(0.0, (sum, material) {
      double qty =
          double.tryParse(material['material_quantity'].toString()) ?? 0.0;
      return sum + qty;
    });
  }

  void _clearFields() {
    setState(() {
      for (var material in materials) {
        material['material_quantity'] = 0.0;
      }
      controllers.forEach((key, controller) {
        controller.text = '0';
      });
      selectedCustomer = null;
    });
  }

  Future<void> fetchMaterials() async {
    try {
      String? token = await storage.read(key: "token");

      print("TOKEN :  $token");

      if (token == null) {
        setState(() {
          errorMessage = "Authentication data missing.";
          isLoading = false;
        });
        return;
      }

      final url = Uri.parse("$baseUrl/fetch-material");
      final response = await http.post(
        url,
        headers: {
          'X-App-Version': '2.1.1',
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'cust_id': "0",
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        print("REMOTE ORDERS $data");
        if (data['success'] == true && data['data']['status'] == true) {
          setState(() {
            materials = data['data']['data'];
            for (var material in materials) {
              material['material_quantity'] = 0.0;
            }
            controllers = {};
            for (var material in materials) {
              controllers[material['material_id'].toString()] =
                  TextEditingController(text: '0');
            }
            isLoading = false;
          });
        } else {
          setState(() {
            errorMessage = data['message'] ?? "Failed to fetch materials.";
            isLoading = false;
          });
        }
      } else {
        setState(() {
          errorMessage = "Failed to fetch materials. Please try again.";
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

  Future<void> fetchCustomers(int custType) async {
    try {
      setState(() {
        isLoadingCustomers = true;
        customers = [];
        selectedCustomer = null;
        customerSearchController.clear();
      });

      String? token = await storage.read(key: "token");

      if (token == null) {
        setState(() {
          errorMessage = "Authentication data missing.";
          isLoadingCustomers = false;
        });
        return;
      }

      final url =
          Uri.parse("$baseUrl/fetch-customer-order");
      final response = await http.post(
        url,
        headers: {
          'X-App-Version': '2.1.1',
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'custType': custType,
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        print("response fetch customer or retailer $data");
        if (data['success'] == true) {
          setState(() {
            customers = data['data'];
            isLoadingCustomers = false;
          });
        } else {
          setState(() {
            errorMessage = data['message'] ?? "Failed to fetch customers.";
            isLoadingCustomers = false;
          });
        }
      } else {
        setState(() {
          errorMessage = "Failed to fetch customers. Please try again.";
          isLoadingCustomers = false;
        });
      }
    } catch (e) {
      setState(() {
        errorMessage = "An error occurred: $e";
        isLoadingCustomers = false;
      });
    }
  }

  Future<void> _addVisitActivity(String activity) async {
    try {
      String? existingActivities = await storage.read(key: visitActivityKey);
      List<String> activities = existingActivities != null
          ? List<String>.from(jsonDecode(existingActivities))
          : [];
      activities.add(activity);
      await storage.write(key: visitActivityKey, value: jsonEncode(activities));
    } catch (e) {
      print("Error saving visit activity: $e");
    }
  }

  Future<void> submitOrder() async {
    setState(() {
      isButtonLoading = true;
    });

    try {
      if (selectedCustomer == null) {
        setState(() {
          errorMessage = "Please select a customer";
          isButtonLoading = false;
        });
        return;
      }

      Position position = await getLocation();

      String? token = await storage.read(key: "token");

      if (token == null) {
        setState(() {
          errorMessage = "Authentication data missing.";
          isButtonLoading = false;
        });
        return;
      }

      String formattedDate = DateFormat('yyyy-MM-dd').format(DateTime.now());

      double total = materials.fold(0.0, (sum, material) {
        return sum + (material['material_quantity'] ?? 0.0);
      });

      List<Map<String, dynamic>> data = materials.map((material) {
        return {
          'mat_id': material['material_id'],
          'quantity': material['material_quantity'],
          'date': formattedDate,
        };
      }).toList();

      Map<String, dynamic> requestData = {
        'customer_id': selectedCustomer['cust_id'],
        'data': data,
        'lati': position.latitude,
        'longi': position.longitude,
        'total_amount': total,
        'orderTakingType': "2"
      };

      print("requested data $requestData");

      final url = Uri.parse("$baseUrl/orders");
      final response = await http.post(
        url,
        headers: {
          'X-App-Version': '2.1.1',
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode(requestData),
      );

      print("Response status code: ${response.statusCode}");
      print("Response body: ${response.body}");

      if (response.statusCode == 200) {
        final responseData = jsonDecode(response.body);
        print("place order response $responseData");

        bool isSuccess = false;
        String message = "";

        if (responseData['success'] == true) {
          isSuccess = true;
          message = responseData['message'] ?? 'Order placed successfully!';
        } else if (responseData['data'] != null &&
            responseData['data']['status'] == true) {
          isSuccess = true;
          message = responseData['message'] ??
              responseData['data']['message'] ??
              'Order placed successfully!';
        } else if (responseData['status'] == 'success' ||
            responseData['status'] == true) {
          isSuccess = true;
          message = responseData['message'] ?? 'Order placed successfully!';
        } else if (response.statusCode == 200 && responseData != null) {
          isSuccess = true;
          message = responseData['message'] ?? 'Order placed successfully!';
        }

        if (isSuccess) {
          _clearFields();
          setState(() {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(message),
                backgroundColor: Colors.green,
              ),
            );
            isButtonLoading = false;
            errorMessage = null;
          });
        } else {
          setState(() {
            errorMessage = responseData['message'] ?? "Failed to place order.";
            isButtonLoading = false;
          });
        }
      } else {
        print("HTTP Error: ${response.statusCode}");
        setState(() {
          errorMessage =
              "Failed to place order. Server returned status ${response.statusCode}";
          isButtonLoading = false;
        });
      }
    } catch (e) {
      print("Exception in submitOrder: $e");
      setState(() {
        errorMessage = "An error occurred: $e";
        isButtonLoading = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('An error occurred: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  bool hasAtLeastOneField() {
    return materials.any((material) {
      double qty =
          double.tryParse(material['material_quantity'].toString()) ?? 0.0;
      return qty > 0;
    });
  }

  Future<void> _showConfirmationDialog() async {
    if (selectedCustomerType == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select a customer type'),
          backgroundColor: Colors.red,
          duration: Duration(seconds: 2),
        ),
      );
      return;
    }

    if (selectedCustomer == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select a customer'),
          backgroundColor: Colors.red,
          duration: Duration(seconds: 2),
        ),
      );
      return;
    }

    if (!hasAtLeastOneField()) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please fill at least one material quantity'),
          backgroundColor: Colors.red,
          duration: Duration(seconds: 2),
        ),
      );
      return;
    }

    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Text('Confirmation'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Are you sure you want to make an Order?'),
              SizedBox(height: 10),
              Text('Customer: ${selectedCustomer['customer_name']}'),
              Text(
                  'Total Quantity: ${calculateTotalQuantity().toStringAsFixed(2)}'),
            ],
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
                Navigator.of(context).pop();
                submitOrder();
              },
              child: Text(
                'Order',
                style: TextStyle(color: Color.fromARGB(255, 22, 126, 26)),
              ),
            ),
          ],
        );
      },
    );
  }

  Color _getFillColor(Map<String, dynamic> material) {
    String quantityText =
        controllers[material['material_id'].toString()]?.text ?? '';
    double quantity = double.tryParse(quantityText) ?? 0.0;

    return quantity <= 0
        ? const Color(0xFFFFEBEE)
        : const Color(0xFFE8F5E9);
  }

  Color _getBorderColor(Map<String, dynamic> material) {
    String quantityText =
        controllers[material['material_id'].toString()]?.text ?? '';
    double quantity = double.tryParse(quantityText) ?? 0.0;

    return quantity <= 0
        ? Colors.red.shade300
        : Colors.green.shade300;
  }

  @override
  Widget build(BuildContext context) {
    return isLoading
        ? Center(
            child: CircularProgressIndicator(
              valueColor: AlwaysStoppedAnimation<Color>(Color(0xffDD2026)),
            ),
          )
        : errorMessage != null
            ? Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.error_outline, color: Colors.red, size: 50),
                    SizedBox(height: 10),
                    Text(errorMessage!,
                        style: TextStyle(color: Colors.red, fontSize: 16)),
                  ],
                ),
              )
            : Container(
                color: const Color(0xFFF4F6F8),
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(12.0),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton2<String>(
                          isExpanded: true,
                          hint: const Text(
                            "Select Customer Type",
                            style: TextStyle(fontSize: 16),
                          ),
                          items: customerTypes
                              .map((item) => DropdownMenuItem<String>(
                                    value: item,
                                    child: Text(
                                      item,
                                      style: const TextStyle(fontSize: 16),
                                    ),
                                  ))
                              .toList(),
                          value: selectedCustomerType,
                          onChanged: (value) {
                            setState(() {
                              selectedCustomerType = value;
                              int custType = value == "Dealer" ? 1 : 2;
                              fetchCustomers(custType);
                            });
                          },
                          buttonStyleData: ButtonStyleData(
                            height: 50,
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: Colors.grey),
                              color: Colors.white,
                            ),
                          ),
                          menuItemStyleData: const MenuItemStyleData(
                            height: 45,
                          ),
                        ),
                      ),
                    ),

                    if (selectedCustomerType != null)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12.0),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton2<dynamic>(
                            isExpanded: true,
                            hint: isLoadingCustomers
                                ? const Text("Loading customers...")
                                : const Text(
                                    "Select Customer",
                                    style: TextStyle(fontSize: 16),
                                  ),
                            items: customers
                                .map((customer) => DropdownMenuItem<dynamic>(
                                      value: customer,
                                      child: Text(
                                        customer['customer_name'] ?? 'N/A',
                                        style: const TextStyle(fontSize: 16),
                                      ),
                                    ))
                                .toList(),
                            value: selectedCustomer,
                            onChanged: (value) {
                              setState(() {
                                selectedCustomer = value;
                              });
                            },
                            buttonStyleData: ButtonStyleData(
                              height: 50,
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(horizontal: 16),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: Colors.grey),
                                color: Colors.white,
                              ),
                            ),
                            menuItemStyleData: const MenuItemStyleData(
                              height: 45,
                            ),
                            dropdownStyleData: DropdownStyleData(
                              maxHeight: 400,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            dropdownSearchData: DropdownSearchData(
                              searchController: customerSearchController,
                              searchInnerWidgetHeight: 50,
                              searchInnerWidget: Container(
                                height: 50,
                                padding: const EdgeInsets.only(
                                  top: 8,
                                  bottom: 4,
                                  right: 8,
                                  left: 8,
                                ),
                                child: TextFormField(
                                  controller: customerSearchController,
                                  decoration: InputDecoration(
                                    isDense: true,
                                    contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 8,
                                    ),
                                    hintText: 'Search for customer...',
                                    hintStyle: const TextStyle(fontSize: 12),
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                  ),
                                ),
                              ),
                              searchMatchFn: (item, searchValue) {
                                return item.value['customer_name']
                                    .toString()
                                    .toLowerCase()
                                    .contains(searchValue.toLowerCase());
                              },
                            ),
                            onMenuStateChange: (isOpen) {
                              if (!isOpen) {
                                customerSearchController.clear();
                              }
                            },
                          ),
                        ),
                      ),

                    Expanded(
                      child: materials.isEmpty
                          ? Center(
                              child: Text(
                                'No materials found',
                                style: TextStyle(
                                  fontSize: 16,
                                  color: Colors.grey[600],
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            )
                          : ListView.builder(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12.0, vertical: 10.0),
                              itemCount: materials.length,
                              itemBuilder: (context, index) {
                                final material = materials[index];
                                return _buildMaterialCard(material);
                              },
                            ),
                    ),
                    _buildBottomPanel(),
                  ],
                ),
              );
  }

  Widget _buildMaterialCard(dynamic material) {
    return Card(
      elevation: 2.0,
      margin: const EdgeInsets.only(bottom: 12.0),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12.0),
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
                  child: Text(
                    material['material_name'] ?? 'N/A',
                    style: const TextStyle(
                      fontSize: 16.0,
                      fontWeight: FontWeight.w700,
                      color: Colors.black87,
                      height: 1.2,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                _buildQuantityInput(material),
              ],
            ),
            const SizedBox(height: 12),
            const Divider(height: 1, color: Color(0xFFEEEEEE)),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _buildInfoRow(
                  Icons.calendar_month,
                  material['last_updated'] != null
                      ? DateFormat('yyyy-MM-dd')
                          .format(DateTime.parse(material['last_updated']))
                      : 'N/A',
                ),
                _buildInfoRow(
                  Icons.person_outline,
                  material['updated_by'] ?? 'N/A',
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow(IconData icon, String text) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: Colors.grey[600]),
        const SizedBox(width: 4),
        Text(
          text,
          style: TextStyle(
            fontSize: 12.0,
            color: Colors.grey[600],
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  Widget _buildQuantityInput(dynamic material) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: 80.0,
          height: 40.0,
          child: TextField(
            controller: controllers[material['material_id'].toString()],
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 16.0,
              fontWeight: FontWeight.w600,
              color: Colors.black87,
            ),
            decoration: InputDecoration(
              contentPadding: const EdgeInsets.symmetric(vertical: 0.0),
              filled: true,
              fillColor: _getFillColor(material),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8.0),
                borderSide:
                    BorderSide(color: _getBorderColor(material), width: 1.5),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8.0),
                borderSide:
                    const BorderSide(color: Color(0xffDD2026), width: 2.0),
              ),
            ),
            keyboardType:
                const TextInputType.numberWithOptions(decimal: true),
            onChanged: (value) {
              setState(() {
                material['material_quantity'] = double.tryParse(value) ?? 0.0;
              });
            },
          ),
        ),
        const SizedBox(width: 8),
        Text(
          material['mat_uom'] ?? 'N/A',
          style: const TextStyle(
            fontSize: 14.0,
            fontWeight: FontWeight.w600,
            color: Colors.black54,
          ),
        ),
      ],
    );
  }

  Widget _buildBottomPanel() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, -5),
          ),
        ],
      ),
      padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 16.0),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  "Total Quantity",
                  style: TextStyle(
                    fontSize: 16.0,
                    fontWeight: FontWeight.w600,
                    color: Colors.black54,
                  ),
                ),
                Text(
                  calculateTotalQuantity().toStringAsFixed(2),
                  style: const TextStyle(
                    fontSize: 20.0,
                    fontWeight: FontWeight.bold,
                    color: Color(0xffDD2026),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: isButtonLoading ? null : _showConfirmationDialog,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xffDD2026),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10.0),
                ),
                minimumSize: const Size(double.infinity, 50),
                elevation: 0,
              ),
              child: isButtonLoading
                  ? const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2.5,
                          ),
                        ),
                        SizedBox(width: 12),
                        Text(
                          'Submitting...',
                          style: TextStyle(
                            fontSize: 16.0,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    )
                  : const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.check_circle_outline, size: 20),
                        SizedBox(width: 8.0),
                        Text(
                          'Submit Order',
                          style: TextStyle(
                            fontSize: 16.0,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}