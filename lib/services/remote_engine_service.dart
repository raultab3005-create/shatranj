import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../config.dart';

/// Talks to the Shatranj Stockfish server (see /server). Because the engine
/// lives on the server, the app bundles no GPL code and stays closed-source.
///
/// Returns {'from','to', optional 'promotion'} or null if the server is not
/// configured / unreachable — callers then fall back to the on-device engine,
/// so the app still works offline.
class RemoteEngineService {
  static Future<Map<String, String>?> bestMove(
    String fen, {
    int movetimeMs = 1500,
  }) async {
    if (!AppConfig.hasRemoteEngine) return null;
    try {
      final uri = Uri.parse('${AppConfig.engineBaseUrl}/bestmove');
      final resp = await http
          .post(
            uri,
            headers: {
              'content-type': 'application/json',
              if (AppConfig.engineApiKey.isNotEmpty)
                'x-api-key': AppConfig.engineApiKey,
            },
            body: jsonEncode({'fen': fen, 'movetimeMs': movetimeMs}),
          )
          .timeout(Duration(milliseconds: movetimeMs + 6000));

      if (resp.statusCode != 200) return null;
      final data = jsonDecode(resp.body) as Map<String, dynamic>;
      final from = data['from'] as String?;
      final to = data['to'] as String?;
      if (from == null || to == null) return null;
      return {
        'from': from,
        'to': to,
        if (data['promotion'] != null) 'promotion': data['promotion'] as String,
      };
    } catch (_) {
      return null; // offline / timeout / bad response -> fall back to Dart AI
    }
  }
}
