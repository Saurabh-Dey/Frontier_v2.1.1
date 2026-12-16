import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'GiftTab.dart';
import 'LeadCollectionTab.dart';

class MoreActivity extends StatelessWidget {
  final int meetingId;
  final int attendiesId;
  final int attUserId;

  const MoreActivity({
    super.key,
    required this.meetingId,
    required this.attendiesId,
    required this.attUserId,
  });

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(CupertinoIcons.back, color: Colors.white),
            onPressed: () => Navigator.of(context).pop(),
          ),
          title: const Text(
            'More Options',
            style: TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.3,
            ),
          ),
          backgroundColor: const Color(0xFFDD2026),
          foregroundColor: Colors.white,
          centerTitle: true,
          elevation: 0,
          iconTheme: const IconThemeData(color: Colors.white),
          bottom: const TabBar(
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            indicatorColor: Colors.white,
            tabs: [
              Tab(text: 'Lead Collection'),
              Tab(text: 'Gift'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            LeadCollectionTab(
              meetingId: meetingId,
              attendiesId: attendiesId,
              attUserId: attUserId,
            ),
            GiftTab(
              meetingId: meetingId,
              attendiesId: attendiesId,
            ),
          ],
        ),
      ),
    );
  }
}
