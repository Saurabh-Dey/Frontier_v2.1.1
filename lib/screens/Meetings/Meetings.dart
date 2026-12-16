// import 'package:flutter/material.dart';
// import 'package:flutter/services.dart';
// import 'package:flutter_secure_storage/flutter_secure_storage.dart';
// import 'package:http/http.dart' as http;
// import 'dart:convert';
// import 'package:test/screens/Meetings/AddMeeting.dart';
// import 'package:intl/intl.dart';
// import 'package:test/screens/Meetings/SpecificMeeting.dart';
// import 'package:test/screens/Meetings/SpecificEvents.dart';

// class Meeting {
//   final int meetingId;
//   final String meName;
//   final String meetingDate;
//   final String startTime;
//   final String meetingStatus;
//   final String meetingPlace;
//   final int isStarted;
//   final int meetingType;

//   Meeting({
//     required this.meetingId,
//     required this.meName,
//     required this.meetingDate,
//     required this.startTime,
//     required this.meetingStatus,
//     required this.meetingPlace,
//     this.isStarted = 0,
//     required this.meetingType,
//   });

//   factory Meeting.fromJson(Map<String, dynamic> json) {
//     int parsedIsStarted = 0;
//     if (json['is_started'] != null) {
//       if (json['is_started'] is int) {
//         parsedIsStarted = json['is_started'];
//       } else if (json['is_started'] is String) {
//         parsedIsStarted = int.tryParse(json['is_started']) ?? 0;
//       }
//     }

//     return Meeting(
//       meetingId: json['meeting_id'],
//       meName: json['me_name'] ?? json['meeting_name'] ?? 'Unknown',
//       meetingDate: json['meeting_date'],
//       startTime: json['start_time'],
//       meetingStatus: json['meeting_status'],
//       meetingPlace: json['meeting_place'] ?? '',
//       isStarted: parsedIsStarted,
//       meetingType: json['meeting_type'] ?? 1,
//     );
//   }

//   String get formattedDateTime {
//     try {
//       final date = DateTime.parse(meetingDate);
//       final time = TimeOfDay(
//         hour: int.parse(startTime.split(':')[0]),
//         minute: int.parse(startTime.split(':')[1]),
//       );
//       final dateFormat = DateFormat('dd MMM yyyy');
//       final hour = time.hourOfPeriod == 0 ? 12 : time.hourOfPeriod;
//       final period = time.period == DayPeriod.am ? 'AM' : 'PM';
//       final minute = time.minute.toString().padLeft(2, '0');
//       return '${dateFormat.format(date)}, $hour:$minute $period';
//     } catch (e) {
//       return '$meetingDate, $startTime';
//     }
//   }

//   String get location => meetingPlace.split('\n').first;

//   String get initials {
//     final parts = meName.trim().split(' ');
//     if (parts.length >= 2) {
//       return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
//     }
//     return meName.isNotEmpty ? meName[0].toUpperCase() : '?';
//   }

//   Color get statusColor {
//     switch (meetingStatus.toLowerCase()) {
//       case 'proposed':
//         return const Color(0xFF2979FF);
//       case 'rejected':
//         return const Color(0xFFE53935);
//       case 'approved':
//         return const Color(0xFF00C07F);
//       default:
//         return const Color(0xFF9E9E9E);
//     }
//   }

//   Color get statusBg {
//     switch (meetingStatus.toLowerCase()) {
//       case 'proposed':
//         return const Color(0xFFE8F0FF);
//       case 'rejected':
//         return const Color(0xFFFFEBEB);
//       case 'approved':
//         return const Color(0xFFE0F9F1);
//       default:
//         return const Color(0xFFF0F0F0);
//     }
//   }

//   Color get accentColor {
//     switch (meetingStatus.toLowerCase()) {
//       case 'proposed':
//         return const Color(0xFF2979FF);
//       case 'rejected':
//         return const Color(0xFFE53935);
//       case 'approved':
//         return const Color(0xFF00C07F);
//       default:
//         return const Color(0xFF9E9E9E);
//     }
//   }

//   Color get avatarBg {
//     final colors = [
//       const Color(0xFFFFEBEE),
//       const Color(0xFFFFF3E0),
//       const Color(0xFFE8F5E9),
//       const Color(0xFFE3F2FD),
//       const Color(0xFFF3E5F5),
//       const Color(0xFFE0F7FA),
//     ];
//     return colors[meetingId % colors.length];
//   }

//   Color get avatarFg {
//     final colors = [
//       const Color(0xFFE53935),
//       const Color(0xFFF57C00),
//       const Color(0xFF43A047),
//       const Color(0xFF1E88E5),
//       const Color(0xFF8E24AA),
//       const Color(0xFF00ACC1),
//     ];
//     return colors[meetingId % colors.length];
//   }
// }

// class Meetings extends StatefulWidget {
//   const Meetings({super.key});

//   @override
//   State<Meetings> createState() => _MeetingsState();
// }

// class _MeetingsState extends State<Meetings>
//     with SingleTickerProviderStateMixin {
//   final _storage = const FlutterSecureStorage();
//   List<Meeting> meetings = [];
//   List<Meeting> filteredMeetings = [];
//   bool isLoading = true;
//   String? errorMessage;
//   String _activeFilter = 'All';
//   late AnimationController _animController;

//   static const _accent = Color(0xFFDD2026);
//   static const _bg = Color(0xFFF7F8FC);
//   static const _surface = Colors.white;
//   static const _textPrimary = Color(0xFF0F1419);
//   static const _textMuted = Color(0xFF8492A6);

//   final _filters = ['All', 'Proposed', 'Approved', 'Rejected'];

//   @override
//   void initState() {
//     super.initState();
//     _animController = AnimationController(
//       vsync: this,
//       duration: const Duration(milliseconds: 600),
//     );
//     fetchMeetings();
//   }

//   @override
//   void dispose() {
//     _animController.dispose();
//     super.dispose();
//   }

