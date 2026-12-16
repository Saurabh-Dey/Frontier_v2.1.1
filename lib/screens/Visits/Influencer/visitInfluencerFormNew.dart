import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:geolocator/geolocator.dart';
import 'package:provider/provider.dart';
import 'package:test/providers/visit_provider.dart';
import 'package:test/screens/Visits/Influencer/InfluencerTask.dart';
import 'package:test/screens/Visits/Influencer/LeadTabs.dart';
import 'package:test/widgets/custom_drawer.dart';
import '../../../config/url.dart';
import 'package:record/record.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:http_parser/http_parser.dart';
import 'package:test/helper/voice_analysis_helper.dart';
import 'package:test/screens/Help/ai_chat_modal.dart';

// ─────────────────────────── THEME CONSTANTS ────────────────────────────────
const _kRed = Color(0xffDD2026);
const _kPageBg = Color(0xFFF4F6FA);
const _kTextDark = Color(0xFF1A1D23);
const _kTextMid = Color(0xFF5A6072);
const _kTextLight = Color(0xFF9BA3B5);
const _kGreen = Color(0xFF27AE60);
// ─────────────────────────────────────────────────────────────────────────────

class VisitInfluencerFormNew extends StatefulWidget {
  const VisitInfluencerFormNew({Key? key}) : super(key: key);

  @override
  _VisitInfluencerFormNewState createState() => _VisitInfluencerFormNewState();
}

