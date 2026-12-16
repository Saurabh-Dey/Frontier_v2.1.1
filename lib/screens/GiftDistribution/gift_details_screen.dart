import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shimmer/shimmer.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:path_provider/path_provider.dart';
import 'dart:io';
import 'dart:typed_data';
import 'package:open_file/open_file.dart'; // Add this import
import 'package:test/config/url.dart';

class GiftDetailsScreen extends StatefulWidget {
  final int giftId;

  const GiftDetailsScreen({super.key, required this.giftId});

  @override
  State<GiftDetailsScreen> createState() => _GiftDetailsScreenState();
}

class _GiftDetailsScreenState extends State<GiftDetailsScreen> {
  final FlutterSecureStorage _secureStorage = const FlutterSecureStorage();
  bool _isLoading = true;
  bool _isGeneratingPdf = false;
  String? _errorMessage;
  Map<String, dynamic>? _giftDetails;
  List<String>? _images;
  String? _lastSavedPdfPath; // Track the last saved PDF path

  @override
  void initState() {
    super.initState();
    _fetchGiftDetails();
  }

  Future<void> _fetchGiftDetails() async {
    try {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });

      final token = await _secureStorage.read(key: 'token');
      if (token == null) {
        setState(() {
          _errorMessage = 'Authentication token not found';
          _isLoading = false;
        });
        return;
      }

