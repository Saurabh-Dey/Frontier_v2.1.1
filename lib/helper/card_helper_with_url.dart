import 'package:flutter/material.dart';

// Function to build a single card widget with a tap to navigate
Widget buildCardWithUrl(BuildContext context, IconData icon, String title,
    Color color, String? destinationPage,
    [Function? onTapFunction]) {
  return GestureDetector(
    onTap: () {
      if (onTapFunction != null) {
        onTapFunction();
      }
      if (destinationPage != null && destinationPage.isNotEmpty) {
        Navigator.pushNamed(context, destinationPage);
      }
    },
    child: Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.grey.shade200, width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.08),
            blurRadius: 8,
            spreadRadius: 1,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, size: 22, color: color),
          ),
          const SizedBox(height: 10),
          Text(
            title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: Colors.black87,
              letterSpacing: 0.2,
            ),
          ),
        ],
      ),
    ),
  );
}
