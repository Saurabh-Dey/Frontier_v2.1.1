// Image Mandatory code
// =========================================

// import 'dart:async';
// import 'dart:convert';
// import 'dart:io';
// import 'package:flutter/material.dart';
// import 'package:flutter/cupertino.dart';
// import 'package:flutter_secure_storage/flutter_secure_storage.dart';
// import 'MoreActivity.dart';
// import 'package:http/http.dart' as http;
// import 'package:image_picker/image_picker.dart';
// import 'package:geolocator/geolocator.dart';
// import 'package:permission_handler/permission_handler.dart';
// import '../../helper/location_service.dart';

// class SpecificMeeting extends StatefulWidget {
//   final int meetingId;

//   const SpecificMeeting({super.key, required this.meetingId});

//   @override
//   State<SpecificMeeting> createState() => _SpecificMeetingState();
// }

// class _SpecificMeetingState extends State<SpecificMeeting> {
//   // Meeting data from API
//   Map<String, dynamic> meetingData = {};
//   List<Map<String, dynamic>> attendees = [];
//   bool isLoading = true;
//   String errorMessage = '';

//   final ImagePicker _picker = ImagePicker();
//   bool _meetingStarted = false;
//   bool _hasJoined = false;
//   final storage = const FlutterSecureStorage();
  
//   // Location variables
//   bool _isGettingLocation = false;

//   @override
//   void initState() {
//     super.initState();
//     _fetchMeetingData();
//   }

//   Future<void> _fetchMeetingData() async {
//     try {
//       final String url = 'https://elegantsteels.in/api/get-meeting-data';

//       final userId = await storage.read(key: 'user_id');
//       final token = await storage.read(key: 'token');

//       if (userId == null) {
//         throw Exception('User not logged in');
//       }

//       final int? parsedUserId = int.tryParse(userId);
//       if (parsedUserId == null) {
//         throw Exception('Invalid user ID format');
//       }

//       final response = await http.post(
//         Uri.parse(url),
//         headers: {
//           'X-App-Version': '2.1.1',
//           'Content-Type': 'application/json',
//           'Authorization': 'Bearer $token',
//         },
//         body: json.encode({
//           'meeting_id': widget.meetingId,
//           'user_id': parsedUserId,
//         }),
//       );

//       if (response.statusCode == 200) {
//         final jsonResponse = json.decode(response.body);
//         print("GET MEETING DATA RESPONSE $jsonResponse");

//         if (jsonResponse['success'] == true) {
//           if (jsonResponse['data'] != null && jsonResponse['data'] is Map) {
//             setState(() {
//               meetingData = jsonResponse['data'];

//               final isStartedValue = meetingData['is_started'];
//               if (isStartedValue is int) {
//                 _meetingStarted = isStartedValue == 1;
//               } else if (isStartedValue is String) {
//                 _meetingStarted = isStartedValue == '1';
//               } else if (isStartedValue is bool) {
//                 _meetingStarted = isStartedValue;
//               }

//               if (meetingData.containsKey('join_status')) {
//                 final joinStatusValue = meetingData['join_status'];
//                 if (joinStatusValue is bool) {
//                   _hasJoined = joinStatusValue;
//                 } else if (joinStatusValue is int) {
//                   _hasJoined = joinStatusValue == 1;
//                 } else if (joinStatusValue is String) {
//                   _hasJoined = joinStatusValue == '1' || joinStatusValue.toLowerCase() == 'true';
//                 }
//               } else {
//                 final joinedUsers = meetingData['joined_users'];
//                 if (joinedUsers != null && joinedUsers is List) {
//                   _hasJoined = joinedUsers.contains(parsedUserId);
//                 }
//               }

//               if (meetingData['meeting_attendies'] != null) {
//                 attendees = List<Map<String, dynamic>>.from(
//                   meetingData['meeting_attendies'].map((attendee) {
//                     final isPresentValue = attendee['is_present'];
//                     bool isPresent = false;

//                     if (isPresentValue is int) {
//                       isPresent = isPresentValue == 1;
//                     } else if (isPresentValue is String) {
//                       isPresent = isPresentValue == '1';
//                     } else if (isPresentValue is bool) {
//                       isPresent = isPresentValue;
//                     }

//                     return {
//                       'attendies_id': attendee['attendies_id'],
//                       'name': attendee['inf_name']?.toString() ?? 'Unknown',
//                       'contact_number':
//                           attendee['contact_number']?.toString() ?? '',
//                       'inf_type':
//                           attendee['inf_type']?.toString() ?? 'Attendee',
//                       'is_present': isPresent,
//                       'photo': null,
//                       'attendance_submitted': isPresent,
//                     };
//                   }).toList(),
//                 );
//               }
//               isLoading = false;
//             });
//           } else {
//             setState(() {
//               errorMessage = jsonResponse['data']?.toString() ??
//                   jsonResponse['message']?.toString() ??
//                   'Invalid data format';
//               isLoading = false;
//             });
//           }
//         } else {
//           setState(() {
//             if (jsonResponse['data'] != null && jsonResponse['data'] is String) {
//               errorMessage = jsonResponse['data'];
//             } else {
//               errorMessage = jsonResponse['message']?.toString() ??
//                   'Failed to load meeting data';
//             }
//             isLoading = false;
//           });
//         }
//       } else {
//         setState(() {
//           errorMessage = 'Server error: ${response.statusCode}';
//           isLoading = false;
//         });
//       }
//     } catch (e) {
//       setState(() {
//         errorMessage = 'Error: $e';
//         isLoading = false;
//       });
//     }
//   }

//   String _formatDate(String dateString) {
//     try {
//       final date = DateTime.parse(dateString);
//       return '${_getMonthName(date.month)} ${date.day}, ${date.year}';
//     } catch (e) {
//       return dateString;
//     }
//   }

//   String _getMonthName(int month) {
//     const months = [
//       'January', 'February', 'March', 'April', 'May', 'June',
//       'July', 'August', 'September', 'October', 'November', 'December'
//     ];
//     return months[month - 1];
//   }

//   String _formatTime(String timeString) {
//     try {
//       final timeParts = timeString.split(':');
//       if (timeParts.length >= 2) {
//         final hour = int.tryParse(timeParts[0]) ?? 0;
//         final minute = timeParts[1];
//         final period = hour >= 12 ? 'PM' : 'AM';
//         final displayHour = hour > 12 ? hour - 12 : (hour == 0 ? 12 : hour);
//         return '${displayHour.toString().padLeft(2, '0')}:$minute $period';
//       }
//       return timeString;
//     } catch (e) {
//       return timeString;
//     }
//   }

//   Future<bool> _requestLocationPermissions() async {
//     PermissionStatus status = await Permission.location.request();
//     if (status.isGranted) {
//       return true;
//     } else if (status.isDenied) {
//       _showAlertMessage(
//       title: 'Warning',

//       message: 'Location permission is required to start the meeting',

//       icon: Icons.warning_amber_rounded,

//       color: Colors.orange,

//       );

//       return false;
//     } else if (status.isPermanentlyDenied) {
//       _showAlertMessage(
//       title: 'Error',

//       message: 'Please enable location permission in app settings',

//       icon: Icons.error_outline_rounded,

//       color: Colors.red,

//       );

//       openAppSettings();
//       return false;
//     }
//     return false;
//   }

//   Future<Position?> _getCurrentLocation() async {
//     try {
//       bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
//       if (!serviceEnabled) {
//         _showAlertMessage(
//       title: 'Warning',

//       message: 'Please enable location services',

//       icon: Icons.warning_amber_rounded,

//       color: Colors.orange,

//       );

//         return null;
//       }

//       LocationPermission permission = await Geolocator.checkPermission();
//       if (permission == LocationPermission.denied) {
//         permission = await Geolocator.requestPermission();
//         if (permission == LocationPermission.denied) {
//           _showAlertMessage(
//       title: 'Warning',

//       message: 'Location permission denied',

//       icon: Icons.warning_amber_rounded,

//       color: Colors.orange,

//       );

//           return null;
//         }
//       }

//       if (permission == LocationPermission.deniedForever) {
//         _showAlertMessage(
//       title: 'Error',

//       message: 'Location permission permanently denied',

//       icon: Icons.error_outline_rounded,

//       color: Colors.red,

//       );

//         return null;
//       }

//       Position position = await Geolocator.getCurrentPosition(
//         locationSettings: const LocationSettings(
//           accuracy: LocationAccuracy.high,
//           distanceFilter: 0,
//         ),
//       );
      
//       return position;
//     } catch (e) {
//       print('Error getting location: $e');
//       return null;
//     }
//   }

//   Future<void> _startMeeting(double latitude, double longitude) async {
//     try {
//       final userId = await storage.read(key: 'user_id');
//       final token = await storage.read(key: 'token');

//       print('🔍 DEBUG: Starting meeting - userId = $userId');
//       print('🔍 DEBUG: Latitude = $latitude, Longitude = $longitude');

//       if (userId == null) {
//         throw Exception('User not logged in');
//       }

//       final requestBody = {
//         'user_id': int.parse(userId),
//         'meeting_id': widget.meetingId,
//         'lati': latitude.toString(),
//         'longi': longitude.toString(),
//       };

//       print('🔍 DEBUG: Request URL = $baseUrl/start-meeting');
//       print('🔍 DEBUG: Request Body = ${json.encode(requestBody)}');

//       final response = await http.post(
//         Uri.parse('https://elegantsteels.in/api/start-meeting'),
//         headers: {
//           'X-App-Version': '2.1.1',
//           'Content-Type': 'application/json',
//           'Authorization': 'Bearer $token',
//         },
//         body: json.encode(requestBody),
//       );

//       print('🔍 DEBUG: Response Status Code = ${response.statusCode}');
//       print('🔍 DEBUG: Response Body = ${response.body}');

//       if (response.statusCode == 200) {
//         final jsonResponse = json.decode(response.body);
//         print("RESPONSE START MEETING $jsonResponse");

//         if (jsonResponse['success'] == true ||
//             jsonResponse['success'] == 1 ||
//             jsonResponse['success'] == '1' ||
//             jsonResponse['success'].toString().toLowerCase() == 'true') {
//           setState(() {
//             _meetingStarted = true;
//             _hasJoined = true;
//           });

//           _showAlertMessage(
//       title: 'Success',

//       message: //                       jsonResponse['message']?.toString(,

//       icon: Icons.check_circle_rounded,

//       color: Colors.green,

//       );

//         } else {
//           String errorMsg = 'Failed to start meeting';
//           if (jsonResponse['message'] != null && jsonResponse['message'].toString() != 'false' && jsonResponse['message'].toString() != '') {
//             errorMsg = jsonResponse['message'].toString();
//           } else if (jsonResponse['data'] != null && jsonResponse['data'].toString() != 'false' && jsonResponse['data'].toString() != '') {
//             errorMsg = jsonResponse['data'].toString();
//           }
//           throw Exception(errorMsg);
//         }
//       } else {
//         throw Exception('Server error: ${response.statusCode} - ${response.body}');
//       }
//     } catch (e, stackTrace) {
//       print('❌ DEBUG: Exception caught: $e');
//       print('❌ DEBUG: Stack trace: $stackTrace');

//       _showAlertMessage(
//       title: 'Error',

//       message: //                   'Error: ${e.toString(,

//       icon: Icons.error_outline_rounded,

//       color: Colors.red,

//       );

//     }
//   }

//   void _showLocationLoadingDialog() {
//     showDialog(
//       context: context,
//       barrierDismissible: false,
//       builder: (BuildContext context) {
//         return Dialog(
//           backgroundColor: Colors.transparent,
//           elevation: 0,
//           insetPadding: const EdgeInsets.all(24),
//           child: Container(
//             padding: const EdgeInsets.all(20),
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
//                 const CircularProgressIndicator(
//                   color: Color(0xFFDD2026),
//                 ),
//                 const SizedBox(height: 16),
//                 Text(
//                   'Getting your location...',
//                   style: TextStyle(
//                     fontSize: 14,
//                     color: Colors.grey.shade700,
//                   ),
//                 ),
//               ],
//             ),
//           ),
//         );
//       },
//     );
//   }

//   void _startMeetingWithLocation() async {
//     bool hasPermission = await _requestLocationPermissions();
//     if (!hasPermission) return;

//     _showLocationLoadingDialog();

//     try {
//       Position? position = await _getCurrentLocation();
      
//       Navigator.of(context).pop();

//       if (position != null) {
//         print('📍 Got location: Lat=${position.latitude}, Lng=${position.longitude}');
//         await _startMeeting(position.latitude, position.longitude);
//       } else {
//         _showAlertMessage(
//       title: 'Warning',

//       message: 'Unable to get your location. Please try again.',

//       icon: Icons.warning_amber_rounded,

//       color: Colors.orange,

//       );

//       }
//     } catch (e) {
//       if (Navigator.canPop(context)) {
//         Navigator.of(context).pop();
//       }
//       print('Error in location flow: $e');
//       _showAlertMessage(
//       title: 'Error',

//       message: 'Error getting location: $e',

//       icon: Icons.error_outline_rounded,

//       color: Colors.red,

//       );

//     }
//   }

