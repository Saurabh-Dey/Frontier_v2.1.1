import 'package:google_generative_ai/google_generative_ai.dart';

void main() async {
  final apiKey = 'AIzaSyAZUt92esCqjOODNAFYiMxikOubWG8UNq4';
  
  final model = GenerativeModel(
    model: 'gemini-2.5-flash',
    apiKey: apiKey,
    systemInstruction: Content.system('You are the Frontier app assistant. Always answer briefly.'),
  );

  try {
    final chat = model.startChat();
    final response = await chat.sendMessage(Content.text('How to start duty?'));
    print('Response: ${response.text}');
  } catch (e) {
    print('Error: $e');
  }
}
