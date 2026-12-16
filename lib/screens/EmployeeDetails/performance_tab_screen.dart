import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:syncfusion_flutter_gauges/gauges.dart';
import 'package:shimmer/shimmer.dart';
import 'package:test/config/url.dart';

class PerformanceTabScreen extends StatefulWidget {
  final Map<String, dynamic>? userData;

  const PerformanceTabScreen({Key? key, required this.userData})
      : super(key: key);

  @override
  _PerformanceTabScreenState createState() => _PerformanceTabScreenState();
}

class _PerformanceTabScreenState extends State<PerformanceTabScreen> {
  final _storage = const FlutterSecureStorage();
  double achievementValue = 0.0;
  String achievementLabel = '';
  Color labelColor = Colors.grey;
  bool isLoading = true;
  double goalValue = 0.0;
  String monthName = '';

  // Sales goal variables
  double salesAchievementValue = 0.0;
  double salesGoalValue = 0.0;
  String salesAchievementLabel = '';
  Color salesLabelColor = Colors.grey;

  @override
  void initState() {
    super.initState();
    _fetchAchievementData();
  }

  Future<void> _fetchAchievementData() async {
    try {
      final token = await _storage.read(key: 'token');
      String empId = widget.userData?['emp_id'].toString() ?? '';

      if (token == null) {
        throw Exception("Token or User ID not found");
      }

      final url = Uri.parse("$baseUrl/target-analysis");
      final response = await http.post(
        url,
        headers: {
          'X-App-Version': '2.1.1',
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({'user_id': empId}),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        print("RESPONSE ACh $data");
        if (data['success'] == true) {
          final achievement = data['data']['achivment'].toDouble();
          final month_name = data['data']['month_name'];
          final goal = data['data']['goal'].toDouble();
          final salesAchievement = data['data']['salesAchivment'].toDouble();
          final salesGoal = data['data']['salesGoal'].toDouble();

          setState(() {
            achievementValue = achievement;
            goalValue = goal;
            monthName = month_name;
            salesAchievementValue = salesAchievement;
            salesGoalValue = salesGoal;

            // Calculate achievement percentage for main goal
            double achievementPercentage = (achievement / goalValue) * 100;
            if (achievementPercentage <= 30) {
              achievementLabel = "Bad";
              labelColor = Colors.red;
            } else if (achievementPercentage <= 70) {
              achievementLabel = "Good";
              labelColor = Colors.orange;
            } else {
              achievementLabel = "Excellent";
              labelColor = Colors.green;
            }

            // Calculate achievement percentage for sales goal
            double salesAchievementPercentage =
                (salesAchievement / salesGoalValue) * 100;
            if (salesAchievementPercentage <= 30) {
              salesAchievementLabel = "Bad";
              salesLabelColor = Colors.red;
            } else if (salesAchievementPercentage <= 70) {
              salesAchievementLabel = "Good";
              salesLabelColor = Colors.orange;
            } else {
              salesAchievementLabel = "Excellent";
              salesLabelColor = Colors.green;
            }

            isLoading = false;
          });
        } else {
          throw Exception("Failed to fetch data");
        }
      } else {
        throw Exception("HTTP Error: ${response.statusCode}");
      }
    } catch (e) {
      setState(() {
        achievementValue = 0.0;
        goalValue = 0.0;
        achievementLabel = "Error";
        labelColor = Colors.grey;
        salesAchievementValue = 0.0;
        salesGoalValue = 0.0;
        salesAchievementLabel = "Error";
        salesLabelColor = Colors.grey;
        isLoading = false;
      });
      print("Error fetching data: $e");
    }
  }

  Widget _buildShimmerLoader() {
    return Shimmer.fromColors(
      baseColor: Colors.grey.shade300,
      highlightColor: Colors.grey.shade100,
      child: Column(
        children: [
          Container(
            width: double.infinity,
            height: 20,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          const SizedBox(height: 16),
          Container(
            width: 200,
            height: 20,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            height: 130,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          const SizedBox(height: 16),
          Container(
            width: 200,
            height: 20,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            height: 130,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGaugeComponent({
    required String title,
    required double achievementValue,
    required double goalValue,
    required String achievementLabel,
    required Color labelColor,
    required IconData icon,
  }) {
    return Card(
      color: Colors.white,
      elevation: 2,
      shadowColor: Colors.black12,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      margin: const EdgeInsets.fromLTRB(16, 10, 16, 5),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Title with accent bar
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 3,
                  height: 14,
                  decoration: BoxDecoration(
                    color: const Color(0xFFDD2026),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(width: 8),
                Icon(icon, size: 18, color: const Color(0xFFDD2026)),
                const SizedBox(width: 6),
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: Colors.black87,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            (goalValue == 0.0 && achievementValue == 0.0)
                ? Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      children: [
                        Icon(Icons.info_outline,
                            size: 36, color: Colors.grey[400]),
                        const SizedBox(height: 10),
                        Text(
                          "No target has been set yet.\nPlease contact your coordinator.",
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: Colors.grey.shade600,
                          ),
                        ),
                      ],
                    ),
                  )
                : SizedBox(
                    height: 220,
                    width: 320,
                    child: SfRadialGauge(
                      axes: [
                        RadialAxis(
                          minimum: 0,
                          maximum: 100,
                          startAngle: 180,
                          endAngle: 0,
                          showLabels: false,
                          showTicks: false,
                          radiusFactor: 0.9,
                          axisLineStyle: AxisLineStyle(
                            thickness: 30,
                            color: Colors.grey.shade200,
                            cornerStyle: CornerStyle.bothCurve,
                          ),
                          ranges: [
                            GaugeRange(
                              startValue: 0,
                              endValue: 30,
                              color: const Color(0xFFF44336),
                              startWidth: 22,
                              endWidth: 22,
                            ),
                            GaugeRange(
                              startValue: 30,
                              endValue: 70,
                              color: Colors.orange,
                              startWidth: 22,
                              endWidth: 22,
                            ),
                            GaugeRange(
                              startValue: 70,
                              endValue: 100,
                              color: const Color(0xff8bc34a),
                              startWidth: 22,
                              endWidth: 22,
                            ),
                          ],
                          pointers: [
                            NeedlePointer(
                              value: (achievementValue / goalValue) * 100,
                              needleLength: 0.9,
                              needleColor: Colors.black87,
                              needleEndWidth: 5,
                              knobStyle: const KnobStyle(
                                color: Color(0xFFDD2026),
                                borderWidth: 3,
                                borderColor: Colors.white,
                              ),
                              enableAnimation: true,
                              animationDuration: 2000,
                            ),
                          ],
                          annotations: [
                            GaugeAnnotation(
                              widget: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    '${achievementValue.toInt()}',
                                    style: const TextStyle(
                                      fontSize: 22,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.black87,
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: labelColor.withValues(alpha: 0.1),
                                      borderRadius:
                                          BorderRadius.circular(20),
                                      border: Border.all(
                                        color:
                                            labelColor.withValues(alpha: 0.4),
                                      ),
                                    ),
                                    child: Text(
                                      achievementLabel,
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: labelColor,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Target: ${goalValue.toInt()}',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: Colors.grey.shade500,
                                    ),
                                  ),
                                ],
                              ),
                              angle: 270,
                              positionFactor: 0.1,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade50,
      body: isLoading
          ? Padding(
              padding: const EdgeInsets.all(16),
              child: _buildShimmerLoader(),
            )
          : SingleChildScrollView(
              child: Column(
                children: [
                  // Main Achievement Component
                  _buildGaugeComponent(
                    title: 'Visit Achievement for $monthName',
                    achievementValue: achievementValue,
                    goalValue: goalValue,
                    achievementLabel: achievementLabel,
                    labelColor: labelColor,
                    icon: Icons.directions_walk_outlined,
                  ),

                  // Sales Achievement Component
                  _buildGaugeComponent(
                    title: 'Sales Achievement for $monthName',
                    achievementValue: salesAchievementValue,
                    goalValue: salesGoalValue,
                    achievementLabel: salesAchievementLabel,
                    labelColor: salesLabelColor,
                    icon: Icons.trending_up_outlined,
                  ),
                  const SizedBox(height: 8),
                ],
              ),
            ),
    );
  }
}
