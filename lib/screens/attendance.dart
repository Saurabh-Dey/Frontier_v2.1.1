import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:shimmer/shimmer.dart';
import 'package:test/helper/appbar_helper.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:open_file/open_file.dart';
import 'package:intl/intl.dart';
import '../config/url.dart';

// ── Design tokens ──────────────────────────────────────────────────────
class _C {
  static const brand = Color(0xffDD2026);
  static const bg = Color(0xFFF6F7FB);
  static const surface = Colors.white;
  static const textPrimary = Color(0xFF1A1D26);
  static const textSecondary = Color(0xFF6B7280);
}

class AttendanceScreen extends StatefulWidget {
  @override
  _AttendanceScreenState createState() => _AttendanceScreenState();
}

class _AttendanceScreenState extends State<AttendanceScreen> {
  final FlutterSecureStorage _secureStorage = FlutterSecureStorage();
  List<dynamic> _dutyHistory = [];
  bool _isLoading = true;
  bool _isGeneratingPdf = false;
  String _message = '';

  @override
  void initState() {
    super.initState();
    fetchDutyHistory();
  }

  Future<void> fetchDutyHistory() async {
    try {
      String? userId = await _secureStorage.read(key: 'user_id');
      String? token = await _secureStorage.read(key: 'token');

      if (userId == null || token == null) {
        setState(() {
          _message = 'User ID or Token not found!';
          _isLoading = false;
        });
        return;
      }

      final response = await http.post(
        Uri.parse('$baseUrl/duty-history'),
        headers: {
          'X-App-Version': '2.1.1',
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({'user_id': userId}),
      );

      if (response.statusCode == 200) {
        final responseData = jsonDecode(response.body);

        if (responseData['success']) {
          setState(() {
            _dutyHistory = responseData['data']['dutyHistory'];
            _message = responseData['message'];
          });
        } else {
          setState(() {
            _message = 'Failed to fetch duty history';
          });
        }
      } else {
        setState(() {
          _message = 'Server error: ${response.statusCode}';
        });
      }
    } catch (error) {
      setState(() {
        _message = 'Error occurred: $error';
      });
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  // ── Attendance status color logic ──────────────────────────────────
  Color _statusColor(String? status) {
    switch (status) {
      case 'Full Day':
        return const Color(0xFF16A34A); // green
      case 'Half Day':
        return const Color(0xFFF59E0B); // orange/amber
      case 'Absent':
      default:
        return const Color(0xFFEF4444); // red
    }
  }

  Color _statusBgColor(String? status) {
    switch (status) {
      case 'Full Day':
        return const Color(0xFF16A34A).withOpacity(0.08);
      case 'Half Day':
        return const Color(0xFFF59E0B).withOpacity(0.08);
      case 'Absent':
      default:
        return const Color(0xFFEF4444).withOpacity(0.08);
    }
  }

  IconData _statusIcon(String? status) {
    switch (status) {
      case 'Full Day':
        return Icons.check_circle_rounded;
      case 'Half Day':
        return Icons.timelapse_rounded;
      case 'Absent':
      default:
        return Icons.cancel_rounded;
    }
  }

  // ── PDF Generation ─────────────────────────────────────────────────
  Future<void> _generateAndSharePdf() async {
    if (_dutyHistory.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No attendance data to export'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    setState(() => _isGeneratingPdf = true);

    try {
      final pdf = pw.Document();
      final brandColor = PdfColor.fromInt(0xffDD2026);
      final greenColor = PdfColor.fromInt(0xFF16A34A);
      final orangeColor = PdfColor.fromInt(0xFFF59E0B);
      final redColor = PdfColor.fromInt(0xFFEF4444);
      final greyColor = PdfColor.fromInt(0xFF6B7280);
      final lightGrey = PdfColor.fromInt(0xFFF3F4F6);

      PdfColor statusPdfColor(String? status) {
        switch (status) {
          case 'Full Day':
            return greenColor;
          case 'Half Day':
            return orangeColor;
          case 'Absent':
          default:
            return redColor;
        }
      }

      // Count stats
      int fullDays = 0, halfDays = 0, absentDays = 0;
      for (var h in _dutyHistory) {
        switch (h['attendance_status']) {
          case 'Full Day':
            fullDays++;
            break;
          case 'Half Day':
            halfDays++;
            break;
          default:
            absentDays++;
        }
      }

      pdf.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(32),
          header: (context) => pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        'Attendance Report',
                        style: pw.TextStyle(
                          fontSize: 22,
                          fontWeight: pw.FontWeight.bold,
                          color: brandColor,
                        ),
                      ),
                      pw.SizedBox(height: 4),
                      pw.Text(
                        'Generated on ${DateFormat('dd MMM yyyy, hh:mm a').format(DateTime.now())}',
                        style: pw.TextStyle(
                          fontSize: 10,
                          color: greyColor,
                        ),
                      ),
                    ],
                  ),
                  pw.Container(
                    padding: const pw.EdgeInsets.symmetric(
                        horizontal: 12, vertical: 6),
                    decoration: pw.BoxDecoration(
                      color: PdfColor.fromInt(0xFFFEE2E2),
                      borderRadius: pw.BorderRadius.circular(6),
                    ),
                    child: pw.Text(
                      '${_dutyHistory.length} Days',
                      style: pw.TextStyle(
                        fontSize: 11,
                        fontWeight: pw.FontWeight.bold,
                        color: brandColor,
                      ),
                    ),
                  ),
                ],
              ),
              pw.SizedBox(height: 16),
              // Summary row
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.start,
                children: [
                  _pdfStatBox('Full Day', '$fullDays', greenColor),
                  pw.SizedBox(width: 12),
                  _pdfStatBox('Half Day', '$halfDays', orangeColor),
                  pw.SizedBox(width: 12),
                  _pdfStatBox('Absent', '$absentDays', redColor),
                ],
              ),
              pw.SizedBox(height: 16),
              pw.Divider(color: PdfColor.fromInt(0xFFE5E7EB), thickness: 1),
              pw.SizedBox(height: 8),
            ],
          ),
          build: (context) {
            List<pw.Widget> widgets = [];

            for (var history in _dutyHistory) {
              final String date = history['date'] ?? 'N/A';
              final String totalTime = history['total_time'] ?? '00:00:00';
              final String? attendanceStatus = history['attendance_status'];
              final List<dynamic> data =
                  (history['data'] as List<dynamic>).reversed.toList();

              // Build session rows
              List<pw.TableRow> sessionRows = [
                pw.TableRow(
                  decoration: pw.BoxDecoration(color: lightGrey),
                  children: [
                    _pdfTableCell('Start', isHeader: true),
                    _pdfTableCell('End', isHeader: true),
                    _pdfTableCell('Mode', isHeader: true),
                    _pdfTableCell('Duration', isHeader: true),
                  ],
                ),
              ];

              for (int i = 0; i < data.length; i += 2) {
                String? start = i < data.length &&
                        data[i]['activity_type'] == 'Duty Start'
                    ? data[i]['time']
                    : null;
                String? end = i + 1 < data.length &&
                        data[i + 1]['activity_type'] == 'Duty End'
                    ? data[i + 1]['time']
                    : null;
                String subType = data[i]['sub_type'] ?? '';

                if (start != null && end != null) {
                  final startParts = start.split(':');
                  final endParts = end.split(':');
                  final startSecs = int.parse(startParts[0]) * 3600 +
                      int.parse(startParts[1]) * 60 +
                      int.parse(startParts[2]);
                  final endSecs = int.parse(endParts[0]) * 3600 +
                      int.parse(endParts[1]) * 60 +
                      int.parse(endParts[2]);
                  final diffSecs = (endSecs - startSecs).abs();
                  final dur = Duration(seconds: diffSecs);
                  final durStr =
                      '${dur.inHours}:${(dur.inMinutes % 60).toString().padLeft(2, '0')}:${(dur.inSeconds % 60).toString().padLeft(2, '0')}';

                  sessionRows.add(
                    pw.TableRow(
                      children: [
                        _pdfTableCell(start),
                        _pdfTableCell(end),
                        _pdfTableCell(subType),
                        _pdfTableCell(durStr),
                      ],
                    ),
                  );
                }
              }

              widgets.add(
                pw.Container(
                  margin: const pw.EdgeInsets.only(bottom: 14),
                  padding: const pw.EdgeInsets.all(12),
                  decoration: pw.BoxDecoration(
                    border: pw.Border.all(
                        color: PdfColor.fromInt(0xFFE5E7EB), width: 1),
                    borderRadius: pw.BorderRadius.circular(8),
                  ),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      // Date header row
                      pw.Row(
                        mainAxisAlignment:
                            pw.MainAxisAlignment.spaceBetween,
                        children: [
                          pw.Row(children: [
                            pw.Text(
                              date,
                              style: pw.TextStyle(
                                fontSize: 13,
                                fontWeight: pw.FontWeight.bold,
                              ),
                            ),
                            pw.SizedBox(width: 8),
                            pw.Text(
                              'Total: $totalTime',
                              style: pw.TextStyle(
                                fontSize: 10,
                                color: greyColor,
                              ),
                            ),
                          ]),
                          pw.Container(
                            padding: const pw.EdgeInsets.symmetric(
                                horizontal: 8, vertical: 3),
                            decoration: pw.BoxDecoration(
                              color: statusPdfColor(attendanceStatus),
                              borderRadius: pw.BorderRadius.circular(10),
                            ),
                            child: pw.Text(
                              attendanceStatus ?? 'N/A',
                              style: pw.TextStyle(
                                fontSize: 9,
                                fontWeight: pw.FontWeight.bold,
                                color: PdfColors.white,
                              ),
                            ),
                          ),
                        ],
                      ),
                      pw.SizedBox(height: 8),
                      // Sessions table
                      if (sessionRows.length > 1)
                        pw.Table(
                          border: pw.TableBorder.all(
                            color: PdfColor.fromInt(0xFFE5E7EB),
                            width: 0.5,
                          ),
                          children: sessionRows,
                        )
                      else
                        pw.Text(
                          'No completed sessions',
                          style: pw.TextStyle(
                            fontSize: 10,
                            color: greyColor,
                            fontStyle: pw.FontStyle.italic,
                          ),
                        ),
                    ],
                  ),
                ),
              );
            }
            return widgets;
          },
        ),
      );

      // Save to temp
      final bytes = await pdf.save();
      final dir = Directory.systemTemp;
      final fileName =
          'Attendance_Report_${DateFormat('dd_MMM_yyyy').format(DateTime.now())}.pdf';
      final file = File('${dir.path}/$fileName');
      await file.writeAsBytes(bytes);

      // Open the file
      await OpenFile.open(file.path);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('PDF generated successfully!'),
            backgroundColor: Color(0xFF16A34A),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to generate PDF: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isGeneratingPdf = false);
      }
    }
  }

  pw.Widget _pdfStatBox(String label, String value, PdfColor color) {
    return pw.Container(
      padding:
          const pw.EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: color, width: 1),
        borderRadius: pw.BorderRadius.circular(6),
      ),
      child: pw.Column(
        children: [
          pw.Text(
            value,
            style: pw.TextStyle(
              fontSize: 16,
              fontWeight: pw.FontWeight.bold,
              color: color,
            ),
          ),
          pw.SizedBox(height: 2),
          pw.Text(
            label,
            style: pw.TextStyle(
              fontSize: 9,
              color: PdfColor.fromInt(0xFF6B7280),
            ),
          ),
        ],
      ),
    );
  }

  pw.Widget _pdfTableCell(String text, {bool isHeader = false}) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      child: pw.Text(
        text,
        style: pw.TextStyle(
          fontSize: isHeader ? 9 : 10,
          fontWeight:
              isHeader ? pw.FontWeight.bold : pw.FontWeight.normal,
          color: isHeader
              ? PdfColor.fromInt(0xFF374151)
              : PdfColor.fromInt(0xFF1F2937),
        ),
      ),
    );
  }

  // ── Shimmer loading ────────────────────────────────────────────────
  Widget _buildShimmerList() {
    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      itemCount: 5,
      itemBuilder: (context, index) {
        return Shimmer.fromColors(
          baseColor: Colors.grey.shade200,
          highlightColor: Colors.grey.shade50,
          child: Container(
            margin: const EdgeInsets.only(bottom: 12),
            height: 88,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
            ),
          ),
        );
      },
    );
  }

  // ── Empty state ────────────────────────────────────────────────────
  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: _C.bg,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Icon(
                Icons.event_busy_rounded,
                size: 36,
                color: _C.textSecondary,
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'No Attendance Records',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: _C.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _message.isNotEmpty
                  ? _message
                  : 'Your duty history will appear here',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                color: _C.textSecondary,
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Info cell ──────────────────────────────────────────────────────
  Widget _buildInfoCell(String label, String value,
      {Color? valueColor, IconData? icon}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 11, color: _C.textSecondary),
              const SizedBox(width: 3),
            ],
            Text(
              label,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: _C.textSecondary,
                letterSpacing: 0.5,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: valueColor ?? _C.textPrimary,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _C.bg,
      appBar: myAppBar('Attendance'),
      floatingActionButton: _dutyHistory.isNotEmpty
          ? FloatingActionButton.extended(
              onPressed: _isGeneratingPdf ? null : _generateAndSharePdf,
              backgroundColor: _C.brand,
              icon: _isGeneratingPdf
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.picture_as_pdf_rounded,
                      color: Colors.white, size: 20),
              label: Text(
                _isGeneratingPdf ? 'Generating...' : 'Download',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              elevation: 2,
            )
          : null,
      body: _isLoading
          ? _buildShimmerList()
          : _dutyHistory.isEmpty
              ? _buildEmptyState()
              : RefreshIndicator(
                  color: _C.brand,
                  onRefresh: fetchDutyHistory,
                  child: ListView.builder(
                    itemCount: _dutyHistory.length + 1, // +1 for header
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 16),
                    itemBuilder: (context, index) {
                      // ── Section header ──
                      if (index == 0) {
                        return Padding(
                          padding:
                              const EdgeInsets.only(bottom: 16, left: 4),
                          child: Row(
                            children: [
                              Container(
                                width: 3,
                                height: 16,
                                decoration: BoxDecoration(
                                  color: _C.brand,
                                  borderRadius: BorderRadius.circular(2),
                                ),
                              ),
                              const SizedBox(width: 8),
                              const Text(
                                'Duty History',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: _C.textPrimary,
                                  letterSpacing: 0.3,
                                ),
                              ),
                              const Spacer(),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: _C.brand.withOpacity(0.08),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  '${_dutyHistory.length} ${_dutyHistory.length == 1 ? 'day' : 'days'}',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: _C.brand,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      }

                      final history = _dutyHistory[index - 1];
                      List<dynamic> dutyData = history['data'];
                      dutyData = dutyData.reversed.toList();
                      final String? attendanceStatus =
                          history['attendance_status'];

                      int totalElapsedSeconds = 0;
                      List<Map<String, dynamic>> rows = [];

                      for (int i = 0; i < dutyData.length; i += 2) {
                        String? start = i < dutyData.length &&
                                dutyData[i]['activity_type'] == 'Duty Start'
                            ? dutyData[i]['time']
                            : null;
                        String? end = i + 1 < dutyData.length &&
                                dutyData[i + 1]['activity_type'] == 'Duty End'
                            ? dutyData[i + 1]['time']
                            : null;

                        if (start != null && end != null) {
                          // Parse time strings "HH:mm:ss" into seconds
                          final startParts = start.split(':');
                          final endParts = end.split(':');
                          final startSecs = int.parse(startParts[0]) * 3600 +
                              int.parse(startParts[1]) * 60 +
                              int.parse(startParts[2]);
                          final endSecs = int.parse(endParts[0]) * 3600 +
                              int.parse(endParts[1]) * 60 +
                              int.parse(endParts[2]);
                          final diffSecs = (endSecs - startSecs).abs();
                          final Duration elapsedDuration =
                              Duration(seconds: diffSecs);
                          final String elapsedTime =
                              '${elapsedDuration.inHours}:${(elapsedDuration.inMinutes % 60).toString().padLeft(2, '0')}:${(elapsedDuration.inSeconds % 60).toString().padLeft(2, '0')}';

                          rows.add({
                            'startTime': start,
                            'endTime': end,
                            'subType': dutyData[i]['sub_type'],
                            'elapsedTime': elapsedTime,
                            'elapsedDuration': elapsedDuration,
                          });

                          totalElapsedSeconds +=
                              elapsedDuration.inSeconds;
                        }
                      }

                      // Use total_time from API if available, else calculate
                      String totalElapsedTime;
                      final String? apiTotalTime = history['total_time'];
                      if (apiTotalTime != null && apiTotalTime.isNotEmpty) {
                        final parts = apiTotalTime.split(':');
                        final h = int.tryParse(parts[0]) ?? 0;
                        final m = int.tryParse(parts[1]) ?? 0;
                        totalElapsedTime = '${h}h ${m.toString().padLeft(2, '0')}m';
                      } else {
                        final totalElapsedDuration =
                            Duration(seconds: totalElapsedSeconds);
                        final totalHours = totalElapsedDuration.inHours;
                        final totalMinutes =
                            totalElapsedDuration.inMinutes % 60;
                        totalElapsedTime =
                            '${totalHours}h ${totalMinutes.toString().padLeft(2, '0')}m';
                      }

                      final statusColor = _statusColor(attendanceStatus);
                      final statusBg = _statusBgColor(attendanceStatus);
                      final statusIcon = _statusIcon(attendanceStatus);

                      return Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        decoration: BoxDecoration(
                          color: _C.surface,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                              color: Colors.grey.withOpacity(0.12)),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.02),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Theme(
                          data: Theme.of(context).copyWith(
                            dividerColor: Colors.transparent,
                          ),
                          child: ExpansionTile(
                            tilePadding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 8),
                            childrenPadding: EdgeInsets.zero,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                            collapsedShape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),

                            // ── Leading: status icon badge ──
                            leading: Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: statusBg,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(
                                statusIcon,
                                color: statusColor,
                                size: 22,
                              ),
                            ),

                            // ── Title: date ──
                            title: Text(
                              history['date'],
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 14,
                                color: _C.textPrimary,
                                letterSpacing: 0.2,
                              ),
                            ),

                            // ── Subtitle: time + status badge ──
                            subtitle: Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Row(
                                children: [
                                  // Total time
                                  Icon(Icons.schedule_rounded,
                                      size: 12,
                                      color: _C.textSecondary),
                                  const SizedBox(width: 4),
                                  Text(
                                    totalElapsedTime,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                      color: _C.textSecondary,
                                    ),
                                  ),
                                  const SizedBox(width: 10),

                                  // Attendance status pill
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: statusBg,
                                      borderRadius:
                                          BorderRadius.circular(20),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(statusIcon,
                                            size: 10,
                                            color: statusColor),
                                        const SizedBox(width: 4),
                                        Text(
                                          attendanceStatus ?? 'N/A',
                                          style: TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.w700,
                                            color: statusColor,
                                            letterSpacing: 0.3,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),

                                  const SizedBox(width: 8),

                                  // Session count
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: Colors.grey.withOpacity(0.08),
                                      borderRadius:
                                          BorderRadius.circular(20),
                                    ),
                                    child: Text(
                                      '${rows.length} ${rows.length == 1 ? 'session' : 'sessions'}',
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w600,
                                        color: _C.textSecondary,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            trailing: Container(
                              padding: const EdgeInsets.all(4),
                              decoration: BoxDecoration(
                                color: _C.bg,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Icon(
                                Icons.keyboard_arrow_down_rounded,
                                color: _C.textSecondary,
                                size: 20,
                              ),
                            ),

                            // ── Expanded children: session rows ──
                            children: [
                              Divider(
                                color: Colors.grey.shade100,
                                height: 1,
                                indent: 16,
                                endIndent: 16,
                              ),
                              ...rows.asMap().entries.map((entry) {
                                final rowIndex = entry.key;
                                final row = entry.value;
                                final isPublic = row['subType']
                                        ?.toString()
                                        .toLowerCase() ==
                                    'public';

                                return Column(
                                  children: [
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 16, vertical: 12),
                                      child: Row(
                                        children: [
                                          // Start time
                                          Expanded(
                                            child: _buildInfoCell(
                                              'START',
                                              row['startTime']!,
                                              icon: Icons
                                                  .play_circle_outline_rounded,
                                              valueColor:
                                                  const Color(0xFF16A34A),
                                            ),
                                          ),
                                          // End time
                                          Expanded(
                                            child: _buildInfoCell(
                                              'END',
                                              row['endTime']!,
                                              icon: Icons
                                                  .stop_circle_outlined,
                                              valueColor: _C.brand,
                                            ),
                                          ),
                                          // Mode badge
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment
                                                      .start,
                                              children: [
                                                Text(
                                                  'MODE',
                                                  style: TextStyle(
                                                    fontSize: 10,
                                                    fontWeight:
                                                        FontWeight.w600,
                                                    color:
                                                        _C.textSecondary,
                                                    letterSpacing: 0.5,
                                                  ),
                                                ),
                                                const SizedBox(height: 4),
                                                Container(
                                                  padding: const EdgeInsets
                                                      .symmetric(
                                                      horizontal: 8,
                                                      vertical: 3),
                                                  decoration:
                                                      BoxDecoration(
                                                    color: isPublic
                                                        ? Colors.blue
                                                            .withOpacity(
                                                                0.08)
                                                        : Colors.purple
                                                            .withOpacity(
                                                                0.08),
                                                    borderRadius:
                                                        BorderRadius
                                                            .circular(20),
                                                  ),
                                                  child: Text(
                                                    row['subType']!,
                                                    style: TextStyle(
                                                      fontSize: 11,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                      color: isPublic
                                                          ? Colors.blue
                                                              .shade700
                                                          : Colors.purple
                                                              .shade700,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          // Duration
                                          Expanded(
                                            child: _buildInfoCell(
                                              'DURATION',
                                              row['elapsedTime']!,
                                              icon:
                                                  Icons.timer_outlined,
                                              valueColor: _C.textPrimary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    if (rowIndex != rows.length - 1)
                                      Divider(
                                        color: Colors.grey.shade100,
                                        thickness: 1,
                                        indent: 16,
                                        endIndent: 16,
                                        height: 1,
                                      ),
                                  ],
                                );
                              }).toList(),
                              const SizedBox(height: 6),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
    );
  }
}


