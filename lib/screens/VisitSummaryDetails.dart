// import 'package:flutter/material.dart';

// class VisitSummaryDetails extends StatelessWidget {
//   @override
//   Widget build(BuildContext context) {
//     return Scaffold(
//       appBar: AppBar(
//         title: Text('Visit Summary Details'),
//         backgroundColor: Colors.orangeAccent,
//       ),
//       body: Center(
//         child: Text(
//           'Visit Summary Details',
//           style: TextStyle(
//             fontSize: 24,
//             fontWeight: FontWeight.bold,
//             color: Colors.black,
//           ),
//         ),
//       ),
//     );
//   }
// }

// import 'package:flutter/material.dart';

// class VisitSummaryDetails extends StatelessWidget {
//   @override
//   Widget build(BuildContext context) {
//     return Scaffold(
//       appBar: AppBar(
//         title: Text('Visit Summary Details'),
//         backgroundColor: Colors.orangeAccent,
//       ),
//       body: Padding(
//         padding: const EdgeInsets.all(16.0),
//         child: Column(
//           crossAxisAlignment: CrossAxisAlignment.start,
//           children: [
//             // Header
//             Text(
//               'Monthly Visit Summary',
//               style: TextStyle(
//                 fontSize: 20,
//                 fontWeight: FontWeight.bold,
//                 color: Colors.black,
//               ),
//             ),
//             SizedBox(height: 16),

//             // Summary Card
//             Card(
//               elevation: 5,
//               shape: RoundedRectangleBorder(
//                 borderRadius: BorderRadius.circular(15),
//               ),
//               child: Padding(
//                 padding: const EdgeInsets.all(16.0),
//                 child: Column(
//                   crossAxisAlignment: CrossAxisAlignment.start,
//                   children: [
//                     _buildSummaryRow('Total Visits', '120'),
//                     Divider(),
//                     _buildSummaryRow('Customer Visits', '80'),
//                     Divider(),
//                     _buildSummaryRow('Influencer Visits', '25'),
//                     Divider(),
//                     _buildSummaryRow('Prospective Visits', '15'),
//                   ],
//                 ),
//               ),
//             ),

//             SizedBox(height: 20),

//             // Additional Details
//             Text(
//               'Details',
//               style: TextStyle(
//                 fontSize: 18,
//                 fontWeight: FontWeight.bold,
//                 color: Colors.black,
//               ),
//             ),
//             SizedBox(height: 10),

//             Expanded(
//               child: ListView.builder(
//                 itemCount: 5,
//                 itemBuilder: (context, index) {
//                   return Card(
//                     elevation: 3,
//                     margin: const EdgeInsets.symmetric(vertical: 8),
//                     child: ListTile(
//                       leading: CircleAvatar(
//                         backgroundColor: Colors.orangeAccent,
//                         child: Text(
//                           '${index + 1}',
//                           style: TextStyle(color: Colors.white),
//                         ),
//                       ),
//                       title: Text('Visitor Name ${index + 1}'),
//                       subtitle: Text('Visit Type: Customer'),
//                       trailing: Icon(Icons.arrow_forward_ios, size: 16),
//                       onTap: () {
//                         // Add any additional navigation or action here
//                       },
//                     ),
//                   );
//                 },
//               ),
//             ),
//           ],
//         ),
//       ),
//     );
//   }

//   // Helper to build summary row
//   Widget _buildSummaryRow(String label, String value) {
//     return Row(
//       mainAxisAlignment: MainAxisAlignment.spaceBetween,
//       children: [
//         Text(
//           label,
//           style: TextStyle(fontSize: 16, color: Colors.black54),
//         ),
//         Text(
//           value,
//           style: TextStyle(
//             fontSize: 16,
//             fontWeight: FontWeight.bold,
//             color: Colors.black,
//           ),
//         ),
//       ],
//     );
//   }
// }

// practice app

import 'package:flutter/material.dart';

class VisitSummaryDetails extends StatefulWidget {
  const VisitSummaryDetails({super.key});

  @override
  State<VisitSummaryDetails> createState() => _VisitSummaryDetailsState();
}

class _VisitSummaryDetailsState extends State<VisitSummaryDetails> {
  @override
  Widget build(BuildContext context) {
    var time = DateTime.now();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Visit Summary Details'),
        backgroundColor: Colors.orangeAccent,
      ),
      body: Center(
        child: SizedBox(
          width: 200,
          height: 200,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                'Current Time ${time.weekday}',
                style: const TextStyle(fontSize: 25),
              ),
              ElevatedButton(
                  onPressed: () {
                    setState(() {});
                  },
                  child: const Text('Current Time'))
            ],
          ),
        ),
      ),
    );
  }
}
