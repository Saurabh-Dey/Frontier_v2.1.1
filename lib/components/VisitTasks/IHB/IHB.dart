import 'package:flutter/material.dart';
import 'package:test/components/VisitTasks/IHB/new_lead.dart';
import 'package:test/components/VisitTasks/IHB/previous_lead.dart';

class IHB extends StatelessWidget {
  const IHB({super.key});

  @override
  Widget build(BuildContext context) {
    return const DefaultTabController(
      length: 2, // Number of tabs
      child: Column(
        children: [
          TabBar(
            labelColor: Colors.red, // Active tab color
            unselectedLabelColor: Colors.grey, // Inactive tab color
            indicatorColor: Colors.red, // Underline indicator color
            tabs: [
              Tab(text: "Previous Lead"),
              Tab(text: "New Lead"),
            ],
          ),
          Expanded(
            child: TabBarView(
              children: [
                PreviousLead(),
                NewLead(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
