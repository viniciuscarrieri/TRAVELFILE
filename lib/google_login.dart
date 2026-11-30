import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:travelfile/services/user_service.dart';

class GoogleAuthController {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final GoogleSignIn googleSignIn = GoogleSignIn.instance;

  Future<User?> signInWithGoogle() async {
    try {
      await googleSignIn.initialize();

      final GoogleSignInAccount googleUser = await googleSignIn.authenticate();

      final GoogleSignInAuthentication googleAuth = googleUser.authentication;
      final AuthCredential credential = GoogleAuthProvider.credential(
        idToken: googleAuth.idToken,
      );

      final UserCredential userCredential = await _auth.signInWithCredential(
        credential,
      );
      final user = userCredential.user;

      if (user != null) {
        // Documento indexado pelo uid do Firebase (não pelo id do Google).
        await UserService.syncSocialUser(
          user: user,
          loginMetodo: 'Google',
          nome: googleUser.displayName,
          email: googleUser.email,
        );
      }
      return user;
    } catch (e) {
      debugPrint('Erro ao autenticar com o Google: $e');
      return null;
    }
  }
}
