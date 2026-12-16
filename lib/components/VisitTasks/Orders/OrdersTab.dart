import 'package:flutter/material.dart';
import 'package:test/components/VisitTasks/Orders/NewOrder.dart';
import 'package:test/components/VisitTasks/Orders/OrderHistory.dart';

class Orders extends StatelessWidget {
  const Orders({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2, // Number of tabs
      child: Scaffold(
        body: Column(
          children: [
            const TabBar(
              indicatorColor: Color(0xffDD2026), // Tab indicator color
              labelColor: Color(0xffDD2026), // Selected tab label color
              unselectedLabelColor: Colors.grey, // Unselected tab label color
              tabs: [
                Tab(text: "New Order"),
                Tab(text: "Order History"),
              ],
            ),
            Expanded(
              child: TabBarView(
                children: [
                  NewOrder(),
                  OrderHistory(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
