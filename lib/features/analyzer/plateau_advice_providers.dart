import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import 'plateau_advice_client.dart';

final plateauHttpClientFactoryProvider = Provider<http.Client Function()>(
  (ref) => http.Client.new,
);

final plateauAdviceClientProvider = Provider.autoDispose<PlateauAdviceClient>((
  ref,
) {
  const emulators = bool.fromEnvironment('USE_FIREBASE_EMULATORS');
  const configured = String.fromEnvironment('PLATEAU_PROXY_URL');
  final Uri? endpoint;
  if (emulators && kDebugMode) {
    const explicitHost = String.fromEnvironment('FIREBASE_EMULATOR_HOST');
    const port = int.fromEnvironment(
      'FIREBASE_FUNCTIONS_PORT',
      defaultValue: 5001,
    );
    final host = explicitHost.isNotEmpty
        ? explicitHost
        : defaultTargetPlatform == TargetPlatform.android
        ? '10.0.2.2'
        : '127.0.0.1';
    endpoint = Uri(
      scheme: 'http',
      host: host,
      port: port,
      path: '/${Firebase.app().options.projectId}/europe-west1/explainPlateau',
    );
  } else {
    // Spark MVP: no production endpoint is assumed to have been deployed.
    endpoint = configured.isEmpty ? null : Uri.tryParse(configured);
  }
  return PlateauAdviceClient(
    createHttpClient: ref.watch(plateauHttpClientFactoryProvider),
    endpoint: endpoint,
    allowEmulatorHttp: kDebugMode && emulators,
    idToken: () async {
      final auth = FirebaseAuth.instance;
      final user = auth.currentUser;
      if (user == null) return null;
      final token = await user.getIdToken();
      return auth.currentUser?.uid == user.uid ? token : null;
    },
  );
});
