import 'package:flutter/material.dart';
import 'package:test/screens/LeaveApplication/LeaveApplication.dart';
import 'package:test/screens/LeaveApplication/MyLeave.dart';
import 'package:test/screens/LeaveApplication/TeamLeave.dart';

class LeaveTab extends StatelessWidget {
  const LeaveTab({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          elevation: 0,
          backgroundColor: const Color(0xFFDD2026),
          iconTheme: const IconThemeData(color: Colors.white),
          title: const Text(
            'Leave',
            style: TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.3,
            ),
          ),
          centerTitle: true,
          bottom: const TabBar(
            indicatorColor: Colors.white,
            indicatorWeight: 3,
            indicatorSize: TabBarIndicatorSize.label,
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            labelStyle: TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 12,
            ),
            unselectedLabelStyle: TextStyle(
              fontWeight: FontWeight.w400,
              fontSize: 12,
            ),
            dividerColor: Colors.transparent,
            tabs: [
              Tab(icon: Icon(Icons.list_alt_outlined, size: 22), text: 'My Leave'),
              Tab(icon: Icon(Icons.add_circle_outline, size: 22), text: 'New Leave'),
              Tab(icon: Icon(Icons.group_outlined, size: 22), text: 'Team Leave'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            const MyLeave(),
            const LeaveApplication(),
            const TeamLeave(),
          ],
        ),
      ),
    );
  }
}