//   Future<void> _leaveMeeting() async {
//     showDialog(
//       context: context,
//       barrierDismissible: false,
//       builder: (BuildContext context) {
//         return Dialog(
//           backgroundColor: Colors.transparent,
//           elevation: 0,
//           insetPadding: const EdgeInsets.all(24),
//           child: Container(
//             padding: const EdgeInsets.all(20),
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
//                 const CircularProgressIndicator(
//                   color: Color(0xFFDD2026),
//                 ),
//                 const SizedBox(height: 16),
//                 const Text(
//                   'Leaving meeting...',
//                   style: TextStyle(
//                     fontSize: 14,
//                     color: Colors.black87,
//                   ),
//                 ),
//               ],
//             ),
//           ),
//         );
//       },
//     );

//     try {
//       final userId = await storage.read(key: 'user_id');
//       final token = await storage.read(key: 'token');

//       print('🔍 DEBUG: Leaving meeting - userId = $userId');

//       if (userId == null) {
//         throw Exception('User not logged in');
//       }

//       // Fetch current GPS coordinates
//       final position = await getLocation();
//       print('🔍 DEBUG: Location = ${position.latitude}, ${position.longitude}');

//       final requestBody = {
//         'user_id': int.parse(userId),
//         'meeting_id': widget.meetingId,
//         'lati': position.latitude,
//         'longi': position.longitude,
//       };

//       print('🔍 DEBUG: Request URL = $baseUrl/leave-meeting');
//       print('🔍 DEBUG: Request Body = ${json.encode(requestBody)}');

//       final response = await http.post(
//         Uri.parse('https://elegantsteels.in/api/leave-meeting'),
//         headers: {
//           'X-App-Version': '2.1.1',
//           'Content-Type': 'application/json',
//           'Authorization': 'Bearer $token',
//         },
//         body: json.encode(requestBody),
//       );

//       print('🔍 DEBUG: Response Status Code = ${response.statusCode}');
//       print('🔍 DEBUG: Response Body = ${response.body}');

//       Navigator.of(context).pop();

//       if (response.statusCode == 200) {
//         final jsonResponse = json.decode(response.body);
//         print("RESPONSE LEAVE MEETING $jsonResponse");

//         if (jsonResponse['success'] == true ||
//             jsonResponse['success'] == 1 ||
//             jsonResponse['success'] == '1' ||
//             jsonResponse['success'].toString().toLowerCase() == 'true') {
//           setState(() {
//             _hasJoined = false;
//           });

//           _showAlertMessage(
//       title: 'Success',

//       message: //                       jsonResponse['message']?.toString(,

//       icon: Icons.check_circle_rounded,

//       color: Colors.green,

//       );

//         } else {
//           String errorMsg = jsonResponse['message']?.toString() ??
//                            jsonResponse['data']?.toString() ??
//                            'Failed to leave meeting';
//           throw Exception(errorMsg);
//         }
//       } else {
//         throw Exception('Server error: ${response.statusCode} - ${response.body}');
//       }
//     } catch (e, stackTrace) {
//       if (Navigator.canPop(context)) {
//         Navigator.of(context).pop();
//       }
      
//       print('❌ DEBUG: Exception caught: $e');
//       print('❌ DEBUG: Stack trace: $stackTrace');

//       _showAlertMessage(
//       title: 'Error',

//       message: //                   'Error leaving meeting: ${e.toString(,

//       icon: Icons.error_outline_rounded,

//       color: Colors.red,

//       );

//     }
//   }

//   void _showLeaveConfirmation() {
//     showDialog(
//       context: context,
//       builder: (BuildContext context) {
//         return Dialog(
//           backgroundColor: Colors.transparent,
//           elevation: 0,
//           insetPadding: const EdgeInsets.all(24),
//           child: Container(
//             padding: const EdgeInsets.all(20),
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
//                 Row(
//                   children: [
//                     Container(
//                       width: 3,
//                       height: 16,
//                       decoration: BoxDecoration(
//                         color: Colors.red,
//                         borderRadius: BorderRadius.circular(2),
//                       ),
//                     ),
//                     const SizedBox(width: 8),
//                     const Icon(
//                       Icons.exit_to_app,
//                       color: Colors.red,
//                       size: 20,
//                     ),
//                     const SizedBox(width: 8),
//                     const Text(
//                       'Leave Meeting',
//                       style: TextStyle(
//                         fontSize: 15,
//                         fontWeight: FontWeight.w700,
//                         color: Colors.black87,
//                         letterSpacing: 0.3,
//                       ),
//                     ),
//                   ],
//                 ),
//                 const SizedBox(height: 14),
//                 Padding(
//                   padding: const EdgeInsets.symmetric(horizontal: 2),
//                   child: Text(
//                     'Are you sure you want to leave this meeting?',
//                     style: TextStyle(
//                       fontSize: 13,
//                       color: Colors.grey.shade700,
//                       fontWeight: FontWeight.w400,
//                       height: 1.5,
//                     ),
//                   ),
//                 ),
//                 const SizedBox(height: 20),
//                 Row(
//                   children: [
//                     Expanded(
//                       child: OutlinedButton(
//                         onPressed: () => Navigator.of(context).pop(),
//                         style: OutlinedButton.styleFrom(
//                           side: BorderSide(color: Colors.grey.shade300),
//                           shape: RoundedRectangleBorder(
//                             borderRadius: BorderRadius.circular(8),
//                           ),
//                           padding: const EdgeInsets.symmetric(vertical: 12),
//                         ),
//                         child: Text(
//                           'Cancel',
//                           style: TextStyle(
//                             color: Colors.grey.shade700,
//                             fontWeight: FontWeight.w600,
//                             fontSize: 13,
//                           ),
//                         ),
//                       ),
//                     ),
//                     const SizedBox(width: 10),
//                     Expanded(
//                       child: ElevatedButton(
//                         onPressed: () async {
//                           Navigator.of(context).pop();
//                           await _leaveMeeting();
//                         },
//                         style: ElevatedButton.styleFrom(
//                           backgroundColor: Colors.red,
//                           foregroundColor: Colors.white,
//                           padding: const EdgeInsets.symmetric(vertical: 12),
//                           shape: RoundedRectangleBorder(
//                             borderRadius: BorderRadius.circular(8),
//                           ),
//                           elevation: 0,
//                         ),
//                         child: const Text(
//                           'Leave Meeting',
//                           style: TextStyle(
//                             fontWeight: FontWeight.w600,
//                             fontSize: 13,
//                           ),
//                         ),
//                       ),
//                     ),
//                   ],
//                 ),
//               ],
//             ),
//           ),
//         );
//       },
//     );
//   }

//   void _showImageCaptureModal(int index) async {
//     final hasPhoto = attendees[index]['photo'] != null;
//     final attendanceSubmitted = attendees[index]['attendance_submitted'] == true;
//     final isPresentFromAPI = attendees[index]['is_present'] == true;

//     if (isPresentFromAPI || attendanceSubmitted) {
//       if (hasPhoto) {
//         _showImageZoom(attendees[index]['photo']);
//       } else {
//         _showAttendanceAlreadyMarkedDialog(index);
//       }
//     } else {
//       if (!_meetingStarted || !_hasJoined) {
//         _showMeetingNotStartedDialog();
//         return;
//       }

//       if (hasPhoto) {
//         _showRetakeOrSubmitModal(index);
//       } else {
//         _showCaptureModal(index);
//       }
//     }
//   }

//   void _showMeetingNotStartedDialog() {
//     showDialog(
//       context: context,
//       builder: (BuildContext context) {
//         return Dialog(
//           backgroundColor: Colors.transparent,
//           elevation: 0,
//           insetPadding: const EdgeInsets.all(24),
//           child: Container(
//             padding: const EdgeInsets.all(20),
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
//                 Row(
//                   children: [
//                     Container(
//                       width: 3,
//                       height: 16,
//                       decoration: BoxDecoration(
//                         color: Colors.red,
//                         borderRadius: BorderRadius.circular(2),
//                       ),
//                     ),
//                     const SizedBox(width: 8),
//                     const Icon(
//                       Icons.warning_amber_rounded,
//                       color: Colors.red,
//                       size: 20,
//                     ),
//                     const SizedBox(width: 8),
//                     const Text(
//                       'Cannot Take Attendance',
//                       style: TextStyle(
//                         fontSize: 15,
//                         fontWeight: FontWeight.w700,
//                         color: Colors.black87,
//                         letterSpacing: 0.3,
//                       ),
//                     ),
//                   ],
//                 ),
//                 const SizedBox(height: 14),
//                 Padding(
//                   padding: const EdgeInsets.symmetric(horizontal: 2),
//                   child: Text(
//                     'Please start and join the meeting before taking attendance pictures.',
//                     style: TextStyle(
//                       fontSize: 13,
//                       color: Colors.grey.shade700,
//                       fontWeight: FontWeight.w400,
//                       height: 1.5,
//                     ),
//                   ),
//                 ),
//                 const SizedBox(height: 20),
//                 SizedBox(
//                   width: double.infinity,
//                   child: ElevatedButton(
//                     onPressed: () => Navigator.pop(context),
//                     style: ElevatedButton.styleFrom(
//                       backgroundColor: const Color(0xFFDD2026),
//                       foregroundColor: Colors.white,
//                       padding: const EdgeInsets.symmetric(vertical: 12),
//                       shape: RoundedRectangleBorder(
//                         borderRadius: BorderRadius.circular(8),
//                       ),
//                       elevation: 0,
//                     ),
//                     child: const Text(
//                       'OK',
//                       style: TextStyle(
//                         fontWeight: FontWeight.w600,
//                         fontSize: 13,
//                       ),
//                     ),
//                   ),
//                 ),
//               ],
//             ),
//           ),
//         );
//       },
//     );
//   }

//   void _showMustJoinMeetingDialog() {
//     showDialog(
//       context: context,
//       builder: (BuildContext context) {
//         return Dialog(
//           backgroundColor: Colors.transparent,
//           elevation: 0,
//           insetPadding: const EdgeInsets.all(24),
//           child: Container(
//             padding: const EdgeInsets.all(20),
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
//                 Row(
//                   children: [
//                     Container(
//                       width: 3,
//                       height: 16,
//                       decoration: BoxDecoration(
//                         color: Colors.orange,
//                         borderRadius: BorderRadius.circular(2),
//                       ),
//                     ),
//                     const SizedBox(width: 8),
//                     const Icon(
//                       Icons.info_outline,
//                       color: Colors.orange,
//                       size: 20,
//                     ),
//                     const SizedBox(width: 8),
//                     const Text(
//                       'Cannot Take Attendance',
//                       style: TextStyle(
//                         fontSize: 15,
//                         fontWeight: FontWeight.w700,
//                         color: Colors.black87,
//                         letterSpacing: 0.3,
//                       ),
//                     ),
//                   ],
//                 ),
//                 const SizedBox(height: 14),
//                 Padding(
//                   padding: const EdgeInsets.symmetric(horizontal: 2),
//                   child: Text(
//                     'Please join the meeting first before proceeding.',
//                     style: TextStyle(
//                       fontSize: 13,
//                       color: Colors.grey.shade700,
//                       fontWeight: FontWeight.w400,
//                       height: 1.5,
//                     ),
//                   ),
//                 ),
//                 const SizedBox(height: 20),
//                 SizedBox(
//                   width: double.infinity,
//                   child: ElevatedButton(
//                     onPressed: () => Navigator.pop(context),
//                     style: ElevatedButton.styleFrom(
//                       backgroundColor: const Color(0xFFDD2026),
//                       foregroundColor: Colors.white,
//                       padding: const EdgeInsets.symmetric(vertical: 12),
//                       shape: RoundedRectangleBorder(
//                         borderRadius: BorderRadius.circular(8),
//                       ),
//                       elevation: 0,
//                     ),
//                     child: const Text(
//                       'OK',
//                       style: TextStyle(
//                         fontWeight: FontWeight.w600,
//                         fontSize: 13,
//                       ),
//                     ),
//                   ),
//                 ),
//               ],
//             ),
//           ),
//         );
//       },
//     );
//   }

//   void _showAttendanceAlreadyMarkedDialog(int index) {
//     showDialog(
//       context: context,
//       builder: (BuildContext context) {
//         return Dialog(
//           backgroundColor: Colors.transparent,
//           elevation: 0,
//           insetPadding: const EdgeInsets.all(24),
//           child: Container(
//             padding: const EdgeInsets.all(20),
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
//                 Row(
//                   children: [
//                     Container(
//                       width: 3,
//                       height: 16,
//                       decoration: BoxDecoration(
//                         color: Colors.green,
//                         borderRadius: BorderRadius.circular(2),
//                       ),
//                     ),
//                     const SizedBox(width: 8),
//                     const Icon(
//                       Icons.check_circle,
//                       color: Colors.green,
//                       size: 20,
//                     ),
//                     const SizedBox(width: 8),
//                     const Text(
//                       'Attendance Already Marked',
//                       style: TextStyle(
//                         fontSize: 15,
//                         fontWeight: FontWeight.w700,
//                         color: Colors.black87,
//                         letterSpacing: 0.3,
//                       ),
//                     ),
//                   ],
//                 ),
//                 const SizedBox(height: 14),
//                 Padding(
//                   padding: const EdgeInsets.symmetric(horizontal: 2),
//                   child: Text(
//                     'Attendance for ${attendees[index]['name']} has already been marked as present.',
//                     style: TextStyle(
//                       fontSize: 13,
//                       color: Colors.grey.shade700,
//                       fontWeight: FontWeight.w400,
//                       height: 1.5,
//                     ),
//                   ),
//                 ),
//                 const SizedBox(height: 20),
//                 SizedBox(
//                   width: double.infinity,
//                   child: ElevatedButton(
//                     onPressed: () => Navigator.pop(context),
//                     style: ElevatedButton.styleFrom(
//                       backgroundColor: const Color(0xFFDD2026),
//                       foregroundColor: Colors.white,
//                       padding: const EdgeInsets.symmetric(vertical: 12),
//                       shape: RoundedRectangleBorder(
//                         borderRadius: BorderRadius.circular(8),
//                       ),
//                       elevation: 0,
//                     ),
//                     child: const Text(
//                       'OK',
//                       style: TextStyle(
//                         fontWeight: FontWeight.w600,
//                         fontSize: 13,
//                       ),
//                     ),
//                   ),
//                 ),
//               ],
//             ),
//           ),
//         );
//       },
//     );
//   }

