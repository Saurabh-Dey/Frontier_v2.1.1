import 'package:flutter/material.dart';
import 'package:test/screens/OfflineOrders/offline_orders_history.dart';
import 'package:test/screens/OfflineOrders/offline_orders_tab.dart';

class OfflineOrderTabView extends StatelessWidget {
  const OfflineOrderTabView({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2, // number of tabs
      child: Scaffold(
        appBar: AppBar(
          title: const Text(
            'Remote Orders',
            style: TextStyle(color: Colors.white, letterSpacing: 0.3,fontWeight: FontWeight.w600, fontSize: 16),
          ),
          backgroundColor: const Color(0xffDD2026),
          centerTitle: true,
          elevation: 0,
          iconTheme: const IconThemeData(color: Colors.white),
          bottom: const TabBar(
            indicatorColor: Colors.white,
            labelColor: Colors.white, // active tab color
            unselectedLabelColor: Colors.white70, // inactive tab color
            tabs: [
              Tab(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.list_alt),
                    SizedBox(width: 6),
                    Text("Orders"),
                  ],
                ),
              ),
              Tab(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.history),
                    SizedBox(width: 6),
                    Text("History"),
                  ],
                ),
              ),
            ],
          ),
        ),
        body: const TabBarView(
          children: [
            OfflineOrdersTab(),
            OfflineOrdersHistory(),
          ],
        ),
      ),
    );
  }
}
