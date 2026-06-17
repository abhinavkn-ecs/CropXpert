class AppConfig {
  /// Turn this on after you have created a Firebase project,
  /// added the Android app, and configured `google-services.json`.
  static const bool enableFirebaseJobs = true;

  /// When true, the AI assistant will try to read job listings
  /// from Firestore and use them as context.
  static const bool enableAiJobContext = true;
}
