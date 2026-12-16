// import 'package:flutter/material.dart';
// import 'package:test/screens/Team/member_list.dart';
// import 'package:test/screens/Team/member_performance.dart';

// class MemberTabView extends StatelessWidget {
//   const MemberTabView({super.key});

//   @override
//   Widget build(BuildContext context) {
//     return DefaultTabController(
//       length: 2,
//       child: Scaffold(
//         backgroundColor: Colors.grey.shade50,
//         appBar: AppBar(
//           title: const Text(
//             'My Team',
//             style: TextStyle(
//               color: Colors.white,
//               fontWeight: FontWeight.w600,
//               fontSize: 16,
//               letterSpacing: 0.3,
//             ),
//           ),
//           backgroundColor: const Color(0xFFDD2026),
//           centerTitle: true,
//           elevation: 0,
//           iconTheme: const IconThemeData(color: Colors.white),
//           bottom: TabBar(
//             indicatorColor: Colors.white,
//             indicatorWeight: 3,
//             indicatorSize: TabBarIndicatorSize.label,
//             labelColor: Colors.white,
//             unselectedLabelColor: Colors.white60,
//             labelStyle: const TextStyle(
//               fontWeight: FontWeight.w600,
//               fontSize: 13,
//             ),
//             unselectedLabelStyle: const TextStyle(
//               fontWeight: FontWeight.w400,
//               fontSize: 13,
//             ),
//             dividerColor: Colors.transparent,
//             tabs: const [
//               Tab(
//                 icon: Icon(Icons.assessment_outlined, size: 22),
//                 text: 'Performance',
//               ),
//               Tab(
//                 icon: Icon(Icons.people_outline, size: 22),
//                 text: 'Members',
//               ),
//             ],
//           ),
//         ),
//         body: TabBarView(
//           children: [
//             MemberPerformance(),
//             const MemberList(),
//           ],
//         ),
//       ),
//     );
//   }
// }


import 'package:flutter/material.dart';
import 'package:test/screens/Team/member_list.dart';
import 'package:test/screens/Team/member_performance.dart';

class MemberTabView extends StatelessWidget {
  const MemberTabView({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: Colors.grey.shade50,
        appBar: AppBar(
          title: const Text(
            'My Team',
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w600,
              fontSize: 16,
              letterSpacing: 0.3,
            ),
          ),
          backgroundColor: const Color(0xFFDD2026),
          centerTitle: true,
          elevation: 0,
          iconTheme: const IconThemeData(color: Colors.white),
          bottom: TabBar(
            indicatorColor: Colors.white,
            indicatorWeight: 3,
            indicatorSize: TabBarIndicatorSize.label,
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white60,
            labelStyle: const TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 13,
            ),
            unselectedLabelStyle: const TextStyle(
              fontWeight: FontWeight.w400,
              fontSize: 13,
            ),
            dividerColor: Colors.transparent,
            tabs: const [
              Tab(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.assessment_outlined, size: 20),
                    SizedBox(width: 6),
                    Text('Performance'),
                  ],
                ),
              ),
              Tab(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.people_outline, size: 20),
                    SizedBox(width: 6),
                    Text('Members'),
                  ],
                ),
              ),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            MemberPerformance(),
            const MemberList(),
          ],
        ),
      ),
    );
  }
}