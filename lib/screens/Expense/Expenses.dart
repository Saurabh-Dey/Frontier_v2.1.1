// import 'package:flutter/material.dart';
// import 'package:flutter/cupertino.dart';
// import 'package:flutter_secure_storage/flutter_secure_storage.dart';
// import 'package:intl/intl.dart';
// import 'dart:convert';
// import 'package:http/http.dart' as http;
// import 'package:shimmer/shimmer.dart';
// import 'package:test/helper/appbar_helper.dart';
// import 'package:test/screens/Expense/ExpenseForm.dart';
// import 'package:test/widgets/custom_drawer.dart';
// import '../../config/url.dart';
// import 'package:flutter_svg/flutter_svg.dart';
// import 'package:pdf/pdf.dart';
// import 'package:pdf/widgets.dart' as pw;
// import 'package:path_provider/path_provider.dart';
// import 'dart:io';
// import 'package:open_file/open_file.dart';
// import 'package:dropdown_button2/dropdown_button2.dart';
// import 'package:share_plus/share_plus.dart';

// class Expenses extends StatefulWidget {
//   @override
//   State<Expenses> createState() => _ExpensesState();
// }

// class _ExpensesState extends State<Expenses> {
//   String? selectedMonth;
//   late List<String> months;
//   Map<String, List<dynamic>> expenseData = {};
//   double grandTotal = 0.0;
//   bool isLoading = false;
//   final storage = FlutterSecureStorage();
//   bool isFabOpen = false;

//   // Design tokens
//   static const Color _primaryRed = Color(0xffDD2026);

//   @override
//   void initState() {
//     super.initState();
//     _initializeMonths();
//     _fetchExpenses();
//   }

//   void _initializeMonths() {
//     DateTime currentDate = DateTime.now();
//     List<String> monthList = [];
//     for (int i = 0; i < 3; i++) {
//       DateTime month = DateTime(currentDate.year, currentDate.month - i);
//       String formattedMonth = DateFormat('MMMM yyyy').format(month);
//       monthList.add(formattedMonth);
//     }
//     months = monthList;
//     selectedMonth = months[0];
//   }

//   double calculateDailyTotal(List<dynamic> expenses) {
//     return expenses.fold(
//         0.0, (sum, expense) => sum + double.parse(expense['amount']));
//   }

//   Future<void> _fetchExpenses() async {
//     setState(() {
//       isLoading = true;
//       expenseData.clear();
//       grandTotal = 0.0;
//     });

//     try {
//       String? token = await storage.read(key: 'token');
//       String? userId = await storage.read(key: 'user_id');

//       if (token == null || userId == null) {
//         throw Exception("User not authenticated.");
//       }

//       String apiUrl = "$baseUrl/get-travelling-exp";
//       String month = DateFormat('MM-yyyy').format(
//         DateFormat('MMMM yyyy').parse(selectedMonth!),
//       );

//       final response = await http.post(
//         Uri.parse(apiUrl),
//         headers: {
//           'X-App-Version': '2.1.1',
//           'Authorization': 'Bearer $token',
//           'Content-Type': 'application/json',
//         },
//         body: jsonEncode({
//           'user_id': userId,
//           'monthYr': month,
//         }),
//       );

//       print(jsonEncode({
//         'user_id': userId,
//         'monthYr': month,
//       }));

//       if (response.statusCode == 200) {
//         final data = jsonDecode(response.body);

//         print("expense response $data");
//         if (data['success'] && data['data']['status']) {
//           setState(() {
//             expenseData =
//                 Map<String, List<dynamic>>.from(data['data']['newData']);
//             grandTotal = data['data']['gTotal'].toDouble();
//           });
//         } else {
//           throw Exception(data['message'] ?? "Error fetching data.");
//         }
//       } else {
//         throw Exception("Failed to fetch data.");
//       }
//     } catch (e) {
//       print("Error: $e");
//     } finally {
//       setState(() {
//         isLoading = false;
//       });
//     }
//   }

//   void _toggleFab() {
//     setState(() {
//       isFabOpen = !isFabOpen;
//     });
//   }

//   Future<void> _shareImages(Map<String, dynamic> expense, VoidCallback onStart, VoidCallback onEnd) async {
//     try {
//       onStart();
//       final startImgUrl = expense['start_img'];
//       final endImgUrl = expense['end_img'];
//       List<XFile> filesToShare = [];
//       final tempDir = await getTemporaryDirectory();

//       if (startImgUrl != null && startImgUrl.toString().isNotEmpty) {
//         final response = await http.get(Uri.parse(startImgUrl));
//         final file = File('${tempDir.path}/start_odo_${DateTime.now().millisecondsSinceEpoch}.jpg');
//         await file.writeAsBytes(response.bodyBytes);
//         filesToShare.add(XFile(file.path));
//       }

//       if (endImgUrl != null && endImgUrl.toString().isNotEmpty) {
//         final response = await http.get(Uri.parse(endImgUrl));
//         final file = File('${tempDir.path}/end_odo_${DateTime.now().millisecondsSinceEpoch}.jpg');
//         await file.writeAsBytes(response.bodyBytes);
//         filesToShare.add(XFile(file.path));
//       }

//       onEnd();
//       if (filesToShare.isNotEmpty) {
//         await Share.shareXFiles(filesToShare, text: "Private Expense ODO Images");
//       } else {
//         if (mounted) {
//           ScaffoldMessenger.of(context).showSnackBar(
//             const SnackBar(content: Text("No images to share.")),
//           );
//         }
//       }
//     } catch (e) {
//       print("Error sharing images: $e");
//       onEnd();
//       if (mounted) {
//         ScaffoldMessenger.of(context).showSnackBar(
//           const SnackBar(content: Text("Failed to share images.")),
//         );
//       }
//     }
//   }

//   void _showPrivateExpenseImages(Map<String, dynamic> expense) {
//     bool isSharing = false;
//     showDialog(
//       context: context,
//       builder: (BuildContext context) {
//         return StatefulBuilder(
//           builder: (context, setModalState) {
//             return Dialog(
//               backgroundColor: Colors.transparent,
//               elevation: 0,
//               insetPadding: const EdgeInsets.all(16),
//               child: Container(
//             padding: const EdgeInsets.all(20),
//             constraints: BoxConstraints(
//               maxWidth: MediaQuery.of(context).size.width * 0.9,
//               maxHeight: MediaQuery.of(context).size.height * 0.85,
//             ),
//             decoration: BoxDecoration(
//               color: Colors.white,
//               borderRadius: BorderRadius.circular(16),
//               border: Border.all(color: Colors.grey.shade200),
//               boxShadow: [
//                 BoxShadow(
//                   color: Colors.grey.withOpacity(0.1),
//                   blurRadius: 10,
//                   spreadRadius: 2,
//                   offset: const Offset(0, 4),
//                 ),
//               ],
//             ),
//             child: Column(
//               mainAxisSize: MainAxisSize.min,
//               children: [
//                 // Header with red accent strip
//                 Row(
//                   children: [
//                     Container(
//                       width: 3,
//                       height: 16,
//                       decoration: BoxDecoration(
//                         color: _primaryRed,
//                         borderRadius: BorderRadius.circular(2),
//                       ),
//                     ),
//                     const SizedBox(width: 8),
//                     const Expanded(
//                       child: Text(
//                         'Private Expense Images',
//                         style: TextStyle(
//                           fontSize: 15,
//                           fontWeight: FontWeight.w700,
//                           color: Colors.black87,
//                           letterSpacing: 0.3,
//                         ),
//                       ),
//                     ),
//                     isSharing
//                         ? Container(
//                             width: 28,
//                             height: 28,
//                             margin: const EdgeInsets.only(right: 8),
//                             padding: const EdgeInsets.all(6),
//                             decoration: BoxDecoration(
//                               color: Colors.blue.shade50,
//                               borderRadius: BorderRadius.circular(8),
//                             ),
//                             child: const CircularProgressIndicator(
//                               strokeWidth: 2,
//                             ),
//                           )
//                         : GestureDetector(
//                             onTap: () => _shareImages(
//                               expense,
//                               () {
//                                 if (mounted) {
//                                   setModalState(() {
//                                     isSharing = true;
//                                   });
//                                 }
//                               },
//                               () {
//                                 if (mounted) {
//                                   setModalState(() {
//                                     isSharing = false;
//                                   });
//                                 }
//                               },
//                             ),
//                             child: Container(
//                               width: 28,
//                               height: 28,
//                               margin: const EdgeInsets.only(right: 8),
//                               decoration: BoxDecoration(
//                                 color: Colors.blue.shade50,
//                                 borderRadius: BorderRadius.circular(8),
//                               ),
//                               child: Icon(
//                                 Icons.share_rounded,
//                                 size: 16,
//                                 color: Colors.blue.shade600,
//                               ),
//                             ),
//                           ),
//                     GestureDetector(
//                       onTap: () => Navigator.of(context).pop(),
//                       child: Container(
//                         width: 28,
//                         height: 28,
//                         decoration: BoxDecoration(
//                           color: Colors.grey.shade100,
//                           borderRadius: BorderRadius.circular(8),
//                         ),
//                         child: Icon(
//                           Icons.close_rounded,
//                           size: 16,
//                           color: Colors.grey.shade600,
//                         ),
//                       ),
//                     ),
//                   ],
//                 ),
//                 const SizedBox(height: 14),

