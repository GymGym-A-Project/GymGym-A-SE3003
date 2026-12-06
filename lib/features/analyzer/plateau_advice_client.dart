import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../data/models/exercise.dart';
import 'plateau_advice.dart';

/// One client per request: closing cancels a timed-out native HTTP operation.
class PlateauAdviceClient {
  PlateauAdviceClient({
    required this.endpoint,
    required this.idToken,
    this.allowEmulatorHttp = false,
    http.Client Function()? createHttpClient,
    this.deadline = const Duration(milliseconds: 4500),
  }) : _createHttpClient = createHttpClient ?? http.Client.new;

  final Uri? endpoint;
  final Future<String?> Function() idToken;
  final bool allowEmulatorHttp;
  final Duration deadline;
  final http.Client Function() _createHttpClient;

  bool get _trustedEndpoint {
    final uri = endpoint;
    if (uri == null ||
        uri.userInfo.isNotEmpty ||
        uri.hasQuery ||
        uri.hasFragment) {
      return false;
    }
    if (uri.scheme == 'https' && uri.host.isNotEmpty) return true;
    return allowEmulatorHttp &&
        uri.scheme == 'http' &&
        {'127.0.0.1', 'localhost', '10.0.2.2', '::1'}.contains(uri.host);
  }

  Future<PlateauAdvice> explain({
    required Map<String, List<PlateauMetric>> exercises,
    required Iterable<String> allowedExerciseIds,
    required List<Exercise> catalog,
  }) async {
    final body = plateauRequest(
      exercises: exercises,
      allowedExerciseIds: allowedExerciseIds,
      catalog: catalog,
    );
    final allowed = (body['allowedExerciseIds'] as List<String>).toSet();
    PlateauAdvice fallback() => PlateauAdvice.fromJson(
      const {},
      catalog: catalog,
      allowedExerciseIds: allowed,
    );
    final encoded = utf8.encode(jsonEncode(body));
    final projected = (body['summary'] as Map)['exercises'] as List;
    if (!_trustedEndpoint ||
        projected.isEmpty ||
        allowed.length < 2 ||
        encoded.length > 32768) {
      return fallback();
    }
    final client = _createHttpClient();
    var cancelled = false;
    Future<PlateauAdvice> request() async {
      final token = await idToken();
      if (cancelled || token == null || token.isEmpty) return fallback();
      final request = http.Request('POST', endpoint!)
        ..followRedirects = false
        ..headers.addAll({
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        })
        ..bodyBytes = encoded;
      final response = await client.send(request);
      if (response.statusCode != 200) return fallback();
      final bytes = <int>[];
      await for (final chunk in response.stream) {
        if (bytes.length + chunk.length > 65536) return fallback();
        bytes.addAll(chunk);
      }
      if (cancelled) return fallback();
      final data = jsonDecode(utf8.decode(bytes));
      if (data is! Map<String, dynamic>) return fallback();
      return PlateauAdvice.fromJson(
        data,
        catalog: catalog,
        allowedExerciseIds: allowed,
      );
    }

    try {
      // Covers token acquisition, connection, headers and the entire body.
      return await request().timeout(deadline);
    } on Exception {
      return fallback();
    } finally {
      cancelled = true;
      client.close();
    }
  }
}
