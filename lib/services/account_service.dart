import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';

/// Exclusão definitiva de conta (exigência da App Store, diretriz 5.1.1(v)).
class AccountService {
  static final _auth = FirebaseAuth.instance;

  /// Deve espelhar a lista `categoriaValida()` em storage.rules.
  static const categorias = [
    'aviao',
    'hotel',
    'transfer',
    'carro',
    'ingressos',
    'seguro',
  ];

  /// Provedor principal de login do usuário atual
  /// ('password', 'google.com' ou 'apple.com').
  static String? get currentProvider {
    final providers =
        _auth.currentUser?.providerData.map((p) => p.providerId).toList() ??
        [];
    for (final id in ['apple.com', 'google.com', 'password']) {
      if (providers.contains(id)) return id;
    }
    return null;
  }

  /// Reautentica, apaga arquivos, documento do Firestore e a conta.
  ///
  /// [password] é obrigatório quando o login é por e-mail/senha.
  /// Lança [FirebaseAuthException] em caso de falha de autenticação.
  static Future<void> deleteAccount({String? password}) async {
    final user = _auth.currentUser;
    if (user == null) {
      throw FirebaseAuthException(code: 'no-current-user');
    }

    // 1. Reautenticar antes de apagar qualquer dado, para não deixar a conta
    //    sem dados caso o delete() falhe com requires-recent-login.
    String? appleAuthorizationCode;
    final provider = currentProvider;
    switch (provider) {
      case 'password':
        if (password == null || password.isEmpty) {
          throw FirebaseAuthException(code: 'missing-password');
        }
        await user.reauthenticateWithCredential(
          EmailAuthProvider.credential(email: user.email!, password: password),
        );
      case 'google.com':
        final google = GoogleSignIn.instance;
        await google.initialize();
        final account = await google.authenticate();
        await user.reauthenticateWithCredential(
          GoogleAuthProvider.credential(
            idToken: account.authentication.idToken,
          ),
        );
      case 'apple.com':
        final apple = await SignInWithApple.getAppleIDCredential(
          scopes: const [],
        );
        appleAuthorizationCode = apple.authorizationCode;
        await user.reauthenticateWithCredential(
          OAuthProvider('apple.com').credential(
            idToken: apple.identityToken,
            accessToken: apple.authorizationCode,
          ),
        );
    }

    // 2. Apagar arquivos do usuário no Storage, categoria por categoria
    //    (as regras só permitem listar dentro de files/{uid}/{categoria}).
    for (final categoria in categorias) {
      await _deleteFolder(
        FirebaseStorage.instance.ref('files/${user.uid}/$categoria'),
      );
    }

    // 3. Apagar documento do usuário.
    await FirebaseFirestore.instance
        .collection('usuarios')
        .doc(user.uid)
        .delete();

    // 4. Revogar token da Apple (exigido pela Apple para Sign in with Apple).
    if (appleAuthorizationCode != null) {
      try {
        await _auth.revokeTokenWithAuthorizationCode(appleAuthorizationCode);
      } catch (e) {
        debugPrint('Falha ao revogar token Apple: $e');
      }
    }

    // 5. Apagar a conta no Firebase Auth.
    await user.delete();

    if (provider == 'google.com') {
      try {
        await GoogleSignIn.instance.disconnect();
      } catch (_) {}
    }
  }

  static Future<void> _deleteFolder(Reference ref) async {
    final result = await ref.listAll();
    await Future.wait(result.items.map((item) => item.delete()));
  }
}