//                 // Content
//                 Expanded(
//                   child: SingleChildScrollView(
//                     child: Column(
//                       mainAxisSize: MainAxisSize.min,
//                       children: [
//                         if (expense['start_img'] != null &&
//                             expense['start_img'].isNotEmpty)
//                           _buildImageCard(
//                             "Start ODO Image",
//                             expense['start_img'],
//                             Colors.green,
//                             odoValue:
//                                 expense['starting_odo_value']?.toString() ??
//                                     "N/A",
//                           ),
//                         if (expense['start_img'] != null &&
//                             expense['start_img'].isNotEmpty &&
//                             expense['end_img'] != null &&
//                             expense['end_img'].isNotEmpty)
//                           const SizedBox(height: 14),
//                         if (expense['end_img'] != null &&
//                             expense['end_img'].isNotEmpty)
//                           _buildImageCard(
//                             "End ODO Image",
//                             expense['end_img'],
//                             _primaryRed,
//                             odoValue: expense['ending_odo_value']?.toString() ??
//                                 "N/A",
//                           ),
//                       ],
//                     ),
//                   ),
//                 ),

//                 const SizedBox(height: 16),
//                 // Close button
//                 SizedBox(
//                   width: double.infinity,
//                   child: ElevatedButton(
//                     onPressed: () => Navigator.of(context).pop(),
//                     style: ElevatedButton.styleFrom(
//                       backgroundColor: _primaryRed,
//                       foregroundColor: Colors.white,
//                       padding: const EdgeInsets.symmetric(vertical: 12),
//                       shape: RoundedRectangleBorder(
//                         borderRadius: BorderRadius.circular(8),
//                       ),
//                       elevation: 0,
//                     ),
//                     child: const Text(
//                       'Close',
//                       style: TextStyle(
//                         fontSize: 13,
//                         fontWeight: FontWeight.w600,
//                       ),
//                     ),
//                   ),
//                 ),
//               ],
//             ),
//           ),
//         );
//           },
//         );
//       },
//     );
//   }

//   Widget _buildImageCard(String title, String imageUrl, Color accentColor,
//       {String? odoValue}) {
//     return Container(
//       decoration: BoxDecoration(
//         border: Border.all(color: Colors.grey.shade200),
//         borderRadius: BorderRadius.circular(10),
//       ),
//       child: Column(
//         crossAxisAlignment: CrossAxisAlignment.start,
//         children: [
//           // Title with accent
//           Container(
//             width: double.infinity,
//             padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
//             decoration: BoxDecoration(
//               color: accentColor.withOpacity(0.06),
//               borderRadius: const BorderRadius.only(
//                 topLeft: Radius.circular(10),
//                 topRight: Radius.circular(10),
//               ),
//             ),
//             child: Row(
//               mainAxisAlignment: MainAxisAlignment.spaceBetween,
//               children: [
//                 Row(
//                   children: [
//                     Container(
//                       width: 3,
//                       height: 12,
//                       decoration: BoxDecoration(
//                         color: accentColor,
//                         borderRadius: BorderRadius.circular(2),
//                       ),
//                     ),
//                     const SizedBox(width: 6),
//                     Text(
//                       title,
//                       style: TextStyle(
//                         fontWeight: FontWeight.w600,
//                         fontSize: 13,
//                         color: accentColor,
//                       ),
//                     ),
//                   ],
//                 ),
//                 if (odoValue != null)
//                   Container(
//                     padding:
//                         const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
//                     decoration: BoxDecoration(
//                       color: accentColor.withOpacity(0.1),
//                       borderRadius: BorderRadius.circular(6),
//                     ),
//                     child: Text(
//                       "ODO: $odoValue",
//                       style: TextStyle(
//                         fontWeight: FontWeight.w600,
//                         fontSize: 10,
//                         color: accentColor,
//                       ),
//                     ),
//                   ),
//               ],
//             ),
//           ),
//           // Image
//           Padding(
//             padding: const EdgeInsets.all(10),
//             child: Container(
//               constraints: const BoxConstraints(maxHeight: 280),
//               child: ClipRRect(
//                 borderRadius: BorderRadius.circular(8),
//                 child: Image.network(
//                   imageUrl,
//                   fit: BoxFit.contain,
//                   width: double.infinity,
//                   loadingBuilder: (BuildContext context, Widget child,
//                       ImageChunkEvent? loadingProgress) {
//                     if (loadingProgress == null) return child;
//                     return SizedBox(
//                       height: 180,
//                       child: Center(
//                         child: CupertinoActivityIndicator(
//                           radius: 14,
//                           color: _primaryRed,
//                         ),
//                       ),
//                     );
//                   },
//                   errorBuilder: (BuildContext context, Object error,
//                       StackTrace? stackTrace) {
//                     return SizedBox(
//                       height: 180,
//                       child: Center(
//                         child: Column(
//                           mainAxisAlignment: MainAxisAlignment.center,
//                           children: [
//                             Icon(Icons.broken_image_rounded,
//                                 color: Colors.grey.shade400, size: 36),
//                             const SizedBox(height: 8),
//                             Text(
//                               "Failed to load image",
//                               style: TextStyle(
//                                 color: Colors.grey.shade500,
//                                 fontSize: 12,
//                               ),
//                             ),
//                           ],
//                         ),
//                       ),
//                     );
//                   },
//                 ),
//               ),
//             ),
//           ),
//         ],
//       ),
//     );
//   }

//   Future<void> _generatePdf() async {
//     setState(() {
//       isLoading = true;
//     });

//     try {
//       final pdf = pw.Document();

//       pdf.addPage(
//         pw.MultiPage(
//           pageFormat: PdfPageFormat.a4,
//           margin: pw.EdgeInsets.all(20),
//           build: (pw.Context context) {
//             return [
//               pw.Header(
//                 level: 0,
//                 child: pw.Row(
//                   mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
//                   children: [
//                     pw.Text('Expense Report',
//                         style: pw.TextStyle(
//                             fontSize: 24, fontWeight: pw.FontWeight.bold)),
//                     pw.Text(selectedMonth!, style: pw.TextStyle(fontSize: 16)),
//                   ],
//                 ),
//               ),
//               pw.SizedBox(height: 20),
//               pw.Container(
//                 decoration: pw.BoxDecoration(
//                   border: pw.Border.all(width: 1, color: PdfColors.black),
//                   borderRadius: pw.BorderRadius.circular(5),
//                 ),
//                 padding: pw.EdgeInsets.all(10),
//                 child: pw.Row(
//                   mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
//                   children: [
//                     pw.Text('Month Total:',
//                         style: pw.TextStyle(
//                             fontSize: 18, fontWeight: pw.FontWeight.bold)),
//                     pw.Text('Rs. ${grandTotal.toStringAsFixed(2)}',
//                         style: pw.TextStyle(
//                             fontSize: 18,
//                             fontWeight: pw.FontWeight.bold,
//                             color: PdfColors.red)),
//                   ],
//                 ),
//               ),
//               pw.SizedBox(height: 20),
//               ...expenseData.keys.map((date) {
//                 return _buildPdfDailyExpense(date, expenseData[date]!);
//               }).toList(),
//             ];
//           },
//         ),
//       );

//       final output = await getTemporaryDirectory();
//       final file = File(
//           "${output.path}/expense_report_${selectedMonth?.replaceAll(' ', '_')}.pdf");
//       await file.writeAsBytes(await pdf.save());
//       await OpenFile.open(file.path);

//       ScaffoldMessenger.of(context).showSnackBar(
//         SnackBar(content: Text("PDF generated successfully!")),
//       );
//     } catch (e) {
//       print("Error generating PDF: $e");
//       ScaffoldMessenger.of(context).showSnackBar(
//         SnackBar(content: Text("Failed to generate PDF")),
//       );
//     } finally {
//       setState(() {
//         isLoading = false;
//       });
//     }
//   }

//   pw.Widget _buildPdfDailyExpense(String date, List<dynamic> details) {
//     double dailyTotal = calculateDailyTotal(details);

