import 'package:flutter/material.dart';
import 'package:test/components/History/Visits/my_visits_tab.dart';
import 'package:test/components/History/Visits/team_visits_tab.dart';

class VisitsHistoryScreen extends StatelessWidget {
  const VisitsHistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    const Color themeColor = Color(0xffDD2026);

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: themeColor,
          centerTitle: true,
          title: const Text(
            'Visits',
            style: TextStyle(color: Colors.white),
          ),
          iconTheme: const IconThemeData(color: Colors.white),
          bottom: const TabBar(
            indicatorColor: Colors.white,
            labelColor: Colors.white,
            unselectedLabelColor: Color.fromARGB(255, 190, 173, 173),
            tabs: [
              Tab(
                icon: Icon(Icons.shopping_bag),
                text: 'My Visits',
              ),
              Tab(
                icon: Icon(Icons.group),
                text: 'Team Visits',
              ),
            ],
          ),
        ),
        body: const TabBarView(
          children: [
            MyVisitsTabScreen(),
            TeamVisitsTabScreen(),
          ],
        ),
      ),
    );
  }
}