//   void _applyFilter(String filter) {
//     setState(() {
//       _activeFilter = filter;
//       if (filter == 'All') {
//         filteredMeetings = List.from(meetings);
//       } else {
//         filteredMeetings = meetings
//             .where(
//               (m) => m.meetingStatus.toLowerCase() == filter.toLowerCase(),
//             )
//             .toList();
//       }
//     });
//   }

//   Future<void> fetchMeetings() async {
//     setState(() {
//       isLoading = true;
//       errorMessage = null;
//     });

//     try {
//       final userId = await _storage.read(key: 'user_id');
//       final token = await _storage.read(key: 'token');

//       if (userId == null || token == null) {
//         setState(() {
//           errorMessage = 'Authentication required';
//           isLoading = false;
//         });
//         return;
//       }

//       final response = await http.post(
//         Uri.parse('https://elegantsteels.in/api/fetch-customer-data'),
//         headers: {
//           'X-App-Version': '2.1.1',
//           'Content-Type': 'application/json',
//           'Authorization': 'Bearer $token',
//         },
//         body: jsonEncode({'user_id': userId}),
//       );

//       if (response.statusCode == 200) {
//         final data = jsonDecode(response.body);
//         print("MEETING DATA : $data");
//         if (data['success'] == true) {
//           final List<dynamic> meetingsJson = data['data'];
//           setState(() {
//             meetings =
//                 meetingsJson.map((json) => Meeting.fromJson(json)).toList();
//             filteredMeetings = List.from(meetings);
//             isLoading = false;
//           });
//           _animController.forward(from: 0);
//         } else {
//           setState(() {
//             errorMessage = data['message'] ?? 'Failed to fetch meetings';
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

//   int _countByStatus(String status) => meetings
//       .where((m) => m.meetingStatus.toLowerCase() == status.toLowerCase())
//       .length;

//   void _navigateToMeetingDetails(Meeting meeting) {
//     if (meeting.meetingType > 3) {
//       Navigator.push(
//         context,
//         MaterialPageRoute(
//           builder: (context) => SpecificEvents(meetingId: meeting.meetingId),
//         ),
//       );
//     } else {
//       Navigator.push(
//         context,
//         MaterialPageRoute(
//           builder: (context) => SpecificMeeting(meetingId: meeting.meetingId),
//         ),
//       );
//     }
//   }

//   @override
//   Widget build(BuildContext context) {
//     return Scaffold(
//       backgroundColor: _bg,
//       appBar: AppBar(
//         elevation: 0,
//         backgroundColor: _accent,
//         foregroundColor: Colors.white,
//         centerTitle: true,
//         leading: IconButton(
//           onPressed: () => Navigator.maybePop(context),
//           icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18),
//           splashRadius: 22,
//         ),
//         title: const Text(
//           'Meetings/Events',
//           style: TextStyle(
//             fontWeight: FontWeight.w600,
//             fontSize: 16,
//             letterSpacing: 0.3,
//           ),
//         ),
//         systemOverlayStyle: SystemUiOverlayStyle.light.copyWith(
//           statusBarColor: Colors.transparent,
//         ),
//       ),
//       body: Column(
//         children: [
//           _buildSubHeader(),
//           if (!isLoading && errorMessage == null) _buildFilterRow(),
//           Expanded(child: _buildBody()),
//         ],
//       ),
//       floatingActionButton: _buildFAB(),
//       floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
//     );
//   }

//   Widget _buildSubHeader() {
//     if (isLoading || errorMessage != null || meetings.isEmpty) {
//       return const SizedBox.shrink();
//     }
//     return Container(
//       color: _surface,
//       child: Column(
//         crossAxisAlignment: CrossAxisAlignment.start,
//         children: [
//           Padding(
//             padding: const EdgeInsets.fromLTRB(20, 16, 20, 14),
//             child: Row(
//               children: [
//                 Text(
//                   '${meetings.length} total scheduled',
//                   style: const TextStyle(
//                     fontSize: 13,
//                     color: _textMuted,
//                     fontWeight: FontWeight.w400,
//                   ),
//                 ),
//               ],
//             ),
//           ),
//           Padding(
//             padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
//             child: Row(
//               children: [
//                 _statChip(
//                   label: 'Proposed',
//                   count: _countByStatus('proposed'),
//                   color: const Color(0xFF2979FF),
//                   bg: const Color(0xFFE8F0FF),
//                 ),
//                 const SizedBox(width: 10),
//                 _statChip(
//                   label: 'Approved',
//                   count: _countByStatus('approved'),
//                   color: const Color(0xFF00C07F),
//                   bg: const Color(0xFFE0F9F1),
//                 ),
//                 const SizedBox(width: 10),
//                 _statChip(
//                   label: 'Rejected',
//                   count: _countByStatus('rejected'),
//                   color: const Color(0xFFE53935),
//                   bg: const Color(0xFFFFEBEB),
//                 ),
//               ],
//             ),
//           ),
//           Container(height: 1, color: const Color(0xFFF0F2F7)),
//         ],
//       ),
//     );
//   }

//   Widget _statChip({
//     required String label,
//     required int count,
//     required Color color,
//     required Color bg,
//   }) {
//     return Expanded(
//       child: Container(
//         padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
//         decoration: BoxDecoration(
//           color: bg,
//           borderRadius: BorderRadius.circular(12),
//         ),
//         child: Column(
//           crossAxisAlignment: CrossAxisAlignment.start,
//           children: [
//             Text(
//               '$count',
//               style: TextStyle(
//                 fontSize: 20,
//                 fontWeight: FontWeight.w800,
//                 color: color,
//                 letterSpacing: -0.5,
//                 height: 1.0,
//               ),
//             ),
//             const SizedBox(height: 3),
//             Text(
//               label,
//               style: TextStyle(
//                 fontSize: 11,
//                 fontWeight: FontWeight.w600,
//                 color: color.withOpacity(0.75),
//                 letterSpacing: 0.2,
//               ),
//             ),
//           ],
//         ),
//       ),
//     );
//   }