//     List<dynamic> travellingDetails =
//         details.where((item) => item['type'] == 'Travelling').toList();
//     List<dynamic> foodingDetails =
//         details.where((item) => item['type'] == 'Fooding').toList();
//     List<dynamic> otherDetails =
//         details.where((item) => item['type'] == 'Other').toList();

//     return pw.Column(
//       crossAxisAlignment: pw.CrossAxisAlignment.start,
//       children: [
//         pw.Container(
//           width: double.infinity,
//           decoration: pw.BoxDecoration(
//             border: pw.Border(
//                 bottom: pw.BorderSide(width: 1, color: PdfColors.grey300)),
//           ),
//           padding: pw.EdgeInsets.only(bottom: 10),
//           child: pw.Row(
//             mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
//             children: [
//               pw.Text('Date: $date',
//                   style: pw.TextStyle(
//                       fontSize: 16, fontWeight: pw.FontWeight.bold)),
//               pw.Text('Daily Total: Rs. ${dailyTotal.toStringAsFixed(2)}',
//                   style: pw.TextStyle(fontSize: 16, color: PdfColors.red)),
//             ],
//           ),
//         ),
//         pw.SizedBox(height: 10),
//         if (travellingDetails.isNotEmpty) ...[
//           pw.Text('Travelling Expenses',
//               style:
//                   pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
//           pw.SizedBox(height: 5),
//           pw.Table(
//             border: pw.TableBorder.all(width: 0.5, color: PdfColors.grey300),
//             children: [
//               pw.TableRow(
//                 children: ['Mode', 'From', 'To', 'Exp Via', 'Amount']
//                     .map((text) => pw.Padding(
//                           padding: pw.EdgeInsets.all(5),
//                           child: pw.Text(text,
//                               style:
//                                   pw.TextStyle(fontWeight: pw.FontWeight.bold)),
//                         ))
//                     .toList(),
//               ),
//               ...travellingDetails.map((item) => pw.TableRow(
//                     children: [
//                       item['mode'] ?? '-',
//                       item['frm'] ?? '-',
//                       item['to'] ?? '-',
//                       item['exp_via'] ?? '-',
//                       'Rs. ${double.parse(item['amount']).toStringAsFixed(2)}',
//                     ]
//                         .map((text) => pw.Padding(
//                               padding: pw.EdgeInsets.all(5),
//                               child: pw.Text(text.toString()),
//                             ))
//                         .toList(),
//                   )),
//             ],
//           ),
//           pw.SizedBox(height: 10),
//         ],
//         if (foodingDetails.isNotEmpty) ...[
//           pw.Text('Fooding Expenses',
//               style:
//                   pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
//           pw.SizedBox(height: 5),
//           pw.Table(
//             border: pw.TableBorder.all(width: 0.5, color: PdfColors.grey300),
//             children: [
//               pw.TableRow(
//                 children: ['Exp Via', 'Amount']
//                     .map((text) => pw.Padding(
//                           padding: pw.EdgeInsets.all(5),
//                           child: pw.Text(text,
//                               style:
//                                   pw.TextStyle(fontWeight: pw.FontWeight.bold)),
//                         ))
//                     .toList(),
//               ),
//               ...foodingDetails.map((item) => pw.TableRow(
//                     children: [
//                       item['exp_via'] ?? '-',
//                       'Rs. ${double.parse(item['amount']).toStringAsFixed(2)}',
//                     ]
//                         .map((text) => pw.Padding(
//                               padding: pw.EdgeInsets.all(5),
//                               child: pw.Text(text.toString()),
//                             ))
//                         .toList(),
//                   )),
//             ],
//           ),
//           pw.SizedBox(height: 10),
//         ],
//         if (otherDetails.isNotEmpty) ...[
//           pw.Text('Other Expenses',
//               style:
//                   pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
//           pw.SizedBox(height: 5),
//           pw.Table(
//             border: pw.TableBorder.all(width: 0.5, color: PdfColors.grey300),
//             children: [
//               pw.TableRow(
//                 children: ['Description', 'Amount']
//                     .map((text) => pw.Padding(
//                           padding: pw.EdgeInsets.all(5),
//                           child: pw.Text(text,
//                               style:
//                                   pw.TextStyle(fontWeight: pw.FontWeight.bold)),
//                         ))
//                     .toList(),
//               ),
//               ...otherDetails.map((item) => pw.TableRow(
//                     children: [
//                       item['exp_via'] ?? '-',
//                       'Rs. ${double.parse(item['amount']).toStringAsFixed(2)}',
//                     ]
//                         .map((text) => pw.Padding(
//                               padding: pw.EdgeInsets.all(5),
//                               child: pw.Text(text.toString()),
//                             ))
//                         .toList(),
//                   )),
//             ],
//           ),
//           pw.SizedBox(height: 10),
//         ],
//         pw.SizedBox(height: 20),
//       ],
//     );
//   }

//   // Shimmer loading
//   Widget _buildShimmerLoading() {
//     return Expanded(
//       child: ListView.builder(
//         itemCount: 4,
//         itemBuilder: (context, index) {
//           return Shimmer.fromColors(
//             baseColor: Colors.grey.shade200,
//             highlightColor: Colors.grey.shade50,
//             child: Container(
//               margin: const EdgeInsets.only(bottom: 10),
//               height: 80,
//               decoration: BoxDecoration(
//                 color: Colors.white,
//                 borderRadius: BorderRadius.circular(10),
//               ),
//             ),
//           );
//         },
//       ),
//     );
//   }

//   // Empty state
//   Widget _buildEmptyState() {
//     return Expanded(
//       child: Center(
//         child: Column(
//           mainAxisSize: MainAxisSize.min,
//           children: [
//             Container(
//               width: 60,
//               height: 60,
//               decoration: BoxDecoration(
//                 color: Colors.grey.shade100,
//                 borderRadius: BorderRadius.circular(14),
//               ),
//               child: Icon(
//                 Icons.receipt_long_rounded,
//                 size: 28,
//                 color: Colors.grey.shade400,
//               ),
//             ),
//             const SizedBox(height: 14),
//             Text(
//               'No Expenses Found',
//               style: TextStyle(
//                 fontSize: 14,
//                 fontWeight: FontWeight.w600,
//                 color: Colors.grey.shade700,
//               ),
//             ),
//             const SizedBox(height: 4),
//             Text(
//               'No expenses recorded for $selectedMonth',
//               style: TextStyle(
//                 fontSize: 12,
//                 color: Colors.grey.shade500,
//               ),
//             ),
//           ],
//         ),
//       ),
//     );
//   }

//   @override
//   Widget build(BuildContext context) {
//     return Scaffold(
//       backgroundColor: const Color(0xFFF5F5F5),
//       appBar: myAppBar('Expenses'),
//       drawer: CustomDrawer(),
//       body: Padding(
//         padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
//         child: Column(
//           crossAxisAlignment: CrossAxisAlignment.start,
//           children: [
//             _buildMonthDropdown(),
//             const SizedBox(height: 14),

//             // Grand Total Card
//             Container(
//               padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
//               decoration: BoxDecoration(
//                 color: Colors.white,
//                 borderRadius: BorderRadius.circular(10),
//                 border: Border.all(color: Colors.grey.shade200),
//                 boxShadow: [
//                   BoxShadow(
//                     color: Colors.grey.withOpacity(0.06),
//                     blurRadius: 6,
//                     spreadRadius: 1,
//                     offset: const Offset(0, 2),
//                   ),
//                 ],
//               ),
//               child: Row(
//                 children: [
//                   Container(
//                     width: 40,
//                     height: 40,
//                     decoration: BoxDecoration(
//                       color: _primaryRed.withOpacity(0.08),
//                       borderRadius: BorderRadius.circular(10),
//                     ),
//                     child: const Icon(
//                       Icons.account_balance_wallet_rounded,
//                       size: 20,
//                       color: _primaryRed,
//                     ),
//                   ),
//                   const SizedBox(width: 12),
//                   Column(
//                     crossAxisAlignment: CrossAxisAlignment.start,
//                     children: [
//                       Text(
//                         'Month Total',
//                         style: TextStyle(
//                           fontSize: 11,
//                           fontWeight: FontWeight.w500,
//                           color: Colors.grey.shade600,
//                           letterSpacing: 0.3,
//                         ),
//                       ),
//                       const SizedBox(height: 2),
//                       Text(
//                         '₹${grandTotal.toStringAsFixed(2)}',
//                         style: const TextStyle(
//                           fontSize: 18,
//                           fontWeight: FontWeight.w700,
//                           color: _primaryRed,
//                         ),
//                       ),
//                     ],
//                   ),
//                   const Spacer(),
//                   Container(
//                     padding:
//                         const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
//                     decoration: BoxDecoration(
//                       color: _primaryRed.withOpacity(0.08),
//                       borderRadius: BorderRadius.circular(6),
//                     ),
//                     child: Text(
//                       '${expenseData.length} ${expenseData.length == 1 ? 'day' : 'days'}',
//                       style: TextStyle(
//                         fontSize: 11,
//                         fontWeight: FontWeight.w600,
//                         color: _primaryRed,
//                       ),
//                     ),
//                   ),
//                 ],
//               ),
//             ),
//             const SizedBox(height: 14),

