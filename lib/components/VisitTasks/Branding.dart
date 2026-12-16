import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:shimmer/shimmer.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:io';
import 'package:test/config/url.dart';

class Branding extends StatefulWidget {
  const Branding({super.key});

  @override
  _BrandingState createState() => _BrandingState();
}

class _BrandingState extends State<Branding> {
  final storage = const FlutterSecureStorage();
  Map<String, List<Map<String, dynamic>>> dynamicElements = {};
  Map<String, dynamic> formData = {};
  bool _isLoading = true;
  final ImagePicker _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    fetchDynamicElements();
  }

  Future<void> fetchDynamicElements() async {
    setState(() {
      _isLoading = true;
    });

    try {
      String? token = await storage.read(key: "token");
      String? userId = await storage.read(key: "user_id");

      if (token == null || userId == null) {
        print("Token or User ID is missing.");
        setState(() {
          _isLoading = false;
        });
        return;
      }

      final response = await http.post(
        Uri.parse("$baseUrl/dynamic-elements"),
        headers: {
          'X-App-Version': '2.1.1',
          "Authorization": "Bearer $token",
          "Content-Type": "application/json",
        },
        body: jsonEncode({"user_id": userId}),
      );

      if (response.statusCode == 200) {
        var data = jsonDecode(response.body);
        print("Dynamic Elements Data: $data");

        if (data['success'] == true) {
          setState(() {
            dynamicElements = Map<String, List<Map<String, dynamic>>>.from(
              data['data'].map((key, value) => MapEntry(
                    key,
                    List<Map<String, dynamic>>.from(value),
                  )),
            );
            _initializeFormData();
          });
        }
      } else {
        print("Failed to fetch dynamic elements: ${response.body}");
      }
    } catch (e) {
      print("Error fetching dynamic elements: $e");
    }

    setState(() {
      _isLoading = false;
    });
  }

  void _initializeFormData() {
    formData.clear();
    dynamicElements.forEach((category, elements) {
      for (var element in elements) {
        String entityName = element['entity_name'];
        String inputType = element['entity_input_type'];

        switch (inputType) {
          case 'text':
            formData[entityName] = TextEditingController();
            break;
          case 'boolean':
            formData[entityName] = false;
            break;
          case 'image':
            formData[entityName] = null; // Will store File object
            break;
        }
      }
    });
  }

  Future<void> _pickImage(String entityName) async {
    try {
      final XFile? image = await _picker.pickImage(
        source: ImageSource.camera,
        maxWidth: 1080,
        maxHeight: 1080,
        imageQuality: 85,
      );

      if (image != null) {
        setState(() {
          formData[entityName] = File(image.path);
        });
      }
    } catch (e) {
      print("Error picking image: $e");
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Error picking image. Please try again.'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Widget _buildImageField(Map<String, dynamic> element) {
    String entityName = element['entity_name'];
    String label = element['element_lable'];
    bool isRequired = element['is_required'] == "1";
    File? selectedImage = formData[entityName];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: Colors.grey[700],
              ),
            ),
            if (isRequired)
              const Text(
                ' *',
                style: TextStyle(
                  color: Colors.red,
                  fontSize: 14,
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        GestureDetector(
          onTap: () => _pickImage(entityName),
          child: Container(
            width: double.infinity,
            height: 120,
            decoration: BoxDecoration(
              border: Border.all(color: Colors.grey[400]!),
              borderRadius: BorderRadius.circular(8),
              color: Colors.grey[50],
            ),
            child: selectedImage != null
                ? ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.file(
                      selectedImage,
                      fit: BoxFit.cover,
                    ),
                  )
                : Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.camera_alt_outlined,
                        size: 32,
                        color: Colors.grey[600],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Tap to capture image',
                        style: TextStyle(
                          color: Colors.grey[600],
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ],
    );
  }

  Widget _buildTextField(Map<String, dynamic> element) {
    String entityName = element['entity_name'];
    String label = element['element_lable'];
    bool isRequired = element['is_required'] == "1";
    TextEditingController controller = formData[entityName];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: Colors.grey[700],
              ),
            ),
            if (isRequired)
              const Text(
                ' *',
                style: TextStyle(
                  color: Colors.red,
                  fontSize: 14,
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        TextField(
          controller: controller,
          decoration: InputDecoration(
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
            ),
            contentPadding: const EdgeInsets.symmetric(
              vertical: 12,
              horizontal: 12,
            ),
            hintText: 'Enter $label',
          ),
        ),
      ],
    );
  }

  Widget _buildBooleanField(Map<String, dynamic> element) {
    String entityName = element['entity_name'];
    String label = element['element_lable'];
    bool isRequired = element['is_required'] == "1";
    bool value = formData[entityName] ?? false;

    return Row(
      children: [
        Expanded(
          child: Row(
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: Colors.grey[700],
                ),
              ),
              if (isRequired)
                const Text(
                  ' *',
                  style: TextStyle(
                    color: Colors.red,
                    fontSize: 14,
                  ),
                ),
            ],
          ),
        ),
        Switch(
          value: value,
          onChanged: (newValue) {
            setState(() {
              formData[entityName] = newValue;
            });
          },
          activeThumbColor: Colors.green,
        ),
      ],
    );
  }

  Widget _buildElement(Map<String, dynamic> element) {
    String inputType = element['entity_input_type'];

    switch (inputType) {
      case 'image':
        return _buildImageField(element);
      case 'text':
        return _buildTextField(element);
      case 'boolean':
        return _buildBooleanField(element);
      default:
        return Container();
    }
  }

  Widget _buildCategoryCard(
      String category, List<Map<String, dynamic>> elements) {
    return Card(
      color: Colors.white,
      elevation: 4,
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Category Header
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
              decoration: BoxDecoration(
                color: Colors.red[50],
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                category,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Colors.red[800],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Dynamic Elements
            ...elements.map((element) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: _buildElement(element),
              );
            }),
          ],
        ),
      ),
    );
  }

  Widget _buildShimmerCard() {
    return Shimmer.fromColors(
      baseColor: Colors.grey[300]!,
      highlightColor: Colors.grey[100]!,
      child: Card(
        elevation: 4,
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        child: Container(
          height: 200,
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                height: 24,
                width: 100,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              const SizedBox(height: 16),
              Container(
                height: 40,
                width: double.infinity,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              const SizedBox(height: 16),
              Container(
                height: 80,
                width: double.infinity,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  bool _validateForm() {
    for (String category in dynamicElements.keys) {
      for (var element in dynamicElements[category]!) {
        if (element['is_required'] == "1") {
          String entityName = element['entity_name'];
          String inputType = element['entity_input_type'];

          if (inputType == 'text') {
            TextEditingController controller = formData[entityName];
            if (controller.text.trim().isEmpty) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('${element['element_lable']} is required'),
                  backgroundColor: Colors.red,
                ),
              );
              return false;
            }
          } else if (inputType == 'image') {
            if (formData[entityName] == null) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('${element['element_lable']} is required'),
                  backgroundColor: Colors.red,
                ),
              );
              return false;
            }
          }
        }
      }
    }
    return true;
  }

  Future<void> _submitForm() async {
    if (!_validateForm()) {
      return;
    }

    // Prepare form data for submission
    Map<String, dynamic> submissionData = {};

    formData.forEach((key, value) {
      if (value is TextEditingController) {
        submissionData[key] = value.text;
      } else if (value is bool) {
        submissionData[key] = value;
      } else if (value is File) {
        // For images, you might want to convert to base64 or handle file upload
        submissionData[key] = value.path; // or convert to base64
      } else {
        submissionData[key] = value;
      }
    });

    print("Form submission data: $submissionData");

    // TODO: Implement your submission logic here
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Form submitted successfully!'),
        backgroundColor: Colors.green,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      body: Column(
        children: [
          Expanded(
            child: _isLoading
                ? ListView.builder(
                    itemCount: 3,
                    itemBuilder: (context, index) => _buildShimmerCard(),
                  )
                : dynamicElements.isEmpty
                    ? const Center(
                        child: Text(
                          'No dynamic elements found',
                          style: TextStyle(
                            fontSize: 16,
                            color: Colors.grey,
                          ),
                        ),
                      )
                    : ListView.builder(
                        itemCount: dynamicElements.length,
                        itemBuilder: (context, index) {
                          String category =
                              dynamicElements.keys.elementAt(index);
                          List<Map<String, dynamic>> elements =
                              dynamicElements[category]!;
                          return _buildCategoryCard(category, elements);
                        },
                      ),
          ),

          // Submit Button
          if (!_isLoading && dynamicElements.isNotEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                boxShadow: [
                  BoxShadow(
                    color: Colors.grey.withOpacity(0.2),
                    spreadRadius: 1,
                    blurRadius: 5,
                    offset: const Offset(0, -2),
                  ),
                ],
              ),
              child: ElevatedButton(
                onPressed: _submitForm,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.black,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  minimumSize: const Size(double.infinity, 50),
                ),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.send,
                      color: Colors.white,
                      size: 20,
                    ),
                    SizedBox(width: 12),
                    Text(
                      'Submit Form',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    // Dispose text controllers
    formData.forEach((key, value) {
      if (value is TextEditingController) {
        value.dispose();
      }
    });
    super.dispose();
  }
}