//   void _showCaptureModal(int index) {
//     showModalBottomSheet(
//       context: context,
//       backgroundColor: Colors.transparent,
//       isScrollControlled: true,
//       builder: (BuildContext context) {
//         return Container(
//           margin: const EdgeInsets.all(20),
//           decoration: BoxDecoration(
//             color: Colors.white,
//             borderRadius: BorderRadius.circular(20),
//             boxShadow: [
//               BoxShadow(
//                 color: Colors.black.withOpacity(0.2),
//                 blurRadius: 20,
//                 spreadRadius: 2,
//               ),
//             ],
//           ),
//           child: Padding(
//             padding: const EdgeInsets.all(24),
//             child: Column(
//               mainAxisSize: MainAxisSize.min,
//               crossAxisAlignment: CrossAxisAlignment.start,
//               children: [
//                 Row(
//                   children: [
//                     const Icon(
//                       Icons.camera_alt_rounded,
//                       color: Color(0xFFDD2026),
//                       size: 28,
//                     ),
//                     const SizedBox(width: 12),
//                     Expanded(
//                       child: Text(
//                         'Capture Photo for ${attendees[index]['name']}',
//                         style: const TextStyle(
//                           fontSize: 16,
//                           fontWeight: FontWeight.w600,
//                           color: Color(0xFF1A1A1A),
//                         ),
//                         maxLines: 2,
//                         overflow: TextOverflow.ellipsis,
//                       ),
//                     ),
//                     IconButton(
//                       onPressed: () => Navigator.pop(context),
//                       icon: const Icon(
//                         Icons.close_rounded,
//                         color: Colors.grey,
//                       ),
//                     ),
//                   ],
//                 ),
//                 const SizedBox(height: 8),
//                 const Divider(height: 1),
//                 const SizedBox(height: 24),

//                 Container(
//                   padding: const EdgeInsets.all(16),
//                   decoration: BoxDecoration(
//                     color: const Color(0xFFF8F9FA),
//                     borderRadius: BorderRadius.circular(12),
//                     border: Border.all(color: Colors.grey.shade200),
//                   ),
//                   child: const Row(
//                     children: [
//                       Icon(
//                         Icons.info_outline_rounded,
//                         color: Color(0xFFDD2026),
//                         size: 20,
//                       ),
//                       SizedBox(width: 12),
//                       Expanded(
//                         child: Text(
//                           'Please capture a clear photo of the attendee for attendance verification.',
//                           style: TextStyle(
//                             fontSize: 14,
//                             color: Color(0xFF666666),
//                           ),
//                         ),
//                       ),
//                     ],
//                   ),
//                 ),
//                 const SizedBox(height: 32),

//                 Row(
//                   children: [
//                     Expanded(
//                       child: OutlinedButton.icon(
//                         onPressed: () async {
//                           Navigator.pop(context);
//                           await _capturePhoto(index, ImageSource.camera);
//                         },
//                         style: OutlinedButton.styleFrom(
//                           padding: const EdgeInsets.symmetric(vertical: 16),
//                           side: const BorderSide(color: Color(0xFFDD2026)),
//                           shape: RoundedRectangleBorder(
//                             borderRadius: BorderRadius.circular(12),
//                           ),
//                         ),
//                         icon: const Icon(
//                           Icons.camera_alt_rounded,
//                           color: Color(0xFFDD2026),
//                         ),
//                         label: const Text(
//                           'Take Photo',
//                           style: TextStyle(
//                             fontSize: 16,
//                             fontWeight: FontWeight.w500,
//                             color: Color(0xFFDD2026),
//                           ),
//                         ),
//                       ),
//                     ),
//                   ],
//                 ),

//                 const SizedBox(height: 16),

//                 TextButton(
//                   onPressed: () => Navigator.pop(context),
//                   style: TextButton.styleFrom(
//                     padding: const EdgeInsets.symmetric(vertical: 16),
//                     minimumSize: const Size(double.infinity, 0),
//                   ),
//                   child: const Text(
//                     'Cancel',
//                     style: TextStyle(
//                       fontSize: 16,
//                       color: Color(0xFF666666),
//                     ),
//                   ),
//                 ),
//               ],
//             ),
//           ),
//         );
//       },
//     );
//   }

//   void _showRetakeOrSubmitModal(int index) {
//     showModalBottomSheet(
//       context: context,
//       backgroundColor: Colors.transparent,
//       isScrollControlled: true,
//       builder: (BuildContext context) {
//         return Container(
//           margin: const EdgeInsets.all(20),
//           decoration: BoxDecoration(
//             color: Colors.white,
//             borderRadius: BorderRadius.circular(20),
//             boxShadow: [
//               BoxShadow(
//                 color: Colors.black.withOpacity(0.2),
//                 blurRadius: 20,
//                 spreadRadius: 2,
//               ),
//             ],
//           ),
//           child: Padding(
//             padding: const EdgeInsets.all(24),
//             child: Column(
//               mainAxisSize: MainAxisSize.min,
//               crossAxisAlignment: CrossAxisAlignment.start,
//               children: [
//                 Row(
//                   children: [
//                     const Icon(
//                       Icons.photo_camera_rounded,
//                       color: Color(0xFFDD2026),
//                       size: 28,
//                     ),
//                     const SizedBox(width: 12),
//                     Expanded(
//                       child: Text(
//                         'Captured Photo',
//                         style: const TextStyle(
//                           fontSize: 18,
//                           fontWeight: FontWeight.w600,
//                           color: Color(0xFF1A1A1A),
//                         ),
//                       ),
//                     ),
//                     IconButton(
//                       onPressed: () => Navigator.pop(context),
//                       icon: const Icon(
//                         Icons.close_rounded,
//                         color: Colors.grey,
//                       ),
//                     ),
//                   ],
//                 ),
//                 const SizedBox(height: 8),
//                 const Divider(height: 1),
//                 const SizedBox(height: 24),

//                 Container(
//                   height: 240,
//                   decoration: BoxDecoration(
//                     borderRadius: BorderRadius.circular(12),
//                     image: DecorationImage(
//                       image: FileImage(File(attendees[index]['photo'])),
//                       fit: BoxFit.cover,
//                     ),
//                   ),
//                 ),
//                 const SizedBox(height: 20),

//                 Column(
//                   children: [
//                     SizedBox(
//                       width: double.infinity,
//                       child: ElevatedButton.icon(
//                         onPressed: () async {
//                           Navigator.pop(context);
//                           await _submitAttendance(index);
//                         },
//                         icon: const Icon(Icons.check_circle_rounded, size: 20),
//                         label: const Text(
//                           'Final',
//                           style: TextStyle(
//                             fontSize: 16,
//                             fontWeight: FontWeight.w600,
//                           ),
//                         ),
//                         style: ElevatedButton.styleFrom(
//                           backgroundColor: const Color(0xFF22C55E),
//                           foregroundColor: Colors.white,
//                           padding: const EdgeInsets.symmetric(vertical: 16),
//                           shape: RoundedRectangleBorder(
//                             borderRadius: BorderRadius.circular(12),
//                           ),
//                           elevation: 0,
//                         ),
//                       ),
//                     ),
//                     const SizedBox(height: 12),

//                     SizedBox(
//                       width: double.infinity,
//                       child: OutlinedButton.icon(
//                         onPressed: () async {
//                           Navigator.pop(context);
//                           await _capturePhoto(index, ImageSource.camera);
//                         },
//                         icon: const Icon(
//                           Icons.camera_alt_rounded,
//                           size: 20,
//                           color: Colors.red,
//                         ),
//                         label: const Text(
//                           'Retake Photo',
//                           style: TextStyle(
//                               fontSize: 16,
//                               fontWeight: FontWeight.w500,
//                               color: Colors.red),
//                         ),
//                         style: OutlinedButton.styleFrom(
//                           padding: const EdgeInsets.symmetric(vertical: 16),
//                           side: const BorderSide(color: Color(0xFFDD2026)),
//                           shape: RoundedRectangleBorder(
//                             borderRadius: BorderRadius.circular(12),
//                           ),
//                         ),
//                       ),
//                     ),
//                     const SizedBox(height: 12),

//                     TextButton(
//                       onPressed: () => Navigator.pop(context),
//                       style: TextButton.styleFrom(
//                         padding: const EdgeInsets.symmetric(vertical: 16),
//                         minimumSize: const Size(double.infinity, 0),
//                       ),
//                       child: const Text(
//                         'Cancel',
//                         style: TextStyle(
//                           fontSize: 16,
//                           color: Color(0xFF666666),
//                         ),
//                       ),
//                     ),
//                   ],
//                 ),
//               ],
//             ),
//           ),
//         );
//       },
//     );
//   }

//   Future<void> _capturePhoto(int index, ImageSource source) async {
//     final XFile? photo = await _picker.pickImage(
//       source: source,
//       imageQuality: 85,
//       maxWidth: 1080,
//     );

//     if (photo != null) {
//       setState(() {
//         attendees[index]['photo'] = photo.path;
//       });

//       _showAlertMessage(
//       title: 'Success',

//       message: 'Message',

//       icon: Icons.check_circle_rounded,

//       color: Colors.green,

//       );

//     }
//   }

//   Future<void> _submitAttendance(int index, {bool submitWithoutImage = false}) async {
//     try {
//       _showLoadingAlert('Message');

//       final userId = await storage.read(key: 'user_id');
//       final token = await storage.read(key: 'token');

//       if (userId == null) {
//         throw Exception('User not logged in');
//       }

//       final imageFile = File(attendees[index]['photo']);
//       final bytes = await imageFile.readAsBytes();
//       final base64Image = base64Encode(bytes);
//       final imageData = 'data:image/png;base64,$base64Image';

//       final requestBody = {
//         'att_id': attendees[index]['attendies_id'],
//         'user_id': int.parse(userId),
//         'att_image': imageData,
//       };

//       print('Submitting attendance for: ${attendees[index]['name']}');
//       print('Attendee ID: ${attendees[index]['attendies_id']}');
//       print('User ID: $userId');

//       final response = await http.post(
//         Uri.parse('https://elegantsteels.in/api/attendance-data'),
//         headers: {
//           'X-App-Version': '2.1.1',
//           'Content-Type': 'application/json',
//           'Authorization': 'Bearer $token',
//         },
//         body: json.encode(requestBody),
//       );

//       Navigator.of(context, rootNavigator: true).pop();

//       if (response.statusCode == 200) {
//         final jsonResponse = json.decode(response.body);
//         print('API Response: $jsonResponse');

//         if (jsonResponse['success'] == true) {
//           setState(() {
//             attendees[index]['attendance_submitted'] = true;
//           });

//           _showAlertMessage(
//       title: 'Success',

//       message: 'Message',

//       icon: Icons.check_circle_rounded,

//       color: Colors.green,

//       );

//         } else {
//           throw Exception(jsonResponse['message'] ?? 'Failed to submit attendance');
//         }
//       } else {
//         throw Exception('Server error: ${response.statusCode}');
//       }
//     } catch (e) {
//       Navigator.of(context, rootNavigator: true).pop();

//       _showAlertMessage(
//       title: 'Error',

//       message: 'Message',

//       icon: Icons.error_outline_rounded,

//       color: Colors.red,

//       );

//       print('Error submitting attendance: $e');
//     }
//   }

//   void _showImageZoom(String imagePath) {
//     showDialog(
//       context: context,
//       barrierColor: Colors.black87,
//       builder: (BuildContext context) {
//         return Dialog(
//           backgroundColor: Colors.transparent,
//           insetPadding: const EdgeInsets.all(20),
//           child: GestureDetector(
//             onTap: () {
//               Navigator.of(context).pop();
//             },
//             child: Stack(
//               alignment: Alignment.topRight,
//               children: [
//                 Container(
//                   decoration: BoxDecoration(
//                     borderRadius: BorderRadius.circular(16),
//                     boxShadow: [
//                       BoxShadow(
//                         color: Colors.black.withOpacity(0.5),
//                         blurRadius: 30,
//                         spreadRadius: 5,
//                       ),
//                     ],
//                   ),
//                   child: ClipRRect(
//                     borderRadius: BorderRadius.circular(16),
//                     child: InteractiveViewer(
//                       panEnabled: true,
//                       minScale: 0.5,
//                       maxScale: 5,
//                       child: Image.file(
//                         File(imagePath),
//                         fit: BoxFit.contain,
//                         errorBuilder: (context, error, stackTrace) {
//                           return Container(
//                             color: Colors.grey.shade200,
//                             child: const Center(
//                               child: Icon(
//                                 Icons.broken_image_rounded,
//                                 color: Colors.grey,
//                                 size: 50,
//                               ),
//                             ),
//                           );
//                         },
//                       ),
//                     ),
//                   ),
//                 ),
//                 Positioned(
//                   top: 16,
//                   right: 16,
//                   child: GestureDetector(
//                     onTap: () {
//                       Navigator.of(context).pop();
//                     },
//                     child: Container(
//                       padding: const EdgeInsets.all(8),
//                       decoration: BoxDecoration(
//                         color: Colors.black.withOpacity(0.6),
//                         shape: BoxShape.circle,
//                       ),
//                       child: const Icon(
//                         Icons.close_rounded,
//                         color: Colors.white,
//                         size: 28,
//                       ),
//                     ),
//                   ),
//                 ),
//               ],
//             ),
//           ),
//         );
//       },
//     );
//   }

