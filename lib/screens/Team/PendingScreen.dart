import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:test/config/url.dart';

class District {
  final int districtId;
  final String districtName;

  District({required this.districtId, required this.districtName});

  factory District.fromJson(Map<String, dynamic> json) {
    return District(
      districtId: json['district_id'],
      districtName: json['district_name'],
    );
  }
}

class Requisition {
  final int requisitionId;
  final String materialName;
  final String customerName;
  final String takenBy;
  final String createdAt;
  final int existing;
  int requirement;
  final int approvedStatus;
  TextEditingController requirementController;

  Requisition({
    required this.requisitionId,
    required this.materialName,
    required this.customerName,
    required this.takenBy,
    required this.createdAt,
    required this.existing,
    required this.requirement,
    required this.approvedStatus,
  }) : requirementController =
            TextEditingController(text: requirement.toString());

  factory Requisition.fromJson(Map<String, dynamic> json) {
    final req = Requisition(
      requisitionId: _toInt(json['requisition_id']),
      materialName: json['material_name']?.toString() ?? '',
      customerName: json['customer_name']?.toString() ?? '',
      takenBy: json['taken_by']?.toString() ?? '',
      createdAt: json['created_at']?.toString() ?? '',
      existing: _toInt(json['existing']),
      requirement: _toInt(json['requirement']),
      approvedStatus: _toInt(json['approved_status']),
    );
    return req;
  }

  static int _toInt(dynamic value) {
    if (value == null) return 0;
    if (value is int) return value;
    if (value is String) {
      return int.tryParse(value) ?? 0;
    }
    if (value is double) return value.toInt();
    return 0;
  }

  void dispose() {
    requirementController.dispose();
  }
}

class PendingScreen extends StatefulWidget {
  const PendingScreen({super.key});

  @override
  State<PendingScreen> createState() => _PendingScreenState();
}

class _PendingScreenState extends State<PendingScreen> {
  final List<District> _allDistricts = [];
  List<District> _filteredDistricts = [];
  List<District> _selectedDistricts = [];
  bool _isDropdownOpen = false;
  bool _selectAll = false;
  bool _isLoading = true;
  bool _isSearching = false;
  String? _errorMessage;
  DateTime? _fromDate;
  DateTime? _toDate;
  final List<Requisition> _requisitions = [];
  List<bool> _selectedItems = [];
  final TextEditingController _searchController = TextEditingController();
  List<Requisition> _filteredRequisitions = [];
  bool _isSearchingInModal = false;

  final FlutterSecureStorage _secureStorage = const FlutterSecureStorage();
  final String _districtsApiUrl =
      "$baseUrl/allowed-districts";
  final String _requisitionsApiUrl =
      "$baseUrl/fetch-new-requisition";

  @override
  void initState() {
    super.initState();
    _fetchDistricts();
  }

