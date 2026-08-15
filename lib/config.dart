/// App configuration.
///
/// The Grandmaster engine (Stockfish) runs on YOUR server, not in the app, so
/// the app ships no GPL code and can stay closed-source. Point [engineBaseUrl]
/// at your deployed server and set the matching [engineApiKey].
///
/// You can override these at build time without editing the file:
///   flutter run --dart-define=ENGINE_URL=https://your-host --dart-define=ENGINE_KEY=secret
class AppConfig {
  static const String engineBaseUrl = String.fromEnvironment(
    'ENGINE_URL',
    defaultValue: '', // e.g. https://shatranj-engine.onrender.com
  );

  static const String engineApiKey = String.fromEnvironment(
    'ENGINE_KEY',
    defaultValue: '',
  );

  /// Whether a remote engine is configured. If false, Grandmaster falls back to
  /// the on-device Dart engine automatically.
  static bool get hasRemoteEngine => engineBaseUrl.isNotEmpty;
}