//   Future<void> _joinMeeting() async {
//     try {
//       final userId = await storage.read(key: 'user_id');
//       final token = await storage.read(key: 'token');

//       print('🔍 DEBUG: Joining meeting - userId = $userId');

//       if (userId == null) {
//         throw Exception('User not logged in');
//       }

//       final requestBody = {
//         'user_id': int.parse(userId),
//         'meeting_id': widget.meetingId,
//       };

//       print('🔍 DEBUG: Request URL = $baseUrl/join-meeting');
//       print('🔍 DEBUG: Request Body = ${json.encode(requestBody)}');

//       final response = await http.post(
//         Uri.parse('https://elegantsteels.in/api/join-meeting'),
//         headers: {
//           'X-App-Version': '2.1.1',
//           'Content-Type': 'application/json',
//           'Authorization': 'Bearer $token',
//         },
//         body: json.encode(requestBody),
//       );

//       print('🔍 DEBUG: Response Status Code = ${response.statusCode}');
//       print('🔍 DEBUG: Response Body = ${response.body}');

//       if (response.statusCode == 200) {
//         final jsonResponse = json.decode(response.body);
//         print("RESPONSE JOIN MEETING $jsonResponse");

//         if (jsonResponse['success'] == true ||
//             jsonResponse['success'] == 1 ||
//             jsonResponse['success'] == '1' ||
//             jsonResponse['success'].toString().toLowerCase() == 'true') {
//           setState(() {
//             _hasJoined = true;
//           });
          
//           _showAlertMessage(
//       title: 'Success',

//       message: //                       jsonResponse['message']?.toString(,

//       icon: Icons.check_circle_rounded,

//       color: Colors.green,

//       );

//         } else {
//           String errorMsg = 'Failed to join meeting';
//           if (jsonResponse['message'] != null && jsonResponse['message'].toString() != 'false' && jsonResponse['message'].toString() != '') {
//             errorMsg = jsonResponse['message'].toString();
//           } else if (jsonResponse['data'] != null && jsonResponse['data'].toString() != 'false' && jsonResponse['data'].toString() != '') {
//             errorMsg = jsonResponse['data'].toString();
//           }
//           throw Exception(errorMsg);
//         }
//       } else {
//         throw Exception('Server error: ${response.statusCode} - ${response.body}');
//       }
//     } catch (e, stackTrace) {
//       print('❌ DEBUG: Exception caught: $e');
//       print('❌ DEBUG: Stack trace: $stackTrace');

//       _showAlertMessage(
//       title: 'Error',

//       message: //                   'Error joining meeting: ${e.toString(,

//       icon: Icons.error_outline_rounded,

//       color: Colors.red,

//       );

//     }
//   }

//   @override
//   Widget build(BuildContext context) {
//     if (isLoading) {
//       return Scaffold(
//         backgroundColor: Colors.grey.shade50,
//         appBar: _buildAppBar(),
//         body: const Center(
//           child: Column(
//             mainAxisAlignment: MainAxisAlignment.center,
//             children: [
//               CircularProgressIndicator(
//                 color: Color(0xFFDD2026),
//               ),
//               SizedBox(height: 20),
//               Text(
//                 'Loading meeting details...',
//                 style: TextStyle(
//                   fontSize: 16,
//                   color: Colors.grey,
//                 ),
//               ),
//             ],
//           ),
//         ),
//       );
//     }

//     if (errorMessage.isNotEmpty) {
//       return Scaffold(
//         backgroundColor: Colors.grey.shade50,
//         appBar: _buildAppBar(),
//         body: Center(
//           child: Padding(
//             padding: const EdgeInsets.all(24),
//             child: Column(
//               mainAxisAlignment: MainAxisAlignment.center,
//               children: [
//                 Container(
//                   width: 80,
//                   height: 80,
//                   decoration: BoxDecoration(
//                     color: const Color(0xFFDD2026).withOpacity(0.1),
//                     shape: BoxShape.circle,
//                   ),
//                   child: const Icon(
//                     Icons.error_outline_rounded,
//                     color: Color(0xFFDD2026),
//                     size: 40,
//                   ),
//                 ),
//                 const SizedBox(height: 20),
//                 const Text(
//                   'Meeting Not Available',
//                   style: TextStyle(
//                     fontSize: 20,
//                     fontWeight: FontWeight.w600,
//                     color: Color(0xFF1A1A1A),
//                   ),
//                   textAlign: TextAlign.center,
//                 ),
//                 const SizedBox(height: 12),
//                 Padding(
//                   padding: const EdgeInsets.symmetric(horizontal: 16),
//                   child: Text(
//                     errorMessage,
//                     style: TextStyle(
//                       fontSize: 15,
//                       color: Colors.grey.shade600,
//                     ),
//                     textAlign: TextAlign.center,
//                   ),
//                 ),
//                 const SizedBox(height: 28),
//                 ElevatedButton(
//                   onPressed: _fetchMeetingData,
//                   style: ElevatedButton.styleFrom(
//                     backgroundColor: const Color(0xFFDD2026),
//                     foregroundColor: Colors.white,
//                     padding: const EdgeInsets.symmetric(
//                       horizontal: 32,
//                       vertical: 14,
//                     ),
//                     shape: RoundedRectangleBorder(
//                       borderRadius: BorderRadius.circular(8),
//                     ),
//                     elevation: 0,
//                   ),
//                   child: const Text(
//                     'Try Again',
//                     style: TextStyle(
//                       fontSize: 16,
//                       fontWeight: FontWeight.w600,
//                     ),
//                   ),
//                 ),
//               ],
//             ),
//           ),
//         ),
//       );
//     }

//     return Scaffold(
//       backgroundColor: Colors.grey.shade50,
//       appBar: _buildAppBar(),
//       body: Column(
//         children: [
//           Expanded(
//             child: SingleChildScrollView(
//               padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
//               child: Column(
//                 children: [
//                   // Meeting Info Card
//                   _buildMeetingInfoCard(),
                  
//                   const SizedBox(height: 16),
                  
//                   // Attendees Header
//                   _buildAttendeesHeader(),
                  
//                   const SizedBox(height: 12),
                  
//                   // Attendees List
//                   _buildAttendeesList(),
//                 ],
//               ),
//             ),
//           ),
//         ],
//       ),
//     );
//   }

//   PreferredSizeWidget _buildAppBar() {
//     return AppBar(
//       leading: IconButton(
//         icon: const Icon(CupertinoIcons.back, color: Colors.white),
//         onPressed: () => Navigator.of(context).pop(),
//       ),
//       title: const Text(
//         'Meeting Details',
//         style: TextStyle(
//           color: Colors.white,
//           fontSize: 16,
//           fontWeight: FontWeight.w600,
//           letterSpacing: 0.3,
//         ),
//       ),
//       backgroundColor: const Color(0xFFDD2026),
//       foregroundColor: Colors.white,
//       centerTitle: true,
//       elevation: 0,
//       iconTheme: const IconThemeData(color: Colors.white),
//     );
//   }

//   Widget _buildMeetingInfoCard() {
//     return Container(
//       decoration: BoxDecoration(
//         color: Colors.white,
//         borderRadius: BorderRadius.circular(16),
//         boxShadow: [
//           BoxShadow(
//             color: Colors.grey.withOpacity(0.08),
//             blurRadius: 20,
//             spreadRadius: 2,
//             offset: const Offset(0, 4),
//           ),
//         ],
//       ),
//       child: Padding(
//         padding: const EdgeInsets.all(20),
//         child: Column(
//           crossAxisAlignment: CrossAxisAlignment.start,
//           children: [
//             // Meeting Title and Status
//             Row(
//               crossAxisAlignment: CrossAxisAlignment.start,
//               children: [
//                 Expanded(
//                   child: Column(
//                     crossAxisAlignment: CrossAxisAlignment.start,
//                     children: [
//                       Text(
//                         (meetingData['meeting_type']?.toString() ?? 'Meeting')
//                             .split('\n')[0],
//                         style: const TextStyle(
//                           fontSize: 20,
//                           fontWeight: FontWeight.w700,
//                           color: Color(0xFF1A1A1A),
//                         ),
//                         maxLines: 2,
//                         overflow: TextOverflow.ellipsis,
//                       ),
//                       const SizedBox(height: 6),
//                       Row(
//                         children: [
//                           Icon(
//                             Icons.location_on_outlined,
//                             size: 16,
//                             color: Colors.grey.shade600,
//                           ),
//                           const SizedBox(width: 4),
//                           Expanded(
//                             child: Text(
//                               (meetingData['meeting_place']?.toString() ??
//                                       'No location specified')
//                                   .replaceAll('\n', ', ')
//                                   .replaceAll(RegExp(r'ID:\s*\d+,?\s*'), ''),
//                               style: TextStyle(
//                                 fontSize: 13,
//                                 color: Colors.grey.shade600,
//                               ),
//                               maxLines: 2,
//                               overflow: TextOverflow.ellipsis,
//                             ),
//                           ),
//                         ],
//                       ),
//                     ],
//                   ),
//                 ),
//                 const SizedBox(width: 12),
//                 if (_meetingStarted)
//                   Container(
//                     padding: const EdgeInsets.symmetric(
//                       horizontal: 12,
//                       vertical: 6,
//                     ),
//                     decoration: BoxDecoration(
//                       gradient: LinearGradient(
//                         colors: [
//                           Colors.green.shade500,
//                           Colors.green.shade600,
//                         ],
//                         begin: Alignment.topLeft,
//                         end: Alignment.bottomRight,
//                       ),
//                       borderRadius: BorderRadius.circular(20),
//                       boxShadow: [
//                         BoxShadow(
//                           color: Colors.green.withOpacity(0.3),
//                           blurRadius: 8,
//                           offset: const Offset(0, 2),
//                         ),
//                       ],
//                     ),
//                     child: Row(
//                       mainAxisSize: MainAxisSize.min,
//                       children: [
//                         const Icon(
//                           Icons.circle,
//                           size: 6,
//                           color: Colors.white,
//                         ),
//                         const SizedBox(width: 4),
//                         const Text(
//                           'Live',
//                           style: TextStyle(
//                             color: Colors.white,
//                             fontWeight: FontWeight.w600,
//                             fontSize: 12,
//                             letterSpacing: 0.5,
//                           ),
//                         ),
//                       ],
//                     ),
//                   ),
//               ],
//             ),
            
//             const SizedBox(height: 16),
            
//             // Meeting Details Grid
//             _buildMeetingDetailsGrid(),
            
//             const SizedBox(height: 16),
            
//             // Action Buttons
//             _buildActionButtons(),
//           ],
//         ),
//       ),
//     );
//   }

//   Widget _buildMeetingDetailsGrid() {
//     return GridView.count(
//       shrinkWrap: true,
//       physics: const NeverScrollableScrollPhysics(),
//       crossAxisCount: 2,
//       childAspectRatio: 3.8,
//       mainAxisSpacing: 10,
//       crossAxisSpacing: 12,
//       children: [
//         _buildDetailItem(
//           Icons.calendar_month_rounded,
//           'Date',
//           _formatDate(meetingData['meeting_date']?.toString() ?? 'N/A'),
//         ),
//         _buildDetailItem(
//           Icons.person_rounded,
//           'Created By',
//           meetingData['created_by']?.toString() ?? 'Unknown',
//         ),
//         _buildDetailItem(
//           Icons.access_time_rounded,
//           'Time',
//           meetingData['start_time'] != null
//               ? _formatTime(meetingData['start_time'].toString())
//               : 'Not set',
//         ),
//         _buildDetailItem(
//           Icons.people_rounded,
//           'Attendees',
//           attendees.length.toString(),
//         ),
//       ],
//     );
//   }

