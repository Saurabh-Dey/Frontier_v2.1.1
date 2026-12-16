import 'package:flutter/material.dart';
import 'my_orders_tab.dart';
import 'team_orders_tab.dart';

class OrdersHistoryScreen extends StatelessWidget {
  const OrdersHistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    const Color themeColor = Color(0xffDD2026);

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          elevation: 0,
          backgroundColor: themeColor,
          centerTitle: true,
          title: const Text(
            'Orders',
            style: TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.5,
            ),
          ),
          iconTheme: const IconThemeData(color: Colors.white),
          bottom: const TabBar(
            indicatorColor: Colors.white,
            indicatorWeight: 3,
            indicatorSize: TabBarIndicatorSize.label,
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            dividerColor: Colors.transparent,
            tabs: [
              Tab(
                icon: Icon(Icons.shopping_bag_outlined),
                text: 'My Orders',
              ),
              Tab(
                icon: Icon(Icons.groups_outlined),
                text: 'Team Orders',
              ),
            ],
          ),
        ),
        body: const TabBarView(
          children: [
            MyOrdersTab(),
            TeamOrdersTab(),
          ],
        ),
      ),
    );
  }
}
