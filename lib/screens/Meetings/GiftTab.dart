import 'dart:io';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http;
import 'package:test/config/url.dart';

class GiftTab extends StatefulWidget {
  final int meetingId;
  final int attendiesId;

  const GiftTab({
    super.key,
    required this.meetingId,
    required this.attendiesId,
  });

  @override
  State<GiftTab> createState() => _GiftTabState();
}

class _GiftTabState extends State<GiftTab> {
  File? _image;
  final ImagePicker _picker = ImagePicker();
  final FlutterSecureStorage _storage = const FlutterSecureStorage();

  bool _isLoading = true;
  bool _isSubmitting = false;
  String _errorMessage = '';

  Map<String, dynamic>? _allocatedGift;

  @override
  void initState() {
    super.initState();
    _fetchGiftData();
  }

  Future<void> _fetchGiftData() async {
    try {
      final token = await _storage.read(key: 'token');
      final userId = await _storage.read(key: 'user_id');

      if (token == null || userId == null) {
        throw Exception("Token or User ID not found");
      }

      final url = Uri.parse("$baseUrl/fetch-gift");
      final response = await http.post(
        url,
        headers: {
          'X-App-Version': '2.1.1',
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'meeting_id': widget.meetingId,
          'attendies_id': widget.attendiesId,
        }),
      );

      final data = jsonDecode(response.body);
      print("RESPONSE GIFT $data");

      if (response.statusCode == 200) {
        if (data['success'] == true) {
          setState(() {
            _allocatedGift = data['data'];
            _isLoading = false;
            _errorMessage = '';
          });
        } else {
          // success: false case
          setState(() {
            final msg = data['message'];
            final dataField = data['data'];

            if (dataField != null && dataField is String && dataField.isNotEmpty && dataField != 'false') {
              _errorMessage = dataField;
            } else if (msg != null && msg.toString() != 'false' && msg.toString().isNotEmpty) {
              _errorMessage = msg.toString();
            } else {
              _errorMessage = "No gift data found";
            }
            _isLoading = false;
          });
        }
      } else {
        throw Exception("HTTP Error: ${response.statusCode}");
      }
    } catch (e) {
      setState(() {
        _errorMessage = "Error fetching gift data. Please try again later.";
        _isLoading = false;
      });
      print("Error fetching gift data: $e");
    }
  }

  Future<String?> _convertImageToBase64() async {
    if (_image == null) return null;
    final bytes = await _image!.readAsBytes();
    final base64String = base64Encode(bytes);
    return 'data:image/png;base64,$base64String';
  }

  Future<void> _submitDistribution() async {
    if (_image == null) return;

    setState(() => _isSubmitting = true);

    try {
      final token = await _storage.read(key: 'token');
      final userId = await _storage.read(key: 'user_id');

      if (token == null || userId == null) {
        throw Exception("Token or User ID not found");
      }

      final fileUrl = await _convertImageToBase64();
      if (fileUrl == null) throw Exception("Failed to convert image");

      print("========== FORM DATA ==========");
      print("meeting_id: ${widget.meetingId}");
      print("attendies_id: ${widget.attendiesId}");
      print("file_url (first 100 chars): ${fileUrl.substring(0, 100)}...");
      print("file_url total length: ${fileUrl.length} characters");
      print("================================");

      final url = Uri.parse("$baseUrl/submit-gift-img");
      final response = await http.post(
        url,
        headers: {
          'X-App-Version': '2.1.1',
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'meeting_id': widget.meetingId,
          'attendies_id': widget.attendiesId,
          'file_url': fileUrl,
        }),
      );

      final data = jsonDecode(response.body);
      print("RESPONSE SUBMIT GIFT $data");

      if (!mounted) return;

      if (response.statusCode == 200 && data['success'] == true) {
        final msg = data['message'];
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text((msg != null && msg.toString() != 'false') 
                ? msg.toString() 
                : 'Gift distribution saved successfully!'),
            backgroundColor: Colors.green,
          ),
        );
        // Refresh gift data to reflect updated distribute_status
        setState(() {
          _image = null;
          _isLoading = true;
          _errorMessage = '';
        });
        _fetchGiftData();
      } else {
        final msg = data['message'];
        final dataField = data['data'];
        String errorText = 'Submission failed. Please try again.';
        
        if (dataField != null && dataField is String && dataField.isNotEmpty && dataField != 'false') {
          errorText = dataField;
        } else if (msg != null && msg.toString() != 'false' && msg.toString().isNotEmpty) {
          errorText = msg.toString();
        }

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(errorText),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      print("Error submitting gift: $e");
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error submitting distribution: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _pickImageFromCamera() async {
    try {
      final XFile? pickedFile = await _picker.pickImage(
        source: ImageSource.camera,
        imageQuality: 80,
      );
      if (pickedFile != null) {
        setState(() {
          _image = File(pickedFile.path);
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error capturing image: $e')),
        );
      }
    }
  }

  bool get _isAlreadyDistributed {
    return (_allocatedGift?['distribute_status'] ?? 0) == 1;
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.grey[50],
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: _isLoading
          ? const SizedBox(
              height: 300,
              child: Center(child: CircularProgressIndicator()),
            )
          : _errorMessage.isNotEmpty
              ? Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(top: 20, bottom: 20),
                  padding: const EdgeInsets.symmetric(vertical: 50, horizontal: 24),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: Colors.grey.shade200),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.02),
                        blurRadius: 15,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: const Color(0xFFDD2026).withOpacity(0.08),
                          shape: BoxShape.circle,
                          border: Border.all(color: const Color(0xFFDD2026).withOpacity(0.2)),
                        ),
                        child: const Icon(
                          Icons.inbox_rounded,
                          color: Color(0xFFDD2026),
                          size: 48,
                        ),
                      ),
                      const SizedBox(height: 24),
                      Text(
                        _errorMessage.toLowerCase().contains('allocated') 
                            ? 'Not Allocated' 
                            : 'No Data Found',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF1A1A1A),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        _errorMessage,
                        style: TextStyle(
                          fontSize: 15,
                          color: Colors.grey.shade600,
                          height: 1.4,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildSummaryCard(),
                    const SizedBox(height: 16),

                    // Meeting & Attendee ID info
                    // Container(
                    //   padding: const EdgeInsets.all(12),
                    //   decoration: BoxDecoration(
                    //     color: Colors.blue.shade50,
                    //     borderRadius: BorderRadius.circular(8),
                    //     border: Border.all(color: Colors.blue.shade200),
                    //   ),
                    //   child: Row(
                    //     mainAxisAlignment: MainAxisAlignment.spaceAround,
                    //     children: [
                    //       Text(
                    //         'Meeting ID: ${widget.meetingId}',
                    //         style: TextStyle(
                    //           fontWeight: FontWeight.w600,
                    //           color: Colors.blue.shade800,
                    //         ),
                    //       ),
                    //       Text(
                    //         'Attendee ID: ${widget.attendiesId}',
                    //         style: TextStyle(
                    //           fontWeight: FontWeight.w600,
                    //           color: Colors.blue.shade800,
                    //         ),
                    //       ),
                    //     ],
                    //   ),
                    // ),
                    // const SizedBox(height: 24),

                    const Text(
                      'Your Allocated Gift',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF1A1A1A),
                      ),
                    ),
                    const SizedBox(height: 12),
                    _buildAllocatedGiftCard(),
                    const SizedBox(height: 24),

                    // Conditionally show proof section OR already distributed banner
                    if (_isAlreadyDistributed) ...[
                      _buildAlreadyDistributedBanner(),
                    ] else ...[
                      const Text(
                        'Proof of Distribution',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF1A1A1A),
                        ),
                      ),
                      const SizedBox(height: 12),
                      _buildImageUploadSection(),
                      const SizedBox(height: 24),

                      // Submit Button
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: (_image != null && !_isSubmitting)
                              ? _submitDistribution
                              : null,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFFDD2026),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            elevation: 2,
                            disabledBackgroundColor: Colors.grey.shade300,
                          ),
                          child: _isSubmitting
                              ? const SizedBox(
                                  height: 20,
                                  width: 20,
                                  child: CircularProgressIndicator(
                                    color: Colors.white,
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Text(
                                  'Submit Distribution',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                        ),
                      ),

                      if (_image == null)
                        Padding(
                          padding: const EdgeInsets.only(top: 8.0),
                          child: Text(
                            'Please capture a photo as proof of distribution',
                            style: TextStyle(
                              color: Colors.grey.shade600,
                              fontSize: 13,
                              fontStyle: FontStyle.italic,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                    ],
                  ],
                ),
      ),
    );
  }

  Widget _buildAlreadyDistributedBanner() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
      decoration: BoxDecoration(
        color: Colors.green.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.green.shade300, width: 1),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.green.shade100,
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.check_circle_rounded,
              color: Colors.green.shade700,
              size: 36,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Gift Already Distributed',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: Colors.green.shade800,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'This gift has already been distributed to the attendee.',
            style: TextStyle(
              fontSize: 13,
              color: Colors.green.shade700,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade300, width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Your Gift Status',
                style: TextStyle(
                  color: Colors.grey,
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                _isAlreadyDistributed ? 'Distributed' : '1 Gift Allocated',
                style: TextStyle(
                  color: _isAlreadyDistributed
                      ? Colors.green.shade700
                      : const Color(0xFF1A1A1A),
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: _isAlreadyDistributed
                  ? Colors.green.shade100
                  : Colors.grey.shade200,
              shape: BoxShape.circle,
            ),
            child: Icon(
              _isAlreadyDistributed
                  ? Icons.check_circle_outline
                  : Icons.card_giftcard,
              color: _isAlreadyDistributed
                  ? Colors.green.shade700
                  : Colors.grey.shade700,
              size: 32,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAllocatedGiftCard() {
    final giftName = _allocatedGift?['allocate_gift_name'] ?? 'N/A';
    final giftImageUrl = _allocatedGift?['allocate_gift_image_url'];

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade300, width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.08),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (giftImageUrl != null)
            ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
              child: Image.network(
                giftImageUrl,
                width: double.infinity,
                height: 220,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) => _buildPlaceholderImage(),
                loadingBuilder: (context, child, loadingProgress) {
                  if (loadingProgress == null) return child;
                  return const SizedBox(
                    height: 220,
                    child: Center(
                      child: CircularProgressIndicator(color: Color(0xFFDD2026)),
                    ),
                  );
                },
              ),
            )
          else
            _buildPlaceholderImage(),
          Padding(
            padding: const EdgeInsets.all(20.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  giftName,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 18,
                    color: Color(0xFF1A1A1A),
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: const Color(0xFFDD2026).withOpacity(0.1),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Text(
                    'Quantity: 1',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: Color(0xFFDD2026),
                      fontSize: 14,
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

  Widget _buildPlaceholderImage() {
    return Container(
      width: double.infinity,
      height: 220,
      decoration: const BoxDecoration(
        color: Color(0xFFF8F9FA),
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      child: Icon(Icons.card_giftcard, color: Colors.grey.shade400, size: 64),
    );
  }

  Widget _buildImageUploadSection() {
    return GestureDetector(
      onTap: _isSubmitting ? null : _pickImageFromCamera,
      child: Container(
        height: 160,
        width: double.infinity,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: _image == null ? Colors.grey.shade300 : Colors.grey.shade400,
            width: 1,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.grey.withOpacity(0.05),
              blurRadius: 10,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: _image != null
            ? Stack(
                fit: StackFit.expand,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: Image.file(_image!, fit: BoxFit.cover),
                  ),
                  if (!_isSubmitting)
                    Positioned(
                      top: 8,
                      right: 8,
                      child: GestureDetector(
                        onTap: () => setState(() => _image = null),
                        child: Container(
                          padding: const EdgeInsets.all(4),
                          decoration: const BoxDecoration(
                            color: Colors.black54,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.close,
                              color: Colors.white, size: 20),
                        ),
                      ),
                    ),
                  Positioned(
                    bottom: 12,
                    left: 0,
                    right: 0,
                    child: Container(
                      margin: const EdgeInsets.symmetric(horizontal: 16),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.black54,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Text(
                        '✓ Photo captured',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
                ],
              )
            : Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade100,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Icons.camera_alt,
                        size: 32, color: Colors.grey.shade600),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Tap to capture photo',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: Colors.grey.shade800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Camera only - proof of distribution',
                    style: TextStyle(fontSize: 13, color: Colors.grey.shade500),
                  ),
                ],
              ),
      ),
    );
  }
}