//   Widget _buildFilterRow() {
//     return Container(
//       color: _surface,
//       padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
//       child: SingleChildScrollView(
//         scrollDirection: Axis.horizontal,
//         physics: const BouncingScrollPhysics(),
//         child: Row(
//           children: _filters.map((f) {
//             final isActive = f == _activeFilter;
//             return GestureDetector(
//               onTap: () => _applyFilter(f),
//               child: AnimatedContainer(
//                 duration: const Duration(milliseconds: 200),
//                 margin: const EdgeInsets.only(right: 8),
//                 padding: const EdgeInsets.symmetric(
//                   horizontal: 16,
//                   vertical: 8,
//                 ),
//                 decoration: BoxDecoration(
//                   color: isActive ? _accent : Colors.transparent,
//                   borderRadius: BorderRadius.circular(30),
//                   border: Border.all(
//                     color: isActive ? _accent : const Color(0xFFDDE2EE),
//                     width: 1,
//                   ),
//                 ),
//                 child: Text(
//                   f,
//                   style: TextStyle(
//                     fontSize: 13,
//                     fontWeight: FontWeight.w600,
//                     color: isActive ? Colors.white : _textMuted,
//                     letterSpacing: 0.2,
//                   ),
//                 ),
//               ),
//             );
//           }).toList(),
//         ),
//       ),
//     );
//   }

//   Widget _buildBody() {
//     if (isLoading) {
//       return Center(
//         child: Column(
//           mainAxisAlignment: MainAxisAlignment.center,
//           children: [
//             SizedBox(
//               width: 36,
//               height: 36,
//               child: CircularProgressIndicator(
//                 color: _accent,
//                 strokeWidth: 2.5,
//               ),
//             ),
//             const SizedBox(height: 16),
//             const Text(
//               'Loading meetings...',
//               style: TextStyle(
//                 fontSize: 14,
//                 color: _textMuted,
//                 fontWeight: FontWeight.w500,
//               ),
//             ),
//           ],
//         ),
//       );
//     }

//     if (errorMessage != null) {
//       return Center(
//         child: Padding(
//           padding: const EdgeInsets.symmetric(horizontal: 32),
//           child: Column(
//             mainAxisAlignment: MainAxisAlignment.center,
//             children: [
//               Container(
//                 width: 72,
//                 height: 72,
//                 decoration: BoxDecoration(
//                   color: const Color(0xFFFFEBEB),
//                   borderRadius: BorderRadius.circular(20),
//                 ),
//                 child: const Icon(
//                   Icons.error_outline_rounded,
//                   size: 36,
//                   color: Color(0xFFE53935),
//                 ),
//               ),
//               const SizedBox(height: 20),
//               Text(
//                 errorMessage!,
//                 textAlign: TextAlign.center,
//                 style: const TextStyle(
//                   fontSize: 15,
//                   color: _textPrimary,
//                   fontWeight: FontWeight.w500,
//                   height: 1.5,
//                 ),
//               ),
//               const SizedBox(height: 24),
//               SizedBox(
//                 height: 46,
//                 child: ElevatedButton.icon(
//                   onPressed: fetchMeetings,
//                   icon: const Icon(Icons.refresh_rounded, size: 18),
//                   label: const Text('Try again'),
//                   style: ElevatedButton.styleFrom(
//                     backgroundColor: _accent,
//                     foregroundColor: Colors.white,
//                     elevation: 0,
//                     padding: const EdgeInsets.symmetric(horizontal: 24),
//                     shape: RoundedRectangleBorder(
//                       borderRadius: BorderRadius.circular(14),
//                     ),
//                     textStyle: const TextStyle(
//                       fontSize: 14,
//                       fontWeight: FontWeight.w600,
//                     ),
//                   ),
//                 ),
//               ),
//             ],
//           ),
//         ),
//       );
//     }

//     if (filteredMeetings.isEmpty) {
//       return Center(
//         child: Column(
//           mainAxisAlignment: MainAxisAlignment.center,
//           children: [
//             Container(
//               width: 80,
//               height: 80,
//               decoration: BoxDecoration(
//                 color: const Color(0xFFF0F2F7),
//                 borderRadius: BorderRadius.circular(24),
//               ),
//               child: Icon(
//                 Icons.event_busy_rounded,
//                 size: 40,
//                 color: _textMuted.withOpacity(0.6),
//               ),
//             ),
//             const SizedBox(height: 20),
//             Text(
//               _activeFilter == 'All'
//                   ? 'No meetings scheduled'
//                   : 'No $_activeFilter meetings',
//               style: const TextStyle(
//                 fontSize: 16,
//                 fontWeight: FontWeight.w600,
//                 color: _textPrimary,
//               ),
//             ),
//             const SizedBox(height: 6),
//             const Text(
//               'Tap + New Meeting to get started',
//               style: TextStyle(fontSize: 13, color: _textMuted),
//             ),
//           ],
//         ),
//       );
//     }

//     return RefreshIndicator(
//       onRefresh: fetchMeetings,
//       color: _accent,
//       strokeWidth: 2,
//       child: ListView.builder(
//         padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
//         physics: const BouncingScrollPhysics(
//           parent: AlwaysScrollableScrollPhysics(),
//         ),
//         itemCount: filteredMeetings.length,
//         itemBuilder: (context, index) {
//           final meeting = filteredMeetings[index];
//           return AnimatedBuilder(
//             animation: _animController,
//             builder: (context, child) {
//               final delay = (index * 0.1).clamp(0.0, 0.5);
//               final progress =
//                   ((_animController.value - delay) / (1.0 - delay))
//                       .clamp(0.0, 1.0);
//               final curve = Curves.easeOutCubic.transform(progress);
//               return Opacity(
//                 opacity: curve,
//                 child: Transform.translate(
//                   offset: Offset(0, 24 * (1 - curve)),
//                   child: child,
//                 ),
//               );
//             },
//             child: _MeetingCard(
//               meeting: meeting,
//               onTap: () => _navigateToMeetingDetails(meeting),
//             ),
//           );
//         },
//       ),
//     );
//   }

