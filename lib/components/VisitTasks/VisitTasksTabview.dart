import 'package:flutter/material.dart';
import 'package:test/components/VisitTasks/Ageing.dart';
import 'package:test/components/VisitTasks/Branding.dart';
import 'package:test/components/VisitTasks/IHB/IHB.dart';
import 'package:test/components/VisitTasks/Orders/OrdersTab.dart';
import 'package:test/components/VisitTasks/Payments.dart';
import 'package:test/components/VisitTasks/visit_dashboard.dart';

class VisitTasksTabview extends StatelessWidget {
  final double? customHeight; // Optional custom height parameter

  const VisitTasksTabview({super.key, this.customHeight});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: customHeight ??
          MediaQuery.of(context).size.height *
              0.8, // Custom height or 80% of screen
      child: DefaultTabController(
        length: 3,
        child: Column(
          children: [
            const TabBar(
              isScrollable: false, // Prevents scrolling if all tabs fit
              tabs: [
                Tab(text: "Stocks"),
                Tab(text: "Orders"),
                // Tab(text: "Payments"),
                // Tab(text: "Branding"),
                // Tab(text: "Ageing"),
                Tab(text: "IHB"),
              ],
              indicatorColor: Color(0xffDD2026), // Tab indicator color
              labelColor: Color(0xffDD2026), // Selected tab label color
              unselectedLabelColor: Colors.grey, // Unselected tab label color
              labelPadding: EdgeInsets.zero, // No padding around labels
            ),
            Expanded(
              // Use Expanded instead of fixed height
              child: TabBarView(
                children: [
                  VisitDashboard(),
                  Orders(),
                  // Payments(),
                  // Branding(),
                  // Ageing(),
                  const IHB()
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}


