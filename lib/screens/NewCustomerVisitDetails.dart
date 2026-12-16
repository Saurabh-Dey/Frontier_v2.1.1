import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'dart:convert';
import 'dart:io';
import 'dart:async';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:geolocator/geolocator.dart';
import 'package:test/config/url.dart';
import 'package:test/helper/appbar_helper.dart';
import 'package:test/screens/NewCustomerDiscussionForm.dart';
import 'package:test/widgets/custom_drawer.dart';
import 'package:record/record.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:http_parser/http_parser.dart';
import 'package:test/helper/voice_analysis_helper.dart';
import 'package:test/screens/Help/ai_chat_modal.dart';

const _kRed = Color(0xffDD2026);
const _kPageBg = Color(0xFFF4F6FA);
const _kTextDark = Color(0xFF1A1D23);
const _kTextMid = Color(0xFF5A6072);
const _kTextLight = Color(0xFF9BA3B5);
const _kBlue = Color(0xFF1A73E8);
const _kGreen = Color(0xFF27AE60);
const _kBorderLeft = 5.0;

class NewCustomerVisitDetails extends StatefulWidget {
  final int prospectId;
  final dynamic visitId;

  const NewCustomerVisitDetails({
    super.key,
    required this.prospectId,
    this.visitId,
  });

  @override
  _NewCustomerVisitDetailsState createState() =>
      _NewCustomerVisitDetailsState();
}

class _NewCustomerVisitDetailsState extends State<NewCustomerVisitDetails> {
  final FlutterSecureStorage storage = const FlutterSecureStorage();
  bool isEndingVisit = false;
  late Future<Map<String, dynamic>> _customerDetailsFuture;
  final TextEditingController _remarksController = TextEditingController();

  String? currentVisitId;

  File? _capturedImageFile;
  String? _capturedImageBase64;
  bool _isImageCaptured = false;
  bool _isImageLoading = false;

  String? _audioAnalysisJson;
  StateSetter? _dialogSetState;
  late VoiceAnalysisHelper _voiceHelper;
  bool _remarksError = false;

  @override
  void initState() {
    super.initState();
    _voiceHelper = VoiceAnalysisHelper(
      notesController: _remarksController,
      onStateChanged: () {
        if (mounted) setState(() {});
      },
      onDialogStateChanged: () => _dialogSetState?.call(() {}),
      onRemarksErrorCleared: () {
        if (mounted) setState(() => _remarksError = false);
      },
      onAnalysisReady: (json) {
        if (mounted) setState(() => _audioAnalysisJson = json);
      },
      context: context,
    );
    currentVisitId = widget.visitId?.toString();
    _customerDetailsFuture = fetchNewCustomerDetails();
    if (currentVisitId == null ||
        currentVisitId!.isEmpty ||
        currentVisitId == "null") {
      _fetchActiveVisitIdFromApi();
    }
  }

  @override
  void dispose() {
    _remarksController.dispose();
    _voiceHelper.dispose();
    super.dispose();
  }

  Future<String?> _fetchToken() async {
    return await storage.read(key: 'token');
  }

  Future<String?> _fetchActiveVisitIdFromApi() async {
    try {
      final token = await _fetchToken();
      if (token == null) return null;

      final response = await http.post(
        Uri.parse('$baseUrl/fetch-visit-data'),
        headers: {
          'X-App-Version': '2.1.1',
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({}),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['success'] == true && data['data'] != null) {
          final vid = (data['data']['visit_id'] ?? data['data']['visitId'])
              ?.toString();
          if (vid != null && vid.isNotEmpty && vid != "null") {
            if (mounted) {
              setState(() {
                currentVisitId = vid;
              });
            } else {
              currentVisitId = vid;
            }
            debugPrint("Retrieved active visit_id from /fetch-visit-data API: $vid");
            return vid;
          }
        }
      }
    } catch (e) {
      debugPrint("Error fetching active visit_id from API: $e");
    }
    return null;
  }