//   Widget _buildFAB() {
//     return Padding(
//       padding: const EdgeInsets.symmetric(horizontal: 24),
//       child: SizedBox(
//         height: 52,
//         child: FloatingActionButton.extended(
//           onPressed: () async {
//             final result = await Navigator.push(
//               context,
//               MaterialPageRoute(builder: (context) => const AddMeeting()),
//             );
//             if (result == true) fetchMeetings();
//           },
//           icon: const Icon(Icons.add_rounded, size: 22),
//           label: const Text(
//             'New Meeting/Event',
//             style: TextStyle(
//               fontSize: 15,
//               fontWeight: FontWeight.w700,
//               letterSpacing: 0.2,
//             ),
//           ),
//           backgroundColor: _accent,
//           foregroundColor: Colors.white,
//           elevation: 4,
//           shape: RoundedRectangleBorder(
//             borderRadius: BorderRadius.circular(18),
//           ),
//           extendedPadding: const EdgeInsets.symmetric(horizontal: 28),
//         ),
//       ),
//     );
//   }
// }

// class _MeetingCard extends StatefulWidget {
//   final Meeting meeting;
//   final VoidCallback onTap;

//   const _MeetingCard({required this.meeting, required this.onTap});

//   @override
//   State<_MeetingCard> createState() => _MeetingCardState();
// }

// class _MeetingCardState extends State<_MeetingCard> {
//   bool _pressed = false;

//   @override
//   Widget build(BuildContext context) {
//     final m = widget.meeting;
//     final isDisabled = m.isStarted == 2;

//     return GestureDetector(
//       onTapDown: isDisabled ? null : (_) => setState(() => _pressed = true),
//       onTapUp: isDisabled ? null : (_) {
//         setState(() => _pressed = false);
//         widget.onTap();
//       },
//       onTapCancel: isDisabled ? null : () => setState(() => _pressed = false),
//       child: AnimatedScale(
//         scale: _pressed && !isDisabled ? 0.97 : 1.0,
//         duration: const Duration(milliseconds: 120),
//         child: Opacity(
//           opacity: isDisabled ? 0.6 : 1.0,
//           child: Container(
//             margin: const EdgeInsets.only(bottom: 12),
//             decoration: BoxDecoration(
//               color: Colors.white,
//               borderRadius: BorderRadius.circular(20),
//               border: Border.all(color: const Color(0xFFF0F2F7), width: 1),
//               boxShadow: [
//                 if (!isDisabled)
//                   BoxShadow(
//                     color: Colors.black.withOpacity(0.05),
//                     blurRadius: 12,
//                     offset: const Offset(0, 4),
//                   ),
//               ],
//             ),
//             child: ClipRRect(
//               borderRadius: BorderRadius.circular(20),
//               child: IntrinsicHeight(
//                 child: Row(
//                   crossAxisAlignment: CrossAxisAlignment.stretch,
//                   children: [
//                     // Left accent bar
//                     Container(width: 4, color: m.accentColor),
//                     // Card content
//                     Expanded(
//                       child: Padding(
//                         padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
//                         child: Column(
//                           crossAxisAlignment: CrossAxisAlignment.start,
//                           children: [
//                             Row(
//                               crossAxisAlignment: CrossAxisAlignment.start,
//                               children: [
//                                 // Avatar
//                                 Container(
//                                   width: 44,
//                                   height: 44,
//                                   decoration: BoxDecoration(
//                                     color: m.avatarBg,
//                                     borderRadius: BorderRadius.circular(13),
//                                   ),
//                                   child: Center(
//                                     child: Text(
//                                       m.initials,
//                                       style: TextStyle(
//                                         fontSize: 14,
//                                         fontWeight: FontWeight.w800,
//                                         color: m.avatarFg,
//                                         letterSpacing: 0.5,
//                                       ),
//                                     ),
//                                   ),
//                                 ),
//                                 const SizedBox(width: 12),
//                                 // Name + status
//                                 Expanded(
//                                   child: Column(
//                                     crossAxisAlignment: CrossAxisAlignment.start,
//                                     children: [
//                                       Text(
//                                         m.meName,
//                                         style: const TextStyle(
//                                           fontSize: 15,
//                                           fontWeight: FontWeight.w700,
//                                           color: Color(0xFF0F1419),
//                                           letterSpacing: -0.3,
//                                           height: 1.2,
//                                         ),
//                                         maxLines: 1,
//                                         overflow: TextOverflow.ellipsis,
//                                       ),
//                                       const SizedBox(height: 6),
//                                       Wrap(
//                                         spacing: 8,
//                                         runSpacing: 4,
//                                         children: [
//                                           _TypePill(meeting: m),
//                                           _StatusPill(meeting: m),
//                                           if (m.isStarted == 1 || m.isStarted == 2)
//                                             _StartedEndedPill(isStarted: m.isStarted),
//                                         ],
//                                       ),
//                                     ],
//                                   ),
//                                 ),
//                                 const SizedBox(width: 8),
//                                 Icon(
//                                   Icons.chevron_right_rounded,
//                                   size: 22,
//                                   color: Colors.grey[300],
//                                 ),
//                               ],
//                             ),
//                             const SizedBox(height: 14),
//                             Container(
//                               height: 1,
//                               color: const Color(0xFFF4F5F9),
//                             ),
//                             const SizedBox(height: 12),
//                             _InfoRow(
//                               icon: Icons.calendar_today_rounded,
//                               text: m.formattedDateTime,
//                               color: m.accentColor,
//                             ),
//                             const SizedBox(height: 8),
//                             _InfoRow(
//                               icon: Icons.location_on_rounded,
//                               text: m.location,
//                               color: m.accentColor,
//                             ),
//                           ],
//                         ),
//                       ),
//                     ),
//                   ],
//                 ),
//               ),
//             ),
//           ),
//         ),
//       ),
//     );
//   }
// }

// class _TypePill extends StatelessWidget {
//   final Meeting meeting;
//   const _TypePill({required this.meeting});

//   @override
//   Widget build(BuildContext context) {
//     final bool isEvent = meeting.meetingType > 3;
//     final String label = isEvent ? "EVENT" : "MEETING";
//     final Color color = isEvent ? const Color(0xFF8E24AA) : const Color(0xFFF57C00);
//     final Color bgColor = isEvent ? const Color(0xFFF3E5F5) : const Color(0xFFFFF3E0);

