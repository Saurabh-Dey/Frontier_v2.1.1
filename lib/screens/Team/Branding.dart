import 'package:flutter/material.dart';
import 'package:test/screens/Team/ApprovedScreen.dart';
import 'package:test/screens/Team/PendingScreen.dart';

class TeamBranding extends StatelessWidget {
  const TeamBranding({super.key});

  @override
  Widget build(BuildContext context) {
    return const DefaultTabController(
      length: 2, // Number of tabs
      child: Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              TabBar(
                labelColor: Colors.red,
                unselectedLabelColor: Colors.grey,
                indicatorColor: Colors.red,
                tabs: [
                  Tab(text: 'Pending'),
                  Tab(text: 'Approved'),
                ],
              ),
              Expanded(
                child: TabBarView(
                  children: [
                    PendingScreen(),
                    ApprovedScreen(),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