//             // Section header
//             Padding(
//               padding: const EdgeInsets.only(left: 4, bottom: 8),
//               child: Row(
//                 children: [
//                   Container(
//                     width: 3,
//                     height: 14,
//                     decoration: BoxDecoration(
//                       color: _primaryRed,
//                       borderRadius: BorderRadius.circular(2),
//                     ),
//                   ),
//                   const SizedBox(width: 8),
//                   Text(
//                     'Daily Breakdown',
//                     style: TextStyle(
//                       fontSize: 13,
//                       fontWeight: FontWeight.w700,
//                       color: Colors.grey.shade700,
//                       letterSpacing: 0.3,
//                     ),
//                   ),
//                 ],
//               ),
//             ),

//             // Content
//             isLoading
//                 ? _buildShimmerLoading()
//                 : expenseData.isEmpty
//                     ? _buildEmptyState()
//                     : Expanded(
//                         child: RefreshIndicator(
//                           color: _primaryRed,
//                           onRefresh: _fetchExpenses,
//                           child: ListView(
//                             children: expenseData.keys.map((date) {
//                               return _buildExpenseCard(
//                                   date, expenseData[date]!);
//                             }).toList(),
//                           ),
//                         ),
//                       ),
//           ],
//         ),
//       ),
//       floatingActionButton: Column(
//         mainAxisAlignment: MainAxisAlignment.end,
//         crossAxisAlignment: CrossAxisAlignment.end,
//         children: [
//           if (isFabOpen) ...[
//             _buildSubFab(
//               icon: Icons.picture_as_pdf_rounded,
//               text: "PDF",
//               onPressed: _generatePdf,
//               color: Colors.blue,
//             ),
//             const SizedBox(height: 8),
//             _buildSubFab(
//               icon: Icons.add_rounded,
//               text: "Add",
//               onPressed: () async {
//                 _toggleFab();
//                 await Navigator.push(
//                   context,
//                   MaterialPageRoute(builder: (context) => ExpenseForm()),
//                 );
//                 _fetchExpenses();
//               },
//               color: Colors.green,
//             ),
//             const SizedBox(height: 14),
//           ],
//           FloatingActionButton(
//             onPressed: _toggleFab,
//             backgroundColor: _primaryRed,
//             elevation: 2,
//             shape: RoundedRectangleBorder(
//               borderRadius: BorderRadius.circular(14),
//             ),
//             child: AnimatedRotation(
//               duration: const Duration(milliseconds: 300),
//               turns: isFabOpen ? 0.125 : 0,
//               child: SvgPicture.asset(
//                 'assets/menu-deep.svg',
//                 width: 22,
//                 height: 22,
//                 color: Colors.white,
//               ),
//             ),
//           ),
//         ],
//       ),
//     );
//   }

//   Widget _buildSubFab({
//     required IconData icon,
//     required String text,
//     required VoidCallback onPressed,
//     required Color color,
//   }) {
//     return GestureDetector(
//       onTap: onPressed,
//       child: Container(
//         padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
//         decoration: BoxDecoration(
//           color: Colors.white,
//           borderRadius: BorderRadius.circular(10),
//           border: Border.all(color: Colors.grey.shade200),
//           boxShadow: [
//             BoxShadow(
//               color: Colors.grey.withOpacity(0.12),
//               blurRadius: 8,
//               spreadRadius: 1,
//               offset: const Offset(0, 2),
//             ),
//           ],
//         ),
//         child: Row(
//           mainAxisSize: MainAxisSize.min,
//           children: [
//             Container(
//               width: 30,
//               height: 30,
//               decoration: BoxDecoration(
//                 color: color.withOpacity(0.1),
//                 borderRadius: BorderRadius.circular(8),
//               ),
//               child: Icon(icon, size: 16, color: color),
//             ),
//             const SizedBox(width: 8),
//             Text(
//               text,
//               style: TextStyle(
//                 fontSize: 13,
//                 fontWeight: FontWeight.w600,
//                 color: Colors.black87,
//               ),
//             ),
//           ],
//         ),
//       ),
//     );
//   }

//   Widget _buildExpenseCard(String date, List<dynamic> details) {
//     double dailyTotal = calculateDailyTotal(details);

//     List<dynamic> travellingDetails =
//         details.where((item) => item['type'] == 'Travelling').toList();
//     List<dynamic> foodingDetails =
//         details.where((item) => item['type'] == 'Fooding').toList();
//     List<dynamic> otherDetails =
//         details.where((item) => item['type'] == 'Other').toList();

//     return Container(
//       margin: const EdgeInsets.only(bottom: 10),
//       decoration: BoxDecoration(
//         color: Colors.white,
//         borderRadius: BorderRadius.circular(10),
//         border: Border.all(color: Colors.grey.shade200),
//         boxShadow: [
//           BoxShadow(
//             color: Colors.grey.withOpacity(0.06),
//             blurRadius: 6,
//             spreadRadius: 1,
//             offset: const Offset(0, 2),
//           ),
//         ],
//       ),
//       child: Theme(
//         data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
//         child: ExpansionTile(
//           tilePadding:
//               const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
//           childrenPadding: EdgeInsets.zero,
//           shape: RoundedRectangleBorder(
//             borderRadius: BorderRadius.circular(10),
//           ),
//           collapsedShape: RoundedRectangleBorder(
//             borderRadius: BorderRadius.circular(10),
//           ),
//           leading: Container(
//             width: 40,
//             height: 40,
//             decoration: BoxDecoration(
//               color: Colors.orange.withOpacity(0.08),
//               borderRadius: BorderRadius.circular(10),
//             ),
//             child: Icon(
//               Icons.receipt_rounded,
//               color: Colors.orange.shade700,
//               size: 18,
//             ),
//           ),
//           title: Text(
//             date,
//             style: const TextStyle(
//               fontSize: 14,
//               fontWeight: FontWeight.w600,
//               color: Colors.black87,
//               letterSpacing: 0.2,
//             ),
//           ),
//           subtitle: Padding(
//             padding: const EdgeInsets.only(top: 3),
//             child: Row(
//               children: [
//                 Text(
//                   '₹${dailyTotal.toStringAsFixed(2)}',
//                   style: const TextStyle(
//                     fontSize: 13,
//                     fontWeight: FontWeight.w700,
//                     color: _primaryRed,
//                   ),
//                 ),
//                 const SizedBox(width: 10),
//                 Container(
//                   padding:
//                       const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
//                   decoration: BoxDecoration(
//                     color: Colors.grey.shade100,
//                     borderRadius: BorderRadius.circular(4),
//                   ),
//                   child: Text(
//                     '${details.length} ${details.length == 1 ? 'item' : 'items'}',
//                     style: TextStyle(
//                       fontSize: 10,
//                       fontWeight: FontWeight.w600,
//                       color: Colors.grey.shade600,
//                     ),
//                   ),
//                 ),
//               ],
//             ),
//           ),
//           trailing: Icon(
//             Icons.keyboard_arrow_down_rounded,
//             color: Colors.grey.shade400,
//             size: 22,
//           ),
//           children: [
//             Divider(
//               color: Colors.grey.shade100,
//               height: 1,
//               indent: 14,
//               endIndent: 14,
//             ),
//             if (travellingDetails.isNotEmpty) ...[
//               _buildCategoryHeader('Travelling', Icons.directions_car_rounded,
//                   Colors.blue),
//               _buildTableHeader(['Mode', 'From', 'To', 'Via', 'Amt']),
//               ...travellingDetails.map((item) => _buildTableRow(
//                     [
//                       item['mode'],
//                       item['frm'],
//                       item['to'],
//                       item['exp_via'],
//                       '₹${double.parse(item['amount']).toStringAsFixed(0)}',
//                     ],
//                     onTap: item['mode'] == 'Private'
//                         ? () => _showPrivateExpenseImages(item)
//                         : null,
//                   )),
//               Divider(
//                 color: Colors.grey.shade100,
//                 height: 1,
//                 indent: 14,
//                 endIndent: 14,
//               ),
//             ],
//             if (foodingDetails.isNotEmpty) ...[
//               _buildCategoryHeader(
//                   'Fooding', Icons.restaurant_rounded, Colors.orange),
//               _buildTableHeader(['Via', 'Amount']),
//               ...foodingDetails.map((item) => _buildTableRow([
//                     item['exp_via'],
//                     '₹${double.parse(item['amount']).toStringAsFixed(0)}',
//                   ])),
//               Divider(
//                 color: Colors.grey.shade100,
//                 height: 1,
//                 indent: 14,
//                 endIndent: 14,
//               ),
//             ],
//             if (otherDetails.isNotEmpty) ...[
//               _buildCategoryHeader(
//                   'Other', Icons.more_horiz_rounded, Colors.purple),
//               _buildTableHeader(['Description', 'Amount']),
//               ...otherDetails.map((item) => _buildTableRow([
//                     item['exp_via'],
//                     '₹${double.parse(item['amount']).toStringAsFixed(0)}',
//                   ])),
//             ],
//             const SizedBox(height: 6),
//           ],
//         ),
//       ),
//     );
//   }