//     return Container(
//       padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
//       decoration: BoxDecoration(
//         color: bgColor,
//         borderRadius: BorderRadius.circular(20),
//       ),
//       child: Text(
//         label,
//         style: TextStyle(
//           fontSize: 10,
//           fontWeight: FontWeight.w800,
//           color: color,
//           letterSpacing: 0.5,
//         ),
//       ),
//     );
//   }
// }

// class _StatusPill extends StatelessWidget {
//   final Meeting meeting;
//   const _StatusPill({required this.meeting});

//   @override
//   Widget build(BuildContext context) {
//     return Container(
//       padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
//       decoration: BoxDecoration(
//         color: meeting.statusBg,
//         borderRadius: BorderRadius.circular(20),
//       ),
//       child: Row(
//         mainAxisSize: MainAxisSize.min,
//         children: [
//           Container(
//             width: 5,
//             height: 5,
//             decoration: BoxDecoration(
//               color: meeting.statusColor,
//               shape: BoxShape.circle,
//             ),
//           ),
//           const SizedBox(width: 5),
//           Text(
//             meeting.meetingStatus,
//             style: TextStyle(
//               fontSize: 11,
//               fontWeight: FontWeight.w700,
//               color: meeting.statusColor,
//               letterSpacing: 0.3,
//             ),
//           ),
//         ],
//       ),
//     );
//   }
// }

// class _StartedEndedPill extends StatelessWidget {
//   final int isStarted;
//   const _StartedEndedPill({required this.isStarted});

//   @override
//   Widget build(BuildContext context) {
//     final String label = isStarted == 1 ? "Started" : "Ended";
//     final Color color = isStarted == 1 ? const Color(0xFF00C07F) : const Color(0xFF757575);
//     final Color bgColor = isStarted == 1 ? const Color(0xFFE0F9F1) : const Color(0xFFF0F0F0);

//     return Container(
//       padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
//       decoration: BoxDecoration(
//         color: bgColor,
//         borderRadius: BorderRadius.circular(20),
//       ),
//       child: Row(
//         mainAxisSize: MainAxisSize.min,
//         children: [
//           Container(
//             width: 5,
//             height: 5,
//             decoration: BoxDecoration(
//               color: color,
//               shape: BoxShape.circle,
//             ),
//           ),
//           const SizedBox(width: 5),
//           Text(
//             label,
//             style: TextStyle(
//               fontSize: 11,
//               fontWeight: FontWeight.w700,
//               color: color,
//               letterSpacing: 0.3,
//             ),
//           ),
//         ],
//       ),
//     );
//   }
// }

// class _InfoRow extends StatelessWidget {
//   final IconData icon;
//   final String text;
//   final Color color;

//   const _InfoRow({
//     required this.icon,
//     required this.text,
//     required this.color,
//   });

//   @override
//   Widget build(BuildContext context) {
//     return Row(
//       children: [
//         Container(
//           width: 28,
//           height: 28,
//           decoration: BoxDecoration(
//             color: color.withOpacity(0.08),
//             borderRadius: BorderRadius.circular(8),
//           ),
//           child: Icon(icon, size: 15, color: color.withOpacity(0.8)),
//         ),
//         const SizedBox(width: 10),
//         Expanded(
//           child: Text(
//             text,
//             style: const TextStyle(
//               fontSize: 13,
//               color: Color(0xFF6B7689),
//               fontWeight: FontWeight.w500,
//               height: 1.3,
//             ),
//             maxLines: 1,
//             overflow: TextOverflow.ellipsis,
//           ),
//         ),
//       ],
//     );
//   }
// }



import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:test/screens/Meetings/AddMeeting.dart';
import 'package:intl/intl.dart';
import 'package:test/screens/Meetings/SpecificMeeting.dart';
import 'package:test/screens/Meetings/SpecificEvents.dart';
import 'package:test/config/url.dart';

class Meeting {
  final int meetingId;
  final String meName;
  final String meetingDate;
  final String startTime;
  final String meetingStatus;
  final String meetingPlace;
  final int isStarted;
  final int meetingType;

  Meeting({
    required this.meetingId,
    required this.meName,
    required this.meetingDate,
    required this.startTime,
    required this.meetingStatus,
    required this.meetingPlace,
    this.isStarted = 0,
    required this.meetingType,
  });

  factory Meeting.fromJson(Map<String, dynamic> json) {
    int parsedIsStarted = 0;
    if (json['is_started'] != null) {
      if (json['is_started'] is int) {
        parsedIsStarted = json['is_started'];
      } else if (json['is_started'] is String) {
        parsedIsStarted = int.tryParse(json['is_started']) ?? 0;
      }
    }

    return Meeting(
      meetingId: json['meeting_id'],
      meName: json['me_name'] ?? json['meeting_name'] ?? 'Unknown',
      meetingDate: json['meeting_date'],
      startTime: json['start_time'],
      meetingStatus: json['meeting_status'],
      meetingPlace: json['meeting_place'] ?? '',
      isStarted: parsedIsStarted,
      meetingType: json['meeting_type'] ?? 1,
    );
  }

  String get formattedDateTime {
    try {
      final date = DateTime.parse(meetingDate);
      final time = TimeOfDay(
        hour: int.parse(startTime.split(':')[0]),
        minute: int.parse(startTime.split(':')[1]),
      );
      final dateFormat = DateFormat('dd MMM yyyy');
      final hour = time.hourOfPeriod == 0 ? 12 : time.hourOfPeriod;
      final period = time.period == DayPeriod.am ? 'AM' : 'PM';
      final minute = time.minute.toString().padLeft(2, '0');
      return '${dateFormat.format(date)}, $hour:$minute $period';
    } catch (e) {
      return '$meetingDate, $startTime';
    }
  }

  String get location => meetingPlace.split('\n').first;

  String get initials {
    final parts = meName.trim().split(' ');
    if (parts.length >= 2) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    return meName.isNotEmpty ? meName[0].toUpperCase() : '?';
  }

