import 'dart:convert';
import 'package:http/http.dart' as http;

/// Singleton HTTP client wrapper to enable connection pooling (keep-alive)
/// and consistent FastAPI error parsing across all remote data sources.
class ApiClient {
  ApiClient._();

  static final http.Client shared = http.Client();

  /// Parses an error response from FastAPI/REST endpoints into a concise message.
  static Never throwFromResponse(
    http.Response response, {
    String fallbackPrefix = 'Server error',
    String? notFoundMessage,
  }) {
    if (response.statusCode == 404 && notFoundMessage != null) {
      throw Exception(notFoundMessage);
    }

    try {
      final body = jsonDecode(response.body);
      if (body is Map<String, dynamic>) {
        dynamic msg = body['detail'] ?? body['message'] ?? response.reasonPhrase;
        if (msg is List && msg.isNotEmpty) {
          final first = msg.first;
          if (first is Map && first.containsKey('msg')) {
            msg = first['msg'];
          } else {
            msg = first.toString();
          }
        }
        if (msg != null && msg.toString().trim().isNotEmpty) {
          throw Exception(msg.toString());
        }
      }
    } catch (e) {
      if (e is Exception && !e.toString().contains('FormatException')) {
        rethrow;
      }
    }
    throw Exception('$fallbackPrefix (${response.statusCode})');
  }
}
