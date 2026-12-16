import 'dart:async';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MaterialApp(
    debugShowCheckedModeBanner: false,
    home: SslTestScreen(),
  ));
}

class SslTestScreen extends StatefulWidget {
  const SslTestScreen({super.key});

  @override
  State<SslTestScreen> createState() => _SslTestScreenState();
}

class _SslTestScreenState extends State<SslTestScreen> {
  String _output = 'Running SSL test...';
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _runTest();
  }

  Future<void> _runTest() async {
    setState(() {
      _loading = true;
      _output = 'Testing https://elegantsteels.in/api/test ...';
    });
    print('=== SSL TEST STARTED ===');

    try {
      final response = await http
          .get(Uri.parse('https://elegantsteels.in/api/test'))
          .timeout(const Duration(seconds: 15));

      final result =
          'Status: ${response.statusCode}\n\nResponse:\n${response.body}';
      print(result);
      if (mounted) {
        setState(() {
          _output = result;
          _loading = false;
        });
      }
    } catch (e, stackTrace) {
      final err =
          'ERROR TYPE: ${e.runtimeType}\n\nERROR:\n$e\n\nSTACK TRACE:\n$stackTrace';
      print(err);
      if (mounted) {
        setState(() {
          _output = err;
          _loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('SSL Test')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            if (_loading) const LinearProgressIndicator(),
            const SizedBox(height: 12),
            Expanded(
              child: SingleChildScrollView(
                child: SelectableText(_output),
              ),
            ),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: _loading ? null : _runTest,
              child: const Text('Re-run SSL Test'),
            ),
          ],
        ),
      ),
    );
  }
}