  Color get statusColor {
    switch (meetingStatus.toLowerCase()) {
      case 'proposed':
        return const Color(0xFF2979FF);
      case 'rejected':
        return const Color(0xFFE53935);
      case 'approved':
        return const Color(0xFF00C07F);
      default:
        return const Color(0xFF9E9E9E);
    }
  }

  Color get statusBg {
    switch (meetingStatus.toLowerCase()) {
      case 'proposed':
        return const Color(0xFFE8F0FF);
      case 'rejected':
        return const Color(0xFFFFEBEB);
      case 'approved':
        return const Color(0xFFE0F9F1);
      default:
        return const Color(0xFFF0F0F0);
    }
  }

  Color get accentColor {
    switch (meetingStatus.toLowerCase()) {
      case 'proposed':
        return const Color(0xFF2979FF);
      case 'rejected':
        return const Color(0xFFE53935);
      case 'approved':
        return const Color(0xFF00C07F);
      default:
        return const Color(0xFF9E9E9E);
    }
  }

  Color get avatarBg {
    final colors = [
      const Color(0xFFFFEBEE),
      const Color(0xFFFFF3E0),
      const Color(0xFFE8F5E9),
      const Color(0xFFE3F2FD),
      const Color(0xFFF3E5F5),
      const Color(0xFFE0F7FA),
    ];
    return colors[meetingId % colors.length];
  }

  Color get avatarFg {
    final colors = [
      const Color(0xFFE53935),
      const Color(0xFFF57C00),
      const Color(0xFF43A047),
      const Color(0xFF1E88E5),
      const Color(0xFF8E24AA),
      const Color(0xFF00ACC1),
    ];
    return colors[meetingId % colors.length];
  }
}

class Meetings extends StatefulWidget {
  const Meetings({super.key});

  @override
  State<Meetings> createState() => _MeetingsState();
}

