import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:travelfile/app_widget.dart';
import 'package:travelfile/firebase_options.dart';
import 'package:firebase_app_check/firebase_app_check.dart';

import 'package:provider/provider.dart';
import 'package:travelfile/providers.dart';

/// Token de debug do App Check, injetado via
/// `--dart-define-from-file=app_check_debug.json` (arquivo fora do git).
/// Se vazio, o SDK gera um token aleatório e o imprime no log.
String? get _appCheckDebugToken {
  const token = String.fromEnvironment('APP_CHECK_DEBUG_TOKEN');
  return token.isEmpty ? null : token;
}

main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  // Uma única ativação: chamadas repetidas sobrescrevem a configuração anterior.
  // Em debug usa o provider de debug (registre o token no Console do Firebase).
  await FirebaseAppCheck.instance.activate(
    providerWeb: ReCaptchaV3Provider(
      '6Lfq2v0lAAAAAEE1Xk4g7q5x8r9a1j4nqz0e2f8g',
    ),
    providerAndroid: kDebugMode
        ? AndroidDebugProvider(debugToken: _appCheckDebugToken)
        : const AndroidPlayIntegrityProvider(),
    providerApple: kDebugMode
        ? AppleDebugProvider(debugToken: _appCheckDebugToken)
        : const AppleDeviceCheckProvider(),
  );

  runApp(
    MultiProvider(
      providers: providers,
      child: const AppWidget(),
    ),
  );
}