      final response = await http.post(
        Uri.parse('$baseUrl/gift-submit-details'),
        headers: {
          'X-App-Version': '2.1.1',
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({'gift_id': widget.giftId.toString()}),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['status'] == true) {
          setState(() {
            _giftDetails = data['gift_details'] as Map<String, dynamic>? ?? {};
            _images = List<String>.from(data['images'] as List<dynamic>? ?? []);
            _isLoading = false;
          });
        } else {
          setState(() {
            _errorMessage =
                data['message'] as String? ?? 'Failed to fetch gift details';
            _isLoading = false;
          });
        }
      } else {
        setState(() {
          _errorMessage = 'Server error: ${response.statusCode}';
          _isLoading = false;
        });
      }
    } catch (e) {
      setState(() {
        _errorMessage = 'Network error: ${e.toString()}';
        _isLoading = false;
      });
    }
  }

  String _getApprovalStatus(int? status) {
    switch (status) {
      case 0:
        return 'Pending';
      case 1:
        return 'Approved';
      case 2:
        return 'Verified';
      default:
        return 'Unknown';
    }
  }

  Future<void> _generateAndSavePdf() async {
    if (_giftDetails == null) return;

    setState(() {
      _isGeneratingPdf = true;
    });

    try {
      final pdf = pw.Document();

      // Convert base64 images to pdf images
      List<pw.MemoryImage> pdfImages = [];
      if (_images != null && _images!.isNotEmpty) {
        for (String base64Image in _images!) {
          try {
            final imageBytes = base64Decode(base64Image.split(',')[1]);
            pdfImages.add(pw.MemoryImage(imageBytes));
          } catch (e) {
            print('Error processing image: $e');
          }
        }
      }

      pdf.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(20),
          build: (pw.Context context) {
            return [
              // Header
              pw.Container(
                padding: const pw.EdgeInsets.all(10),
                decoration: pw.BoxDecoration(
                  color: PdfColors.red,
                  borderRadius: pw.BorderRadius.circular(10),
                ),
                child: pw.Center(
                  child: pw.Text(
                    'Gift Details Report',
                    style: pw.TextStyle(
                      fontSize: 18,
                      fontWeight: pw.FontWeight.bold,
                      color: PdfColors.white,
                    ),
                  ),
                ),
              ),
              pw.SizedBox(height: 10),
              pw.Container(
                padding: const pw.EdgeInsets.all(10),
                decoration: pw.BoxDecoration(
                  color: PdfColors.grey100,
                  borderRadius: pw.BorderRadius.circular(5),
                ),
                child: pw.Center(
                  child: pw.Text(
                    'Generated on ${DateTime.now().toString().split('.')[0]}',
                    style: const pw.TextStyle(
                      fontSize: 12,
                      color: PdfColors.grey600,
                    ),
                  ),
                ),
              ),
              pw.SizedBox(height: 20),

              // Gift Item
              pw.Container(
                padding: const pw.EdgeInsets.all(15),
                decoration: pw.BoxDecoration(
                  border: pw.Border.all(color: PdfColors.grey300),
                  borderRadius: pw.BorderRadius.circular(8),
                ),
                child: pw.Row(
                  children: [
                    pw.SizedBox(width: 15),
                    pw.Expanded(
                      child: pw.Text(
                        _giftDetails?['gift_item'] as String? ?? 'N/A',
                        style: pw.TextStyle(
                          fontSize: 18,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              pw.SizedBox(height: 15),

              // Two column layout for District & Dealer and Achiever Info
              pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  // District & Dealer Information (Left Column)
                  pw.Expanded(
                    child: _buildPdfSection(
                      'District & Dealer Information',
                      [
                        [
                          'District',
                          _giftDetails?['district_name'] as String? ?? 'N/A'
                        ],
                        [
                          'Dealer',
                          _giftDetails?['dealer_name'] as String? ?? 'N/A'
                        ],
                        [
                          'Contact',
                          _giftDetails?['dealer_contact'] as String? ?? 'N/A'
                        ],
                      ],
                    ),
                  ),
                  pw.SizedBox(width: 10),
                  // Achiever Information (Right Column)
                  pw.Expanded(
                    child: _buildPdfSection(
                      'Achiever Information',
                      [
                        [
                          'Name',
                          _giftDetails?['achiver_name'] as String? ?? 'N/A'
                        ],
                        [
                          'Contact',
                          _giftDetails?['achiver_contact'] as String? ?? 'N/A'
                        ],
                      ],
                    ),
                  ),
                ],
              ),
              pw.SizedBox(height: 15),

              // Two column layout for Gift Status and Verification Details
              pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  // Gift Status (Left Column)
                  pw.Expanded(
                    child: _buildPdfSection(
                      'Gift Status',
                      [
                        [
                          'Item',
                          _giftDetails?['gift_item'] as String? ?? 'N/A'
                        ],
                        ['Year', _giftDetails?['fin_year'] as String? ?? 'N/A'],
                        [
                          'Allotted',
                          (_giftDetails?['is_allorted'] as String?) == '1'
                              ? 'Yes'
                              : 'No'
                        ],
                        [
                          'Status',
                          _getApprovalStatus(
                              _giftDetails?['approved_status'] as int?)
                        ],
                      ],
                    ),
                  ),
                  pw.SizedBox(width: 10),
                  // Verification Details (Right Column)
                  pw.Expanded(
                    child: _buildPdfSection(
                      'Verification Details',
                      [
                        [
                          'Dealer Verified',
                          _giftDetails?['d_verify_time'] as String? ?? 'N/A'
                        ],
                        [
                          'Achiever Verified',
                          _giftDetails?['a_verify_time'] as String? ?? 'N/A'
                        ],
                        [
                          'Allotted By',
                          _giftDetails?['allotted_by'] as String? ?? 'N/A'
                        ],
                        [
                          'Date',
                          _giftDetails?['allotment_date'] as String? ?? 'N/A'
                        ],
                      ],
                    ),
                  ),
                ],
              ),
              pw.SizedBox(height: 15),

              // Images Section
              if (pdfImages.isNotEmpty) ...[
                pw.SizedBox(height: 20),
                pw.Text(
                  'Images',
                  style: pw.TextStyle(
                    fontSize: 18,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.SizedBox(height: 10),
                // Create rows of images (2 per row)
                ...List.generate(
                  (pdfImages.length / 2).ceil(),
                  (rowIndex) {
                    final startIndex = rowIndex * 2;
                    final endIndex =
                        (startIndex + 2).clamp(0, pdfImages.length);
                    final rowImages = pdfImages.sublist(startIndex, endIndex);

                    return pw.Padding(
                      padding: const pw.EdgeInsets.only(bottom: 10),
                      child: pw.Row(
                        mainAxisAlignment: pw.MainAxisAlignment.spaceEvenly,
                        children: rowImages.map((image) {
                          return pw.Container(
                            width: 180,
                            height: 180,
                            decoration: pw.BoxDecoration(
                              border: pw.Border.all(color: PdfColors.grey300),
                              borderRadius: pw.BorderRadius.circular(8),
                            ),
                            child: pw.ClipRRect(
                              child: pw.Image(image, fit: pw.BoxFit.cover),
                            ),
                          );
                        }).toList(),
                      ),
                    );
                  },
                ),
              ],
            ];
          },
        ),
      );

      // Save the PDF to device storage
      Directory? directory;

      if (Platform.isAndroid) {
        directory = Directory('/storage/emulated/0/Download');
        if (!await directory.exists()) {
          directory = await getExternalStorageDirectory();
        }
      } else if (Platform.isIOS) {
        directory = await getApplicationDocumentsDirectory();
      } else {
        directory = await getApplicationDocumentsDirectory();
      }

      if (directory != null) {
        final giftItem = _giftDetails?['gift_item'] as String? ?? 'Gift';
        final fileName =
            'Gift_Details_${giftItem.replaceAll(' ', '_')}_${DateTime.now().millisecondsSinceEpoch}.pdf';
        final file = File('${directory.path}/$fileName');
        await file.writeAsBytes(await pdf.save());

        setState(() {
          _isGeneratingPdf = false;
          _lastSavedPdfPath = file.path; // Store the path for opening later
        });

        if (mounted) {
          final snackBar = SnackBar(
            content: Text('PDF saved successfully to:\n${file.path}'),
            backgroundColor: Colors.green,
            duration: const Duration(seconds: 6),
            action: SnackBarAction(
              label: 'OPEN',
              textColor: Colors.white,
              onPressed: () {
                if (_lastSavedPdfPath != null) {
                  OpenFile.open(_lastSavedPdfPath!);
                }
              },
            ),
          );
          ScaffoldMessenger.of(context).showSnackBar(snackBar);
        }
      } else {
        throw Exception('Could not access storage directory');
      }
    } catch (e) {
      setState(() {
        _isGeneratingPdf = false;
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error generating PDF: $e'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 4),
          ),
        );
      }
    }
  }

  pw.Widget _buildPdfSection(String title, List<List<String>> data) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(15),
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: PdfColors.grey300),
        borderRadius: pw.BorderRadius.circular(8),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            title,
            style: pw.TextStyle(
              fontSize: 16,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.red,
            ),
          ),
          pw.SizedBox(height: 10),
          pw.Divider(color: PdfColors.grey400),
          pw.SizedBox(height: 10),
          ...data.map((row) => pw.Padding(
                padding: const pw.EdgeInsets.symmetric(vertical: 3),
                child: pw.Row(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.SizedBox(
                      width: 120,
                      child: pw.Text(
                        '${row[0]}:',
                        style: pw.TextStyle(
                          fontWeight: pw.FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                    ),
                    pw.SizedBox(width: 10),
                    pw.Expanded(
                      child: pw.Text(
                        row[1],
                        style: const pw.TextStyle(fontSize: 12),
                      ),
                    ),
                  ],
                ),
              )),
        ],
      ),
    );
  }

  void _showImageDialog(String image) {
    showDialog(
      context: context,
      builder: (context) => Dialog(
        child: InteractiveViewer(
          panEnabled: true,
          minScale: 0.5,
          maxScale: 4.0,
          child: Image.memory(
            base64Decode(image.split(',')[1]),
            fit: BoxFit.contain,
          ),
        ),
      ),
    );
  }

  Widget _buildPremiumCard({required Widget child, EdgeInsetsGeometry padding = const EdgeInsets.all(14)}) {
    return Card(
      color: Colors.white,
      elevation: 2,
      shadowColor: Colors.black12,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: Colors.grey.shade200, width: 1),
      ),
      child: Padding(
        padding: padding,
        child: child,
      ),
    );
  }

  Widget _buildCardHeader(String title) {
    return Row(
      children: [
        Container(
          width: 3,
          height: 14,
          decoration: BoxDecoration(
            color: const Color(0xffDD2026),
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
          ),
        ),
      ],
    );
  }

  Widget _buildCompactDetailRow(String label, String? value) {
    final bool isStatus = label.toLowerCase() == 'status';
    final String displayValue = value ?? 'N/A';

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              label,
              style: TextStyle(
                color: Colors.grey.shade600,
                fontWeight: FontWeight.w500,
                fontSize: 13,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: isStatus
                  ? _buildStatusBadge(displayValue)
                  : Text(
                      displayValue,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: Colors.black87,
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusBadge(String status) {
    Color bgColor;
    Color borderColor;
    Color textColor;

    switch (status.toLowerCase()) {
      case 'approved':
        bgColor = Colors.green.shade50;
        borderColor = Colors.green.shade200;
        textColor = Colors.green.shade800;
        break;
      case 'verified':
        bgColor = Colors.blue.shade50;
        borderColor = Colors.blue.shade200;
        textColor = Colors.blue.shade800;
        break;
      case 'pending':
        bgColor = Colors.orange.shade50;
        borderColor = Colors.orange.shade200;
        textColor = Colors.orange.shade800;
        break;
      default:
        bgColor = Colors.grey.shade100;
        borderColor = Colors.grey.shade300;
        textColor = Colors.grey.shade700;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: borderColor),
      ),
      child: Text(
        status,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.bold,
          color: textColor,
        ),
      ),
    );
  }

  Widget _buildShimmerDetailRow() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 120,
            height: 14,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Container(
              height: 14,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildImageGrid() {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 10,
        mainAxisSpacing: 10,
        childAspectRatio: 1,
      ),
      itemCount: _images?.length ?? 0,
      itemBuilder: (context, index) {
        return GestureDetector(
          onTap: () => _showImageDialog(_images![index]),
          child: Container(
            decoration: BoxDecoration(
              border: Border.all(color: Colors.grey.shade200),
              borderRadius: BorderRadius.circular(10),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.03),
                  spreadRadius: 1,
                  blurRadius: 3,
                  offset: const Offset(0, 1),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(9),
              child: Image.memory(
                base64Decode(_images![index].split(',')[1]),
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) {
                  return const Center(
                    child: Icon(Icons.broken_image, color: Colors.grey),
                  );
                },
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildShimmerImageGrid() {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 10,
        mainAxisSpacing: 10,
        childAspectRatio: 1,
      ),
      itemCount: 2,
      itemBuilder: (context, index) {
        return Container(
          decoration: BoxDecoration(
            border: Border.all(color: Colors.grey.shade200),
            borderRadius: BorderRadius.circular(10),
            color: Colors.white,
          ),
        );
      },
    );
  }

  Widget _buildShimmerLoading() {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 0),
      child: Shimmer.fromColors(
        baseColor: Colors.grey.shade300,
        highlightColor: Colors.grey.shade100,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // Basic Info Shimmer
            _buildPremiumCard(
              padding: const EdgeInsets.all(16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: double.infinity,
                          height: 20,
                          color: Colors.white,
                        ),
                        const SizedBox(height: 4),
                        Container(
                          width: 150,
                          height: 16,
                          color: Colors.white,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 5),

            // Details Sections Shimmer
            _buildPremiumCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 120,
                    height: 18,
                    color: Colors.white,
                  ),
                  const SizedBox(height: 12),
                  _buildShimmerDetailRow(),
                  _buildShimmerDetailRow(),
                  _buildShimmerDetailRow(),
                ],
              ),
            ),
            const SizedBox(height: 5),

            _buildPremiumCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 120,
                    height: 18,
                    color: Colors.white,
                  ),
                  const SizedBox(height: 12),
                  _buildShimmerDetailRow(),
                  _buildShimmerDetailRow(),
                ],
              ),
            ),
            const SizedBox(height: 5),

            _buildPremiumCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 120,
                    height: 18,
                    color: Colors.white,
                  ),
                  const SizedBox(height: 12),
                  _buildShimmerDetailRow(),
                  _buildShimmerDetailRow(),
                  _buildShimmerDetailRow(),
                  _buildShimmerDetailRow(),
                ],
              ),
            ),
            const SizedBox(height: 5),

            _buildPremiumCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 120,
                    height: 18,
                    color: Colors.white,
                  ),
                  const SizedBox(height: 12),
                  _buildShimmerDetailRow(),
                  _buildShimmerDetailRow(),
                  _buildShimmerDetailRow(),
                  _buildShimmerDetailRow(),
                ],
              ),
            ),
            const SizedBox(height: 5),

            // Images Shimmer
            _buildPremiumCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 120,
                    height: 18,
                    color: Colors.white,
                  ),
                  const SizedBox(height: 12),
                  _buildShimmerImageGrid(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade50,
      appBar: AppBar(
        title: const Text(
          'Gift Details',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.3,
            fontSize: 16,
          ),
        ),
        centerTitle: true,
        backgroundColor: const Color(0xFFDD2026),
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        actions: [
          if (!_isLoading && _errorMessage == null && _giftDetails != null)
            IconButton(
              icon: _isGeneratingPdf
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                      ),
                    )
                  : const Icon(Icons.save_alt),
              onPressed: _isGeneratingPdf ? null : _generateAndSavePdf,
              tooltip: 'Save PDF',
            ),
        ],
      ),
      body: _isLoading
          ? _buildShimmerLoading()
          : _errorMessage != null
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(_errorMessage!),
                      const SizedBox(height: 16),
                      ElevatedButton(
                        onPressed: _fetchGiftDetails,
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                )
              : SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(10, 10, 10, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      // Basic Info
                      _buildPremiumCard(
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: const Color(0xFFDD2026).withOpacity(0.08),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: const Color(0xFFDD2026).withOpacity(0.18)),
                              ),
                              child: const Icon(
                                Icons.card_giftcard,
                                color: Color(0xFFDD2026),
                                size: 26,
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'GIFT ITEM',
                                    style: TextStyle(
                                      color: Colors.grey.shade500,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w500,
                                      letterSpacing: 0.8,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    _giftDetails?['gift_item'] as String? ?? 'N/A',
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.black,
                                      letterSpacing: 0.2,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 5),

                      // District & Dealer Information
                      _buildPremiumCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _buildCardHeader('District & Dealer Info'),
                            const SizedBox(height: 12),
                            _buildCompactDetailRow('District',
                                _giftDetails?['district_name'] as String?),
                            _buildCompactDetailRow('Dealer',
                                _giftDetails?['dealer_name'] as String?),
                            _buildCompactDetailRow('Contact',
                                _giftDetails?['dealer_contact'] as String?),
                          ],
                        ),
                      ),
                      const SizedBox(height: 5),

                      // Achiever Information
                      _buildPremiumCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _buildCardHeader('Achiever Info'),
                            const SizedBox(height: 12),
                            _buildCompactDetailRow('Name',
                                _giftDetails?['achiver_name'] as String?),
                            _buildCompactDetailRow('Contact',
                                _giftDetails?['achiver_contact'] as String?),
                          ],
                        ),
                      ),
                      const SizedBox(height: 5),

                      // Gift Status
                      _buildPremiumCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _buildCardHeader('Gift Status Details'),
                            const SizedBox(height: 12),
                            _buildCompactDetailRow('Item',
                                _giftDetails?['gift_item'] as String?),
                            _buildCompactDetailRow(
                                'Year', _giftDetails?['fin_year'] as String?),
                            _buildCompactDetailRow(
                                'Allotted',
                                (_giftDetails?['is_allorted'] as String?) ==
                                        '1'
                                    ? 'Yes'
                                    : 'No'),
                            _buildCompactDetailRow(
                                'Status',
                                _getApprovalStatus(
                                    _giftDetails?['approved_status']
                                        as int?)),
                          ],
                        ),
                      ),
                      const SizedBox(height: 5),

                      // Verification Details
                      _buildPremiumCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _buildCardHeader('Verification Details'),
                            const SizedBox(height: 12),
                            _buildCompactDetailRow('Dealer Verified',
                                _giftDetails?['d_verify_time'] as String?),
                            _buildCompactDetailRow('Achiever Verified',
                                _giftDetails?['a_verify_time'] as String?),
                            _buildCompactDetailRow('Allotted By',
                                _giftDetails?['allotted_by'] as String?),
                            _buildCompactDetailRow('Date',
                                _giftDetails?['allotment_date'] as String?),
                          ],
                        ),
                      ),

                      // Images
                      if (_images != null && _images!.isNotEmpty) ...[
                        const SizedBox(height: 5),
                        _buildPremiumCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _buildCardHeader('Uploaded Images'),
                              const SizedBox(height: 12),
                              _buildImageGrid(),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 20),
                    ],
                  ),
                ),
    );
  }
}