//   Widget _buildCategoryHeader(String title, IconData icon, Color color) {
//     return Padding(
//       padding: const EdgeInsets.fromLTRB(14, 10, 14, 4),
//       child: Row(
//         children: [
//           Container(
//             width: 3,
//             height: 12,
//             decoration: BoxDecoration(
//               color: color,
//               borderRadius: BorderRadius.circular(2),
//             ),
//           ),
//           const SizedBox(width: 6),
//           Icon(icon, size: 14, color: color),
//           const SizedBox(width: 4),
//           Text(
//             title,
//             style: TextStyle(
//               fontSize: 12,
//               fontWeight: FontWeight.w700,
//               color: color,
//               letterSpacing: 0.3,
//             ),
//           ),
//         ],
//       ),
//     );
//   }

//   Widget _buildTableHeader(List<String> columns) {
//     return Padding(
//       padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 14),
//       child: Row(
//         children: columns.map((col) {
//           return Expanded(
//             child: Text(
//               col,
//               style: TextStyle(
//                 fontSize: 10,
//                 fontWeight: FontWeight.w700,
//                 color: Colors.grey.shade500,
//                 letterSpacing: 0.3,
//               ),
//               textAlign: TextAlign.center,
//             ),
//           );
//         }).toList(),
//       ),
//     );
//   }

//   Widget _buildTableRow(List<String> values, {VoidCallback? onTap}) {
//     return GestureDetector(
//       onTap: onTap,
//       child: Container(
//         margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
//         padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
//         decoration: BoxDecoration(
//           color: onTap != null ? _primaryRed.withOpacity(0.03) : null,
//           borderRadius: BorderRadius.circular(6),
//           border: onTap != null
//               ? Border.all(color: _primaryRed.withOpacity(0.1))
//               : null,
//         ),
//         child: Row(
//           children: values.map((val) {
//             return Expanded(
//               child: Text(
//                 val.isEmpty ? '-' : val,
//                 style: TextStyle(
//                   fontSize: 12,
//                   fontWeight: FontWeight.w500,
//                   color: Colors.grey.shade800,
//                 ),
//                 textAlign: TextAlign.center,
//                 maxLines: 1,
//                 overflow: TextOverflow.ellipsis,
//               ),
//             );
//           }).toList(),
//         ),
//       ),
//     );
//   }

//   Widget _buildMonthDropdown() {
//     return Container(
//       padding: const EdgeInsets.symmetric(horizontal: 14),
//       decoration: BoxDecoration(
//         color: Colors.white,
//         borderRadius: BorderRadius.circular(10),
//         border: Border.all(color: Colors.grey.shade200),
//         boxShadow: [
//           BoxShadow(
//             color: Colors.grey.withOpacity(0.06),
//             blurRadius: 6,
//             spreadRadius: 1,
//             offset: const Offset(0, 2),
//           ),
//         ],
//       ),
//       child: DropdownButton2<String>(
//         value: selectedMonth,
//         onChanged: (String? newValue) {
//           setState(() {
//             selectedMonth = newValue!;
//             _fetchExpenses();
//           });
//         },
//         isExpanded: true,
//         underline: const SizedBox(),
//         iconStyleData: IconStyleData(
//           icon: Icon(
//             Icons.keyboard_arrow_down_rounded,
//             color: Colors.grey.shade500,
//           ),
//         ),
//         dropdownStyleData: DropdownStyleData(
//           decoration: BoxDecoration(
//             borderRadius: BorderRadius.circular(10),
//             color: Colors.white,
//           ),
//           elevation: 4,
//           offset: const Offset(0, -4),
//         ),
//         buttonStyleData: const ButtonStyleData(
//           padding: EdgeInsets.zero,
//         ),
//         menuItemStyleData: const MenuItemStyleData(
//           padding: EdgeInsets.symmetric(horizontal: 14),
//         ),
//         items: months.map<DropdownMenuItem<String>>((String value) {
//           return DropdownMenuItem<String>(
//             value: value,
//             child: Text(
//               value,
//               style: const TextStyle(
//                 fontSize: 14,
//                 fontWeight: FontWeight.w600,
//                 color: Colors.black87,
//               ),
//             ),
//           );
//         }).toList(),
//       ),
//     );
//   }
// }



import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:intl/intl.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shimmer/shimmer.dart';
import 'package:test/helper/appbar_helper.dart';
import 'package:test/screens/Expense/ExpenseForm.dart';
import 'package:test/widgets/custom_drawer.dart';
import '../../config/url.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:path_provider/path_provider.dart';
import 'dart:io';
import 'package:open_file/open_file.dart';
import 'package:dropdown_button2/dropdown_button2.dart';
import 'package:share_plus/share_plus.dart';

class Expenses extends StatefulWidget {
  @override
  State<Expenses> createState() => _ExpensesState();
}

class _ExpensesState extends State<Expenses> {
  String? selectedMonth;
  late List<String> months;
  Map<String, List<dynamic>> expenseData = {};
  double grandTotal = 0.0;
  bool isLoading = false;
  final storage = FlutterSecureStorage();
  bool isFabOpen = false;

  // Design tokens
  static const Color _primaryRed = Color(0xffDD2026);

  @override
  void initState() {
    super.initState();
    _initializeMonths();
    _fetchExpenses();
  }

  void _initializeMonths() {
    DateTime currentDate = DateTime.now();
    List<String> monthList = [];
    for (int i = 0; i < 3; i++) {
      DateTime month = DateTime(currentDate.year, currentDate.month - i);
      String formattedMonth = DateFormat('MMMM yyyy').format(month);
      monthList.add(formattedMonth);
    }
    months = monthList;
    selectedMonth = months[0];
  }

  double calculateDailyTotal(List<dynamic> expenses) {
    return expenses.fold(
        0.0, (sum, expense) => sum + double.parse(expense['amount']));
  }

  Future<void> _fetchExpenses() async {
    setState(() {
      isLoading = true;
      expenseData.clear();
      grandTotal = 0.0;
    });

    try {
      String? token = await storage.read(key: 'token');
      String? userId = await storage.read(key: 'user_id');

      if (token == null || userId == null) {
        throw Exception("User not authenticated.");
      }

      String apiUrl = "$baseUrl/get-travelling-exp";
      String month = DateFormat('MM-yyyy').format(
        DateFormat('MMMM yyyy').parse(selectedMonth!),
      );

      final response = await http.post(
        Uri.parse(apiUrl),
        headers: {
          'X-App-Version': '2.1.1',
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'user_id': userId,
          'monthYr': month,
        }),
      );

      print(jsonEncode({
        'user_id': userId,
        'monthYr': month,
      }));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);