class _MeetingsState extends State<Meetings>
    with SingleTickerProviderStateMixin {
  final _storage = const FlutterSecureStorage();
  List<Meeting> meetings = [];
  List<Meeting> filteredMeetings = [];
  bool isLoading = true;
  String? errorMessage;
  String _activeFilter = 'All';
  late AnimationController _animController;

  static const _accent = Color(0xFFDD2026);
  static const _bg = Color(0xFFF4F5F9);
  static const _surface = Colors.white;
  static const _textPrimary = Color(0xFF0F1419);
  static const _textMuted = Color(0xFF8492A6);

  final _filters = ['All', 'Proposed', 'Approved', 'Rejected'];

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    fetchMeetings();
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  void _applyFilter(String filter) {
    setState(() {
      _activeFilter = filter;
      if (filter == 'All') {
        filteredMeetings = List.from(meetings);
      } else {
        filteredMeetings = meetings
            .where(
              (m) => m.meetingStatus.toLowerCase() == filter.toLowerCase(),
            )
            .toList();
      }
    });
  }

  Future<void> fetchMeetings() async {
    setState(() {
      isLoading = true;
      errorMessage = null;
    });

    try {
      final userId = await _storage.read(key: 'user_id');
      final token = await _storage.read(key: 'token');

      if (userId == null || token == null) {
        setState(() {
          errorMessage = 'Authentication required';
          isLoading = false;
        });
        return;
      }

      final response = await http.post(
        Uri.parse('$baseUrl/fetch-customer-data'),
        headers: {
          'X-App-Version': '2.1.1',
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({'user_id': userId}),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        print("MEETING DATA : $data");
        if (data['success'] == true) {
          final List<dynamic> meetingsJson = data['data'];
          setState(() {
            meetings =
                meetingsJson.map((json) => Meeting.fromJson(json)).toList();
            filteredMeetings = List.from(meetings);
            isLoading = false;
          });
          _animController.forward(from: 0);
        } else {
          setState(() {
            errorMessage = data['message'] ?? 'Failed to fetch meetings';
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

  int _countByStatus(String status) => meetings
      .where((m) => m.meetingStatus.toLowerCase() == status.toLowerCase())
      .length;

  Future<void> _navigateToMeetingDetails(Meeting meeting) async {
    if (meeting.meetingType > 3) {
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => SpecificEvents(meetingId: meeting.meetingId),
        ),
      );
    } else {
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => SpecificMeeting(meetingId: meeting.meetingId),
        ),
      );
    }
    fetchMeetings();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        elevation: 0,
        backgroundColor: _accent,
        foregroundColor: Colors.white,
        centerTitle: true,
        leading: IconButton(
          onPressed: () => Navigator.maybePop(context),
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18),
          splashRadius: 22,
        ),
        title: const Text(
          'Meetings/Events',
          style: TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 16,
            letterSpacing: 0.3,
          ),
        ),
        systemOverlayStyle: SystemUiOverlayStyle.light.copyWith(
          statusBarColor: Colors.transparent,
        ),
      ),
      body: Column(
        children: [
          _buildSubHeader(),
          if (!isLoading && errorMessage == null) _buildFilterRow(),
          Expanded(child: _buildBody()),
        ],
      ),
      floatingActionButton: _buildFAB(),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
    );
  }

  Widget _buildSubHeader() {
    if (isLoading || errorMessage != null || meetings.isEmpty) {
      return const SizedBox.shrink();
    }
    return Container(
      color: _surface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
            child: Row(
              children: [
                Container(
                  width: 3,
                  height: 14,
                  color: _accent,
                ),
                const SizedBox(width: 8),
                Text(
                  '${meetings.length} TOTAL SCHEDULED',
                  style: const TextStyle(
                    fontSize: 11,
                    color: _textMuted,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.2,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
            child: Row(
              children: [
                _statChip(
                  label: 'Proposed',
                  count: _countByStatus('proposed'),
                  color: const Color(0xFF2979FF),
                  bg: const Color(0xFFE8F0FF),
                ),
                const SizedBox(width: 8),
                _statChip(
                  label: 'Approved',
                  count: _countByStatus('approved'),
                  color: const Color(0xFF00C07F),
                  bg: const Color(0xFFE0F9F1),
                ),
                const SizedBox(width: 8),
                _statChip(
                  label: 'Rejected',
                  count: _countByStatus('rejected'),
                  color: const Color(0xFFE53935),
                  bg: const Color(0xFFFFEBEB),
                ),
              ],
            ),
          ),
          Container(height: 1, color: const Color(0xFFEEEFF4)),
        ],
      ),
    );
  }

  Widget _statChip({
    required String label,
    required int count,
    required Color color,
    required Color bg,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(6),
          border: Border(
            left: BorderSide(color: color, width: 3),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '$count',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: color,
                letterSpacing: -0.5,
                height: 1.0,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              label.toUpperCase(),
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: color.withOpacity(0.7),
                letterSpacing: 0.8,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilterRow() {
    return Container(
      color: _surface,
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        child: Row(
          children: _filters.map((f) {
            final isActive = f == _activeFilter;
            return GestureDetector(
              onTap: () => _applyFilter(f),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                margin: const EdgeInsets.only(right: 8),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: isActive ? _accent : Colors.transparent,
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(
                    color: isActive ? _accent : const Color(0xFFDDE2EE),
                    width: 1.5,
                  ),
                ),
                child: Text(
                  f.toUpperCase(),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: isActive ? Colors.white : _textMuted,
                    letterSpacing: 0.8,
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (isLoading) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox(
              width: 32,
              height: 32,
              child: CircularProgressIndicator(
                color: _accent,
                strokeWidth: 2.5,
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Loading meetings...',
              style: TextStyle(
                fontSize: 13,
                color: _textMuted,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.3,
              ),
            ),
          ],
        ),
      );
    }

    if (errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: const Color(0xFFFFEBEB),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: const Color(0xFFFFCDD2),
                    width: 1,
                  ),
                ),
                child: const Icon(
                  Icons.error_outline_rounded,
                  size: 32,
                  color: Color(0xFFE53935),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                errorMessage!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 14,
                  color: _textPrimary,
                  fontWeight: FontWeight.w500,
                  height: 1.6,
                ),
              ),
              const SizedBox(height: 24),
              SizedBox(
                height: 44,
                child: ElevatedButton.icon(
                  onPressed: fetchMeetings,
                  icon: const Icon(Icons.refresh_rounded, size: 16),
                  label: const Text('Try again'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _accent,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(4),
                    ),
                    textStyle: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (filteredMeetings.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: const Color(0xFFEEEFF4),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: const Color(0xFFDDE2EE),
                  width: 1,
                ),
              ),
              child: Icon(
                Icons.event_busy_rounded,
                size: 36,
                color: _textMuted.withOpacity(0.5),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              _activeFilter == 'All'
                  ? 'No meetings scheduled'
                  : 'No $_activeFilter meetings',
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: _textPrimary,
                letterSpacing: -0.2,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Tap + New Meeting/Event to get started',
              style: TextStyle(
                fontSize: 13,
                color: _textMuted,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: fetchMeetings,
      color: _accent,
      strokeWidth: 2,
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 100),
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        itemCount: filteredMeetings.length,
        itemBuilder: (context, index) {
          final meeting = filteredMeetings[index];
          return AnimatedBuilder(
            animation: _animController,
            builder: (context, child) {
              final delay = (index * 0.1).clamp(0.0, 0.5);
              final progress =
                  ((_animController.value - delay) / (1.0 - delay))
                      .clamp(0.0, 1.0);
              final curve = Curves.easeOutCubic.transform(progress);
              return Opacity(
                opacity: curve,
                child: Transform.translate(
                  offset: Offset(0, 20 * (1 - curve)),
                  child: child,
                ),
              );
            },
            child: _MeetingCard(
              meeting: meeting,
              onTap: () => _navigateToMeetingDetails(meeting),
              onRefresh: fetchMeetings,
            ),
          );
        },
      ),
    );
  }

  Widget _buildFAB() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: SizedBox(
        height: 50,
        child: FloatingActionButton.extended(
          onPressed: () async {
            final result = await Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => const AddMeeting()),
            );
            if (result == true) fetchMeetings();
          },
          icon: const Icon(Icons.add_rounded, size: 20),
          label: const Text(
            'NEW MEETING / EVENT',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.0,
            ),
          ),
          backgroundColor: _accent,
          foregroundColor: Colors.white,
          elevation: 3,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(6),
          ),
          extendedPadding: const EdgeInsets.symmetric(horizontal: 24),
        ),
      ),
    );
  }
}

class _MeetingCard extends StatefulWidget {
  final Meeting meeting;
  final VoidCallback onTap;
  final VoidCallback onRefresh;

  const _MeetingCard({required this.meeting, required this.onTap, required this.onRefresh});

  @override
  State<_MeetingCard> createState() => _MeetingCardState();
}

