import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:test/config/url.dart';
import 'package:test/helper/location_service.dart';
import 'package:test/providers/visit_provider.dart';

class NewOrder extends StatefulWidget {
  @override
  _NewOrderState createState() => _NewOrderState();
}

class _NewOrderState extends State<NewOrder> {
  final FlutterSecureStorage storage = FlutterSecureStorage();
  final String visitActivityKey = "visit_activity";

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
    for (var controller in controllers.values) {
      controller.dispose();
    }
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
    print("clear called");
    setState(() {
      // Reset all material quantities to 0
      for (var material in materials) {
        material['material_quantity'] = 0.0;
      }
      // Clear all text controllers
      controllers.forEach((key, controller) {
        controller.text = '0';
      });
    });
  }

  Future<void> fetchMaterials() async {
    try {
      final visitProvider = Provider.of<VisitProvider>(context, listen: false);
      final custId = visitProvider.custId;
      String? token = await storage.read(key: "token");

      if (custId == null || token == null) {
        setState(() {
          errorMessage = "Authentication or Customer data missing.";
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
          'cust_id': custId,
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        print("RESPONSE MAT for order taken ## $data");
        if (data['success'] == true && data['data']['status'] == true) {
          setState(() {
            materials = data['data']['data'];
            // Set initial material_quantity to 0 for all materials
            for (var material in materials) {
              material['material_quantity'] = 0.0;
            }
            // Initialize TextEditingController for each material with '0'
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

  Future<void> _addVisitActivity(String activity) async {
    try {
      // Get existing activities or create new list
      String? existingActivities = await storage.read(key: visitActivityKey);
      List<String> activities = existingActivities != null
          ? List<String>.from(jsonDecode(existingActivities))
          : [];

      // Add new activity
      activities.add(activity);

      // Save back to storage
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
      print("Starting API call process...");
      Position position = await getLocation();

      final visitProvider = Provider.of<VisitProvider>(context, listen: false);
      final custId = visitProvider.custId;
      final visitId = visitProvider.visitId;

      String? userId = await storage.read(key: "user_id");
      String? token = await storage.read(key: "token");

      if (custId == null || userId == null || token == null || visitId == null) {
        setState(() {
          errorMessage = "Authentication, Customer or Visit data missing.";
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
        'customer_id': custId,
        'user_id': int.parse(userId),
        'data': data,
        'lati': position.latitude,
        'longi': position.longitude,
        'visit_id': visitId,
        'total_amount': total,
        'orderTakingType': "1"
      };
      
      print("Request Data: ${jsonEncode(requestData)}");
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

      if (response.statusCode == 200) {
        print("success    ##");
        final responseData = jsonDecode(response.body);
        if (responseData['success'] == true &&
            responseData['data']['status'] == true) {
          // Add visit activity
          await _addVisitActivity("Order taken");

          // Clear all fields after successful submission
          _clearFields();
          setState(() {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(responseData['message'] ??
                    'All Order placed successfully!'),
                backgroundColor: Colors.green,
              ),
            );
            DefaultTabController.of(context)?.animateTo(1);
            isButtonLoading = false;
          });
        } else {
          setState(() {
            errorMessage =
                responseData['message'] ?? "Failed to update materials.";
            isButtonLoading = false;
          });
        }
      } else {
        setState(() {
          errorMessage = "Failed to update materials. Please try again.";
          isButtonLoading = false;
        });
      }
    } catch (e) {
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

  // Add this helper method to check if at least one field has a value
  bool hasAtLeastOneField() {
    return materials.any((material) {
      double qty =
          double.tryParse(material['material_quantity'].toString()) ?? 0.0;
      return qty > 0;
    });
  }



  // Method to show a confirmation dialog before updating the stock
  Future<void> _showConfirmationDialog() async {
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
      barrierDismissible: false, // Prevent dismissing by tapping outside
      builder: (BuildContext context) {
        return AlertDialog(
          title: Text('Confirmation'),
          content: Text('Are you sure you want to make an Order?'),
          actions: <Widget>[
            TextButton(
              onPressed: () {
                Navigator.of(context).pop(); // Close the dialog
              },
              child: Text(
                'Cancel',
                style: TextStyle(color: Color.fromARGB(255, 197, 76, 67)),
              ),
            ),
            TextButton(
              onPressed: () {
                Navigator.of(context).pop(); // Close the dialog
                submitOrder(); // Proceed with the update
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

  // Method to determine fillColor based on material quantity
  Color _getFillColor(Map material) {
    String quantityText =
        controllers[material['material_id'].toString()]?.text ?? '';
    double quantity = double.tryParse(quantityText) ?? 0.0;

    return quantity <= 0
        ? const Color(0xFFFFEBEE) // Light red
        : const Color(0xFFE8F5E9); // Light green
  }

  Color _getBorderColor(Map material) {
    String quantityText =
        controllers[material['material_id'].toString()]?.text ?? '';
    double quantity = double.tryParse(quantityText) ?? 0.0;

    return quantity <= 0
        ? Colors.red.shade300
        : Colors.green.shade300;
  }

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return Center(
        child: CircularProgressIndicator(
          valueColor: AlwaysStoppedAnimation<Color>(Color(0xffDD2026)),
        ),
      );
    }

    if (errorMessage != null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.error_outline, color: Colors.red, size: 50),
            SizedBox(height: 10),
            Text(errorMessage!,
                style: TextStyle(color: Colors.red, fontSize: 16)),
          ],
        ),
      );
    }

    return Container(
      color: const Color(0xFFF4F6F8),
      child: Column(
        children: [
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
                    padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 10.0),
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
                borderSide: BorderSide(color: _getBorderColor(material), width: 1.5),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8.0),
                borderSide: const BorderSide(color: Color(0xffDD2026), width: 2.0),
              ),
            ),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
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
                        Icon(Icons.cloud_upload_outlined, size: 20),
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