//   Widget _buildActionButtons() {
//     if (_hasJoined) {
//       return SizedBox(
//         width: double.infinity,
//         child: ElevatedButton.icon(
//           onPressed: _showLeaveConfirmation,
//           icon: const Icon(Icons.exit_to_app, size: 20),
//           label: const Text(
//             'Leave Meeting',
//             style: TextStyle(
//               fontSize: 15,
//               fontWeight: FontWeight.w600,
//             ),
//           ),
//           style: ElevatedButton.styleFrom(
//             backgroundColor: Colors.red,
//             foregroundColor: Colors.white,
//             padding: const EdgeInsets.symmetric(vertical: 12),
//             shape: RoundedRectangleBorder(
//               borderRadius: BorderRadius.circular(10),
//             ),
//             elevation: 0,
//           ),
//         ),
//       );
//     } else if (_meetingStarted) {
//       return SizedBox(
//         width: double.infinity,
//         child: ElevatedButton.icon(
//           onPressed: _joinMeeting,
//           icon: const Icon(Icons.group_add_rounded, size: 20),
//           label: const Text(
//             'Join Meeting',
//             style: TextStyle(
//               fontSize: 15,
//               fontWeight: FontWeight.w600,
//             ),
//           ),
//           style: ElevatedButton.styleFrom(
//             backgroundColor: Colors.green,
//             foregroundColor: Colors.white,
//             padding: const EdgeInsets.symmetric(vertical: 12),
//             shape: RoundedRectangleBorder(
//               borderRadius: BorderRadius.circular(10),
//             ),
//             elevation: 0,
//           ),
//         ),
//       );
//     } else {
//       return SizedBox(
//         width: double.infinity,
//         child: ElevatedButton.icon(
//           onPressed: _startMeetingWithLocation,
//           icon: const Icon(Icons.play_arrow_rounded, size: 20),
//           label: const Text(
//             'Start Meeting',
//             style: TextStyle(
//               fontSize: 15,
//               fontWeight: FontWeight.w600,
//             ),
//           ),
//           style: ElevatedButton.styleFrom(
//             backgroundColor: const Color(0xFFDD2026),
//             foregroundColor: Colors.white,
//             padding: const EdgeInsets.symmetric(vertical: 12),
//             shape: RoundedRectangleBorder(
//               borderRadius: BorderRadius.circular(10),
//             ),
//             elevation: 0,
//           ),
//         ),
//       );
//     }
//   }

//   Widget _buildDetailItem(IconData icon, String label, String value) {
//     return Row(
//       children: [
//         Container(
//           width: 28,
//           height: 28,
//           decoration: BoxDecoration(
//             color: const Color(0xFFDD2026).withOpacity(0.08),
//             borderRadius: BorderRadius.circular(6),
//           ),
//           child: Icon(
//             icon,
//             size: 16,
//             color: const Color(0xFFDD2026),
//           ),
//         ),
//         const SizedBox(width: 10),
//         Expanded(
//           child: Column(
//             crossAxisAlignment: CrossAxisAlignment.start,
//             mainAxisAlignment: MainAxisAlignment.center,
//             children: [
//               Text(
//                 label,
//                 style: TextStyle(
//                   fontSize: 11,
//                   color: Colors.grey.shade500,
//                   fontWeight: FontWeight.w500,
//                   letterSpacing: 0.3,
//                 ),
//                 maxLines: 1,
//                 overflow: TextOverflow.ellipsis,
//               ),
//               const SizedBox(height: 2),
//               Text(
//                 value,
//                 style: const TextStyle(
//                   fontSize: 13,
//                   fontWeight: FontWeight.w600,
//                   color: Color(0xFF1A1A1A),
//                 ),
//                 maxLines: 1,
//                 overflow: TextOverflow.ellipsis,
//               ),
//             ],
//           ),
//         ),
//       ],
//     );
//   }

//   Widget _buildAttendeesHeader() {
//     return Row(
//       children: [
//         const Icon(
//           Icons.people_alt_rounded,
//           color: Color(0xFFDD2026),
//           size: 20,
//         ),
//         const SizedBox(width: 8),
//         const Text(
//           'Attendees',
//           style: TextStyle(
//             fontSize: 16,
//             fontWeight: FontWeight.w700,
//             color: Color(0xFF1A1A1A),
//           ),
//         ),
//         const Spacer(),
//         Container(
//           padding: const EdgeInsets.symmetric(
//             horizontal: 12,
//             vertical: 4,
//           ),
//           decoration: BoxDecoration(
//             color: const Color(0xFFF0F1F3),
//             borderRadius: BorderRadius.circular(12),
//           ),
//           child: Text(
//             '${attendees.where((a) => a['is_present'] == true || a['attendance_submitted'] == true).length}/${attendees.length}',
//             style: const TextStyle(
//               fontSize: 13,
//               fontWeight: FontWeight.w600,
//               color: Color(0xFF1A1A1A),
//             ),
//           ),
//         ),
//       ],
//     );
//   }

//   Widget _buildAttendeesList() {
//     if (attendees.isEmpty) {
//       return Container(
//         padding: const EdgeInsets.symmetric(vertical: 40),
//         alignment: Alignment.center,
//         child: Column(
//           children: [
//             Icon(
//               Icons.people_outline_rounded,
//               color: Colors.grey.shade400,
//               size: 56,
//             ),
//             const SizedBox(height: 12),
//             Text(
//               'No attendees found',
//               style: TextStyle(
//                 fontSize: 15,
//                 color: Colors.grey.shade500,
//               ),
//             ),
//           ],
//         ),
//       );
//     }

//     return ListView.separated(
//       shrinkWrap: true,
//       physics: const NeverScrollableScrollPhysics(),
//       itemCount: attendees.length,
//       separatorBuilder: (context, index) => const SizedBox(height: 10),
//       itemBuilder: (context, index) => _buildAttendeeItem(index),
//     );
//   }

//   Widget _buildAttendeeItem(int index) {
//     final attendee = attendees[index];
//     final hasPhoto = attendee['photo'] != null;
//     final attendanceSubmitted = attendee['attendance_submitted'] == true;
//     final isPresentFromAPI = attendee['is_present'] == true;

//     return GestureDetector(
//       onTap: () => _showImageCaptureModal(index),
//       child: Container(
//         padding: const EdgeInsets.all(14),
//         decoration: BoxDecoration(
//           color: Colors.white,
//           borderRadius: BorderRadius.circular(12),
//           boxShadow: [
//             BoxShadow(
//               color: Colors.grey.withOpacity(0.06),
//               blurRadius: 10,
//               offset: const Offset(0, 2),
//             ),
//           ],
//           border: Border.all(
//             color: (attendanceSubmitted || isPresentFromAPI)
//                 ? Colors.green.withOpacity(0.3)
//                 : hasPhoto
//                     ? Colors.orange.withOpacity(0.3)
//                     : Colors.grey.shade200,
//             width: 1.5,
//           ),
//         ),
//         child: Row(
//           children: [
//             // Avatar
//             Container(
//               width: 48,
//               height: 48,
//               decoration: BoxDecoration(
//                 color: (attendanceSubmitted || isPresentFromAPI)
//                     ? const Color(0xFF22C55E).withOpacity(0.1)
//                     : hasPhoto
//                         ? const Color(0xFFDD2026).withOpacity(0.1)
//                         : Colors.grey.shade100,
//                 borderRadius: BorderRadius.circular(12),
//               ),
//               child: hasPhoto
//                   ? ClipRRect(
//                       borderRadius: BorderRadius.circular(11),
//                       child: Image.file(
//                         File(attendee['photo']),
//                         fit: BoxFit.cover,
//                         width: 48,
//                         height: 48,
//                         errorBuilder: (context, error, stackTrace) {
//                           return _buildAvatarText(attendee['name']);
//                         },
//                       ),
//                     )
//                   : _buildAvatarText(attendee['name']),
//             ),
            
//             const SizedBox(width: 14),
            
//             // Name and Contact
//             Expanded(
//               child: Column(
//                 crossAxisAlignment: CrossAxisAlignment.start,
//                 children: [
//                   Text(
//                     attendee['name']?.toString() ?? 'Unknown',
//                     style: const TextStyle(
//                       fontSize: 15,
//                       fontWeight: FontWeight.w600,
//                       color: Color(0xFF1A1A1A),
//                     ),
//                     maxLines: 1,
//                     overflow: TextOverflow.ellipsis,
//                   ),
//                   if (attendee['contact_number'] != null &&
//                       attendee['contact_number'].toString().isNotEmpty)
//                     Padding(
//                       padding: const EdgeInsets.only(top: 2),
//                       child: Text(
//                         attendee['contact_number'].toString(),
//                         style: TextStyle(
//                           fontSize: 13,
//                           color: Colors.grey.shade500,
//                         ),
//                         maxLines: 1,
//                         overflow: TextOverflow.ellipsis,
//                       ),
//                     ),
//                 ],
//               ),
//             ),
            
//             // Status Badge
//             _buildStatusBadge(attendanceSubmitted, isPresentFromAPI, hasPhoto),
//             if (attendanceSubmitted || isPresentFromAPI) ...[
//               const SizedBox(width: 8),
//               IconButton(
//                 icon: const Icon(Icons.more_vert, color: Colors.grey),
//                 onPressed: () {
//                   if (!_hasJoined) {
//                     _showMustJoinMeetingDialog();
//                     return;
//                   }
//                   Navigator.push(
//                     context,
//                     MaterialPageRoute(
//                       builder: (context) => MoreActivity(
//                         meetingId: widget.meetingId,
//                         attendiesId: attendee['attendies_id'],
//                       ),
//                     ),
//                   );
//                 },
//                 padding: EdgeInsets.zero,
//                 constraints: const BoxConstraints(),
//               ),
//             ],
//           ],
//         ),
//       ),
//     );
//   }

//   Widget _buildAvatarText(String name) {
//     return Center(
//       child: Text(
//         name.toString().substring(0, 1).toUpperCase(),
//         style: TextStyle(
//           fontSize: 18,
//           fontWeight: FontWeight.w600,
//           color: const Color(0xFFDD2026).withOpacity(0.7),
//         ),
//       ),
//     );
//   }

//   Widget _buildStatusBadge(bool attendanceSubmitted, bool isPresentFromAPI, bool hasPhoto) {
//     if (attendanceSubmitted || isPresentFromAPI) {
//       return Container(
//         padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
//         decoration: BoxDecoration(
//           color: const Color(0xFF22C55E).withOpacity(0.1),
//           borderRadius: BorderRadius.circular(6),
//           border: Border.all(
//             color: const Color(0xFF22C55E).withOpacity(0.2),
//             width: 1,
//           ),
//         ),
//         child: Row(
//           mainAxisSize: MainAxisSize.min,
//           children: [
//             const Icon(
//               Icons.check_circle_rounded,
//               size: 14,
//               color: Color(0xFF22C55E),
//             ),
//             const SizedBox(width: 4),
//             const Text(
//               'Present',
//               style: TextStyle(
//                 fontSize: 12,
//                 fontWeight: FontWeight.w600,
//                 color: Color(0xFF22C55E),
//               ),
//             ),
//           ],
//         ),
//       );
//     } else if (hasPhoto) {
//       return Container(
//         padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
//         decoration: BoxDecoration(
//           color: const Color(0xFFFFA500).withOpacity(0.1),
//           borderRadius: BorderRadius.circular(6),
//           border: Border.all(
//             color: const Color(0xFFFFA500).withOpacity(0.2),
//             width: 1,
//           ),
//         ),
//         child: Row(
//           mainAxisSize: MainAxisSize.min,
//           children: [
//             const Icon(
//               Icons.camera_alt_rounded,
//               size: 14,
//               color: Color(0xFFFFA500),
//             ),
//             const SizedBox(width: 4),
//             const Text(
//               'Ready',
//               style: TextStyle(
//                 fontSize: 12,
//                 fontWeight: FontWeight.w600,
//                 color: Color(0xFFFFA500),
//               ),
//             ),
//           ],
//         ),
//       );
//     } else {
//       return Container(
//         padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
//         decoration: BoxDecoration(
//           color: Colors.grey.shade100,
//           borderRadius: BorderRadius.circular(6),
//         ),
//         child: const Icon(
//           Icons.camera_alt_outlined,
//           size: 16,
//           color: Colors.grey,
//         ),
//       );
//     }
//   }
// }


// Image Optional code
// =========================================
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'MoreActivity.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../helper/location_service.dart';
import 'package:test/config/url.dart';

class SpecificMeeting extends StatefulWidget {
  final int meetingId;

  const SpecificMeeting({super.key, required this.meetingId});

  @override
  State<SpecificMeeting> createState() => _SpecificMeetingState();
}

class _SpecificMeetingState extends State<SpecificMeeting> {
  // Meeting data from API
  Map<String, dynamic> meetingData = {};
  List<Map<String, dynamic>> attendees = [];
  bool isLoading = true;
  String errorMessage = '';

  final ImagePicker _picker = ImagePicker();
  bool _meetingStarted = false;
  bool _hasJoined = false;
  final storage = const FlutterSecureStorage();
  
  int? _apiUserId;

  // Location variables
  bool _isGettingLocation = false;

  @override
  void initState() {
    super.initState();
    _fetchMeetingData();
  }

