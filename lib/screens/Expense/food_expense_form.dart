import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:geolocator/geolocator.dart';
import 'package:dropdown_button2/dropdown_button2.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:typed_data';
import '../../config/url.dart';
import '../../helper/image_compressor.dart';

class FoodExpenseForm extends StatefulWidget {
  @override
  _FoodExpenseFormState createState() => _FoodExpenseFormState();
}

class _FoodExpenseFormState extends State<FoodExpenseForm>
    with TickerProviderStateMixin {
  DateTime selectedDate = DateTime.now();
  final TextEditingController amountController = TextEditingController();
  String? selectedFoodType = 'Breakfast';
  XFile? _image;
  String? base64Image;

  // ── NEW: preview bytes for the captured image ──
  Uint8List? _previewBytes;
  bool _isCompressing = false; // shows a small progress indicator

  bool isLoading = false;
  List<Map<String, dynamic>> foodExpenses = [];
  String userId = '';
  String token = '';
  String latitude = '';
  String longitude = '';

  final List<String> foodTypes = ['Breakfast', 'Lunch', 'Dinner', 'Others'];
  final FlutterSecureStorage secureStorage = FlutterSecureStorage();

  // Design tokens
  final Color _kRed = const Color(0xffDD2026);

  // Animation
  final GlobalKey _viewButtonKey = GlobalKey();
  late AnimationController _bubbleController;
  late Animation<double> _bubbleScale;
  late Animation<double> _bubbleOpacity;
  late Animation<Offset> _bubbleOffset;
  OverlayEntry? _overlayEntry;

  @override
  void initState() {
    super.initState();
    _fetchTokenAndUserId();
    _getCurrentLocation();

    _bubbleController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );

    _bubbleScale = TweenSequence<double>([
      TweenSequenceItem(
          tween: Tween(begin: 0.3, end: 1.2)
              .chain(CurveTween(curve: Curves.easeOut)),
          weight: 40),
      TweenSequenceItem(
          tween: Tween(begin: 1.2, end: 1.0)
              .chain(CurveTween(curve: Curves.elasticOut)),
          weight: 30),
      TweenSequenceItem(
          tween: Tween(begin: 1.0, end: 0.0)
              .chain(CurveTween(curve: Curves.easeIn)),
          weight: 30),
    ]).animate(_bubbleController);

    _bubbleOpacity = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 0.0, end: 1.0), weight: 20),
      TweenSequenceItem(tween: Tween(begin: 1.0, end: 1.0), weight: 60),
      TweenSequenceItem(tween: Tween(begin: 1.0, end: 0.0), weight: 20),
    ]).animate(_bubbleController);

    _bubbleOffset = Tween<Offset>(
      begin: Offset.zero,
      end: const Offset(0, -1.0),
    ).animate(CurvedAnimation(
      parent: _bubbleController,
      curve: Curves.easeInOut,
    ));
  }

  @override
  void dispose() {
    _bubbleController.dispose();
    _overlayEntry?.remove();
    super.dispose();
  }

  // ── Animated bubble trigger ──
  void _triggerBubbleAnimation() {
    _overlayEntry?.remove();
    _overlayEntry = null;

    final RenderBox? renderBox =
        _viewButtonKey.currentContext?.findRenderObject() as RenderBox?;
    if (renderBox == null) return;

    final Offset position = renderBox.localToGlobal(Offset.zero);
    final Size size = renderBox.size;

    _overlayEntry = OverlayEntry(
      builder: (context) {
        return AnimatedBuilder(
          animation: _bubbleController,
          builder: (context, child) {
            return Positioned(
              left: position.dx + size.width / 2 - 22,
              top: position.dy +
                  size.height / 2 -
                  22 +
                  (_bubbleOffset.value.dy * 80),
              child: IgnorePointer(
                child: Opacity(
                  opacity: _bubbleOpacity.value.clamp(0.0, 1.0),
                  child: Transform.scale(
                    scale: _bubbleScale.value.clamp(0.0, 2.0),
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: Colors.green.shade600,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: Colors.green.withOpacity(0.5),
                            blurRadius: 12,
                            spreadRadius: 2,
                          ),
                        ],
                      ),
                      alignment: Alignment.center,
                      child: const Text(
                        '+1',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );

    Overlay.of(context).insert(_overlayEntry!);
    _bubbleController.forward(from: 0).then((_) {
      _overlayEntry?.remove();
      _overlayEntry = null;
    });
  }

  // ── Section header with red accent + View List button on right ──
  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 3,
            height: 14,
            decoration: BoxDecoration(
              color: _kRed,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            title,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: Colors.black87,
              letterSpacing: 0.3,
            ),
          ),
          const Spacer(),
          // View List pill button
          GestureDetector(
            key: _viewButtonKey,
            onTap: _showExpensesDialog,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              padding:
                  const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: foodExpenses.isNotEmpty
                    ? Colors.blueGrey.shade700
                    : Colors.blueGrey.shade200,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.visibility_outlined,
                      color: Colors.white, size: 13),
                  const SizedBox(width: 5),
                  const Text(
                    'View List',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                      fontSize: 11,
                    ),
                  ),
                  if (foodExpenses.isNotEmpty) ...[
                    const SizedBox(width: 5),
                    _CountBadge(count: foodExpenses.length),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Input decoration ──
  InputDecoration _inputDecoration(String label, IconData icon) {
    return InputDecoration(
      labelText: label,
      labelStyle: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w500,
        color: Colors.grey.shade700,
      ),
      prefixIcon: Icon(icon, size: 18, color: Colors.grey.shade600),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: Colors.grey.shade300),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: Colors.grey.shade300),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: _kRed, width: 1.5),
      ),
      contentPadding:
          const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
    );
  }

  Future<void> _getCurrentLocation() async {
    try {
      Position position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );
      setState(() {
        latitude = position.latitude.toString();
        longitude = position.longitude.toString();
      });
    } catch (e) {
      print('Error fetching location: $e');
    }
  }

  Future<void> _fetchTokenAndUserId() async {
    token = await secureStorage.read(key: 'token') ?? '';
    userId = await secureStorage.read(key: 'user_id') ?? '';
  }

  Future<void> _selectDate(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: selectedDate,
      firstDate: DateTime.now().subtract(const Duration(days: 7)),
      lastDate: DateTime.now(),
    );
    if (picked != null && picked != selectedDate) {
      setState(() {
        selectedDate = picked;
      });
    }
  }

  // ── UPDATED: pick image → compress → store bytes + base64 ──
  Future<void> _pickImage() async {
    final ImagePicker picker = ImagePicker();
    final XFile? image = await picker.pickImage(source: ImageSource.camera);
    if (image == null) return;

    setState(() => _isCompressing = true);

    try {
      // Read raw bytes from the captured file.
      final Uint8List rawBytes = await image.readAsBytes();

      // Compress to ≤ 250 KB using our utility.
      final Uint8List compressedBytes =
          await compressImageToMaxSize(rawBytes, maxSizeKB: 250);

      final int originalKB = rawBytes.lengthInBytes ~/ 1024;
      final int compressedKB = compressedBytes.lengthInBytes ~/ 1024;

      setState(() {
        _image = image;
        _previewBytes = compressedBytes; // ← used for inline preview
        base64Image =
            'data:image/jpeg;base64,${base64Encode(compressedBytes)}';
        _isCompressing = false;
      });

      if (mounted) {
        // ScaffoldMessenger.of(context).showSnackBar(
        //   // SnackBar(
        //   //   content: Text(
        //   //     'Image compressed: ${originalKB} KB → ${compressedKB} KB',
        //   //   ),
        //   //   backgroundColor: Colors.green.shade700,
        //   //   behavior: SnackBarBehavior.floating,
        //   //   duration: const Duration(seconds: 2),
        //   // ),
        // );
      }
    } catch (e) {
      setState(() => _isCompressing = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Image compression failed: $e'),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  // ── NEW: full-screen image viewer ──
  void _showImagePreview(Uint8List bytes) {
    showDialog(
      context: context,
      barrierColor: Colors.black87,
      builder: (_) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: EdgeInsets.zero,
        child: Stack(
          alignment: Alignment.topRight,
          children: [
            InteractiveViewer(
              child: Image.memory(bytes, fit: BoxFit.contain),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: GestureDetector(
                onTap: () => Navigator.of(context).pop(),
                child: Container(
                  decoration: const BoxDecoration(
                    color: Colors.black54,
                    shape: BoxShape.circle,
                  ),
                  padding: const EdgeInsets.all(8),
                  child: const Icon(Icons.close, color: Colors.white, size: 20),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── NEW: inline image preview card ──
  Widget _buildImagePreview() {
    if (_isCompressing) {
      return Container(
        height: 90,
        decoration: BoxDecoration(
          color: Colors.grey.shade100,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.grey.shade300),
        ),
        alignment: Alignment.center,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox(
              height: 18,
              width: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: _kRed,
              ),
            ),
            const SizedBox(width: 10),
            Text(
              'Compressing image…',
              style:
                  TextStyle(fontSize: 13, color: Colors.grey.shade600),
            ),
          ],
        ),
      );
    }

    if (_previewBytes == null) return const SizedBox.shrink();

    return GestureDetector(
      onTap: () => _showImagePreview(_previewBytes!),
      child: Stack(
        alignment: Alignment.topRight,
        children: [
          Container(
            height: 110,
            width: double.infinity,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.grey.shade300),
              boxShadow: [
                BoxShadow(
                  color: Colors.grey.withOpacity(0.12),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Image.memory(
                _previewBytes!,
                fit: BoxFit.cover,
                width: double.infinity,
              ),
            ),
          ),
          // Size badge
          Positioned(
            bottom: 8,
            left: 8,
            child: Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: Colors.black54,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                '${(_previewBytes!.lengthInBytes / 1024).toStringAsFixed(0)} KB',
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.w600),
              ),
            ),
          ),
          // Tap-to-preview hint
          Positioned(
            bottom: 8,
            right: 8,
            child: Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: Colors.black45,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Row(
                children: [
                  Icon(Icons.zoom_in_rounded,
                      color: Colors.white, size: 12),
                  SizedBox(width: 3),
                  Text('Tap to preview',
                      style:
                          TextStyle(color: Colors.white, fontSize: 10)),
                ],
              ),
            ),
          ),
          // Retake button
          Positioned(
            top: 6,
            right: 6,
            child: GestureDetector(
              onTap: _pickImage,
              child: Container(
                padding: const EdgeInsets.all(5),
                decoration: const BoxDecoration(
                  color: Colors.black54,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.refresh_rounded,
                    color: Colors.white, size: 14),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _addFoodExpense() {
    final String amount = amountController.text.trim();
    final String date = DateFormat('yyyy-MM-dd').format(selectedDate);
    final String? imageBase64 = base64Image;

    bool isImageRequired =
        double.tryParse(amount) != null && double.parse(amount) > 150;

    if (amount.isEmpty || selectedFoodType == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please fill all the fields!'),
          backgroundColor: Colors.red,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    if (isImageRequired && imageBase64 == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content:
              Text('Image is required for amount greater than 150!'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() {
      foodExpenses.add({
        'exp_date': date,
        'f_type': selectedFoodType,
        'amount': amount,
        'fooding_image': imageBase64,
      });

      amountController.clear();
      selectedFoodType = 'Breakfast';
      _image = null;
      base64Image = null;
      _previewBytes = null; // ← clear preview
      selectedDate = DateTime.now();
    });

    // ── Trigger bubble animation ──
    _triggerBubbleAnimation();

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
          content: Text('Food Expense Added Successfully!')),
    );
  }

  void _showExpensesDialog() {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return Dialog(
              insetPadding: const EdgeInsets.all(20),
              child: Container(
                width: MediaQuery.of(context).size.width * 0.9,
                height: MediaQuery.of(context).size.height * 0.8,
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    const Text(
                      'Food Expenses',
                      style: TextStyle(
                          fontSize: 20, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Only for Outstation Duty',
                      style: TextStyle(
                          fontSize: 14, color: Colors.grey[600]),
                    ),
                    const SizedBox(height: 12),
                    Expanded(
                      child: foodExpenses.isEmpty
                          ? const Center(
                              child: Text('No expenses added yet.',
                                  style: TextStyle(
                                      fontSize: 16,
                                      color: Colors.grey)),
                            )
                          : ListView.builder(
                              itemCount: foodExpenses.length,
                              itemBuilder: (context, index) {
                                return Card(
                                  margin: const EdgeInsets.symmetric(
                                      vertical: 8),
                                  shape: RoundedRectangleBorder(
                                    borderRadius:
                                        BorderRadius.circular(12),
                                  ),
                                  elevation: 4,
                                  child: Padding(
                                    padding: const EdgeInsets.all(12.0),
                                    child: Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                'Date: ${foodExpenses[index]['exp_date']}',
                                                style: const TextStyle(
                                                    fontWeight:
                                                        FontWeight.bold,
                                                    fontSize: 14),
                                              ),
                                              Text(
                                                  'Type: ${foodExpenses[index]['f_type']}'),
                                              Text(
                                                'Amount: ₹${foodExpenses[index]['amount']}',
                                                style: const TextStyle(
                                                    color: Colors.green),
                                              ),
                                            ],
                                          ),
                                        ),
                                        Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.end,
                                          children: [
                                            IconButton(
                                              icon: const Icon(
                                                  Icons.delete,
                                                  color: Colors.red),
                                              onPressed: () {
                                                setDialogState(() {
                                                  foodExpenses
                                                      .removeAt(index);
                                                });
                                                setState(() {});
                                                ScaffoldMessenger.of(
                                                        context)
                                                    .showSnackBar(
                                                  const SnackBar(
                                                      content: Text(
                                                          'Expense Deleted Successfully!')),
                                                );
                                              },
                                            ),
                                            if (foodExpenses[index]
                                                    ['fooding_image'] !=
                                                null)
                                              GestureDetector(
                                                onTap: () {
                                                  final bytes =
                                                      base64Decode(
                                                    foodExpenses[
                                                                index][
                                                            'fooding_image']
                                                        .split(',')
                                                        .last,
                                                  );
                                                  _showImagePreview(
                                                      bytes);
                                                },
                                                child: Padding(
                                                  padding:
                                                      const EdgeInsets.only(
                                                          right: 8.0),
                                                  child: ClipRRect(
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            8),
                                                    child: Image.memory(
                                                      base64Decode(
                                                        foodExpenses[index]
                                                                ['fooding_image']
                                                            .split(',')
                                                            .last,
                                                      ),
                                                      width: 60,
                                                      height: 60,
                                                      fit: BoxFit.cover,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                    ),
                    const SizedBox(height: 16),
                    Align(
                      alignment: Alignment.bottomRight,
                      child: TextButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text('Close'),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _submitAllExpenses() async {
    if (foodExpenses.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please add at least one expense!'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    await _fetchTokenAndUserId();

    if (token.isEmpty || userId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Token or User ID not found!')),
      );
      return;
    }

    setState(() {
      isLoading = true;
    });

    final Map<String, dynamic> payload = {
      "data": foodExpenses,
      "user_id": userId,
      "lati": latitude,
      "longi": longitude,
    };

    final Uri url = Uri.parse('$baseUrl/fooding-exp');
    final response = await http.post(
      url,
      headers: {
        'X-App-Version': '2.1.1',
        'Authorization': 'Bearer $token',
        'Content-Type': 'application/json',
      },
      body: jsonEncode(payload),
    );

    setState(() {
      isLoading = false;
    });

    if (response.statusCode == 200) {
      final responseData = json.decode(response.body);
      if (responseData['message'] != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(responseData['message']),
            backgroundColor: Colors.green,
            behavior: SnackBarBehavior.floating,
          ),
        );
        setState(() {
          foodExpenses.clear();
        });
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Expenses not successfully submitted!')),
        );
      }
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Failed to submit expenses!')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    bool showImageButton = double.tryParse(amountController.text) !=
            null &&
        double.parse(amountController.text) > 150;

    return Container(
      color: Colors.grey[50],
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── Food Expense Card ──
              Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.grey.shade200),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.grey.withOpacity(0.1),
                      blurRadius: 8,
                      spreadRadius: 2,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Header row: title + view list button
                      _buildSectionHeader('Food Expense'),
                      Text(
                        'Only for Outstation Duty',
                        style: TextStyle(
                          fontSize: 11,
                          color: Colors.grey[600],
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Date Picker
                      GestureDetector(
                        onTap: () => _selectDate(context),
                        child: AbsorbPointer(
                          child: TextField(
                            controller: TextEditingController(
                              text: DateFormat('yyyy-MM-dd')
                                  .format(selectedDate),
                            ),
                            decoration: _inputDecoration(
                                'Date', Icons.date_range),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Food Type Dropdown
                      Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(8),
                          border:
                              Border.all(color: Colors.grey.shade300),
                        ),
                        child: DropdownButton2<String>(
                          value: selectedFoodType,
                          hint: Row(
                            children: [
                              Icon(Icons.fastfood,
                                  color: Colors.grey[600], size: 18),
                              const SizedBox(width: 10),
                              Text(
                                'Select Food Type',
                                style: TextStyle(
                                    fontSize: 13,
                                    color: Colors.grey.shade700),
                              ),
                            ],
                          ),
                          items: foodTypes.map((String type) {
                            return DropdownMenuItem<String>(
                              value: type,
                              child: Row(
                                children: [
                                  Icon(Icons.fastfood,
                                      color: Colors.grey[600],
                                      size: 18),
                                  const SizedBox(width: 10),
                                  Text(type,
                                      style: const TextStyle(
                                          fontSize: 13)),
                                ],
                              ),
                            );
                          }).toList(),
                          onChanged: (value) {
                            setState(() {
                              selectedFoodType = value;
                            });
                          },
                          underline: Container(),
                          buttonStyleData: ButtonStyleData(
                            height: 50,
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(8),
                              color: Colors.transparent,
                            ),
                          ),
                          dropdownStyleData: DropdownStyleData(
                            maxHeight: 200,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(8),
                              color: Colors.white,
                            ),
                            elevation: 8,
                          ),
                          iconStyleData: IconStyleData(
                            icon: Icon(Icons.arrow_drop_down,
                                color: Colors.grey[600]),
                            iconSize: 24,
                          ),
                          menuItemStyleData: const MenuItemStyleData(
                            height: 48,
                            padding:
                                EdgeInsets.symmetric(horizontal: 16),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Amount Input
                      TextField(
                        controller: amountController,
                        keyboardType: TextInputType.number,
                        decoration: _inputDecoration(
                            'Amount', Icons.currency_rupee_rounded),
                        onChanged: (value) {
                          setState(() {});
                        },
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 20),

              // ── Camera Button (conditional) ──
              if (showImageButton) ...[
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: _isCompressing ? null : _pickImage,
                    icon: _isCompressing
                        ? const SizedBox(
                            height: 18,
                            width: 18,
                            child: CircularProgressIndicator(
                                color: Colors.white, strokeWidth: 2),
                          )
                        : const Icon(Icons.camera_alt_outlined,
                            color: Colors.white),
                    label: Text(
                      _isCompressing
                          ? 'Compressing…'
                          : _previewBytes != null
                              ? 'Retake Image'
                              : 'Take Expense Image',
                      style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w600),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.blue.shade700,
                      padding:
                          const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      elevation: 0,
                    ),
                  ),
                ),
                const SizedBox(height: 12),

                // ── Image Preview ──
                _buildImagePreview(),

                if (_previewBytes != null) const SizedBox(height: 12),
              ],

              // ── Add To List Button ──
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _addFoodExpense,
                  icon: const Icon(Icons.add_rounded,
                      color: Colors.white),
                  label: const Text(
                    'Add To List',
                    style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green.shade700,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    elevation: 0,
                  ),
                ),
              ),

              const SizedBox(height: 24),

              // ── Submit All Button ──
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: isLoading ? null : _submitAllExpenses,
                  icon: isLoading
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2,
                          ),
                        )
                      : const Icon(Icons.check_circle_outline,
                          color: Colors.white),
                  label: Text(
                    isLoading ? 'Submitting...' : 'Submit Expense',
                    style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 15),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _kRed,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    elevation: 2,
                    shadowColor: _kRed.withOpacity(0.3),
                  ),
                ),
              ),
              const SizedBox(height: 40),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Animated count badge widget ──
class _CountBadge extends StatefulWidget {
  final int count;
  const _CountBadge({required this.count});

  @override
  State<_CountBadge> createState() => _CountBadgeState();
}

class _CountBadgeState extends State<_CountBadge>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _scale;
  int _prevCount = 0;

  @override
  void initState() {
    super.initState();
    _prevCount = widget.count;
    _ctrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 400));
    _scale = TweenSequence<double>([
      TweenSequenceItem(
          tween: Tween(begin: 1.0, end: 1.5)
              .chain(CurveTween(curve: Curves.easeOut)),
          weight: 40),
      TweenSequenceItem(
          tween: Tween(begin: 1.5, end: 1.0)
              .chain(CurveTween(curve: Curves.elasticOut)),
          weight: 60),
    ]).animate(_ctrl);
  }

  @override
  void didUpdateWidget(_CountBadge oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.count != _prevCount) {
      _prevCount = widget.count;
      _ctrl.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (_, __) => Transform.scale(
        scale: _scale.value,
        child: Container(
          padding:
              const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            '${widget.count}',
            style: const TextStyle(
              color: Colors.blue,
              fontWeight: FontWeight.w800,
              fontSize: 10,
            ),
          ),
        ),
      ),
    );
  }
}