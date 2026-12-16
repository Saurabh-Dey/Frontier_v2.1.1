import 'package:flutter/material.dart';
import 'package:test/widgets/custom_drawer.dart';

class Myperformance extends StatelessWidget {
  const Myperformance({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Dashboard'),
      ),
      drawer: const CustomDrawer(),
      body: const Text('My Performance Page'),
    );
  }
}