  Future<void> _fetchMeetingData() async {
    try {
      final String url = '$baseUrl/get-meeting-data';

      // final userId = await storage.read(key: 'user_id');
      final token = await storage.read(key: 'token');

      // if (userId == null) {
      //   throw Exception('User not logged in');
      // }

      // final int? parsedUserId = int.tryParse(userId);
      // if (parsedUserId == null) {
      //   throw Exception('Invalid user ID format');
      // }

      final response = await http.post(
        Uri.parse(url),
        headers: {
          'X-App-Version': '2.1.1',
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: json.encode({
          'meeting_id': widget.meetingId,
          // 'user_id': parsedUserId,
        }),
      );

      if (response.statusCode == 200) {
        final jsonResponse = json.decode(response.body);
        print("GET MEETING DATA RESPONSE $jsonResponse");

        if (jsonResponse['success'] == true) {
          if (jsonResponse['data'] != null && jsonResponse['data'] is Map) {
            setState(() {
              meetingData = jsonResponse['data'];

              if (meetingData.containsKey('user_id')) {
                _apiUserId = meetingData['user_id'] is int 
                    ? meetingData['user_id'] 
                    : int.tryParse(meetingData['user_id'].toString());
              }

              final isStartedValue = meetingData['is_started'];
              if (isStartedValue is int) {
                _meetingStarted = isStartedValue == 1;
              } else if (isStartedValue is String) {
                _meetingStarted = isStartedValue == '1';
              } else if (isStartedValue is bool) {
                _meetingStarted = isStartedValue;
              }

              if (meetingData.containsKey('join_status')) {
                final joinStatusValue = meetingData['join_status'];
                if (joinStatusValue is bool) {
                  _hasJoined = joinStatusValue;
                } else if (joinStatusValue is int) {
                  _hasJoined = joinStatusValue == 1;
                } else if (joinStatusValue is String) {
                  _hasJoined = joinStatusValue == '1' || joinStatusValue.toLowerCase() == 'true';
                }
              } else {
                final joinedUsers = meetingData['joined_users'];
                if (joinedUsers != null && joinedUsers is List) {
                  _hasJoined = joinedUsers.contains(_apiUserId);
                }
              }

              if (meetingData['meeting_attendies'] != null) {
                attendees = List<Map<String, dynamic>>.from(
                  meetingData['meeting_attendies'].map((attendee) {
                    final isPresentValue = attendee['is_present'];
                    bool isPresent = false;

                    if (isPresentValue is int) {
                      isPresent = isPresentValue == 1;
                    } else if (isPresentValue is String) {
                      isPresent = isPresentValue == '1';
                    } else if (isPresentValue is bool) {
                      isPresent = isPresentValue;
                    }

                    return {
                      'attendies_id': attendee['attendies_id'],
                      'att_user_id': attendee['att_user_id'],
                      'name': attendee['inf_name']?.toString() ?? 'Unknown',
                      'contact_number':
                          attendee['contact_number']?.toString() ?? '',
                      'inf_type':
                          attendee['inf_type']?.toString() ?? 'Attendee',
                      'is_present': isPresent,
                      'photo': null,
                      'attendance_submitted': isPresent,
                    };
                  }).toList(),
                );
              }
              isLoading = false;
            });
          } else {
            setState(() {
              errorMessage = jsonResponse['data']?.toString() ??
                  jsonResponse['message']?.toString() ??
                  'Invalid data format';
              isLoading = false;
            });
          }
        } else {
          setState(() {
            if (jsonResponse['data'] != null && jsonResponse['data'] is String) {
              errorMessage = jsonResponse['data'];
            } else {
              errorMessage = jsonResponse['message']?.toString() ??
                  'Failed to load meeting data';
            }
            isLoading = false;
          });
        }
      } else {
        setState(() {
          errorMessage = 'Server error: ${response.statusCode}';
          isLoading = false;
        });
      }
    } catch (e) {
      setState(() {
        errorMessage = 'Error: $e';
        isLoading = false;
      });
    }
  }

  String _formatDate(String dateString) {
    try {
      final date = DateTime.parse(dateString);
      return '${_getMonthName(date.month)} ${date.day}, ${date.year}';
    } catch (e) {
      return dateString;
    }
  }

  String _getMonthName(int month) {
    const months = [
      'January', 'February', 'March', 'April', 'May', 'June',
      'July', 'August', 'September', 'October', 'November', 'December'
    ];
    return months[month - 1];
  }

  String _formatTime(String timeString) {
    try {
      final timeParts = timeString.split(':');
      if (timeParts.length >= 2) {
        final hour = int.tryParse(timeParts[0]) ?? 0;
        final minute = timeParts[1];
        final period = hour >= 12 ? 'PM' : 'AM';
        final displayHour = hour > 12 ? hour - 12 : (hour == 0 ? 12 : hour);
        return '${displayHour.toString().padLeft(2, '0')}:$minute $period';
      }
      return timeString;
    } catch (e) {
      return timeString;
    }
  }

  Future<bool> _requestLocationPermissions() async {
    PermissionStatus status = await Permission.location.request();
    if (status.isGranted) {
      return true;
    } else if (status.isDenied) {
      _showAlertMessage(
            title: 'Warning',
            message: 'Location permission is required to start the meeting',
            icon: Icons.warning_amber_rounded,
            color: Colors.orange,
          );
      return false;
    } else if (status.isPermanentlyDenied) {
      _showAlertMessage(
            title: 'Error',
            message: 'Please enable location permission in app settings',
            icon: Icons.error_outline_rounded,
            color: Colors.red,
          );
      openAppSettings();
      return false;
    }
    return false;
  }

  Future<Position?> _getCurrentLocation() async {
    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        _showAlertMessage(
              title: 'Warning',
              message: 'Please enable location services',
              icon: Icons.warning_amber_rounded,
              color: Colors.orange,
            );
        return null;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          _showAlertMessage(
                title: 'Warning',
                message: 'Location permission denied',
                icon: Icons.warning_amber_rounded,
                color: Colors.orange,
              );
          return null;
        }
      }

      if (permission == LocationPermission.deniedForever) {
        _showAlertMessage(
              title: 'Error',
              message: 'Location permission permanently denied',
              icon: Icons.error_outline_rounded,
              color: Colors.red,
            );
        return null;
      }

