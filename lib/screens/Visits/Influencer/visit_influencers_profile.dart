import 'package:flutter/material.dart';

class VisitInfluencersProfile extends StatelessWidget {
  final Map<String, dynamic>? visitData;

  const VisitInfluencersProfile({super.key, required this.visitData});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          visitData?['customer_name'] ?? 'N/A',
          style: const TextStyle(
            fontSize: 18.0,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 8.0),
        Row(
          mainAxisAlignment: MainAxisAlignment.start,
          children: [
            const Text(
              "CUST IDss: ",
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            Text(visitData?['cust_erp_id'] ?? 'N/A'),
          ],
        ),
        const SizedBox(height: 8.0),
        Row(
          mainAxisAlignment: MainAxisAlignment.start,
          children: [
            const Text(
              "Contact: ",
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            Text(visitData?['customer_contact'] ?? 'N/A'),
          ],
        ),
      ],
    );
  }
}