  Future<Map<String, dynamic>> fetchNewCustomerDetails() async {
    final token = await _fetchToken();

    if (token == null) {
      throw Exception('Token not found. Please log in again.');
    }

    final response = await http.post(
      Uri.parse('$baseUrl/new-cust-details'),
      body: jsonEncode({'prospect_id': widget.prospectId}),
      headers: {
        'X-App-Version': '2.1.1',
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
    );

    if (response.statusCode == 200) {
      final responseData = json.decode(response.body);
      print("responseData for new customer visit details: $responseData");
      if (responseData['success'] == true) {
        final rawVid = responseData['data']?['visit_id'] ??
            responseData['data']?['visitId'] ??
            responseData['visit_id'];
        if (rawVid != null &&
            rawVid.toString().isNotEmpty &&
            rawVid.toString() != "null") {
          currentVisitId = rawVid.toString();
        }
        return responseData;
      } else {
        throw Exception(
            responseData['message'] ?? 'Failed to fetch customer details.');
      }
    } else {
      throw Exception(
          'Failed to fetch customer details. HTTP status: ${response.statusCode}');
    }
  }

  Future<void> showEndVisitConfirmationDialog() async {
    _remarksController.clear();
    
    setState(() {
      _remarksError = false;
      _capturedImageFile = null;
      _capturedImageBase64 = null;
      _isImageCaptured = false;
      _isImageLoading = false;
      _audioAnalysisJson = null;
      _voiceHelper.reset();
    });
    _dialogSetState = null;

    Future<void> captureAndCompressImage(StateSetter setDialogState) async {
      try {
        final ImagePicker picker = ImagePicker();
        final XFile? photo = await picker.pickImage(
          source: ImageSource.camera,
          imageQuality: 100,
        );
        if (photo == null) return;

        setDialogState(() {
          _isImageLoading = true;
        });
        
        File file = File(photo.path);
        int length = await file.length();
        
        if (length < 200 * 1024) {
          final bytes = await file.readAsBytes();
          setDialogState(() {
            _capturedImageBase64 = base64Encode(bytes);
            _capturedImageFile = file;
            _isImageCaptured = true;
            _isImageLoading = false;
          });
          return;
        }
        
        int quality = 80;
        XFile? compressedFile;
        String targetPath = "${photo.path}_compressed.jpg";
        
        while (quality > 5) {
          compressedFile = await FlutterImageCompress.compressAndGetFile(
            photo.path,
            targetPath,
            quality: quality,
          );
          if (compressedFile != null) {
            int compressedLength = await compressedFile.length();
            if (compressedLength < 200 * 1024) {
              break;
            }
          }
          quality -= 15;
        }
        
        if (compressedFile != null) {
          final bytes = await compressedFile.readAsBytes();
          setDialogState(() {
            _capturedImageBase64 = base64Encode(bytes);
            _capturedImageFile = File(compressedFile!.path);
            _isImageCaptured = true;
            _isImageLoading = false;
          });
        } else {
          setDialogState(() {
            _isImageLoading = false;
          });
        }
      } catch (e) {
        debugPrint("Error capturing image: $e");
        setDialogState(() {
          _isImageLoading = false;
        });
      }
    }

    bool isSubmittingVisit = false;

    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black.withOpacity(0.6),
      builder: (BuildContext dialogContext) {
        return StatefulBuilder(
          builder: (BuildContext ctx, StateSetter setDialogState) {
            _dialogSetState = setDialogState;
            _voiceHelper.context = context;
            return Dialog(
              backgroundColor: Colors.transparent,
              insetPadding: const EdgeInsets.symmetric(horizontal: 20),
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.grey.withOpacity(0.3),
                      blurRadius: 30,
                      offset: const Offset(0, 12),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Header
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 20),
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          colors: [_kRed, Color(0xFFFF4A4F)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.only(
                          topLeft: Radius.circular(24),
                          topRight: Radius.circular(24),
                        ),
                      ),
                      child: Column(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.2),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.exit_to_app_rounded,
                                color: Colors.white, size: 26),
                          ),
                          const SizedBox(height: 10),
                          const Text(
                            'End Visit',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.3,
                            ),
                          ),
                        ],
                      ),
                    ),
                    // Body
                    Flexible(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            // Voice row & waveform from helper
                            _voiceHelper.buildVoiceRow(label: 'Remarks'),
                            _voiceHelper.buildWaveform(),
                            const SizedBox(height: 8),
                            
                            // Remarks Field
                            AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: _remarksError ? _kRed : Colors.grey.shade300,
                                  width: _remarksError ? 1.5 : 1,
                                ),
                                color: _remarksError ? const Color(0xFFFFF5F5) : Colors.grey.shade50,
                              ),
                              child: TextField(
                                controller: _remarksController,
                                maxLines: 4,
                                style: const TextStyle(
                                  fontSize: 14,
                                  color: Color(0xFF1A1A2E),
                                ),
                                decoration: InputDecoration(
                                  hintText: 'Describe your visit experience...',
                                  hintStyle: TextStyle(
                                    color: Colors.grey[400],
                                    fontSize: 13.5,
                                  ),
                                  contentPadding: const EdgeInsets.all(14),
                                  border: InputBorder.none,
                                ),
                                onChanged: (value) {
                                  if (_remarksError && value.trim().isNotEmpty) {
                                    setDialogState(() => _remarksError = false);
                                  }
                                },
                              ),
                            ),
                            if (_remarksError)
                              const Padding(
                                padding: EdgeInsets.only(top: 6),
                                child: Row(
                                  children: [
                                    Icon(Icons.error_outline, size: 14, color: _kRed),
                                    SizedBox(width: 4),
                                    Text(
                                      'Remarks are required to end the visit.',
                                      style: TextStyle(
                                        color: _kRed,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            const SizedBox(height: 16),
                            
                            // Image Capture Label
                            Row(
                              children: [
                                Container(
                                  width: 3,
                                  height: 14,
                                  decoration: BoxDecoration(
                                    color: _kRed,
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  'Capture Image',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.grey[800],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            
                            // Image Capture / Preview Box
                            if (_isImageLoading)
                              Container(
                                width: double.infinity,
                                height: 150,
                                decoration: BoxDecoration(
                                  color: Colors.grey.shade50,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: Colors.grey.shade300,
                                    width: 1,
                                  ),
                                ),
                                child: const Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    SizedBox(
                                      width: 28,
                                      height: 28,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2.5,
                                        color: _kRed,
                                      ),
                                    ),
                                    SizedBox(height: 10),
                                    Text(
                                      'Loading image...',
                                      style: TextStyle(
                                        color: Colors.grey,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ],
                                ),
                              )
                            else if (_isImageCaptured && _capturedImageFile != null)
                              Stack(
                                children: [
                                  Container(
                                    width: double.infinity,
                                    height: 150,
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(12),
                                      color: Colors.grey.shade100,
                                      border: Border.all(color: Colors.grey.shade300),
                                      image: DecorationImage(
                                        image: FileImage(_capturedImageFile!),
                                        fit: BoxFit.cover,
                                      ),
                                    ),
                                  ),
                                  Positioned(
                                    top: 8,
                                    right: 8,
                                    child: GestureDetector(
                                      onTap: () {
                                        setDialogState(() {
                                          _isImageCaptured = false;
                                          _capturedImageFile = null;
                                          _capturedImageBase64 = null;
                                        });
                                      },
                                      child: Container(
                                        padding: const EdgeInsets.all(6),
                                        decoration: BoxDecoration(
                                          color: Colors.white,
                                          shape: BoxShape.circle,
                                          boxShadow: [
                                            BoxShadow(
                                              color: Colors.black.withOpacity(0.1),
                                              blurRadius: 4,
                                            )
                                          ],
                                        ),
                                        child: const Icon(Icons.close, size: 18, color: _kRed),
                                      ),
                                    ),
                                  ),
                                ],
                              )
                            else
                              GestureDetector(
                                onTap: () async {
                                  await captureAndCompressImage(setDialogState);
                                },
                                child: Container(
                                  width: double.infinity,
                                  height: 100,
                                  decoration: BoxDecoration(
                                    color: Colors.grey.shade50,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: Colors.grey.shade300,
                                      width: 1,
                                    ),
                                  ),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(Icons.camera_alt_outlined, color: Colors.grey[500], size: 28),
                                      const SizedBox(height: 8),
                                      Text(
                                        'Tap to capture image',
                                        style: TextStyle(
                                          color: Colors.grey[600],
                                          fontSize: 13,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    // Actions
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                      child: Row(
                        children: [
                          Expanded(
                            child: TextButton(
                              onPressed: () {
                                _voiceHelper.discardOnCancel();
                                Navigator.of(ctx).pop();
                              },
                              style: TextButton.styleFrom(
                                padding: const EdgeInsets.symmetric(vertical: 14),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  side: BorderSide(color: Colors.grey.shade300),
                                ),
                              ),
                              child: Text(
                                'Cancel',
                                style: TextStyle(
                                  color: Colors.grey[700],
                                  fontWeight: FontWeight.w600,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: ElevatedButton(
                              onPressed: (_isImageLoading || isSubmittingVisit)
                                  ? null
                                  : () async {
                                      if (_remarksController.text.trim().isEmpty) {
                                        setDialogState(() => _remarksError = true);
                                      } else {
                                        setDialogState(() => isSubmittingVisit = true);
                                        await _voiceHelper.prepareForSubmit();
                                        if (!ctx.mounted) return;
                                        Navigator.of(ctx).pop();
                                        _processEndVisit(_remarksController.text.trim());
                                      }
                                    },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: _kRed,
                                disabledBackgroundColor: Colors.grey.shade300,
                                padding: const EdgeInsets.symmetric(vertical: 14),
                                elevation: 0,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              ),
                              child: Text(
                                'End Visit',
                                style: TextStyle(
                                  color: _isImageLoading
                                      ? Colors.grey.shade500
                                      : Colors.white,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14,
                                ),
                              ),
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
      },
    ).then((_) {
      _dialogSetState = null;
      if (!isSubmittingVisit) {
        _voiceHelper.discardOnCancel();
      }
    });
  }

  Future<void> _processEndVisit(String remarks) async {
    setState(() {
      isEndingVisit = true;
    });
    try {
      String? token = await storage.read(key: "token");
      if (token == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Authentication expired. Please log in again.")),
        );
        setState(() {
          isEndingVisit = false;
        });
        return;
      }

      // Read visitId purely from API response (passed from visit-start or fetched from /fetch-visit-data)
      String? visitId = currentVisitId ?? widget.visitId?.toString();
      if (visitId == null || visitId.isEmpty || visitId == "null") {
        visitId = await _fetchActiveVisitIdFromApi();
      }

      if (visitId == null || visitId.isEmpty || visitId == "null") {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Active Visit ID not found from API.")),
        );
        setState(() {
          isEndingVisit = false;
        });
        return;
      }

      Position position = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.high);
      double lati = position.latitude;
      double longi = position.longitude;

      var request =
          http.MultipartRequest('POST', Uri.parse("$baseUrl/visit-end"));
      request.headers.addAll({
        'X-App-Version': '2.1.1',
        'Authorization': 'Bearer $token',
        'Accept': 'application/json',
      });
      request.fields['lati'] = lati.toString();
      request.fields['longi'] = longi.toString();
      request.fields['visitId'] = visitId;
      request.fields['remarks'] = remarks;

      if (_capturedImageBase64 != null) {
        request.fields['end_image'] = _capturedImageBase64!;
      }

      await _voiceHelper.attachToRequest(request);

      var streamedResponse = await request.send();
      var response = await http.Response.fromStream(streamedResponse);

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);

        if (data['success'] == true && data['data']['status'] == true) {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(data['message']),
              backgroundColor: Colors.green,
            ),
          );
          await storage.delete(key: "visit_id");
          await storage.delete(key: "isCustomerVisited");
          await storage.delete(key: "isVisited");
          _remarksController.clear();
          _audioAnalysisJson = null;
          await _voiceHelper.deleteTempAudio();

          if (!mounted) return;
          Navigator.pushReplacementNamed(context, 'Dashboard');
        } else {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(data['message'] ?? "Visit could not be ended."),
              backgroundColor: Colors.red,
            ),
          );
        }
      } else {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Something went wrong! Please try again."),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("Error: ${e.toString()}"),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          isEndingVisit = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _kPageBg,
      appBar: myAppBar('New Visit Details'),
      drawer: const CustomDrawer(),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: isEndingVisit ? null : showEndVisitConfirmationDialog,
        backgroundColor: _kRed,
        elevation: 4,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        icon: isEndingVisit
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  color: Colors.white,
                  strokeWidth: 2.5,
                ),
              )
            : const Icon(Icons.exit_to_app_rounded, color: Colors.white),
        label: Text(
          isEndingVisit ? 'Ending...' : 'End Visit',
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
      ),
      body: FutureBuilder<Map<String, dynamic>>(
        future: _customerDetailsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(color: _kRed),
            );
          } else if (snapshot.hasError) {
            return Center(
              child: _EmptyState(
                icon: Icons.error_outline_rounded,
                message: 'Error: ${snapshot.error}',
              ),
            );
          } else if (snapshot.hasData) {
            final customerDetails = snapshot.data!['data']['data'];
            final discussionDetails = snapshot.data!['data']['details'];
            final currentBrands = {
              'TMT': customerDetails['tmt'] ?? 'N/A',
              'Cement': customerDetails['cement'] ?? 'N/A',
            };

            final custId = customerDetails['cust_id'] is String
                ? int.tryParse(customerDetails['cust_id']) ?? 0
                : customerDetails['cust_id'] as int? ?? 0;

            final displayFields = {
              'customer_firm': ['Firm Name', Icons.business],
              'customer_name': ['Proprietor Name', Icons.person],
              'contact': ['Contact', Icons.phone],
              'customer_block': ['Block', Icons.location_on],
              'customer_gp': ['GP/MC', Icons.location_on],
              'cust_type': ['Type', Icons.category],
              'status': ['Status', Icons.info],
            };

            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // ── Customer Details Card ──
                  _ModernCard(
                    title: 'Customer Details',
                    icon: Icons.business_center_rounded,
                    action: _ActionButton(
                      icon: Icons.add_comment_rounded,
                      label: 'Enter Discussion',
                      color: _kRed,
                      bgColor: _kRed.withOpacity(0.08),
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => NewCustomerDiscussionForm(
                              prospectId: widget.prospectId,
                            ),
                          ),
                        );
                      },
                    ),
                    children: [
                      ...displayFields.entries.map((entry) {
                        final key = entry.key;
                        final label = entry.value[0] as String;
                        final icon = entry.value[1] as IconData;
                        final value = customerDetails[key]?.toString() ?? 'N/A';
                        return _InfoRow(label: label, value: value, icon: icon);
                      }),
                    ],
                  ),

                  // ── Current Brands Card ──
                  if (custId < 3) ...[
                    const SizedBox(height: 16),
                    _ModernCard(
                      title: 'Current Brands',
                      icon: Icons.branding_watermark_rounded,
                      children: [
                        ...currentBrands.entries.map((entry) {
                          return _InfoRow(
                            label: entry.key,
                            value: entry.value,
                            icon: Icons.label_important_outline_rounded,
                          );
                        }),
                      ],
                    ),
                  ],

                  const SizedBox(height: 20),

                  // ── Discussion Header ──
                  Row(
                    children: [
                      Container(
                        width: 4,
                        height: 20,
                        decoration: BoxDecoration(
                          color: _kRed,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      const SizedBox(width: 10),
                      const Text(
                        'Discussion History',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: _kTextDark,
                        ),
                      ),
                      const Spacer(),
                      if (discussionDetails.isNotEmpty)
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: _kRed.withOpacity(0.08),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            '${discussionDetails.length} Entries',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: _kRed,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // ── Discussion List ──
                  if (discussionDetails.isNotEmpty)
                    ListView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: discussionDetails.length,
                      itemBuilder: (context, index) {
                        final discussion = discussionDetails[index];
                        return _DiscussionCard(discussion: discussion);
                      },
                    )
                  else
                    const _EmptyState(
                      icon: Icons.mode_comment_outlined,
                      message: 'No discussion details available',
                    ),
                ],
              ),
            );
          } else {
            return const Center(
              child: _EmptyState(
                icon: Icons.cloud_off_rounded,
                message: 'No data available.',
              ),
            );
          }
        },
      ),
    );
  }

}

