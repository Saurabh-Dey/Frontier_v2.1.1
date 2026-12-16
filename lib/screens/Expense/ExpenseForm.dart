import 'package:flutter/material.dart';
import 'package:test/screens/Expense/food_expense_form.dart';
import 'package:test/screens/Expense/other_expense_form.dart';
import 'package:test/screens/Expense/traveling_expense_form.dart';

class ExpenseForm extends StatefulWidget {
  const ExpenseForm({super.key});

  @override
  State<ExpenseForm> createState() => _ExpenseFormState();
}

class _ExpenseFormState extends State<ExpenseForm>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: const Color(0xffDD2026),
          centerTitle: true,
          iconTheme: const IconThemeData(color: Colors.white),
          title: const Text(
            'Expense',
            style: TextStyle(color: Colors.white, letterSpacing: 0.3,fontWeight: FontWeight.w600, fontSize: 16),
          ),
          bottom: TabBar(
            indicatorColor:
                Colors.white, // Set the active tab indicator color to orange
            labelColor:
                Colors.white, // Change the label color of active tab to orange
            unselectedLabelColor:
                Colors.white70, // Change the unselected tab label color
            controller: _tabController,

            tabs: const [
              Tab(text: 'Traveling', icon: Icon(Icons.directions_car)),
              Tab(text: 'Food', icon: Icon(Icons.fastfood_rounded)),
              Tab(text: 'Others', icon: Icon(Icons.card_giftcard)),
            ],
          ),
        ),
        body: TabBarView(
          controller: _tabController,
          children: [
            TravelingExpenseForm(),
            FoodExpenseForm(),
            OtherExpenseForm(),
          ],
        ),
      ),
    );
  }
}