      Position position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          distanceFilter: 0,
        ),
      );
      
      return position;
    } catch (e) {
      print('Error getting location: $e');
      return null;
    }
  }

  Future<void> _startMeeting(double latitude, double longitude) async {
    try {
      final token = await storage.read(key: 'token');

      print('🔍 DEBUG: Starting meeting - userId = $_apiUserId');
      print('🔍 DEBUG: Latitude = $latitude, Longitude = $longitude');

      if (_apiUserId == null) {
        throw Exception('User ID not available from meeting data');
      }

      final requestBody = {
        'user_id': _apiUserId,
        'meeting_id': widget.meetingId,
        'lati': latitude.toString(),
        'longi': longitude.toString(),
      };

      print('🔍 DEBUG: Request URL = $baseUrl/start-meeting');
      print('🔍 DEBUG: Request Body = ${json.encode(requestBody)}');

      final response = await http.post(
        Uri.parse('$baseUrl/start-meeting'),
        headers: {
          'X-App-Version': '2.1.1',
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: json.encode(requestBody),
      );

      print('🔍 DEBUG: Response Status Code = ${response.statusCode}');
      print('🔍 DEBUG: Response Body = ${response.body}');

      if (response.statusCode == 200) {
        final jsonResponse = json.decode(response.body);
        print("RESPONSE START MEETING $jsonResponse");

        if (jsonResponse['success'] == true ||
            jsonResponse['success'] == 1 ||
            jsonResponse['success'] == '1' ||
            jsonResponse['success'].toString().toLowerCase() == 'true') {
          setState(() {
            _meetingStarted = true;
            _hasJoined = true;
          });

          _showAlertMessage(
                title: 'Success',
                message: jsonResponse['message']?.toString() ??
                                    'Meeting started successfully',
                icon: Icons.check_circle_rounded,
                color: Colors.green,
              );
        } else {
          String errorMsg = 'Failed to start meeting';
          if (jsonResponse['message'] != null && jsonResponse['message'].toString() != 'false' && jsonResponse['message'].toString() != '') {
            errorMsg = jsonResponse['message'].toString();
          } else if (jsonResponse['data'] != null && jsonResponse['data'].toString() != 'false' && jsonResponse['data'].toString() != '') {
            errorMsg = jsonResponse['data'].toString();
          }
          throw Exception(errorMsg);
        }
      } else {
        throw Exception('Server error: ${response.statusCode} - ${response.body}');
      }
    } catch (e, stackTrace) {
      print('❌ DEBUG: Exception caught: $e');
      print('❌ DEBUG: Stack trace: $stackTrace');

      _showAlertMessage(
            title: 'Error',
            message: 'Error: ${e.toString().replaceAll("Exception: ", "")}',
            icon: Icons.error_outline_rounded,
            color: Colors.red,
          );
    }
  }

  void _showLocationLoadingDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return Dialog(
          backgroundColor: Colors.transparent,
          elevation: 0,
          insetPadding: const EdgeInsets.all(24),
          child: Container(
            padding: const EdgeInsets.all(20),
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
                const CircularProgressIndicator(
                  color: Color(0xFFDD2026),
                ),
                const SizedBox(height: 16),
                Text(
                  'Getting your location...',
                  style: TextStyle(
                    fontSize: 14,
                    color: Colors.grey.shade700,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _startMeetingWithLocation() async {
    bool hasPermission = await _requestLocationPermissions();
    if (!hasPermission) return;

    _showLocationLoadingDialog();

    try {
      Position? position = await _getCurrentLocation();
      
      Navigator.of(context).pop();

      if (position != null) {
        print('📍 Got location: Lat=${position.latitude}, Lng=${position.longitude}');
        await _startMeeting(position.latitude, position.longitude);
      } else {
        _showAlertMessage(
              title: 'Warning',
              message: 'Unable to get your location. Please try again.',
              icon: Icons.warning_amber_rounded,
              color: Colors.orange,
            );
      }
    } catch (e) {
      if (Navigator.canPop(context)) {
        Navigator.of(context).pop();
      }
      print('Error in location flow: $e');
      _showAlertMessage(
            title: 'Error',
            message: 'Error getting location: $e',
            icon: Icons.error_outline_rounded,
            color: Colors.red,
          );
    }
  }

  Future<void> _leaveMeeting(Position position) async {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return Dialog(
          backgroundColor: Colors.transparent,
          elevation: 0,
          insetPadding: const EdgeInsets.all(24),
          child: Container(
            padding: const EdgeInsets.all(20),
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
                const CircularProgressIndicator(
                  color: Color(0xFFDD2026),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Leaving meeting...',
                  style: TextStyle(
                    fontSize: 14,
                    color: Colors.black87,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );

    try {
      final token = await storage.read(key: 'token');

      print('🔍 DEBUG: Leaving meeting - userId = $_apiUserId');

      if (_apiUserId == null) {
        throw Exception('User ID not available from meeting data');
      }

      final requestBody = {
        'user_id': _apiUserId,
        'meeting_id': widget.meetingId,
        'lati': position.latitude,
        'longi': position.longitude,
      };

      print('🔍 DEBUG: Request URL = $baseUrl/leave-meeting');
      print('🔍 DEBUG: Request Body = ${json.encode(requestBody)}');

      final response = await http.post(
        Uri.parse('$baseUrl/leave-meeting'),
        headers: {
          'X-App-Version': '2.1.1',
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: json.encode(requestBody),
      );

      print('🔍 DEBUG: Response Status Code = ${response.statusCode}');
      print('🔍 DEBUG: Response Body = ${response.body}');

      Navigator.of(context).pop();

      if (response.statusCode == 200) {
        final jsonResponse = json.decode(response.body);
        print("RESPONSE LEAVE MEETING $jsonResponse");

        if (jsonResponse['success'] == true ||
            jsonResponse['success'] == 1 ||
            jsonResponse['success'] == '1' ||
            jsonResponse['success'].toString().toLowerCase() == 'true') {
          setState(() {
            _hasJoined = false;
          });

          _showAlertMessage(
                title: 'Success',
                message: jsonResponse['message']?.toString() ??
                                    'Left meeting successfully',
                icon: Icons.check_circle_rounded,
                color: Colors.green,
              );
        } else {
          String errorMsg = jsonResponse['message']?.toString() ??
                           jsonResponse['data']?.toString() ??
                           'Failed to leave meeting';
          throw Exception(errorMsg);
        }
      } else {
        throw Exception('Server error: ${response.statusCode} - ${response.body}');
      }
    } catch (e, stackTrace) {
      if (Navigator.canPop(context)) {
        Navigator.of(context).pop();
      }
      
      print('❌ DEBUG: Exception caught: $e');
      print('❌ DEBUG: Stack trace: $stackTrace');

      _showAlertMessage(
            title: 'Error',
            message: 'Error leaving meeting: ${e.toString().replaceAll("Exception: ", "")}',
            icon: Icons.error_outline_rounded,
            color: Colors.red,
          );
    }
  }

  void _showLeaveConfirmation() {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return Dialog(
          backgroundColor: Colors.transparent,
          elevation: 0,
          insetPadding: const EdgeInsets.all(24),
          child: Container(
            padding: const EdgeInsets.all(20),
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
                Row(
                  children: [
                    Container(
                      width: 3,
                      height: 16,
                      decoration: BoxDecoration(
                        color: Colors.red,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Icon(
                      Icons.exit_to_app,
                      color: Colors.red,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    const Text(
                      'Leave Meeting',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: Colors.black87,
                        letterSpacing: 0.3,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: Text(
                    'Are you sure you want to leave this meeting?',
                    style: TextStyle(
                      fontSize: 13,
                      color: Colors.grey.shade700,
                      fontWeight: FontWeight.w400,
                      height: 1.5,
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.of(context).pop(),
                        style: OutlinedButton.styleFrom(
                          side: BorderSide(color: Colors.grey.shade300),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                        child: Text(
                          'Cancel',
                          style: TextStyle(
                            color: Colors.grey.shade700,
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () async {
                          Navigator.of(context).pop();
                          final position = await getLocation();
                          await _leaveMeeting(position);
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.red,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                          elevation: 0,
                        ),
                        child: const Text(
                          'Leave Meeting',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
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
    );
  }

  void _showImageCaptureModal(int index) async {
    final hasPhoto = attendees[index]['photo'] != null;
    final attendanceSubmitted = attendees[index]['attendance_submitted'] == true;
    final isPresentFromAPI = attendees[index]['is_present'] == true;

    if (isPresentFromAPI || attendanceSubmitted) {
      if (hasPhoto) {
        _showImageZoom(attendees[index]['photo']);
      } else {
        _showAttendanceAlreadyMarkedDialog(index);
      }
    } else {
      if (!_meetingStarted || !_hasJoined) {
        _showMeetingNotStartedDialog();
        return;
      }

      if (hasPhoto) {
        _showRetakeOrSubmitModal(index);
      } else {
        _showCaptureModal(index);
      }
    }
  }

  void _showMeetingNotStartedDialog() {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return Dialog(
          backgroundColor: Colors.transparent,
          elevation: 0,
          insetPadding: const EdgeInsets.all(24),
          child: Container(
            padding: const EdgeInsets.all(20),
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
                Row(
                  children: [
                    Container(
                      width: 3,
                      height: 16,
                      decoration: BoxDecoration(
                        color: Colors.red,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Icon(
                      Icons.warning_amber_rounded,
                      color: Colors.red,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    const Text(
                      'Cannot Take Attendance',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: Colors.black87,
                        letterSpacing: 0.3,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: Text(
                    'Please start and join the meeting before taking attendance pictures.',
                    style: TextStyle(
                      fontSize: 13,
                      color: Colors.grey.shade700,
                      fontWeight: FontWeight.w400,
                      height: 1.5,
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () => Navigator.pop(context),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFDD2026),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      elevation: 0,
                    ),
                    child: const Text(
                      'OK',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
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
  }

  void _showMustJoinMeetingDialog() {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return Dialog(
          backgroundColor: Colors.transparent,
          elevation: 0,
          insetPadding: const EdgeInsets.all(24),
          child: Container(
            padding: const EdgeInsets.all(20),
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
                Row(
                  children: [
                    Container(
                      width: 3,
                      height: 16,
                      decoration: BoxDecoration(
                        color: Colors.orange,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Icon(
                      Icons.info_outline,
                      color: Colors.orange,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    const Text(
                      'Cannot Take Attendance',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: Colors.black87,
                        letterSpacing: 0.3,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: Text(
                    'Please join the meeting first before proceeding.',
                    style: TextStyle(
                      fontSize: 13,
                      color: Colors.grey.shade700,
                      fontWeight: FontWeight.w400,
                      height: 1.5,
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () => Navigator.pop(context),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFDD2026),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      elevation: 0,
                    ),
                    child: const Text(
                      'OK',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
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
  }

  void _showAttendanceAlreadyMarkedDialog(int index) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return Dialog(
          backgroundColor: Colors.transparent,
          elevation: 0,
          insetPadding: const EdgeInsets.all(24),
          child: Container(
            padding: const EdgeInsets.all(20),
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
                Row(
                  children: [
                    Container(
                      width: 3,
                      height: 16,
                      decoration: BoxDecoration(
                        color: Colors.green,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Icon(
                      Icons.check_circle,
                      color: Colors.green,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    const Text(
                      'Attendance Already Marked',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: Colors.black87,
                        letterSpacing: 0.3,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: Text(
                    'Attendance for ${attendees[index]['name']} has already been marked as present.',
                    style: TextStyle(
                      fontSize: 13,
                      color: Colors.grey.shade700,
                      fontWeight: FontWeight.w400,
                      height: 1.5,
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () => Navigator.pop(context),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFDD2026),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      elevation: 0,
                    ),
                    child: const Text(
                      'OK',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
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
  }

  void _showCaptureModal(int index) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (BuildContext context) {
        return Container(
          margin: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.2),
                blurRadius: 20,
                spreadRadius: 2,
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.camera_alt_rounded,
                      color: Color(0xFFDD2026),
                      size: 28,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Capture Photo for ${attendees[index]['name']}',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF1A1A1A),
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(
                        Icons.close_rounded,
                        color: Colors.grey,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                const Divider(height: 1),
                const SizedBox(height: 24),

                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8F9FA),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.grey.shade200),
                  ),
                  child: const Row(
                    children: [
                      Icon(
                        Icons.info_outline_rounded,
                        color: Color(0xFFDD2026),
                        size: 20,
                      ),
                      SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Please capture a clear photo of the attendee for attendance verification.',
                          style: TextStyle(
                            fontSize: 14,
                            color: Color(0xFF666666),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 32),

                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          Navigator.pop(context);
                          await _capturePhoto(index, ImageSource.camera);
                        },
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          side: const BorderSide(color: Color(0xFFDD2026)),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        icon: const Icon(
                          Icons.camera_alt_rounded,
                          color: Color(0xFFDD2026),
                        ),
                        label: const Text(
                          'Take Photo',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                            color: Color(0xFFDD2026),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () async {
                          Navigator.pop(context);
                          await _submitAttendance(index, submitWithoutImage: true);
                        },
                        style: ElevatedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          backgroundColor: const Color(0xFFDD2026),
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        icon: const Icon(
                          Icons.check_circle_outline,
                          color: Colors.white,
                        ),
                        label: const Text(
                          'Submit without Image',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 16),

                TextButton(
                  onPressed: () => Navigator.pop(context),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    minimumSize: const Size(double.infinity, 0),
                  ),
                  child: const Text(
                    'Cancel',
                    style: TextStyle(
                      fontSize: 16,
                      color: Color(0xFF666666),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showRetakeOrSubmitModal(int index) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (BuildContext context) {
        return Container(
          margin: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.2),
                blurRadius: 20,
                spreadRadius: 2,
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.photo_camera_rounded,
                      color: Color(0xFFDD2026),
                      size: 28,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Captured Photo',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF1A1A1A),
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(
                        Icons.close_rounded,
                        color: Colors.grey,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                const Divider(height: 1),
                const SizedBox(height: 24),

                Container(
                  height: 240,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    image: DecorationImage(
                      image: FileImage(File(attendees[index]['photo'])),
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
                const SizedBox(height: 20),

                Column(
                  children: [
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: () async {
                          Navigator.pop(context);
                          await _submitAttendance(index);
                        },
                        icon: const Icon(Icons.check_circle_rounded, size: 20),
                        label: const Text(
                          'Final',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF22C55E),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          elevation: 0,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),

                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          Navigator.pop(context);
                          await _capturePhoto(index, ImageSource.camera);
                        },
                        icon: const Icon(
                          Icons.camera_alt_rounded,
                          size: 20,
                          color: Colors.red,
                        ),
                        label: const Text(
                          'Retake Photo',
                          style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w500,
                              color: Colors.red),
                        ),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          side: const BorderSide(color: Color(0xFFDD2026)),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),

                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        minimumSize: const Size(double.infinity, 0),
                      ),
                      child: const Text(
                        'Cancel',
                        style: TextStyle(
                          fontSize: 16,
                          color: Color(0xFF666666),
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
    );
  }

  Future<void> _capturePhoto(int index, ImageSource source) async {
    final XFile? photo = await _picker.pickImage(
      source: source,
      imageQuality: 85,
      maxWidth: 1080,
    );

    if (photo != null) {
      setState(() {
        attendees[index]['photo'] = photo.path;
      });
      // Immediately submit — no intermediate READY/Finalize step
      await _submitAttendance(index);
    }
  }

  Future<void> _submitAttendance(int index, {bool submitWithoutImage = false}) async {
    try {
      _showLoadingAlert('Submitting attendance for ${attendees[index]['name']}...');

      final token = await storage.read(key: 'token');

      if (_apiUserId == null) {
        throw Exception('User ID not available from meeting data');
      }

      String imageData = '';
      if (!submitWithoutImage && attendees[index]['photo'] != null) {
        final imageFile = File(attendees[index]['photo']);
        final bytes = await imageFile.readAsBytes();
        final base64Image = base64Encode(bytes);
        imageData = 'data:image/png;base64,$base64Image';
      }

      final requestBody = {
        'att_id': attendees[index]['attendies_id'],
        'user_id': _apiUserId,
        'att_image': imageData,
        'meeting_id': meetingData['meeting_id'],
        'att_user_id': attendees[index]['att_user_id'],
      };

      print('Submitting attendance for: ${attendees[index]['name']}');
      print('Attendee ID: ${attendees[index]['attendies_id']}');
      print('att_user_id: ${attendees[index]['att_user_id']}');
      print('meeting_id: ${meetingData['meeting_id']}');
      print('User ID: $_apiUserId');

      final response = await http.post(
        Uri.parse('$baseUrl/attendance-data'),
        headers: {
          'X-App-Version': '2.1.1',
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: json.encode(requestBody),
      );

      Navigator.of(context, rootNavigator: true).pop();

      if (response.statusCode == 200) {
        final jsonResponse = json.decode(response.body);
        print('API Response: $jsonResponse');

        if (jsonResponse['success'] == true) {
          final data = jsonResponse['data'];
          final message = jsonResponse['message']?.toString() ?? '';

          // data: false means already marked present
          if (data == false || data == 'false') {
            setState(() {
              attendees[index]['attendance_submitted'] = true;
            });
            _showAlertMessage(
              title: 'Already Marked',
              message: message.isNotEmpty
                  ? message
                  : 'This user has already been marked present.',
              icon: Icons.info_outline_rounded,
              color: Colors.orange,
            );
          } else {
            setState(() {
              attendees[index]['attendance_submitted'] = true;
            });
            _showAlertMessage(
              title: 'Success',
              message: message.isNotEmpty
                  ? message
                  : 'Attendance submitted for ${attendees[index]['name']}',
              icon: Icons.check_circle_rounded,
              color: Colors.green,
            );
          }
        } else {
          throw Exception(jsonResponse['message'] ?? 'Failed to submit attendance');
        }
      } else {
        throw Exception('Server error: ${response.statusCode}');
      }
    } catch (e) {
      Navigator.of(context, rootNavigator: true).pop();

      _showAlertMessage(
            title: 'Error',
            message: 'Error: $e',
            icon: Icons.error_outline_rounded,
            color: Colors.red,
          );
      print('Error submitting attendance: $e');
    }
  }

  void _showImageZoom(String imagePath) {
    showDialog(
      context: context,
      barrierColor: Colors.black87,
      builder: (BuildContext context) {
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.all(20),
          child: GestureDetector(
            onTap: () {
              Navigator.of(context).pop();
            },
            child: Stack(
              alignment: Alignment.topRight,
              children: [
                Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.5),
                        blurRadius: 30,
                        spreadRadius: 5,
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: InteractiveViewer(
                      panEnabled: true,
                      minScale: 0.5,
                      maxScale: 5,
                      child: Image.file(
                        File(imagePath),
                        fit: BoxFit.contain,
                        errorBuilder: (context, error, stackTrace) {
                          return Container(
                            color: Colors.grey.shade200,
                            child: const Center(
                              child: Icon(
                                Icons.broken_image_rounded,
                                color: Colors.grey,
                                size: 50,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ),
                Positioned(
                  top: 16,
                  right: 16,
                  child: GestureDetector(
                    onTap: () {
                      Navigator.of(context).pop();
                    },
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.black.withOpacity(0.6),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.close_rounded,
                        color: Colors.white,
                        size: 28,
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
  }

  Future<void> _joinMeeting() async {
    try {
      final token = await storage.read(key: 'token');

      print('🔍 DEBUG: Joining meeting - userId = $_apiUserId');

      if (_apiUserId == null) {
        throw Exception('User ID not available from meeting data');
      }

      final requestBody = {
        'user_id': _apiUserId,
        'meeting_id': widget.meetingId,
      };

      print('🔍 DEBUG: Request URL = $baseUrl/join-meeting');
      print('🔍 DEBUG: Request Body = ${json.encode(requestBody)}');

      final response = await http.post(
        Uri.parse('$baseUrl/join-meeting'),
        headers: {
          'X-App-Version': '2.1.1',
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: json.encode(requestBody),
      );

      print('🔍 DEBUG: Response Status Code = ${response.statusCode}');
      print('🔍 DEBUG: Response Body = ${response.body}');

      if (response.statusCode == 200) {
        final jsonResponse = json.decode(response.body);
        print("RESPONSE JOIN MEETING $jsonResponse");

        if (jsonResponse['success'] == true ||
            jsonResponse['success'] == 1 ||
            jsonResponse['success'] == '1' ||
            jsonResponse['success'].toString().toLowerCase() == 'true') {
          setState(() {
            _hasJoined = true;
          });
          
          _showAlertMessage(
                title: 'Success',
                message: jsonResponse['message']?.toString() ??
                                    'Joined meeting successfully',
                icon: Icons.check_circle_rounded,
                color: Colors.green,
              );
        } else {
          String errorMsg = 'Failed to join meeting';
          if (jsonResponse['message'] != null && jsonResponse['message'].toString() != 'false' && jsonResponse['message'].toString() != '') {
            errorMsg = jsonResponse['message'].toString();
          } else if (jsonResponse['data'] != null && jsonResponse['data'].toString() != 'false' && jsonResponse['data'].toString() != '') {
            errorMsg = jsonResponse['data'].toString();
          }
          throw Exception(errorMsg);
        }
      } else {
        throw Exception('Server error: ${response.statusCode} - ${response.body}');
      }
    } catch (e, stackTrace) {
      print('❌ DEBUG: Exception caught: $e');
      print('❌ DEBUG: Stack trace: $stackTrace');

      _showAlertMessage(
            title: 'Error',
            message: 'Error joining meeting: ${e.toString().replaceAll("Exception: ", "")}',
            icon: Icons.error_outline_rounded,
            color: Colors.red,
          );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return Scaffold(
        backgroundColor: Colors.grey.shade50,
        appBar: _buildAppBar(),
        body: const Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircularProgressIndicator(
                color: Color(0xFFDD2026),
              ),
              SizedBox(height: 20),
              Text(
                'Loading meeting details...',
                style: TextStyle(
                  fontSize: 16,
                  color: Colors.grey,
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (errorMessage.isNotEmpty) {
      return Scaffold(
        backgroundColor: Colors.grey.shade50,
        appBar: _buildAppBar(),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 80,
                  height: 80,
                  decoration: BoxDecoration(
                    color: const Color(0xFFDD2026).withOpacity(0.1),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.error_outline_rounded,
                    color: Color(0xFFDD2026),
                    size: 40,
                  ),
                ),
                const SizedBox(height: 20),
                const Text(
                  'Meeting Not Available',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF1A1A1A),
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Text(
                    errorMessage,
                    style: TextStyle(
                      fontSize: 15,
                      color: Colors.grey.shade600,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
                const SizedBox(height: 28),
                ElevatedButton(
                  onPressed: _fetchMeetingData,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFDD2026),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 32,
                      vertical: 14,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    elevation: 0,
                  ),
                  child: const Text(
                    'Try Again',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: Colors.grey.shade50,
      appBar: _buildAppBar(),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Column(
                children: [
                  // Meeting Info Card
                  _buildMeetingInfoCard(),
                  
                  const SizedBox(height: 16),
                  
                  // Attendees Header
                  _buildAttendeesHeader(),
                  
                  const SizedBox(height: 12),
                  
                  // Attendees List
                  _buildAttendeesList(),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      leading: IconButton(
        icon: const Icon(CupertinoIcons.back, color: Colors.white),
        onPressed: () => Navigator.of(context).pop(),
      ),
      title: const Text(
        'Meeting Details',
        style: TextStyle(
          color: Colors.white,
          fontSize: 16,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.3,
        ),
      ),
      backgroundColor: const Color(0xFFDD2026),
      foregroundColor: Colors.white,
      centerTitle: true,
      elevation: 0,
      iconTheme: const IconThemeData(color: Colors.white),
    );
  }

  Widget _buildMeetingInfoCard() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.08),
            blurRadius: 20,
            spreadRadius: 2,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Meeting Title and Status
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        (meetingData['meeting_type']?.toString() ?? 'Meeting')
                            .split('\n')[0],
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF1A1A1A),
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Icon(
                            Icons.location_on_outlined,
                            size: 16,
                            color: Colors.grey.shade600,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              (meetingData['meeting_place']?.toString() ??
                                      'No location specified')
                                  .replaceAll('\n', ', ')
                                  .replaceAll(RegExp(r'ID:\s*\d+,?\s*'), ''),
                              style: TextStyle(
                                fontSize: 13,
                                color: Colors.grey.shade600,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                if (_meetingStarted)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          Colors.green.shade500,
                          Colors.green.shade600,
                        ],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.green.withOpacity(0.3),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.circle,
                          size: 6,
                          color: Colors.white,
                        ),
                        const SizedBox(width: 4),
                        const Text(
                          'Live',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                            fontSize: 12,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
            
            const SizedBox(height: 16),
            
            // Meeting Details Grid
            _buildMeetingDetailsGrid(),
            
            const SizedBox(height: 16),
            
            // Action Buttons
            _buildActionButtons(),
          ],
        ),
      ),
    );
  }

  Widget _buildMeetingDetailsGrid() {
    return GridView.count(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisCount: 2,
      childAspectRatio: 3.8,
      mainAxisSpacing: 10,
      crossAxisSpacing: 12,
      children: [
        _buildDetailItem(
          Icons.calendar_month_rounded,
          'Date',
          _formatDate(meetingData['meeting_date']?.toString() ?? 'N/A'),
        ),
        _buildDetailItem(
          Icons.person_rounded,
          'Created By',
          meetingData['created_by']?.toString() ?? 'Unknown',
        ),
        _buildDetailItem(
          Icons.access_time_rounded,
          'Time',
          meetingData['start_time'] != null
              ? _formatTime(meetingData['start_time'].toString())
              : 'Not set',
        ),
        _buildDetailItem(
          Icons.people_rounded,
          'Attendees',
          attendees.length.toString(),
        ),
      ],
    );
  }

  Widget _buildActionButtons() {
    if (_hasJoined) {
      return SizedBox(
        width: double.infinity,
        child: ElevatedButton.icon(
          onPressed: _showLeaveConfirmation,
          icon: const Icon(Icons.exit_to_app, size: 20),
          label: const Text(
            'Leave Meeting',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
          ),
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.red,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
            elevation: 0,
          ),
        ),
      );
    } else if (_meetingStarted) {
      return SizedBox(
        width: double.infinity,
        child: ElevatedButton.icon(
          onPressed: _joinMeeting,
          icon: const Icon(Icons.group_add_rounded, size: 20),
          label: const Text(
            'Join Meeting',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
          ),
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.green,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
            elevation: 0,
          ),
        ),
      );
    } else {
      return SizedBox(
        width: double.infinity,
        child: ElevatedButton.icon(
          onPressed: _startMeetingWithLocation,
          icon: const Icon(Icons.play_arrow_rounded, size: 20),
          label: const Text(
            'Start Meeting',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
          ),
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFFDD2026),
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
            elevation: 0,
          ),
        ),
      );
    }
  }

  Widget _buildDetailItem(IconData icon, String label, String value) {
    return Row(
      children: [
        Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            color: const Color(0xFFDD2026).withOpacity(0.08),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Icon(
            icon,
            size: 16,
            color: const Color(0xFFDD2026),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 11,
                  color: Colors.grey.shade500,
                  fontWeight: FontWeight.w500,
                  letterSpacing: 0.3,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF1A1A1A),
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildAttendeesHeader() {
    return Row(
      children: [
        const Icon(
          Icons.people_alt_rounded,
          color: Color(0xFFDD2026),
          size: 20,
        ),
        const SizedBox(width: 8),
        const Text(
          'Attendees',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: Color(0xFF1A1A1A),
          ),
        ),
        const Spacer(),
        Container(
          padding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 4,
          ),
          decoration: BoxDecoration(
            color: const Color(0xFFF0F1F3),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            '${attendees.where((a) => a['is_present'] == true || a['attendance_submitted'] == true).length}/${attendees.length}',
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: Color(0xFF1A1A1A),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildAttendeesList() {
    if (attendees.isEmpty) {
      return Container(
        padding: const EdgeInsets.symmetric(vertical: 40),
        alignment: Alignment.center,
        child: Column(
          children: [
            Icon(
              Icons.people_outline_rounded,
              color: Colors.grey.shade400,
              size: 56,
            ),
            const SizedBox(height: 12),
            Text(
              'No attendees found',
              style: TextStyle(
                fontSize: 15,
                color: Colors.grey.shade500,
              ),
            ),
          ],
        ),
      );
    }

    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: attendees.length,
      separatorBuilder: (context, index) => const SizedBox(height: 10),
      itemBuilder: (context, index) => _buildAttendeeItem(index),
    );
  }

  Widget _buildAttendeeItem(int index) {
    final attendee = attendees[index];
    final hasPhoto = attendee['photo'] != null;
    final attendanceSubmitted = attendee['attendance_submitted'] == true;
    final isPresentFromAPI = attendee['is_present'] == true;

    return GestureDetector(
      onTap: () => _showImageCaptureModal(index),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
              color: Colors.grey.withOpacity(0.06),
              blurRadius: 10,
              offset: const Offset(0, 2),
            ),
          ],
          border: Border.all(
            color: (attendanceSubmitted || isPresentFromAPI)
                ? Colors.green.withOpacity(0.3)
                : hasPhoto
                    ? Colors.orange.withOpacity(0.3)
                    : Colors.grey.shade200,
            width: 1.5,
          ),
        ),
        child: Row(
          children: [
            // Avatar
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: (attendanceSubmitted || isPresentFromAPI)
                    ? const Color(0xFF22C55E).withOpacity(0.1)
                    : hasPhoto
                        ? const Color(0xFFDD2026).withOpacity(0.1)
                        : Colors.grey.shade100,
                borderRadius: BorderRadius.circular(12),
              ),
              child: hasPhoto
                  ? ClipRRect(
                      borderRadius: BorderRadius.circular(11),
                      child: Image.file(
                        File(attendee['photo']),
                        fit: BoxFit.cover,
                        width: 48,
                        height: 48,
                        errorBuilder: (context, error, stackTrace) {
                          return _buildAvatarText(attendee['name']);
                        },
                      ),
                    )
                  : _buildAvatarText(attendee['name']),
            ),
            
            const SizedBox(width: 14),
            
            // Name and Contact
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    attendee['name']?.toString() ?? 'Unknown',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF1A1A1A),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (attendee['contact_number'] != null &&
                      attendee['contact_number'].toString().isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        attendee['contact_number'].toString(),
                        style: TextStyle(
                          fontSize: 13,
                          color: Colors.grey.shade500,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
              ),
            ),
            
            // Status Badge
            _buildStatusBadge(attendanceSubmitted, isPresentFromAPI, hasPhoto),
            if (attendanceSubmitted || isPresentFromAPI) ...[
              const SizedBox(width: 8),
              IconButton(
                icon: const Icon(Icons.more_vert, color: Colors.grey),
                onPressed: () {
                  if (!_hasJoined) {
                    _showMustJoinMeetingDialog();
                    return;
                  }
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => MoreActivity(
                        meetingId: widget.meetingId,
                        attendiesId: attendee['attendies_id'],
                        attUserId: attendee['att_user_id'],
                      ),
                    ),
                  );
                },
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildAvatarText(String name) {
    return Center(
      child: Text(
        name.toString().substring(0, 1).toUpperCase(),
        style: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w600,
          color: const Color(0xFFDD2026).withOpacity(0.7),
        ),
      ),
    );
  }

  Widget _buildStatusBadge(bool attendanceSubmitted, bool isPresentFromAPI, bool hasPhoto) {
    if (attendanceSubmitted || isPresentFromAPI) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: const Color(0xFF22C55E).withOpacity(0.1),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: const Color(0xFF22C55E).withOpacity(0.2),
            width: 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.check_circle_rounded,
              size: 14,
              color: Color(0xFF22C55E),
            ),
            const SizedBox(width: 4),
            const Text(
              'Present',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Color(0xFF22C55E),
              ),
            ),
          ],
        ),
      );
    } else if (hasPhoto) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: const Color(0xFFFFA500).withOpacity(0.1),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: const Color(0xFFFFA500).withOpacity(0.2),
            width: 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.camera_alt_rounded,
              size: 14,
              color: Color(0xFFFFA500),
            ),
            const SizedBox(width: 4),
            const Text(
              'Ready',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Color(0xFFFFA500),
              ),
            ),
          ],
        ),
      );
    } else {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: Colors.grey.shade100,
          borderRadius: BorderRadius.circular(6),
        ),
        child: const Icon(
          Icons.camera_alt_outlined,
          size: 16,
          color: Colors.grey,
        ),
      );
    }
  }

  void _showAlertMessage({
    required String title,
    required String message,
    required IconData icon,
    required Color color,
  }) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return Dialog(
          backgroundColor: Colors.transparent,
          elevation: 0,
          insetPadding: const EdgeInsets.all(24),
          child: Container(
            padding: const EdgeInsets.all(20),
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
                Row(
                  children: [
                    Container(
                      width: 3,
                      height: 16,
                      decoration: BoxDecoration(
                        color: color,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Icon(
                      icon,
                      color: color,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        title,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: Colors.black87,
                          letterSpacing: 0.3,
                        ),
                      ),
                    ),
                  ],
                ),
                if (message.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: Text(
                      message,
                      style: TextStyle(
                        fontSize: 13,
                        color: Colors.grey.shade700,
                        fontWeight: FontWeight.w400,
                        height: 1.5,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () => Navigator.of(context).pop(),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: color,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                          elevation: 0,
                        ),
                        child: const Text(
                          'OK',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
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
    );
  }

  void _showLoadingAlert(String message) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return Dialog(
          backgroundColor: Colors.transparent,
          elevation: 0,
          insetPadding: const EdgeInsets.all(24),
          child: Container(
            padding: const EdgeInsets.all(20),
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
                const CircularProgressIndicator(
                  color: Color(0xFFDD2026),
                ),
                const SizedBox(height: 16),
                Text(
                  message,
                  style: const TextStyle(
                    fontSize: 14,
                    color: Colors.black87,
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