  @override
  void dispose() {
    for (var req in _requisitions) {
      req.dispose();
    }
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _fetchDistricts() async {
    try {
      final userId = await _secureStorage.read(key: 'user_id');
      final token = await _secureStorage.read(key: 'token');

      if (userId == null || token == null) {
        throw Exception('User not authenticated - missing user_id or token');
      }

      final response = await http.post(
        Uri.parse(_districtsApiUrl),
        headers: {
          'X-App-Version': '2.1.1',
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: json.encode({'user_id': userId}),
      );

      final responseData = json.decode(response.body);

      if (response.statusCode == 200) {
        if (responseData['success'] == true) {
          setState(() {
            _allDistricts.clear();
            for (var district in responseData['data']) {
              _allDistricts.add(District.fromJson(district));
            }
            _filteredDistricts = List.from(_allDistricts);
            _isLoading = false;
            _errorMessage = null;
          });
        } else {
          throw Exception(
              responseData['message'] ?? 'Failed to fetch districts');
        }
      } else {
        throw Exception(
            'Server error: ${response.statusCode} - ${responseData['message'] ?? 'Unknown error'}');
      }
    } catch (e) {
      setState(() {
        _errorMessage = 'Error: ${e.toString()}';
        _isLoading = false;
      });
    }
  }

  Future<void> _fetchRequisitions() async {
    if (_fromDate == null || _toDate == null || _selectedDistricts.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select date range and at least one district'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    try {
      setState(() {
        _isSearching = true;
        _errorMessage = null;
      });

      final userId = await _secureStorage.read(key: 'user_id');
      final token = await _secureStorage.read(key: 'token');

      if (userId == null || token == null) {
        throw Exception('User not authenticated - missing user_id or token');
      }

      final response = await http.post(
        Uri.parse(_requisitionsApiUrl),
        headers: {
          'X-App-Version': '2.1.1',
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: json.encode({
          'user_id': userId,
          'start_date': _fromDate?.toIso8601String(),
          'end_date': _toDate?.toIso8601String(),
          'district': _selectedDistricts.map((d) => d.districtId).toList(),
        }),
      );

      final responseData = json.decode(response.body);

      if (response.statusCode == 200) {
        if (responseData['success'] == true) {
          setState(() {
            // Dispose old controllers
            for (var req in _requisitions) {
              req.dispose();
            }

            _requisitions.clear();
            for (var req in responseData['data']) {
              _requisitions.add(Requisition.fromJson(req));
            }
            _selectedItems =
                List.generate(_requisitions.length, (index) => false);
            _isSearching = false;
          });

          // Show modal with results
          _showResultsModal();
        } else {
          throw Exception(
              responseData['message'] ?? 'Failed to fetch requisitions');
        }
      } else {
        throw Exception(
            'Server error: ${response.statusCode} - ${responseData['message'] ?? 'Unknown error'}');
      }
    } catch (e) {
      setState(() {
        _errorMessage = 'Error: ${e.toString()}';
        _isSearching = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error: ${e.toString()}'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void _showResultsModal() {
    // Initialize filtered list with all requisitions when modal opens
    _filteredRequisitions = List.from(_requisitions);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) => Container(
          height: MediaQuery.of(context).size.height * 0.9,
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.only(
              topLeft: Radius.circular(20),
              topRight: Radius.circular(20),
            ),
          ),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Requisition Results',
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
                    const SizedBox(height: 8),
                    TextField(
                      controller: _searchController,
                      decoration: InputDecoration(
                        hintText: 'Search by material or customer...',
                        prefixIcon: const Icon(Icons.search),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        contentPadding:
                            const EdgeInsets.symmetric(horizontal: 16),
                      ),
                      onChanged: (value) {
                        setModalState(() {
                          _isSearchingInModal = value.isNotEmpty;
                          _filteredRequisitions = _requisitions.where((req) {
                            final materialLower =
                                req.materialName.toLowerCase();
                            final customerLower =
                                req.customerName.toLowerCase();
                            final searchLower = value.toLowerCase();
                            return materialLower.contains(searchLower) ||
                                customerLower.contains(searchLower);
                          }).toList();
                        });
                      },
                    ),
                  ],
                ),
              ),
              const Divider(),
              Expanded(
                child: _filteredRequisitions.isEmpty
                    ? Center(
                        child: Text(
                          _isSearchingInModal
                              ? 'No matching requisitions found'
                              : 'No requisitions found',
                        ),
                      )
                    : _buildRequisitionList(setModalState),
              ),
              _buildActionButtons(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRequisitionList(StateSetter setModalState) {
    return ListView.builder(
      padding: const EdgeInsets.all(8),
      itemCount: _filteredRequisitions.length,
      itemBuilder: (context, index) => _buildRequisitionCard(
        index,
        setModalState,
        _filteredRequisitions[index],
      ),
    );
  }

  Widget _buildActionButtons() {
    final selectedCount = _selectedItems.where((item) => item).length;

    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          ElevatedButton(
            onPressed: _handleReject,
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
              minimumSize: const Size(150, 50),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: Text(
              selectedCount > 0 ? 'Reject ($selectedCount)' : 'Reject',
              style: const TextStyle(fontSize: 16),
            ),
          ),
          ElevatedButton(
            onPressed: _handleApprove,
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.green,
              foregroundColor: Colors.white,
              minimumSize: const Size(150, 50),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: Text(
              selectedCount > 0 ? 'Approve ($selectedCount)' : 'Approve',
              style: const TextStyle(fontSize: 16),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRequisitionCard(
      int index, StateSetter setModalState, Requisition req) {
    // Find the original index in _requisitions list to maintain selection state
    final originalIndex =
        _requisitions.indexWhere((r) => r.requisitionId == req.requisitionId);
    final isSelected =
        originalIndex != -1 ? _selectedItems[originalIndex] : false;
    final isPending = req.approvedStatus == 0;

    return Card(
      elevation: 3,
      margin: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: isPending
            ? () {
                setState(() {
                  _selectedItems[originalIndex] =
                      !_selectedItems[originalIndex];
                });
                setModalState(() {});
              }
            : null,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (isPending)
                    Checkbox(
                      value: isSelected,
                      onChanged: (value) {
                        setState(() {
                          _selectedItems[originalIndex] = value ?? false;
                        });
                        setModalState(() {});
                      },
                    ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          req.materialName,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 8),
                        _buildDetailRow('Customer:', req.customerName),
                        _buildDetailRow('Taken by:', req.takenBy),
                        _buildDetailRow(
                            'Date:', _formatDateTime(req.createdAt)),
                      ],
                    ),
                  ),
                  _buildStatusIndicator(req.approvedStatus),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _buildQuantityBox('Existing', req.existing.toString()),
                  _buildRequirementField(req, isPending),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: RichText(
        text: TextSpan(
          style: const TextStyle(
            fontSize: 14,
            color: Colors.black,
          ),
          children: [
            TextSpan(
              text: '$label ',
              style: const TextStyle(fontWeight: FontWeight.w500),
            ),
            TextSpan(
              text: value,
              style: TextStyle(color: Colors.grey[700]),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusIndicator(int status) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: _getStatusColor(status).withOpacity(0.2),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: _getStatusColor(status),
          width: 1,
        ),
      ),
      child: Text(
        _getStatusText(status),
        style: TextStyle(
          color: _getStatusColor(status),
          fontWeight: FontWeight.bold,
          fontSize: 12,
        ),
      ),
    );
  }

  Widget _buildQuantityBox(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 14,
            color: Colors.grey[600],
          ),
        ),
        const SizedBox(height: 4),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            border: Border.all(color: Colors.grey.shade300),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            value,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildRequirementField(Requisition req, bool isPending) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Requirement',
          style: TextStyle(
            fontSize: 14,
            color: Colors.grey,
          ),
        ),
        const SizedBox(height: 4),
        if (isPending)
          SizedBox(
            width: 120,
            child: TextField(
              controller: req.requirementController,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(color: Colors.grey.shade400),
                ),
                contentPadding: const EdgeInsets.symmetric(horizontal: 12),
              ),
              style: const TextStyle(fontSize: 14),
              onChanged: (value) {
                final qty = int.tryParse(value) ?? req.requirement;
                setState(() {
                  req.requirement = qty;
                });
              },
            ),
          )
        else
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              border: Border.all(color: Colors.grey.shade300),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              req.requirement.toString(),
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
      ],
    );
  }

  void _toggleDropdown() {
    setState(() {
      _isDropdownOpen = !_isDropdownOpen;
      if (!_isDropdownOpen) {
        _filteredDistricts = List.from(_allDistricts);
      }
    });
  }

  void _onSearchChanged(String query) {
    setState(() {
      _filteredDistricts = _allDistricts
          .where((district) =>
              district.districtName.toLowerCase().contains(query.toLowerCase()))
          .toList();
      _selectAll = false;
    });
  }

  void _onItemSelected(District district, bool? selected) {
    setState(() {
      if (selected == true) {
        if (!_selectedDistricts
            .any((d) => d.districtId == district.districtId)) {
          _selectedDistricts.add(district);
        }
      } else {
        _selectedDistricts
            .removeWhere((d) => d.districtId == district.districtId);
      }
      _selectAll = _selectedDistricts.length == _allDistricts.length;
    });
  }

  void _toggleSelectAll(bool? selected) {
    setState(() {
      _selectAll = selected ?? false;
      if (_selectAll) {
        _selectedDistricts = List.from(_filteredDistricts);
      } else {
        _selectedDistricts.removeWhere((district) =>
            _filteredDistricts.any((d) => d.districtId == district.districtId));
      }
    });
  }

  void _removeSelectedItem(District district) {
    setState(() {
      _selectedDistricts
          .removeWhere((d) => d.districtId == district.districtId);
      _selectAll = false;
    });
  }

  void _retryFetch() {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    _fetchDistricts();
  }

  Future<void> _selectFromDate() async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _fromDate ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: Theme.of(context).colorScheme.copyWith(
                  primary: Colors.red,
                ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null && picked != _fromDate) {
      setState(() {
        _fromDate = picked;
        if (_toDate != null && _toDate!.isBefore(_fromDate!)) {
          _toDate = null;
        }
      });
    }
  }

  Future<void> _selectToDate() async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _toDate ?? _fromDate ?? DateTime.now(),
      firstDate: _fromDate ?? DateTime(2020),
      lastDate: DateTime.now(),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: Theme.of(context).colorScheme.copyWith(
                  primary: Colors.red,
                ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null && picked != _toDate) {
      setState(() {
        _toDate = picked;
      });
    }
  }

  void _handleApprove() async {
    try {
      final selectedIndices = _selectedItems
          .asMap()
          .entries
          .where((entry) => entry.value)
          .map((entry) => entry.key)
          .toList();

      if (selectedIndices.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Please select at least one requisition'),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }

      // Prepare the data in required format
      final List<Map<String, dynamic>> approvalData = [];

      for (var index in selectedIndices) {
        final req = _requisitions[index];
        final qty =
            int.tryParse(req.requirementController.text) ?? req.requirement;

        approvalData.add({
          'requisition_id': req.requisitionId,
          'qty': qty,
        });
      }

      final userId = await _secureStorage.read(key: 'user_id');
      final token = await _secureStorage.read(key: 'token');

      if (userId == null || token == null) {
        throw Exception('User not authenticated - missing user_id or token');
      }

      final response = await http.post(
        Uri.parse("$baseUrl/approved-requisition"),
        headers: {
          'X-App-Version': '2.1.1',
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: json.encode({
          'user_id': userId,
          'data': approvalData,
        }),
      );

      final responseData = json.decode(response.body);

      print("APPROVE RESPOSNE !!!$responseData");

      if (response.statusCode == 200 && responseData['success'] == true) {
        Navigator.pop(context); // Close the modal
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Approved successfully!'),
            backgroundColor: Colors.green,
          ),
        );
        // Navigate to Approved tab (index 1)
        DefaultTabController.of(context).animateTo(1);
      } else {
        throw Exception(
            responseData['message'] ?? 'Failed to approve requisitions');
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error: ${e.toString()}'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void _handleReject() async {
    try {
      final selectedIndices = _selectedItems
          .asMap()
          .entries
          .where((entry) => entry.value)
          .map((entry) => entry.key)
          .toList();

      if (selectedIndices.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Please select at least one requisition'),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }

      final userId = await _secureStorage.read(key: 'user_id');
      final token = await _secureStorage.read(key: 'token');

      if (userId == null || token == null) {
        throw Exception('User not authenticated - missing user_id or token');
      }

      // Prepare the data for rejection
      final List<Map<String, dynamic>> rejectionData = [];

      for (var index in selectedIndices) {
        final req = _requisitions[index];
        final qty =
            int.tryParse(req.requirementController.text) ?? req.requirement;
        rejectionData.add({
          'requisition_id': req.requisitionId,
          'qty': qty,
        });
      }

      final response = await http.post(
        Uri.parse("$baseUrl/reject-requisition"),
        headers: {
          'X-App-Version': '2.1.1',
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: json.encode({
          'user_id': userId,
          'data': rejectionData,
        }),
      );

      final responseData = json.decode(response.body);

      if (response.statusCode == 200 && responseData['success'] == true) {
        Navigator.pop(context); // Close the modal
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Rejected successfully!'),
            backgroundColor: Colors.red,
          ),
        );
        // Navigate to Approved tab (index 1)
        DefaultTabController.of(context).animateTo(1);
      } else {
        throw Exception(
            responseData['message'] ?? 'Failed to reject requisitions');
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error: ${e.toString()}'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  String _formatDate(DateTime? date) {
    if (date == null) return 'Select Date';
    return '${date.day.toString().padLeft(2, '0')}-${date.month.toString().padLeft(2, '0')}-${date.year}';
  }

  String _formatDateTime(String dateTimeString) {
    try {
      final dateTime = DateTime.parse(dateTimeString);
      return '${dateTime.day.toString().padLeft(2, '0')}-${dateTime.month.toString().padLeft(2, '0')}-${dateTime.year} ${dateTime.hour.toString().padLeft(2, '0')}:${dateTime.minute.toString().padLeft(2, '0')}';
    } catch (e) {
      return dateTimeString;
    }
  }

  String _getStatusText(int status) {
    switch (status) {
      case 0:
        return 'Pending';
      case 1:
        return 'Approved';
      case 2:
        return 'Rejected';
      default:
        return 'Unknown';
    }
  }

  Color _getStatusColor(int status) {
    switch (status) {
      case 0:
        return Colors.orange;
      case 1:
        return Colors.green;
      case 2:
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!_isDropdownOpen)
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'From Date',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            color: Colors.grey,
                          ),
                        ),
                        const SizedBox(height: 4),
                        GestureDetector(
                          onTap: _selectFromDate,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 12),
                            decoration: BoxDecoration(
                              border: Border.all(color: Colors.grey.shade400),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  _formatDate(_fromDate),
                                  style: TextStyle(
                                    color: _fromDate == null
                                        ? Colors.grey.shade600
                                        : Colors.black,
                                    fontSize: 14,
                                  ),
                                ),
                                Icon(
                                  Icons.calendar_today,
                                  size: 18,
                                  color: Colors.grey.shade600,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'To Date',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            color: Colors.grey,
                          ),
                        ),
                        const SizedBox(height: 4),
                        GestureDetector(
                          onTap: _fromDate == null ? null : _selectToDate,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 12),
                            decoration: BoxDecoration(
                              border: Border.all(
                                color: _fromDate == null
                                    ? Colors.grey.shade300
                                    : Colors.grey.shade400,
                              ),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  _formatDate(_toDate),
                                  style: TextStyle(
                                    color: _toDate == null
                                        ? Colors.grey.shade600
                                        : Colors.black,
                                    fontSize: 14,
                                  ),
                                ),
                                Icon(
                                  Icons.calendar_today,
                                  size: 18,
                                  color: _fromDate == null
                                      ? Colors.grey.shade400
                                      : Colors.grey.shade600,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            if (!_isDropdownOpen) const SizedBox(height: 20),
            GestureDetector(
              onTap: _toggleDropdown,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                decoration: BoxDecoration(
                  border: Border.all(
                    color: _isDropdownOpen ? Colors.red : Colors.grey.shade400,
                    width: 1.5,
                  ),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      _selectedDistricts.isEmpty
                          ? "Select Districts"
                          : "${_selectedDistricts.length} Selected",
                      style: TextStyle(
                        color: Colors.grey.shade700,
                        fontSize: 16,
                      ),
                    ),
                    Icon(
                      _isDropdownOpen
                          ? Icons.keyboard_arrow_up
                          : Icons.keyboard_arrow_down,
                      color: Colors.grey.shade700,
                    ),
                  ],
                ),
              ),
            ),
            if (_selectedDistricts.isNotEmpty) ...[
              const SizedBox(height: 12),
              Container(
                height: 80,
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.grey.shade300),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Scrollbar(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(6),
                    child: Wrap(
                      spacing: 4,
                      runSpacing: 2,
                      children: _selectedDistricts
                          .map((district) => Chip(
                                label: Text(
                                  district.districtName,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                backgroundColor: Colors.red.shade100,
                                deleteIcon: Icon(
                                  Icons.close,
                                  size: 14,
                                  color: Colors.red.shade800,
                                ),
                                onDeleted: () => _removeSelectedItem(district),
                                labelStyle: const TextStyle(
                                  color: Colors.black,
                                ),
                                materialTapTargetSize:
                                    MaterialTapTargetSize.shrinkWrap,
                                visualDensity: VisualDensity.compact,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                labelPadding:
                                    const EdgeInsets.symmetric(horizontal: 4),
                              ))
                          .toList(),
                    ),
                  ),
                ),
              ),
            ],
            if (_errorMessage != null) ...[
              const SizedBox(height: 16),
              Column(
                children: [
                  Text(
                    _errorMessage!,
                    style: const TextStyle(color: Colors.red),
                  ),
                  const SizedBox(height: 8),
                  ElevatedButton(
                    onPressed: _retryFetch,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.red,
                      foregroundColor: Colors.white,
                    ),
                    child: const Text('Retry'),
                  ),
                ],
              ),
            ],
            if (_isLoading) ...[
              const SizedBox(height: 16),
              const Center(
                child: CircularProgressIndicator(
                  color: Color(0xffDD2026),
                ),
              ),
            ],
            if (_isDropdownOpen && !_isLoading && _errorMessage == null) ...[
              const SizedBox(height: 12),
              Expanded(
                child: Material(
                  elevation: 2,
                  borderRadius: BorderRadius.circular(8),
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(12),
                        child: TextField(
                          decoration: InputDecoration(
                            hintText: "Search districts...",
                            prefixIcon: const Icon(Icons.search),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                              borderSide: BorderSide.none,
                            ),
                            filled: true,
                            fillColor: Colors.grey.shade100,
                            contentPadding: const EdgeInsets.symmetric(
                                vertical: 12, horizontal: 16),
                          ),
                          onChanged: _onSearchChanged,
                        ),
                      ),
                      if (_filteredDistricts.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          child: Theme(
                            data: Theme.of(context).copyWith(
                              unselectedWidgetColor: Colors.black,
                              checkboxTheme: CheckboxThemeData(
                                fillColor:
                                    WidgetStateProperty.resolveWith<Color>(
                                        (Set<WidgetState> states) {
                                  if (states.contains(WidgetState.selected)) {
                                    return Colors.red;
                                  }
                                  return Colors.white;
                                }),
                                checkColor:
                                    WidgetStateProperty.all(Colors.white),
                                side: const BorderSide(color: Colors.black),
                              ),
                            ),
                            child: CheckboxListTile(
                              title: const Text(
                                "Select All",
                                style: TextStyle(fontWeight: FontWeight.bold),
                              ),
                              value: _selectAll,
                              onChanged: _toggleSelectAll,
                              controlAffinity: ListTileControlAffinity.trailing,
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                          ),
                        ),
                      if (_filteredDistricts.isNotEmpty)
                        const Divider(height: 1, thickness: 1),
                      Expanded(
                        child: _filteredDistricts.isEmpty
                            ? const Center(
                                child: Text("No districts found"),
                              )
                            : ListView.builder(
                                padding: EdgeInsets.zero,
                                itemCount: _filteredDistricts.length,
                                itemBuilder: (context, index) {
                                  final district = _filteredDistricts[index];
                                  final isSelected = _selectedDistricts.any(
                                      (d) =>
                                          d.districtId == district.districtId);

                                  return Theme(
                                    data: Theme.of(context).copyWith(
                                      unselectedWidgetColor: Colors.black,
                                      checkboxTheme: CheckboxThemeData(
                                        fillColor: WidgetStateProperty
                                            .resolveWith<Color>(
                                                (Set<WidgetState> states) {
                                          if (states
                                              .contains(WidgetState.selected)) {
                                            return Colors.red;
                                          }
                                          return Colors.white;
                                        }),
                                        checkColor: WidgetStateProperty.all(
                                            Colors.white),
                                        side: const BorderSide(
                                            color: Colors.black),
                                      ),
                                    ),
                                    child: CheckboxListTile(
                                      title: Text(district.districtName),
                                      value: isSelected,
                                      onChanged: (selected) =>
                                          _onItemSelected(district, selected),
                                      controlAffinity:
                                          ListTileControlAffinity.trailing,
                                      dense: true,
                                      contentPadding:
                                          const EdgeInsets.symmetric(
                                              horizontal: 12),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                    ),
                                  );
                                },
                              ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            if (!_isLoading && _errorMessage == null && !_isDropdownOpen) ...[
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _isSearching ? null : _fetchRequisitions,
                  icon: _isSearching
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.search),
                  label: Text(_isSearching ? 'Searching...' : 'Search'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.red,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
