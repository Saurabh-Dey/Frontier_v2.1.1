import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:syncfusion_flutter_gauges/gauges.dart';
import 'package:shimmer/shimmer.dart';
import 'package:test/config/url.dart';

class Achievements extends StatefulWidget {
  const Achievements({super.key});

  @override
  State<Achievements> createState() => _AchievementsState();
}

class _AchievementsState extends State<Achievements> {
  final _storage = const FlutterSecureStorage();
  double achievementValue = 0.0;
  String achievementLabel = '';
  Color labelColor = Colors.grey;
  bool isLoading = true;
  double goalValue = 0.0;
  String monthName = '';
  String errorMessage = '';

  @override
  void initState() {
    super.initState();
    _fetchAchievementData();
  }

  // Helper method to safely parse values to double
  double _parseToDouble(dynamic value) {
    if (value == null) return 0.0;
    if (value is int) return value.toDouble();
    if (value is double) return value;
    if (value is String) {
      try {
        return double.parse(value);
      } catch (e) {
        print("Error parsing string to double: $e");
        return 0.0;
      }
    }
    return 0.0;
  }

  Future<void> _fetchAchievementData() async {
    try {
      final token = await _storage.read(key: 'token');
      final userId = await _storage.read(key: 'user_id');

      if (token == null || userId == null) {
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
        body: jsonEncode({'user_id': userId}),
      );

      final data = jsonDecode(response.body);
      print("RESPONSE ACH $data");

      if (response.statusCode == 200) {
        if (data['success'] == true) {
          // Use safe parsing for numeric values that might be strings
          final achievement = _parseToDouble(data['data']['achivment']);
          final monthName = data['data']['month_name'] ?? '';
          final goal = _parseToDouble(data['data']['goal']);

          setState(() {
            achievementValue = achievement;
            goalValue = goal;
            // monthName = monthName;
            errorMessage = '';

            // Calculate achievement percentage safely (avoid division by zero)
            double achievementPercentage =
                goalValue > 0 ? (achievement / goalValue) * 100 : 0;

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

            isLoading = false;
          });
        } else {
          // Handle the case where success is false
          setState(() {
            errorMessage = data['message'] ?? "Failed to fetch data";
            isLoading = false;
          });
        }
      } else {
        throw Exception("HTTP Error: ${response.statusCode}");
      }
    } catch (e) {
      setState(() {
        achievementValue = 0.0;
        goalValue = 0.0;
        errorMessage = "Error fetching data. Please try again later.";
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
            color: Colors.white,
          ),
          const SizedBox(height: 16),
          Container(
            width: 200,
            height: 20,
            color: Colors.white,
          ),
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.fromLTRB(0, 0, 0, 18),
            child: Container(
              width: 320,
              height: 130,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorMessage() {
    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Text(
        errorMessage,
        textAlign: TextAlign.center,
        style: const TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.bold,
          color: Colors.red,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Colors.white,
      elevation: 5,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(15),
      ),
      margin: const EdgeInsets.fromLTRB(16.0, 10.0, 16.0, 5.0),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16.0, 10.0, 16.0, 0.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Achievement for ${monthName.isNotEmpty ? monthName : "Current Month"}',
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Colors.black,
              ),
            ),
            const SizedBox(height: 16),
            if (isLoading)
              _buildShimmerLoader()
            else if (errorMessage.isNotEmpty)
              _buildErrorMessage()
            else
              SizedBox(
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
                        thickness: 35,
                        color: Colors.grey.shade300,
                        cornerStyle: CornerStyle.bothCurve,
                      ),
                      ranges: [
                        GaugeRange(
                          startValue: 0,
                          endValue: 30,
                          color: Colors.red,
                          startWidth: 25,
                          endWidth: 25,
                        ),
                        GaugeRange(
                          startValue: 30,
                          endValue: 70,
                          color: Colors.orange,
                          startWidth: 25,
                          endWidth: 25,
                        ),
                        GaugeRange(
                          startValue: 70,
                          endValue: 100,
                          color: Colors.green,
                          startWidth: 25,
                          endWidth: 25,
                        ),
                      ],
                      pointers: [
                        NeedlePointer(
                          value: goalValue > 0
                              ? (achievementValue / goalValue) * 100
                              : 0,
                          needleLength: 0.9,
                          needleColor: Colors.black,
                          needleEndWidth: 6,
                          knobStyle: const KnobStyle(
                            color: Colors.blue,
                            borderWidth: 4,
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
                                  fontSize: 24,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.black,
                                ),
                              ),
                              Text(
                                achievementLabel,
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  color: labelColor,
                                ),
                              ),
                              Text(
                                'Target: ${goalValue.toInt()}',
                                style: const TextStyle(
                                  fontSize: 16,
                                  color: Colors.grey,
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
}
