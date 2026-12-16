import 'package:flutter/material.dart';

PreferredSizeWidget myAppBar(String title) {
  return AppBar(
    iconTheme: const IconThemeData(color: Colors.white),
    backgroundColor: const Color(0xFFDD2026),
    centerTitle: true,
    title: Text(
      title,
      style: const TextStyle(color: Color.fromARGB(255, 247, 242, 242), letterSpacing: 0.3,fontWeight: FontWeight.w600, fontSize: 16),
    ),
  );
}
