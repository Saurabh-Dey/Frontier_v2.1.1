import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:test/helper/appbar_helper.dart';
import 'package:test/widgets/custom_drawer.dart';
import 'package:test/config/url.dart';
import 'package:intl/intl.dart';

class AddPjp extends StatefulWidget {
  const AddPjp({super.key});

  @override
  _AddPjpState createState() => _AddPjpState();
}

class _AddPjpState extends State<AddPjp> {
  final TextEditingController searchController = TextEditingController();
  List<Map<String, dynamic>> allBlocks = [];
  List<String> selectedBlocks = [];
  List<Map<String, dynamic>> formData = [];
  List<Map<String, dynamic>> filteredBlocks = [];
  List<Map<String, dynamic>> allGpsList = [];
  int maxDays = 7;
  DateTime? selectedDate;
  bool isDateSelected = false;
  List<DateTime> disabledDates = [];
  bool isSubmitting = false;

  final FlutterSecureStorage _storage = const FlutterSecureStorage();

  @override
  void initState() {
    super.initState();
    filteredBlocks = allBlocks;
    _fetchBlocks();
  }

  Future<void> _fetchBlocks() async {
    String? token = await _storage.read(key: 'token');
    String? userId = await _storage.read(key: 'user_id');

    if (token != null && userId != null) {
      final url = Uri.parse('$baseUrl/fetchblock');
      final body = json.encode({
        'user_id': userId,
      });

      final response = await http.post(
        url,
        headers: {
          'X-App-Version': '2.1.1',
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: body,
      );

      if (response.statusCode == 200) {
        final responseData = json.decode(response.body);
        print("fetch blocks response $responseData");
        if (responseData['success'] == true) {
          setState(() {
            allBlocks = List<Map<String, dynamic>>.from(responseData['data']);
            filteredBlocks = List.from(allBlocks);

            allGpsList.clear();
            for (var zone in responseData['data']) {
              for (var gp in zone['gps']) {
                allGpsList.add({
                  "gp_name": gp['gp_name'],
                  "gp_id": gp['gp_id'],
                });
              }
            }

            print(allGpsList);
          });
        } else {
          _showError(responseData['message'] ?? 'Failed to fetch blocks');
        }
      } else {
        _showError('Failed to fetch data. Please try again.');
      }
    } else {
      _showError('Token or User ID is missing. Please login again.');
    }
  }

  Future<void> _selectDate(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(Duration(days: maxDays)),
      selectableDayPredicate: (DateTime date) {
        return true;
      },
      builder: (BuildContext context, Widget? child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: Color(0xffDD2026),
              onPrimary: Colors.white,
              onSurface: Colors.black,
            ),
            textButtonTheme: TextButtonThemeData(
              style: TextButton.styleFrom(
                foregroundColor: const Color(0xffDD2026),
              ),
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      // Normalize the picked date to local midnight to avoid timezone issues
      final normalizedDate = DateTime(picked.year, picked.month, picked.day);

      bool isAlreadySelected = disabledDates.any(
        (date) =>
            date.year == normalizedDate.year &&
            date.month == normalizedDate.month &&
            date.day == normalizedDate.day,
      );

      if (isAlreadySelected) {
        _showError("Date already selected. Please choose a different date.");
        return;
      }

      setState(() {
        selectedDate = normalizedDate;
        isDateSelected = true;
      });

      print("Date selected: $normalizedDate");
    }
  }

  void _filterBlocks(String query) {
    setState(() {
      filteredBlocks = allBlocks
          .where((block) =>
              block['zone_name'].toLowerCase().contains(query.toLowerCase()))
          .toList();
    });
  }

  void _addToForm() {
    if (selectedDate == null) {
      _showError('Please select a date first.');
      return;
    }

    if (selectedBlocks.isEmpty) {
      _showError('Please select at least one GP before adding to the list.');
      return;
    }

    final gpsNames = selectedBlocks.map((gpId) {
      final gps = allGpsList.firstWhere(
        (gps) => gps['gp_id'] == gpId,
        orElse: () => {'gp_name': 'Unknown GPS'},
      );
      return gps['gp_name'];
    }).toList();

    final data = {
      'date': selectedDate != null
          ? '${selectedDate!.year}-${selectedDate!.month.toString().padLeft(2, '0')}-${selectedDate!.day.toString().padLeft(2, '0')}'
          : null,
      'gps': gpsNames,
      'gpsid': List<String>.from(selectedBlocks),
    };

    print('Data being added to formData: $data');
    setState(() {
      formData.add(data);
      disabledDates.add(selectedDate!);
    });

    _resetForm();
    _showMessage('PJP added to the list successfully!', Colors.green);
  }

  void _resetForm() {
    setState(() {
      selectedBlocks.clear();
      searchController.clear();
      filteredBlocks = List.from(allBlocks);
      selectedDate = null;
      isDateSelected = false;
    });
  }

  void _deletePjpEntry(int index) {
    setState(() {
      if (formData[index]['date'] != null) {
        final entryDate = DateTime.parse(formData[index]['date']);
        disabledDates.removeWhere((date) =>
            date.year == entryDate.year &&
            date.month == entryDate.month &&
            date.day == entryDate.day);
      }
      formData.removeAt(index);
    });
    _showMessage('PJP entry deleted successfully', Colors.green);
  }

  void _showCardDetailsModal(int index) {
    final data = formData[index];
    final date = data['date'];
    final gpsNames = List<String>.from(data['gps'] ?? []);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (BuildContext context) {
        return Container(
          padding: const EdgeInsets.all(20.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'PJP Details',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const Divider(),
              const SizedBox(height: 10),
              Row(
                children: [
                  const Icon(Icons.calendar_today, color: Color(0xffDD2026)),
                  const SizedBox(width: 10),
                  Text(
                    'Date: $date',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              const Row(
                children: [
                  Icon(Icons.location_on, color: Color(0xffDD2026)),
                  SizedBox(width: 10),
                  Text(
                    'Selected GPs:',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Container(
                constraints: const BoxConstraints(maxHeight: 200),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.grey[100],
                  borderRadius: BorderRadius.circular(8),
                ),
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: gpsNames.map((gpsName) {
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4.0),
                        child: Row(
                          children: [
                            const Icon(Icons.check_circle,
                                color: Colors.green, size: 18),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                gpsName,
                                style: const TextStyle(fontSize: 14),
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () {
                        Navigator.pop(context);
                        _editData(index);
                      },
                      icon: const Icon(Icons.edit, color: Colors.white),
                      label: const Text(
                        'Edit',
                        style: TextStyle(color: Colors.white),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.green,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () {
                        Navigator.pop(context);
                        _deletePjpEntry(index);
                      },
                      icon: const Icon(Icons.delete, color: Colors.white),
                      label: const Text(
                        'Delete',
                        style: TextStyle(color: Colors.white),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.red,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
            ],
          ),
        );
      },
    );
  }

  void _editData(int index) {
    final data = formData[index];
    var gpsIds = data['gpsid'];
    if (gpsIds is String) {
      gpsIds = gpsIds.split(',');
    }
    final List<String> selectedGpsIds = List<String>.from(gpsIds ?? []);
    bool isGpsSelected = selectedGpsIds.isNotEmpty;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.grey[50],
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setModalState) {
            return Container(
              height: MediaQuery.of(context).size.height * 0.7,
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(context).viewInsets.bottom,
                top: 16.0,
                left: 16.0,
                right: 16.0,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Edit GPS Selection',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Expanded(
                    child: ListView(
                      children: filteredBlocks.map((block) {
                        return Theme(
                          data: ThemeData(dividerColor: Colors.transparent),
                          child: ExpansionTile(
                            title: Text(
                              block['zone_name'],
                              style:
                                  const TextStyle(fontWeight: FontWeight.w500),
                            ),
                            leading: const Icon(Icons.location_on,
                                color: Color(0xffDD2026)),
                            trailing: const Icon(Icons.expand_more,
                                color: Color(0xffDD2026)),
                            children: [
                              for (var gps in block['gps'])
                                Builder(
                                  builder: (context) {
                                    var gpName = gps['gp_name'];
                                    var gpId = gps['gp_id'];

                                    bool isChecked = selectedGpsIds
                                        .contains(gpId.toString());

                                    return Container(
                                      decoration: BoxDecoration(
                                        color: isChecked
                                            ? const Color(0xffDD2026)
                                                .withOpacity(0.1)
                                            : Colors.transparent,
                                      ),
                                      child: CheckboxListTile(
                                        title: Text(gpName),
                                        value: isChecked,
                                        onChanged: (bool? value) {
                                          setModalState(() {
                                            if (value == true) {
                                              if (!selectedGpsIds
                                                  .contains(gpId.toString())) {
                                                selectedGpsIds
                                                    .add(gpId.toString());
                                              }
                                            } else {
                                              selectedGpsIds
                                                  .remove(gpId.toString());
                                            }
                                            isGpsSelected =
                                                selectedGpsIds.isNotEmpty;
                                          });
                                        },
                                        controlAffinity:
                                            ListTileControlAffinity.trailing,
                                        activeColor: const Color(0xffDD2026),
                                      ),
                                    );
                                  },
                                ),
                            ],
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                  ElevatedButton(
                    onPressed: isGpsSelected
                        ? () {
                            setState(() {
                              formData[index]['gpsid'] = selectedGpsIds;

                              final gpsNames = selectedGpsIds.map((gpId) {
                                final gps = allGpsList.firstWhere(
                                  (gps) => gps['gp_id'] == gpId,
                                  orElse: () => {'gp_name': 'Unknown GPS'},
                                );
                                return gps['gp_name'];
                              }).toList();
                              formData[index]['gps'] = gpsNames;
                            });
                            Navigator.pop(context);
                          }
                        : null,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.black,
                      disabledBackgroundColor: Colors.grey,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text(
                      'Save Changes',
                      style: TextStyle(color: Colors.white),
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _showAllDataDialog() {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return Dialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          child: Container(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.8,
            ),
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  "All Added PJP Data",
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Colors.black,
                  ),
                ),
                const SizedBox(height: 16),
                Expanded(
                  child: formData.isEmpty
                      ? const Center(
                          child: Text(
                            "No data added yet",
                            style: TextStyle(
                              color: Colors.grey,
                            ),
                          ),
                        )
                      : ListView.builder(
                          shrinkWrap: true,
                          itemCount: formData.length,
                          itemBuilder: (context, index) {
                            final data = formData[index];
                            final date = data['date'];
                            final gpsNames = List<String>.from(
                              data['gps'] ?? [],
                            );

                            return Card(
                              margin: const EdgeInsets.symmetric(vertical: 8.0),
                              elevation: 2,
                              color: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                                side: BorderSide(
                                  color: Colors.grey.withOpacity(0.1),
                                ),
                              ),
                              child: Stack(
                                children: [
                                  Padding(
                                    padding: const EdgeInsets.all(16.0),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            const Icon(
                                              Icons.calendar_today,
                                              color: Color(0xffDD2026),
                                              size: 16,
                                            ),
                                            const SizedBox(width: 8),
                                            Text(
                                              'Date: $date',
                                              style: const TextStyle(
                                                fontSize: 16,
                                                fontWeight: FontWeight.bold,
                                                color: Colors.black,
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 8.0),
                                        Row(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            const Icon(
                                              Icons.location_on,
                                              color: Color(0xffDD2026),
                                              size: 16,
                                            ),
                                            const SizedBox(width: 8),
                                            Expanded(
                                              child: Text(
                                                'GPS: ${gpsNames.join(', ')}',
                                                style: const TextStyle(
                                                  fontSize: 14,
                                                  color: Colors.black87,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                  Positioned(
                                    top: 8,
                                    right: 8,
                                    child: IconButton(
                                      icon: const Icon(
                                        Icons.delete_forever,
                                        color: Colors.red,
                                        size: 20,
                                      ),
                                      onPressed: () {
                                        Navigator.pop(context);
                                        _deletePjpEntry(index);
                                      },
                                    ),
                                  ),
                                  Positioned(
                                    bottom: 8,
                                    right: 8,
                                    child: IconButton(
                                      icon: const Icon(
                                        Icons.edit,
                                        color: Color(0xffDD2026),
                                        size: 20,
                                      ),
                                      onPressed: () {
                                        Navigator.pop(context);
                                        _editData(index);
                                      },
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                ),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: () => Navigator.pop(context),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.black,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text(
                    "Close",
                    style: TextStyle(color: Colors.white),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _submitFormData() async {
    bool? isConfirmed = await _showConfirmationDialog();
    if (isConfirmed != true) {
      return;
    }
    setState(() {
      isSubmitting = true;
    });

    String? token = await _storage.read(key: 'token');
    String? userId = await _storage.read(key: 'user_id');

    if (token == null || userId == null) {
      _showError('Token or User ID is missing. Please login again.');
      setState(() {
        isSubmitting = false;
      });
      return;
    }

    final url = Uri.parse('$baseUrl/addpjp');

    final submissionData = formData.map((entry) {
      return {
        'date': entry['date'],
        'gpsid': entry['gpsid'],
      };
    }).toList();
    print(" ######submissionData $submissionData");
    if (submissionData.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Please fill all the fields"),
          duration: Duration(seconds: 2),
          backgroundColor: Colors.red,
        ),
      );
      setState(() {
        isSubmitting = false;
      });
      return;
    }
    final body = json.encode({
      'user_id': int.parse(userId),
      'data': submissionData,
    });

    print("Request Body: $body");

    try {
      final response = await http.post(
        url,
        headers: {
          'X-App-Version': '2.1.1',
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: body,
      );

      print("Server Response: ${response.body}");

      if (response.statusCode == 200) {
        final responseData = json.decode(response.body);
        if (responseData['success'] == true) {
          _showMessage(responseData['data']['data'], Colors.green);

          setState(() {
            formData.clear();
            selectedBlocks.clear();
            searchController.clear();
            disabledDates.clear();
          });

          Navigator.pop(context);
        } else {
          _showError(responseData['message'] ?? 'Failed to add PJP');
        }
      } else {
        _showError('Failed to submit data. Please try again.');
      }
    } catch (e) {
      _showError('An error occurred: $e');
    } finally {
      setState(() {
        isSubmitting = false;
      });
    }
  }

  Future<bool?> _showConfirmationDialog() {
    return showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          backgroundColor: Colors.white,
          title: const Text(
            "Confirmation",
            style: TextStyle(color: Colors.black),
          ),
          content: const Text(
            "Are you sure you want to submit the data?",
            style: TextStyle(color: Colors.black87),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(
                "Cancel",
                style: TextStyle(color: Colors.red.shade600),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text(
                "Submit",
                style: TextStyle(color: Color(0xffDD2026)),
              ),
            ),
          ],
        );
      },
    );
  }

  void _onDaySelected(DateTime selectedDay, DateTime focusedDay) {
    if (disabledDates.contains(selectedDay)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content:
              Text("Date already selected. Please choose a different date."),
          duration: Duration(seconds: 2),
        ),
      );
      return;
    }

    setState(() {
      selectedDate = selectedDay;
      isDateSelected = true;
      disabledDates.add(selectedDay);
    });
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.red,
      ),
    );
  }

  void _showMessage(String message, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: color,
      ),
    );
  }

  bool _isFormValid() {
    for (var entry in formData) {
      if (entry['date'] == null ||
          entry['gpsid'] == null ||
          entry['gpsid'].isEmpty) {
        return false;
      }
    }

    if (formData.isEmpty || selectedBlocks.isEmpty) {
      return false;
    }

    return true;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: myAppBar('Add PJP'),
      // drawer: const CustomDrawer(),
      body: Stack(
        children: [
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              children: [
                // Data Counter View
                if (formData.isNotEmpty)
                  GestureDetector(
                    onTap: _showAllDataDialog,
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      margin: const EdgeInsets.only(bottom: 16),
                      decoration: BoxDecoration(
                        color: const Color(0xffDD2026).withOpacity(0.1),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: const Color(0xffDD2026),
                          width: 1.5,
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                "Added PJP Data",
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.black,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                "Tap to view all entries",
                                style: TextStyle(
                                  fontSize: 12,
                                  color: const Color(0xffDD2026),
                                ),
                              ),
                            ],
                          ),
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: const BoxDecoration(
                              color: Colors.black,
                              shape: BoxShape.circle,
                            ),
                            child: Text(
                              formData.length.toString(),
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                Expanded(
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Date Selection Section
                        const Text(
                          "Select Date",
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Colors.black,
                          ),
                        ),
                        const SizedBox(height: 12),

                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 12),
                          decoration: BoxDecoration(
                            color: Colors.grey[200],
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: Colors.grey.withOpacity(0.2),
                            ),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.calendar_today,
                                color: Color(0xffDD2026),
                                size: 28,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  selectedDate != null
                                      ? DateFormat('EEEE, MMM dd, yyyy')
                                          .format(selectedDate!)
                                      : 'No date selected',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w500,
                                    color: selectedDate != null
                                        ? Colors.black
                                        : Colors.grey,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              ElevatedButton.icon(
                                onPressed: () => _selectDate(context),
                                icon: const Icon(
                                  Icons.date_range,
                                  color: Colors.white,
                                  size: 18,
                                ),
                                label: const Text(
                                  'Pick Date',
                                  style: TextStyle(color: Colors.white),
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.black,
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 16, vertical: 10),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 24),

                        // Blocks Selection Section
                        const Text(
                          "Select Blocks",
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Colors.black,
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: searchController,
                          onChanged: _filterBlocks,
                          style: const TextStyle(color: Colors.black),
                          decoration: InputDecoration(
                            labelText: 'Search Blocks',
                            labelStyle: const TextStyle(
                              color: Colors.black54,
                            ),
                            prefixIcon: const Icon(
                              Icons.search,
                              color: Color(0xffDD2026),
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(
                                color: Colors.grey.withOpacity(0.3),
                              ),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(
                                color: Color(0xffDD2026),
                              ),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(
                                color: Colors.grey.withOpacity(0.3),
                              ),
                            ),
                            filled: true,
                            fillColor: Colors.grey[50],
                          ),
                        ),
                        const SizedBox(height: 16),

                        // Blocks List
                        ...filteredBlocks.map((block) {
                          return Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: Colors.grey.withOpacity(0.1),
                              ),
                            ),
                            child: Theme(
                              data: ThemeData(dividerColor: Colors.transparent),
                              child: ExpansionTile(
                                title: Text(
                                  block['zone_name'],
                                  style: const TextStyle(
                                    color: Colors.black,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                leading: const Icon(
                                  Icons.location_on,
                                  color: Color(0xffDD2026),
                                ),
                                trailing: const Icon(
                                  Icons.expand_more,
                                  color: Color(0xffDD2026),
                                ),
                                children: [
                                  for (var gps in block['gps'])
                                    Builder(
                                      builder: (context) {
                                        var gpName = gps['gp_name'];
                                        var gpId = gps['gp_id'];

                                        bool isChecked = selectedBlocks
                                            .contains(gpId.toString());

                                        return Container(
                                          decoration: BoxDecoration(
                                            color: isChecked
                                                ? const Color(0xffDD2026)
                                                    .withOpacity(0.1)
                                                : Colors.transparent,
                                          ),
                                          child: CheckboxListTile(
                                            title: Text(
                                              gpName,
                                              style: const TextStyle(
                                                color: Colors.black,
                                              ),
                                            ),
                                            value: isChecked,
                                            onChanged: (bool? value) {
                                              setState(() {
                                                if (value == true) {
                                                  selectedBlocks.add(
                                                    gpId.toString(),
                                                  );
                                                } else {
                                                  selectedBlocks.remove(
                                                    gpId.toString(),
                                                  );
                                                }
                                              });
                                            },
                                            controlAffinity:
                                                ListTileControlAffinity
                                                    .trailing,
                                            activeColor:
                                                const Color(0xffDD2026),
                                          ),
                                        );
                                      },
                                    ),
                                ],
                              ),
                            ),
                          );
                        }),

                        const SizedBox(height: 80),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          Positioned(
            bottom: 10,
            right: 12,
            child: SizedBox(
              width: 100,
              height: 50,
              child: ElevatedButton(
                onPressed:
                    formData.isEmpty || isSubmitting ? null : _submitFormData,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.black,
                  disabledBackgroundColor: Colors.grey.withOpacity(0.5),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10.0),
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 8.0),
                ),
                child: isSubmitting
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2,
                        ),
                      )
                    : const Text(
                        "Submit",
                        style: TextStyle(
                          fontSize: 16,
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
              ),
            ),
          ),
          Positioned(
            bottom: 70,
            right: 20,
            child: SizedBox(
              width: 56,
              height: 56,
              child: ElevatedButton(
                onPressed: _addToForm,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.black,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  padding: EdgeInsets.zero,
                  elevation: 6,
                ),
                child: const Icon(Icons.add, color: Colors.white),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