class _MeetingCardState extends State<_MeetingCard> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final m = widget.meeting;
    final isDisabled = m.isStarted == 2;

    return GestureDetector(
      onTapDown: isDisabled ? null : (_) => setState(() => _pressed = true),
      onTapUp: isDisabled
          ? null
          : (_) {
              setState(() => _pressed = false);
              widget.onTap();
            },
      onTapCancel: isDisabled ? null : () => setState(() => _pressed = false),
      child: AnimatedScale(
        scale: _pressed && !isDisabled ? 0.98 : 1.0,
        duration: const Duration(milliseconds: 100),
        child: Opacity(
          opacity: isDisabled ? 0.55 : 1.0,
          child: Container(
            margin: const EdgeInsets.only(bottom: 10),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: const Color(0xFFE8EAF0),
                width: 1,
              ),
              boxShadow: [
                if (!isDisabled)
                  BoxShadow(
                    color: Colors.black.withOpacity(0.04),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Left accent bar
                    Container(width: 4, color: m.accentColor),
                    // Card content
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // Square avatar
                                Container(
                                  width: 42,
                                  height: 42,
                                  decoration: BoxDecoration(
                                    color: m.avatarBg,
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(
                                      color: m.avatarFg.withOpacity(0.15),
                                      width: 1,
                                    ),
                                  ),
                                  child: Center(
                                    child: Text(
                                      m.initials,
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w800,
                                        color: m.avatarFg,
                                        letterSpacing: 0.5,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                // Name + pills
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        m.meName,
                                        style: const TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700,
                                          color: Color(0xFF0F1419),
                                          letterSpacing: -0.2,
                                          height: 1.2,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      const SizedBox(height: 7),
                                      Wrap(
                                        spacing: 6,
                                        runSpacing: 4,
                                        children: [
                                          _TypePill(meeting: m),
                                          _StatusPill(meeting: m),
                                          if (m.isStarted == 1 ||
                                              m.isStarted == 2)
                                            _StartedEndedPill(
                                                isStarted: m.isStarted),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Icon(
                                  Icons.chevron_right_rounded,
                                  size: 20,
                                  color: Colors.grey[300],
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Container(
                              height: 1,
                              color: const Color(0xFFF0F2F7),
                            ),
                            const SizedBox(height: 10),
                            _InfoRow(
                              icon: Icons.calendar_today_rounded,
                              text: m.formattedDateTime,
                              color: m.accentColor,
                            ),
                            const SizedBox(height: 8),
                            _InfoRow(
                              icon: Icons.location_on_rounded,
                              text: m.location.isNotEmpty
                                  ? m.location
                                  : 'No location set',
                              color: m.accentColor,
                            ),
                            if (m.meetingStatus.toLowerCase() == 'proposed') ...[
                              const SizedBox(height: 12),
                              SizedBox(
                                width: double.infinity,
                                height: 36,
                                child: ElevatedButton(
                                  onPressed: () => _showApproveConfirmation(context, m),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFF4CAF50),
                                    foregroundColor: Colors.white,
                                    elevation: 0,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                  ),
                                  child: const Text(
                                    'Approve',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 0.5,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _approveMeeting(Meeting m) async {
    try {
      final token = await const FlutterSecureStorage().read(key: 'token');
      final response = await http.post(
        Uri.parse('$baseUrl/meeting/update-status'),
        headers: {
          'X-App-Version': '2.1.1',
          'Content-Type': 'application/json',
          if (token != null) 'Authorization': 'Bearer $token',
        },
        body: jsonEncode({'meeting_id': m.meetingId}),
      );
      print('Approve Meeting Response: ${response.body}');
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['success'] == true) {
          if (!mounted) return;
          final String successMsg = data['message'] is String 
              ? data['message']
              : 'Status updated successfully!';
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(successMsg, style: const TextStyle(color: Colors.white)),
              backgroundColor: Colors.green,
              behavior: SnackBarBehavior.floating,
            ),
          );
          widget.onRefresh();
        } else {
          if (!mounted) return;
          final String errorMsg = data['data'] is String 
              ? data['data'] 
              : (data['message'] is String ? data['message'] : 'Failed to approve meeting');
          _showErrorAlert(context, errorMsg);
        }
      }
    } catch (e) {
      print('Error approving meeting: $e');
    }
  }

  void _showApproveConfirmation(BuildContext context, Meeting m) {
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
                        color: const Color(0xFF4CAF50),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Icon(
                      Icons.check_circle_outline,
                      color: Color(0xFF4CAF50),
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    const Text(
                      'Approve Meeting',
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
                    'Are you sure you want to approve this meeting?',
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
                          _approveMeeting(m);
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF4CAF50),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                          elevation: 0,
                        ),
                        child: const Text(
                          'Approve',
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

  void _showErrorAlert(BuildContext context, String message) {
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
                      Icons.error_outline_rounded,
                      color: Colors.red,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    const Text(
                      'Action Failed',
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
                    message,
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
                    onPressed: () => Navigator.of(context).pop(),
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
                      'Dismiss',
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
}

class _TypePill extends StatelessWidget {
  final Meeting meeting;
  const _TypePill({required this.meeting});

  @override
  Widget build(BuildContext context) {
    final bool isEvent = meeting.meetingType > 3;
    final String label = isEvent ? 'EVENT' : 'MEETING';
    final Color color =
        isEvent ? const Color(0xFF7B1FA2) : const Color(0xFFE65100);
    final Color bgColor =
        isEvent ? const Color(0xFFF3E5F5) : const Color(0xFFFFF3E0);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(3),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 9,
          fontWeight: FontWeight.w800,
          color: color,
          letterSpacing: 0.9,
        ),
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  final Meeting meeting;
  const _StatusPill({required this.meeting});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: meeting.statusBg,
        borderRadius: BorderRadius.circular(3),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 5,
            height: 5,
            decoration: BoxDecoration(
              color: meeting.statusColor,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 5),
          Text(
            meeting.meetingStatus.toUpperCase(),
            style: TextStyle(
              fontSize: 9,
              fontWeight: FontWeight.w800,
              color: meeting.statusColor,
              letterSpacing: 0.8,
            ),
          ),
        ],
      ),
    );
  }
}

class _StartedEndedPill extends StatelessWidget {
  final int isStarted;
  const _StartedEndedPill({required this.isStarted});

  @override
  Widget build(BuildContext context) {
    final String label = isStarted == 1 ? 'LIVE' : 'ENDED';
    final Color color = isStarted == 1
        ? const Color(0xFF00897B)
        : const Color(0xFF757575);
    final Color bgColor = isStarted == 1
        ? const Color(0xFFE0F2F1)
        : const Color(0xFFF0F0F0);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(3),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (isStarted == 1)
            Container(
              width: 5,
              height: 5,
              margin: const EdgeInsets.only(right: 5),
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
              ),
            ),
          Text(
            label,
            style: TextStyle(
              fontSize: 9,
              fontWeight: FontWeight.w800,
              color: color,
              letterSpacing: 0.9,
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color color;

  const _InfoRow({
    required this.icon,
    required this.text,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 26,
          height: 26,
          decoration: BoxDecoration(
            color: color.withOpacity(0.08),
            borderRadius: BorderRadius.circular(4),
          ),
          child: Icon(icon, size: 13, color: color.withOpacity(0.85)),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              fontSize: 12,
              color: Color(0xFF6B7689),
              fontWeight: FontWeight.w500,
              height: 1.3,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}