import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_native_splash/flutter_native_splash.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:test/components/History/Orders/OrdersHistoryScreen.dart';
import 'package:test/components/History/Visits/VisitsHistoryScreen.dart';
import 'package:test/screens/Dashboard/dashboard.dart';
import 'package:test/screens/EmployeeDetails/user_details.dart';
import 'package:test/screens/Expense/ExpenseForm.dart';
import 'package:test/screens/Expense/Expenses.dart';
import 'package:test/screens/GiftDistribution/GiftDistribution.dart';
import 'package:test/screens/LeaveApplication/LeaveTab.dart';
import 'package:test/screens/Login/otp.dart';
import 'package:test/screens/Login/phone.dart';
import 'package:test/screens/Meetings/Meetings.dart';
import 'package:test/screens/NewCustomerList.dart';
import 'package:test/screens/OfflineOrders/OfflineOrderTabView.dart';
import 'package:test/screens/PrivateModeScreen.dart';
import 'package:test/screens/Team/MemberTabView.dart';
import 'package:test/screens/Visits/Customer/visitForm.dart';
import 'package:test/screens/Visits/Visit.dart';
import 'package:test/screens/PJP/addPjp.dart';
import 'package:test/screens/PJP/addPJPBlockwise.dart';
import 'package:test/screens/attendance.dart';
import 'package:test/screens/myPerformance.dart';
import 'package:test/screens/PJP/pjp.dart';
import 'package:test/screens/privateVehicleScreen.dart';
import 'package:test/screens/Help/HelpScreen.dart';
import 'package:test/screens/Help/ai_chat_modal.dart';
import 'package:test/screens/Scheme/SchemeScreen.dart';
import 'package:provider/provider.dart';
import 'package:test/providers/visit_provider.dart';
import 'package:test/services/location_tracking_service.dart';

void main() async {
  WidgetsBinding widgetsBinding = WidgetsFlutterBinding.ensureInitialized();
  FlutterNativeSplash.preserve(widgetsBinding: widgetsBinding);

  try {
    final ByteData certData =
        await rootBundle.load('assets/certs/RapidSSLG5.pem');
    SecurityContext.defaultContext.setTrustedCertificatesBytes(
      certData.buffer.asUint8List(),
    );
  } catch (e) {
    debugPrint('Failed to load trusted certificate: $e');
  }

  await Future.delayed(const Duration(seconds: 1));

  const storage = FlutterSecureStorage();
  String? userId;
  String? token;

  try {
    userId = await storage.read(key: 'user_id');
    token = await storage.read(key: 'token');
  } catch (e) {
    // Corrupted/restored EncryptedSharedPreferences after install or backup restore
    debugPrint('SecureStorage read failed, clearing stale data: $e');
    try {
      await storage.deleteAll();
    } catch (_) {}
    userId = null;
    token = null;
  }

  if (userId != null && userId.isNotEmpty) {
    try {
      await initializeBackgroundService(userId);
    } catch (e) {
      debugPrint('Failed to initialize background service: $e');
    }
  }

  FlutterNativeSplash.remove();

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => VisitProvider()),
      ],
      child: MyApp(userId: userId, token: token),
    ),
  );
}

class MyApp extends StatelessWidget {
  final String? userId;
  final String? token;

  const MyApp({super.key, this.userId, this.token});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        primaryColor: const Color.fromARGB(255, 221, 32, 38),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color.fromARGB(255, 221, 32, 38),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color.fromARGB(255, 221, 32, 38),
            foregroundColor: Colors.white,
          ),
        ),
      ),
      home: userId != null && token != null
          ? const DashboardScreen()
          : const MyPhone(),
      routes: {
        'phone': (context) => const MyPhone(),
        'otp': (context) => const MyOtp(),
        'Dashboard': (context) => const DashboardScreen(),
        'DutyStart': (context) => const PrivateVehicleScreen(),
        'Pjp': (context) => const Pjp(),
        'addPjp': (context) => const AddPjp(),
        'AddPJPBlockwise': (context) => const AddPJPBlockwise(),
        'MyTeam': (context) => const MemberTabView(),
        'Visit': (context) => VisitMain(),
        'visitForm': (context) => VisitForm(),
        'MyPerformance': (context) => const Myperformance(),
        'Attendance': (context) => AttendanceScreen(),
        'Expenses': (context) => Expenses(),
        'Apply Leave': (context) => LeaveTab(),
        'GiftDistribution': (context) => const GiftDistributionScreen(),
        'OfflineOrderTabView': (context) => const OfflineOrderTabView(),
        'ExpenseForm': (context) => ExpenseForm(),
        'NewCustomerList': (context) => NewCustomerList(),
        'UserDetails': (context) {
          final String userId =
              ModalRoute.of(context)?.settings.arguments as String;
          return UserDetails(userId: userId);
        },
        'PrivateModeScreen': (context) => const PrivateModeScreen(),
        // Added new routes for history screens
        'OrdersHistory': (context) => const OrdersHistoryScreen(),
        'VisitsHistory': (context) => const VisitsHistoryScreen(),
        'Meetings': (context) => const Meetings(),
        'Help': (context) => const HelpScreen(),
        'AIChat': (context) => const AIChatModal(),
        'Scheme': (context) => const SchemeScreen(),
      },
    );
  }
}

