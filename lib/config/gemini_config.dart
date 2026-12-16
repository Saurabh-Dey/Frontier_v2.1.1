class GeminiConfig {
  // Can be overridden at build time using:
  // flutter run --dart-define=GEMINI_API_KEY=your_key_here
  static const String _defaultApiKey = 'AIzaSyAZUt92esCqjOODNAFYiMxikOubWG8UNq4';

  static const String apiKey = String.fromEnvironment(
    'GEMINI_API_KEY',
    defaultValue: _defaultApiKey,
  );

  static const String primaryModel = 'gemini-2.5-flash';
  static const String fallbackModel = 'gemini-flash-latest';
}