// ─────────────────────────────────────────────────────────────────────────────
// --- Helper Custom Widgets ---
// ─────────────────────────────────────────────────────────────────────────────

class _ModernCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final List<Widget> children;
  final Widget? action;

  const _ModernCard({
    required this.title,
    required this.icon,
    required this.children,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Stack(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                  _kBorderLeft + 14, 14, 14, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: _kRed.withOpacity(0.08),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(icon, color: _kRed, size: 20),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          title,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: _kTextDark,
                          ),
                        ),
                      ),
                      if (action != null) action!,
                    ],
                  ),
                  const SizedBox(height: 12),
                  ...children,
                ],
              ),
            ),
            Positioned(
              top: 0,
              bottom: 0,
              left: 0,
              child: Container(
                width: _kBorderLeft,
                decoration: const BoxDecoration(
                  color: _kRed,
                  borderRadius: BorderRadius.only(
                    topLeft: Radius.circular(12),
                    bottomLeft: Radius.circular(12),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;

  const _InfoRow({required this.label, required this.value, required this.icon});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: _kTextLight),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 12,
                    color: _kTextMid,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 14,
                    color: _kTextDark,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DiscussionCard extends StatelessWidget {
  final Map discussion;

  const _DiscussionCard({required this.discussion});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade100),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.history_edu_rounded, size: 16, color: _kRed),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Discussion',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                    color: _kRed.withOpacity(0.8),
                  ),
                ),
              ),
              Text(
                discussion['dis_date'] ?? 'N/A',
                style: const TextStyle(fontSize: 11, color: _kTextLight),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            discussion['discussion'] ?? 'N/A',
            style: const TextStyle(
              fontSize: 14,
              color: _kTextDark,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: _kPageBg,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                const Icon(Icons.event_repeat_rounded, size: 14, color: _kTextMid),
                const SizedBox(width: 8),
                const Text(
                  'Next Visit: ',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: _kTextMid,
                  ),
                ),
                Text(
                  discussion['next_visit'] ?? 'N/A',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: _kTextDark,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final Color bgColor;
  final VoidCallback onTap;

  const _ActionButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.bgColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: bgColor,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 18, color: color),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final IconData icon;
  final String message;

  const _EmptyState({required this.icon, required this.message});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 40),
      child: Column(
        children: [
          Icon(icon, size: 48, color: _kTextLight.withOpacity(0.5)),
          const SizedBox(height: 16),
          Text(
            message,
            style: const TextStyle(
              fontSize: 14,
              color: _kTextLight,
              fontStyle: FontStyle.italic,
            ),
          ),
        ],
      ),
    );
  }
}