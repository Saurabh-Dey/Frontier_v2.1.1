import 'package:flutter/material.dart';
import 'package:test/screens/Visits/IHB/IHBDetailsForm.dart';
import 'ihb_history.dart';

class IHBTabView extends StatefulWidget {
  const IHBTabView({super.key});

  @override
  _IHBTabViewState createState() => _IHBTabViewState();
}

class _IHBTabViewState extends State<IHBTabView>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  // Public method to switch to History tab
  void switchToHistoryTab() {
    _tabController.animateTo(0); // 0 = History tab index
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        TabBar(
          controller: _tabController,
          indicatorColor: const Color(0xffDD2026),
          labelColor: const Color(0xffDD2026),
          unselectedLabelColor: Colors.grey,
          tabs: const [
            Tab(text: 'IHB History'),
            Tab(text: 'IHB Details'),
          ],
        ),
        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: [
              IHBHistory(),
              IHBDetailsForm(onSuccess: switchToHistoryTab),
            ],
          ),
        ),
      ],
    );
  }
}
