import 'package:google_generative_ai/google_generative_ai.dart';

void main() async {
  final apiKey = 'AIzaSyAZUt92esCqjOODNAFYiMxikOubWG8UNq4';
  
  final modelStr = 'gemini-pro';
  final model = GenerativeModel(
    model: modelStr,
    apiKey: apiKey,
  );

  try {
    final response = await model.generateContent([
      Content.text('Hello')
    ]);
    print('Success with $modelStr: ${response.text}');
  } catch (e) {
    print('Error with $modelStr: $e');
  }
}
