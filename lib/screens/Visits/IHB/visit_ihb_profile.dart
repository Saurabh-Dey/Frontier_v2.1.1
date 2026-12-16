import 'package:flutter/material.dart';

class VisitIHBProfile extends StatelessWidget {
  final Map<String, dynamic>? visitData;

  const VisitIHBProfile({super.key, required this.visitData});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.blue,
      child: Column(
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
                "CUST ID: ",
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
      ),
    );
  }
}