        print("expense response $data");
        if (data['success'] && data['data']['status']) {
          setState(() {
            expenseData =
                Map<String, List<dynamic>>.from(data['data']['newData']);
            grandTotal = data['data']['gTotal'].toDouble();
          });
        } else {
          throw Exception(data['message'] ?? "Error fetching data.");
        }
      } else {
        throw Exception("Failed to fetch data.");
      }
    } catch (e) {
      print("Error: $e");
    } finally {
      setState(() {
        isLoading = false;
      });
    }
  }

  void _toggleFab() {
    setState(() {
      isFabOpen = !isFabOpen;
    });
  }

  Future<void> _shareImages(Map<String, dynamic> expense, VoidCallback onStart, VoidCallback onEnd) async {
    try {
      onStart();
      final startImgUrl = expense['start_img'];
      final endImgUrl = expense['end_img'];
      List<XFile> filesToShare = [];
      final tempDir = await getTemporaryDirectory();

      if (startImgUrl != null && startImgUrl.toString().isNotEmpty) {
        final response = await http.get(Uri.parse(startImgUrl));
        final file = File('${tempDir.path}/start_odo_${DateTime.now().millisecondsSinceEpoch}.jpg');
        await file.writeAsBytes(response.bodyBytes);
        filesToShare.add(XFile(file.path));
      }

      if (endImgUrl != null && endImgUrl.toString().isNotEmpty) {
        final response = await http.get(Uri.parse(endImgUrl));
        final file = File('${tempDir.path}/end_odo_${DateTime.now().millisecondsSinceEpoch}.jpg');
        await file.writeAsBytes(response.bodyBytes);
        filesToShare.add(XFile(file.path));
      }

      onEnd();
      if (filesToShare.isNotEmpty) {
        await Share.shareXFiles(filesToShare, text: "Private Expense ODO Images");
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text("No images to share.")),
          );
        }
      }
    } catch (e) {
      print("Error sharing images: $e");
      onEnd();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Failed to share images.")),
        );
      }
    }
  }

  void _showPrivateExpenseImages(Map<String, dynamic> expense) {
    bool isSharing = false;
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Dialog(
              backgroundColor: Colors.transparent,
              elevation: 0,
              insetPadding: const EdgeInsets.all(16),
              child: Container(
            padding: const EdgeInsets.all(20),
            constraints: BoxConstraints(
              maxWidth: MediaQuery.of(context).size.width * 0.9,
              maxHeight: MediaQuery.of(context).size.height * 0.85,
            ),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.grey.shade200),
              boxShadow: [
                BoxShadow(
                  color: Colors.grey.withOpacity(0.1),
                  blurRadius: 10,
                  spreadRadius: 2,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Header with red accent strip
                Row(
                  children: [
                    Container(
                      width: 3,
                      height: 16,
                      decoration: BoxDecoration(
                        color: _primaryRed,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'Private Expense Images',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: Colors.black87,
                          letterSpacing: 0.3,
                        ),
                      ),
                    ),
                    isSharing
                        ? Container(
                            width: 28,
                            height: 28,
                            margin: const EdgeInsets.only(right: 8),
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: Colors.blue.shade50,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const CircularProgressIndicator(
                              strokeWidth: 2,
                            ),
                          )
                        : GestureDetector(
                            onTap: () => _shareImages(
                              expense,
                              () {
                                if (mounted) {
                                  setModalState(() {
                                    isSharing = true;
                                  });
                                }
                              },
                              () {
                                if (mounted) {
                                  setModalState(() {
                                    isSharing = false;
                                  });
                                }
                              },
                            ),
                            child: Container(
                              width: 28,
                              height: 28,
                              margin: const EdgeInsets.only(right: 8),
                              decoration: BoxDecoration(
                                color: Colors.blue.shade50,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Icon(
                                Icons.share_rounded,
                                size: 16,
                                color: Colors.blue.shade600,
                              ),
                            ),
                          ),
                    GestureDetector(
                      onTap: () => Navigator.of(context).pop(),
                      child: Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: Colors.grey.shade100,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Icon(
                          Icons.close_rounded,
                          size: 16,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // Content
                Expanded(
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (expense['start_img'] != null &&
                            expense['start_img'].isNotEmpty)
                          _buildImageCard(
                            "Start ODO Image",
                            expense['start_img'],
                            Colors.green,
                            odoValue:
                                expense['starting_odo_value']?.toString() ??
                                    "N/A",
                          ),
                        if (expense['start_img'] != null &&
                            expense['start_img'].isNotEmpty &&
                            expense['end_img'] != null &&
                            expense['end_img'].isNotEmpty)
                          const SizedBox(height: 14),
                        if (expense['end_img'] != null &&
                            expense['end_img'].isNotEmpty)
                          _buildImageCard(
                            "End ODO Image",
                            expense['end_img'],
                            _primaryRed,
                            odoValue: expense['ending_odo_value']?.toString() ??
                                "N/A",
                          ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 16),
                // Close button
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _primaryRed,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      elevation: 0,
                    ),
                    child: const Text(
                      'Close',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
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

  Widget _buildImageCard(String title, String imageUrl, Color accentColor,
      {String? odoValue}) {
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: Colors.grey.shade200),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Title with accent
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: accentColor.withOpacity(0.06),
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(10),
                topRight: Radius.circular(10),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Container(
                      width: 3,
                      height: 12,
                      decoration: BoxDecoration(
                        color: accentColor,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      title,
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                        color: accentColor,
                      ),
                    ),
                  ],
                ),
                if (odoValue != null)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: accentColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      "ODO: $odoValue",
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 10,
                        color: accentColor,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          // Image
          Padding(
            padding: const EdgeInsets.all(10),
            child: Container(
              constraints: const BoxConstraints(maxHeight: 280),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.network(
                  imageUrl,
                  fit: BoxFit.contain,
                  width: double.infinity,
                  loadingBuilder: (BuildContext context, Widget child,
                      ImageChunkEvent? loadingProgress) {
                    if (loadingProgress == null) return child;
                    return SizedBox(
                      height: 180,
                      child: Center(
                        child: CupertinoActivityIndicator(
                          radius: 14,
                          color: _primaryRed,
                        ),
                      ),
                    );
                  },
                  errorBuilder: (BuildContext context, Object error,
                      StackTrace? stackTrace) {
                    return SizedBox(
                      height: 180,
                      child: Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.broken_image_rounded,
                                color: Colors.grey.shade400, size: 36),
                            const SizedBox(height: 8),
                            Text(
                              "Failed to load image",
                              style: TextStyle(
                                color: Colors.grey.shade500,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _generatePdf() async {
    setState(() {
      isLoading = true;
    });

    try {
      final pdf = pw.Document();

      pdf.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          margin: pw.EdgeInsets.all(20),
          build: (pw.Context context) {
            return [
              pw.Header(
                level: 0,
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text('Expense Report',
                        style: pw.TextStyle(
                            fontSize: 24, fontWeight: pw.FontWeight.bold)),
                    pw.Text(selectedMonth!, style: pw.TextStyle(fontSize: 16)),
                  ],
                ),
              ),
              pw.SizedBox(height: 20),
              pw.Container(
                decoration: pw.BoxDecoration(
                  border: pw.Border.all(width: 1, color: PdfColors.black),
                  borderRadius: pw.BorderRadius.circular(5),
                ),
                padding: pw.EdgeInsets.all(10),
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text('Month Total:',
                        style: pw.TextStyle(
                            fontSize: 18, fontWeight: pw.FontWeight.bold)),
                    pw.Text('Rs. ${grandTotal.toStringAsFixed(2)}',
                        style: pw.TextStyle(
                            fontSize: 18,
                            fontWeight: pw.FontWeight.bold,
                            color: PdfColors.red)),
                  ],
                ),
              ),
              pw.SizedBox(height: 20),
              ...expenseData.keys.map((date) {
                return _buildPdfDailyExpense(date, expenseData[date]!);
              }).toList(),
            ];
          },
        ),
      );

      final output = await getTemporaryDirectory();
      final file = File(
          "${output.path}/expense_report_${selectedMonth?.replaceAll(' ', '_')}.pdf");
      await file.writeAsBytes(await pdf.save());
      await OpenFile.open(file.path);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("PDF generated successfully!")),
      );
    } catch (e) {
      print("Error generating PDF: $e");
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Failed to generate PDF")),
      );
    } finally {
      setState(() {
        isLoading = false;
      });
    }
  }

  pw.Widget _buildPdfDailyExpense(String date, List<dynamic> details) {
    double dailyTotal = calculateDailyTotal(details);

    List<dynamic> travellingDetails =
        details.where((item) => item['type'] == 'Travelling').toList();
    List<dynamic> foodingDetails =
        details.where((item) => item['type'] == 'Fooding').toList();
    List<dynamic> otherDetails =
        details.where((item) => item['type'] == 'Other').toList();

    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Container(
          width: double.infinity,
          decoration: pw.BoxDecoration(
            border: pw.Border(
                bottom: pw.BorderSide(width: 1, color: PdfColors.grey300)),
          ),
          padding: pw.EdgeInsets.only(bottom: 10),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text('Date: $date',
                  style: pw.TextStyle(
                      fontSize: 16, fontWeight: pw.FontWeight.bold)),
              pw.Text('Daily Total: Rs. ${dailyTotal.toStringAsFixed(2)}',
                  style: pw.TextStyle(fontSize: 16, color: PdfColors.red)),
            ],
          ),
        ),
        pw.SizedBox(height: 10),
        if (travellingDetails.isNotEmpty) ...[
          pw.Text('Travelling Expenses',
              style:
                  pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 5),
          pw.Table(
            border: pw.TableBorder.all(width: 0.5, color: PdfColors.grey300),
            children: [
              pw.TableRow(
                children: ['Mode', 'From', 'To', 'Exp Via', 'Amount']
                    .map((text) => pw.Padding(
                          padding: pw.EdgeInsets.all(5),
                          child: pw.Text(text,
                              style:
                                  pw.TextStyle(fontWeight: pw.FontWeight.bold)),
                        ))
                    .toList(),
              ),
              ...travellingDetails.map((item) => pw.TableRow(
                    children: [
                      item['mode'] ?? '-',
                      item['frm'] ?? '-',
                      item['to'] ?? '-',
                      item['exp_via'] ?? '-',
                      'Rs. ${double.parse(item['amount']).toStringAsFixed(2)}',
                    ]
                        .map((text) => pw.Padding(
                              padding: pw.EdgeInsets.all(5),
                              child: pw.Text(text.toString()),
                            ))
                        .toList(),
                  )),
            ],
          ),
          pw.SizedBox(height: 10),
        ],
        if (foodingDetails.isNotEmpty) ...[
          pw.Text('Fooding Expenses',
              style:
                  pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 5),
          pw.Table(
            border: pw.TableBorder.all(width: 0.5, color: PdfColors.grey300),
            children: [
              pw.TableRow(
                children: ['Exp Via', 'Amount']
                    .map((text) => pw.Padding(
                          padding: pw.EdgeInsets.all(5),
                          child: pw.Text(text,
                              style:
                                  pw.TextStyle(fontWeight: pw.FontWeight.bold)),
                        ))
                    .toList(),
              ),
              ...foodingDetails.map((item) => pw.TableRow(
                    children: [
                      item['exp_via'] ?? '-',
                      'Rs. ${double.parse(item['amount']).toStringAsFixed(2)}',
                    ]
                        .map((text) => pw.Padding(
                              padding: pw.EdgeInsets.all(5),
                              child: pw.Text(text.toString()),
                            ))
                        .toList(),
                  )),
            ],
          ),
          pw.SizedBox(height: 10),
        ],
        if (otherDetails.isNotEmpty) ...[
          pw.Text('Other Expenses',
              style:
                  pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 5),
          pw.Table(
            border: pw.TableBorder.all(width: 0.5, color: PdfColors.grey300),
            children: [
              pw.TableRow(
                children: ['Description', 'Amount']
                    .map((text) => pw.Padding(
                          padding: pw.EdgeInsets.all(5),
                          child: pw.Text(text,
                              style:
                                  pw.TextStyle(fontWeight: pw.FontWeight.bold)),
                        ))
                    .toList(),
              ),
              ...otherDetails.map((item) => pw.TableRow(
                    children: [
                      item['exp_via'] ?? '-',
                      'Rs. ${double.parse(item['amount']).toStringAsFixed(2)}',
                    ]
                        .map((text) => pw.Padding(
                              padding: pw.EdgeInsets.all(5),
                              child: pw.Text(text.toString()),
                            ))
                        .toList(),
                  )),
            ],
          ),
          pw.SizedBox(height: 10),
        ],
        pw.SizedBox(height: 20),
      ],
    );
  }

  // Shimmer loading
  Widget _buildShimmerLoading() {
    return Expanded(
      child: ListView.builder(
        itemCount: 4,
        itemBuilder: (context, index) {
          return Shimmer.fromColors(
            baseColor: Colors.grey.shade200,
            highlightColor: Colors.grey.shade50,
            child: Container(
              margin: const EdgeInsets.only(bottom: 10),
              height: 80,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          );
        },
      ),
    );
  }

  // Empty state
  Widget _buildEmptyState() {
    return Expanded(
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 60,
              height: 60,
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(
                Icons.receipt_long_rounded,
                size: 28,
                color: Colors.grey.shade400,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'No Expenses Found',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: Colors.grey.shade700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'No expenses recorded for $selectedMonth',
              style: TextStyle(
                fontSize: 12,
                color: Colors.grey.shade500,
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
      backgroundColor: const Color(0xFFF5F5F5),
      appBar: myAppBar('Expenses'),
      drawer: CustomDrawer(),
      body: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildMonthDropdown(),
            const SizedBox(height: 14),

            // Grand Total Card
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.grey.shade200),
                boxShadow: [
                  BoxShadow(
                    color: Colors.grey.withOpacity(0.06),
                    blurRadius: 6,
                    spreadRadius: 1,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: _primaryRed.withOpacity(0.08),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.account_balance_wallet_rounded,
                      size: 20,
                      color: _primaryRed,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Month Total',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: Colors.grey.shade600,
                          letterSpacing: 0.3,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '₹${grandTotal.toStringAsFixed(2)}',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: _primaryRed,
                        ),
                      ),
                    ],
                  ),
                  const Spacer(),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: _primaryRed.withOpacity(0.08),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      '${expenseData.length} ${expenseData.length == 1 ? 'day' : 'days'}',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: _primaryRed,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Section header
            Padding(
              padding: const EdgeInsets.only(left: 4, bottom: 8),
              child: Row(
                children: [
                  Container(
                    width: 3,
                    height: 14,
                    decoration: BoxDecoration(
                      color: _primaryRed,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Daily Breakdown',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: Colors.grey.shade700,
                      letterSpacing: 0.3,
                    ),
                  ),
                ],
              ),
            ),

            // Content
            isLoading
                ? _buildShimmerLoading()
                : expenseData.isEmpty
                    ? _buildEmptyState()
                    : Expanded(
                        child: RefreshIndicator(
                          color: _primaryRed,
                          onRefresh: _fetchExpenses,
                          child: ListView(
                            children: expenseData.keys.map((date) {
                              return _buildExpenseCard(
                                  date, expenseData[date]!);
                            }).toList(),
                          ),
                        ),
                      ),
          ],
        ),
      ),
      floatingActionButton: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (isFabOpen) ...[
            _buildSubFab(
              icon: Icons.picture_as_pdf_rounded,
              text: "PDF",
              onPressed: _generatePdf,
              color: Colors.blue,
            ),
            const SizedBox(height: 8),
            _buildSubFab(
              icon: Icons.add_rounded,
              text: "Add",
              onPressed: () async {
                _toggleFab();
                await Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => ExpenseForm()),
                );
                _fetchExpenses();
              },
              color: Colors.green,
            ),
            const SizedBox(height: 14),
          ],
          FloatingActionButton(
            onPressed: _toggleFab,
            backgroundColor: _primaryRed,
            elevation: 2,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            child: AnimatedRotation(
              duration: const Duration(milliseconds: 300),
              turns: isFabOpen ? 0.125 : 0,
              child: SvgPicture.asset(
                'assets/menu-deep.svg',
                width: 22,
                height: 22,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSubFab({
    required IconData icon,
    required String text,
    required VoidCallback onPressed,
    required Color color,
  }) {
    return GestureDetector(
      onTap: onPressed,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.grey.shade200),
          boxShadow: [
            BoxShadow(
              color: Colors.grey.withOpacity(0.12),
              blurRadius: 8,
              spreadRadius: 1,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: color.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(icon, size: 16, color: color),
            ),
            const SizedBox(width: 8),
            Text(
              text,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: Colors.black87,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildExpenseCard(String date, List<dynamic> details) {
    double dailyTotal = calculateDailyTotal(details);

    List<dynamic> travellingDetails =
        details.where((item) => item['type'] == 'Travelling').toList();
    List<dynamic> foodingDetails =
        details.where((item) => item['type'] == 'Fooding').toList();
    List<dynamic> otherDetails =
        details.where((item) => item['type'] == 'Other').toList();

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.06),
            blurRadius: 6,
            spreadRadius: 1,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding:
              const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          childrenPadding: EdgeInsets.zero,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          collapsedShape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          leading: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: Colors.orange.withOpacity(0.08),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              Icons.receipt_rounded,
              color: Colors.orange.shade700,
              size: 18,
            ),
          ),
          title: Text(
            date,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: Colors.black87,
              letterSpacing: 0.2,
            ),
          ),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 3),
            child: Row(
              children: [
                Text(
                  '₹${dailyTotal.toStringAsFixed(2)}',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: _primaryRed,
                  ),
                ),
                const SizedBox(width: 10),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    '${details.length} ${details.length == 1 ? 'item' : 'items'}',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: Colors.grey.shade600,
                    ),
                  ),
                ),
              ],
            ),
          ),
          trailing: Icon(
            Icons.keyboard_arrow_down_rounded,
            color: Colors.grey.shade400,
            size: 22,
          ),
          children: [
            Divider(
              color: Colors.grey.shade100,
              height: 1,
              indent: 14,
              endIndent: 14,
            ),
            if (travellingDetails.isNotEmpty) ...[
              _buildCategoryHeader('Travelling', Icons.directions_car_rounded,
                  Colors.blue),
              _buildTableHeader(['Mode', 'From', 'To', 'Via', 'Amt']),
              ...travellingDetails.map((item) => _buildTableRow(
                    [
                      item['mode'],
                      item['frm'],
                      item['to'],
                      item['exp_via'],
                      '₹${double.parse(item['amount'].toString()).toStringAsFixed(2)}',
                    ],
                    isPrivate: item['mode'] == 'Private',
                    onTap: item['mode'] == 'Private'
                        ? () => _showPrivateExpenseImages(item)
                        : null,
                  )),
              Divider(
                color: Colors.grey.shade100,
                height: 1,
                indent: 14,
                endIndent: 14,
              ),
            ],
            if (foodingDetails.isNotEmpty) ...[
              _buildCategoryHeader(
                  'Fooding', Icons.restaurant_rounded, Colors.orange),
              _buildTableHeader(['Via', 'Amount']),
              ...foodingDetails.map((item) => _buildTableRow([
                    item['exp_via'],
                    '₹${double.parse(item['amount'].toString()).toStringAsFixed(2)}',
                  ])),
              Divider(
                color: Colors.grey.shade100,
                height: 1,
                indent: 14,
                endIndent: 14,
              ),
            ],
            if (otherDetails.isNotEmpty) ...[
              _buildCategoryHeader(
                  'Other', Icons.more_horiz_rounded, Colors.purple),
              _buildTableHeader(['Description', 'Amount']),
              ...otherDetails.map((item) => _buildTableRow([
                    item['exp_via'],
                    '₹${double.parse(item['amount'].toString()).toStringAsFixed(2)}',
                  ])),
            ],
            const SizedBox(height: 6),
          ],
        ),
      ),
    );
  }

  Widget _buildCategoryHeader(String title, IconData icon, Color color) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 4),
      child: Row(
        children: [
          Container(
            width: 3,
            height: 12,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 6),
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 4),
          Text(
            title,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: color,
              letterSpacing: 0.3,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTableHeader(List<String> columns) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 14),
      child: Row(
        children: columns.map((col) {
          return Expanded(
            child: Text(
              col,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: Colors.grey.shade500,
                letterSpacing: 0.3,
              ),
              textAlign: TextAlign.center,
            ),
          );
        }).toList(),
      ),
    );
  }

  // ─── MODIFIED: accepts isPrivate flag, shows animated ODO hint when private ───
  Widget _buildTableRow(List<String> values,
      {VoidCallback? onTap, bool isPrivate = false}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
        decoration: BoxDecoration(
          color: isPrivate ? _primaryRed.withOpacity(0.03) : null,
          borderRadius: BorderRadius.circular(6),
          border: isPrivate
              ? Border.all(color: _primaryRed.withOpacity(0.1))
              : null,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
              child: Row(
                children: values.map((val) {
                  return Expanded(
                    child: Text(
                      val.isEmpty ? '-' : val,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: Colors.grey.shade800,
                      ),
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  );
                }).toList(),
              ),
            ),

            // Animated ODO hint — only for Private mode rows
            if (isPrivate) _OdoHintBanner(),
          ],
        ),
      ),
    );
  }

  Widget _buildMonthDropdown() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.06),
            blurRadius: 6,
            spreadRadius: 1,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: DropdownButton2<String>(
        value: selectedMonth,
        onChanged: (String? newValue) {
          setState(() {
            selectedMonth = newValue!;
            _fetchExpenses();
          });
        },
        isExpanded: true,
        underline: const SizedBox(),
        iconStyleData: IconStyleData(
          icon: Icon(
            Icons.keyboard_arrow_down_rounded,
            color: Colors.grey.shade500,
          ),
        ),
        dropdownStyleData: DropdownStyleData(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            color: Colors.white,
          ),
          elevation: 4,
          offset: const Offset(0, -4),
        ),
        buttonStyleData: const ButtonStyleData(
          padding: EdgeInsets.zero,
        ),
        menuItemStyleData: const MenuItemStyleData(
          padding: EdgeInsets.symmetric(horizontal: 14),
        ),
        items: months.map<DropdownMenuItem<String>>((String value) {
          return DropdownMenuItem<String>(
            value: value,
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: Colors.black87,
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Animated "Tap to view ODO images" hint banner — self-contained StatefulWidget
// so it manages its own AnimationController without polluting the parent state.
// ─────────────────────────────────────────────────────────────────────────────
class _OdoHintBanner extends StatefulWidget {
  const _OdoHintBanner();

  @override
  State<_OdoHintBanner> createState() => _OdoHintBannerState();
}

class _OdoHintBannerState extends State<_OdoHintBanner>
    with TickerProviderStateMixin {
  static const Color _primaryRed = Color(0xffDD2026);

  late final AnimationController _pulseController;
  late final AnimationController _slideController;
  late final AnimationController _dotController;

  late final Animation<double> _scaleAnim;
  late final Animation<double> _glowAnim;
  late final Animation<double> _slideAnim;
  late final Animation<double> _dot1Anim;
  late final Animation<double> _dot2Anim;
  late final Animation<double> _dot3Anim;

  @override
  void initState() {
    super.initState();

    // Pulse: scale the entire banner in/out
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    )..repeat(reverse: true);

    _scaleAnim = Tween<double>(begin: 1.0, end: 1.03).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    _glowAnim = Tween<double>(begin: 0.08, end: 0.22).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    // Slide: finger icon sweeps right repeatedly
    _slideController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    )..repeat(reverse: false);

    _slideAnim = TweenSequence<double>([
      TweenSequenceItem(
          tween: Tween(begin: 0.0, end: 10.0)
              .chain(CurveTween(curve: Curves.easeIn)),
          weight: 50),
      TweenSequenceItem(
          tween: Tween(begin: 10.0, end: 0.0)
              .chain(CurveTween(curve: Curves.easeOut)),
          weight: 50),
    ]).animate(_slideController);

    // Dots: staggered opacity for a "loading/scanning" feel
    _dotController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: false);

    _dot1Anim = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 0.2, end: 1.0), weight: 33),
      TweenSequenceItem(tween: Tween(begin: 1.0, end: 0.2), weight: 67),
    ]).animate(_dotController);

    _dot2Anim = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 0.2, end: 0.2), weight: 33),
      TweenSequenceItem(tween: Tween(begin: 0.2, end: 1.0), weight: 33),
      TweenSequenceItem(tween: Tween(begin: 1.0, end: 0.2), weight: 34),
    ]).animate(_dotController);

    _dot3Anim = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 0.2, end: 0.2), weight: 66),
      TweenSequenceItem(tween: Tween(begin: 0.2, end: 1.0), weight: 17),
      TweenSequenceItem(tween: Tween(begin: 1.0, end: 0.2), weight: 17),
    ]).animate(_dotController);
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _slideController.dispose();
    _dotController.dispose();
    super.dispose();
  }

  Widget _buildDot(Animation<double> anim) {
    return AnimatedBuilder(
      animation: anim,
      builder: (_, __) => Opacity(
        opacity: anim.value,
        child: Container(
          width: 4,
          height: 4,
          margin: const EdgeInsets.symmetric(horizontal: 1.5),
          decoration: const BoxDecoration(
            color: _primaryRed,
            shape: BoxShape.circle,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([_pulseController, _slideController]),
      builder: (context, child) {
        return Transform.scale(
          scale: _scaleAnim.value,
          child: Container(
            width: double.infinity,
            margin: const EdgeInsets.only(left: 4, right: 4, bottom: 6),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: _primaryRed.withOpacity(_glowAnim.value),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(
                color: _primaryRed.withOpacity(0.35),
                width: 1,
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // Camera icon — bobs up slightly on pulse
                Transform.translate(
                  offset: Offset(0, _pulseController.value * -2),
                  child: const Icon(
                    Icons.camera_alt_rounded,
                    size: 12,
                    color: _primaryRed,
                  ),
                ),
                const SizedBox(width: 5),
                const Text(
                  'Tap to view ODO images',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: _primaryRed,
                    letterSpacing: 0.3,
                  ),
                ),
                const SizedBox(width: 4),
                // Staggered dots
                _buildDot(_dot1Anim),
                _buildDot(_dot2Anim),
                _buildDot(_dot3Anim),
                const SizedBox(width: 4),
                // Finger icon sweeps right
                Transform.translate(
                  offset: Offset(_slideAnim.value, 0),
                  child: const Icon(
                    Icons.touch_app_rounded,
                    size: 13,
                    color: _primaryRed,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}