class _VisitInfluencerFormNewState extends State<VisitInfluencerFormNew>
    with TickerProviderStateMixin {
  final FlutterSecureStorage storage = FlutterSecureStorage();
  final String visitActivityKey = "influencer_visit_activity";
  final TextEditingController _notesController = TextEditingController();
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  bool isLoading = true;
  bool isEndingVisit = false;
  String? errorMessage;
  Map<String, dynamic>? visitData;
  bool isPinUpdated = false;
  List<String> visitActivities = [];
  bool _remarksError = false;
  bool _isExpanded = false;
  final String _remarksErrorMessage = 'Remarks are required to end the visit.';

  File? _capturedImageFile;
  String? _capturedImageBase64;
  bool _isImageCaptured = false;
  bool _isImageLoading = false;

  int? currentVisitId;
  String? currentCustId;

  String? _audioAnalysisJson;
  StateSetter? _dialogSetState;
  late VoiceAnalysisHelper _voiceHelper;

  // Animations
  late AnimationController _fadeController;
  late AnimationController _pulseController;
  late AnimationController _cardController;
  late Animation<double> _fadeAnimation;
  late Animation<double> _pulseAnimation;
  late Animation<Offset> _cardSlideAnimation;

  @override
  void initState() {
    super.initState();

    _fadeController = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 700));
    _pulseController = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 1400))
      ..repeat(reverse: true);
    _cardController = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 500));

    _fadeAnimation =
        CurvedAnimation(parent: _fadeController, curve: Curves.easeOut);
    _pulseAnimation = Tween<double>(begin: 0.8, end: 1.0).animate(
        CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut));
    _cardSlideAnimation =
        Tween<Offset>(begin: const Offset(0, 0.06), end: Offset.zero).animate(
            CurvedAnimation(parent: _cardController, curve: Curves.easeOut));

    _voiceHelper = VoiceAnalysisHelper(
      notesController: _notesController,
      onStateChanged: () { if (mounted) setState(() {}); },
      onDialogStateChanged: () => _dialogSetState?.call(() {}),
      onRemarksErrorCleared: () { if (mounted) setState(() => _remarksError = false); },
      onAnalysisReady: (json) { if (mounted) setState(() => _audioAnalysisJson = json); },
      context: context,
    );
    fetchVisitData();
    _loadVisitActivities();
    _initializeVisitActivities();
  }

  @override
  void dispose() {
    _notesController.dispose();
    _fadeController.dispose();
    _pulseController.dispose();
    _cardController.dispose();
    _voiceHelper.dispose();
    super.dispose();
  }

    Future<void> _initializeVisitActivities() async {
    try {
      String? existingActivities = await storage.read(key: visitActivityKey);
      if (existingActivities == null) {
        await storage.write(key: visitActivityKey, value: jsonEncode([]));
      }
    } catch (e) {
      debugPrint("Error initializing visit activities: $e");
    }
  }

  Future<void> _loadVisitActivities() async {
    try {
      String? activitiesJson = await storage.read(key: visitActivityKey);
      if (activitiesJson != null) {
        setState(() {
          visitActivities = List<String>.from(jsonDecode(activitiesJson));
        });
      } else {
        await storage.write(key: visitActivityKey, value: jsonEncode([]));
        setState(() {
          visitActivities = [];
        });
      }
    } catch (e) {
      await storage.write(key: visitActivityKey, value: jsonEncode([]));
      setState(() {
        visitActivities = [];
      });
    }
  }

  Future<void> fetchVisitData() async {
    try {
      String? token = await storage.read(key: "token");

      if (token == null) {
        setState(() {
          errorMessage = "Authentication data missing.";
          isLoading = false;
        });
        return;
      }

      final url = Uri.parse("$baseUrl/fetch-visit-data");
      final response = await http.post(
        url,
        headers: {
          'X-App-Version': '2.1.1',
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({}),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        print("fetchVisitData for Influencers: $data");

        if (data['success'] == true && data['data']['status'] == true) {
          setState(() {
            visitData = data['data']['data'];
            isPinUpdated = data['data']['isPinUpdated'] ?? false;
            currentVisitId = data['data']['visit_id'];
            currentCustId = data['data']['cust_id']?.toString() ?? data['data']['data']?['cust_id']?.toString();
            isLoading = false;
          });

          // Store data in global provider
          if (mounted) {
            final visitProvider = Provider.of<VisitProvider>(context, listen: false);
            final custId = data['data']['data']?['cust_id'];
            visitProvider.setVisitData(currentVisitId, custId);
            print("Stored in provider (Influencer): visit_id=$currentVisitId, cust_id=$custId");
          }

          _fadeController.forward();
          _cardController.forward();
        } else {
          setState(() {
            errorMessage = data['message'] ?? "Unknown error occurred.";
            isLoading = false;
          });
        }
      } else {
        setState(() {
          errorMessage = "Failed to fetch data. Please try again.";
          isLoading = false;
        });
      }
    } catch (e, st) {
      debugPrint("[VisitInfluencersFormNew] fetchVisitData exception: $e\n$st");
      setState(() {
        errorMessage = "An error occurred: $e";
        isLoading = false;
      });
    }
  }


  void _showSnackBar(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(
              isError ? Icons.error_outline : Icons.check_circle_outline,
              color: Colors.white,
              size: 20,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w500,
                  fontSize: 14,
                ),
              ),
            ),
          ],
        ),
        backgroundColor: isError ? _kRed : _kGreen,
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        elevation: 6,
        duration: const Duration(seconds: 3),
      ),
    );
  }

  Future<void> _showConfirmationDialog() async {
    await _loadVisitActivities();
    _notesController.clear();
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
                    // Header with Color(0xFFDD2026)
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
                            'End Visit ddd',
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
                        child: Form(
                          key: _formKey,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              // Activities with gray theme
                              if (visitActivities.isNotEmpty) ...[
                                Row(
                                  children: [
                                    Container(
                                      width: 3,
                                      height: 14,
                                      decoration: BoxDecoration(
                                        color: Colors.grey[600],
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      'Activities Completed',
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                        color: Colors.grey[800],
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFF5F5F5),
                                    borderRadius: BorderRadius.circular(12),
                                    border:
                                        Border.all(color: Colors.grey.shade300),
                                  ),
                                  child: Column(
                                    children: visitActivities
                                        .map(
                                          (activity) => Padding(
                                            padding: const EdgeInsets.symmetric(
                                                vertical: 4),
                                            child: Row(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Icon(
                                                    Icons
                                                        .check_circle_outline_rounded,
                                                    color: Colors.grey[600],
                                                    size: 18),
                                                const SizedBox(width: 8),
                                                Expanded(
                                                  child: Text(
                                                    activity,
                                                    style: TextStyle(
                                                      fontSize: 13,
                                                      color: Colors.grey[700],
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        )
                                        .toList(),
                                  ),
                                ),
                              ] else ...[
                                Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFF5F5F5),
                                    borderRadius: BorderRadius.circular(10),
                                    border:
                                        Border.all(color: Colors.grey.shade300),
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(Icons.info_outline,
                                          color: Colors.grey[600], size: 16),
                                      const SizedBox(width: 8),
                                      Text(
                                        'No activities recorded for this visit',
                                        style: TextStyle(
                                          color: Colors.grey[700],
                                          fontSize: 13,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                              const SizedBox(height: 16),

                              // Voice row & waveform from helper
                              _voiceHelper.buildVoiceRow(),
                              _voiceHelper.buildWaveform(),
                              const SizedBox(height: 8),

                              // Remarks Field
                              AnimatedContainer(
                                duration: const Duration(milliseconds: 200),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: _remarksError
                                        ? _kRed
                                        : Colors.grey.shade300,
                                    width: _remarksError ? 1.5 : 1,
                                  ),
                                  color: _remarksError
                                      ? const Color(0xFFFFF5F5)
                                      : Colors.grey.shade50,
                                ),
                                child: TextFormField(
                                  controller: _notesController,
                                  maxLines: 4,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    color: Color(0xFF1A1A2E),
                                  ),
                                  decoration: InputDecoration(
                                    hintText:
                                        'Describe your visit experience...',
                                    hintStyle: TextStyle(
                                      color: Colors.grey[400],
                                      fontSize: 13.5,
                                    ),
                                    contentPadding: const EdgeInsets.all(14),
                                    border: InputBorder.none,
                                  ),
                                  onChanged: (value) {
                                    if (_remarksError &&
                                        value.trim().isNotEmpty) {
                                      setDialogState(
                                          () => _remarksError = false);
                                    }
                                  },
                                ),
                              ),
                              if (_remarksError)
                                Padding(
                                  padding: const EdgeInsets.only(top: 6),
                                  child: Row(
                                    children: [
                                      const Icon(Icons.error_outline,
                                          size: 14, color: _kRed),
                                      const SizedBox(width: 4),
                                      Text(
                                        _remarksErrorMessage,
                                        style: const TextStyle(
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
                    ),
                    // Actions
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                      child: Row(
                        children: [
                          Expanded(
                            child: TextButton(
                              onPressed: () => Navigator.of(ctx).pop(),
                              style: TextButton.styleFrom(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 14),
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
                                      if (_notesController.text.trim().isEmpty) {
                                        setDialogState(() => _remarksError = true);
                                      } else {
                                        setDialogState(() => isSubmittingVisit = true);
                                        await _voiceHelper.prepareForSubmit();
                                        if (!ctx.mounted) return;
                                        Navigator.of(ctx).pop();
                                        endVisit();
                                      }
                                    },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: _kRed,
                                disabledBackgroundColor: Colors.grey.shade300,
                                padding:
                                    const EdgeInsets.symmetric(vertical: 14),
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12)),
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

  Future<void> endVisit() async {
    setState(() => isEndingVisit = true);
    try {
      String? token = await storage.read(key: "token");

      if (token == null || currentVisitId == null) {
        _showSnackBar("Authentication or visit data missing.", isError: true);
        setState(() => isEndingVisit = false);
        return;
      }

      Position position = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.high);

      var request = http.MultipartRequest('POST', Uri.parse("$baseUrl/visit-end"));
      request.headers.addAll({
        'X-App-Version': '2.1.1',
        'Authorization': 'Bearer $token',
        'Accept': 'application/json',
      });
      request.fields['lati'] = position.latitude.toString();
      request.fields['longi'] = position.longitude.toString();
      request.fields['visitId'] = currentVisitId.toString();
      request.fields['remarks'] = _notesController.text.trim();

      if (_capturedImageBase64 != null) {
        request.fields['end_image'] = _capturedImageBase64!;
      }

      await _voiceHelper.attachToRequest(request);

      var streamedResponse = await request.send();
      var response = await http.Response.fromStream(streamedResponse);

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        print("end data ## $data");
        
        if (data['success'] == true && data['data']['status'] == true) {
          print("Visit activities before clearing: $visitActivities");
          await storage.delete(key: visitActivityKey);
          await storage.delete(key: "visit_id");
          await storage.delete(key: "isVisited");
          await storage.delete(key: "isCustomerVisited");
          _audioAnalysisJson = null;
          await _voiceHelper.deleteTempAudio();
          
          _showSnackBar(data['message'] ?? "Visit ended successfully.");
          Navigator.pushReplacementNamed(context, 'Dashboard');
        } else {
          _showSnackBar(data['message'] ?? "Visit could not be ended.",
              isError: true);
          setState(() => isEndingVisit = false);
        }
      } else {
        print("visit-end API Failed: ${response.statusCode}");
        print("Response body: ${response.body}");
        _showSnackBar("Failed to end visit. Please try again.", isError: true);
        setState(() => isEndingVisit = false);
      }
    } catch (e) {
      _showSnackBar("Something went wrong! Please try again.", isError: true);
      setState(() => isEndingVisit = false);
    }
  }


  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _kPageBg,
      appBar: AppBar(
        centerTitle: true,
        title: Text(
          'Visit Influencer',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: Colors.white,
            letterSpacing: 0.3,
          ),
        ),
        backgroundColor: _kRed,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        actions: [
          IconButton(
            icon: const Icon(Icons.support_agent_rounded,
                color: Colors.white, size: 24),
            tooltip: 'Visit Help',
            onPressed: () => AIChatModal.show(context,
                initialPrompt: 'How to end Influencer visit?'),
          ),
        ],
      ),
      drawer: const CustomDrawer(),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (isLoading) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ScaleTransition(
              scale: _pulseAnimation,
              child: Container(
                width: 68,
                height: 68,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [_kRed, Color(0xFFFF4A4F)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.grey.withOpacity(0.3),
                      blurRadius: 20,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: const Icon(Icons.person_outline,
                    color: Colors.white, size: 30),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'Loading visit details...',
              style: TextStyle(
                color: Colors.grey[600],
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      );
    }

    if (errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: const Color(0xFFF5F5F5),
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.error_outline_rounded,
                    color: Colors.grey[600], size: 40),
              ),
              const SizedBox(height: 20),
              Text(
                'Something went wrong',
                style: TextStyle(
                  color: Colors.grey[800],
                  fontWeight: FontWeight.w700,
                  fontSize: 17,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                errorMessage!,
                style: TextStyle(
                    color: Colors.grey[500], fontSize: 13.5, height: 1.5),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              ElevatedButton.icon(
                onPressed: () {
                  setState(() {
                    isLoading = true;
                    errorMessage = null;
                  });
                  fetchVisitData();
                },
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('Retry'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _kRed,
                  foregroundColor: Colors.white,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 28, vertical: 12),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                  elevation: 0,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return FadeTransition(
      opacity: _fadeAnimation,
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Customer Info Card ────────────────────────────────────
            SlideTransition(
              position: _cardSlideAnimation,
              child: _buildCustomerCard(),
            ),

            const SizedBox(height: 14),

            // ── Main Content (GP Update or Tasks) ─────────────────────
            // Preserving the original nested conditional components
            isPinUpdated
                ? Container(
                    height: 550,
                    child: LeadTabs(),
                  )
                : const InfluencerTask(),
          ],
        ),
      ),
    );
  }

  Widget _buildCustomerCard() {
    final name = visitData?['customer_name'] ?? 'N/A';
    final custId = visitData?['cust_erp_id'] ?? 'N/A';
    final contact = visitData?['customer_contact'] ?? 'N/A';
    final gpName = visitData?['gp_name'] ?? 'N/A';
    final zoneName = visitData?['zone_name'] ?? 'N/A';

    return GestureDetector(
      onTap: () => setState(() => _isExpanded = !_isExpanded),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeInOut,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.grey.withOpacity(0.1),
              blurRadius: 16,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Collapsed Header
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                children: [
                  // Avatar
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [_kRed, Color(0xFFFF4A4F)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Center(
                      child: Text(
                        name.isNotEmpty ? name[0].toUpperCase() : '?',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  // Name + subtitle
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF1A1A2E),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Tap to ${_isExpanded ? 'collapse' : 'view details'}',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: Colors.grey[400],
                          ),
                        ),
                      ],
                    ),
                  ),
                  // Expand toggle
                  AnimatedRotation(
                    turns: _isExpanded ? 0.5 : 0,
                    duration: const Duration(milliseconds: 300),
                    child: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade100,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(
                        Icons.keyboard_arrow_down_rounded,
                        size: 20,
                        color: Colors.grey[600],
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Expanded Details
            if (_isExpanded) ...[
              Divider(height: 1, color: Colors.grey.shade200),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Info rows
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _infoRow(
                            icon: Icons.badge_outlined,
                            label: 'Customer ID',
                            value: custId.toString(),
                          ),
                          const SizedBox(height: 10),
                          _infoRow(
                            icon: Icons.phone_outlined,
                            label: 'Contact',
                            value: contact.toString(),
                          ),
                          const SizedBox(height: 10),
                          _infoRow(
                            icon: Icons.location_on_outlined,
                            label: 'GP Name',
                            value: gpName,
                          ),
                          const SizedBox(height: 10),
                          _infoRow(
                            icon: Icons.place_outlined,
                            label: 'Zone',
                            value: zoneName,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    // End Visit Button
                    _buildEndVisitButton(),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _infoRow({
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: const Color(0xFFF5F5F5),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, size: 15, color: Colors.grey[600]),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 10.5,
                  color: Colors.grey[500],
                  fontWeight: FontWeight.w500,
                ),
              ),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF1A1A2E),
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildEndVisitButton() {
    return GestureDetector(
      onTap: isEndingVisit ? null : _showConfirmationDialog,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: 64,
        height: 64,
        decoration: BoxDecoration(
          gradient: isEndingVisit
              ? null
              : const LinearGradient(
                  colors: [_kRed, Color(0xFFFF4A4F)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
          color: isEndingVisit ? Colors.grey.shade200 : null,
          borderRadius: BorderRadius.circular(16),
          boxShadow: isEndingVisit
              ? []
              : [
                  BoxShadow(
                    color: _kRed.withOpacity(0.35),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
        ),
        child: Center(
          child: isEndingVisit
              ? const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.5,
                    color: _kRed,
                  ),
                )
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: const [
                    Icon(Icons.exit_to_app_rounded,
                        color: Colors.white, size: 22),
                    SizedBox(height: 3),
                    Text(
                      'End',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.3,
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}