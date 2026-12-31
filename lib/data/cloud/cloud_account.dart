import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

class CloudAccount {
  static Future<CloudAccount?> open() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return null;
    final FirebaseApp app;
    try {
      app = await Firebase.initializeApp();
    } on FirebaseException catch (error) {
      if (error.code == 'core/no-app' || error.code == 'no-app') return null;
      rethrow;
    }
    final firestore = FirebaseFirestore.instanceFor(app: app);
    firestore.settings = const Settings(persistenceEnabled: false);
    return CloudAccount(FirebaseAuth.instanceFor(app: app), firestore);
  }

  CloudAccount(this.auth, this.firestore);

  final FirebaseAuth auth;
  final FirebaseFirestore firestore;
  final _google = GoogleSignIn.instance;
  late final Future<void> _googleReady = _google.initialize();

  Future<AuthCredential?> _googleCredential() async {
    await _googleReady;
    try {
      final account = await _google.authenticate();
      final token = account.authentication.idToken;
      if (token == null) {
        throw const FormatException('Google did not return an ID token.');
      }
      return GoogleAuthProvider.credential(idToken: token);
    } on GoogleSignInException catch (error) {
      if (error.code == GoogleSignInExceptionCode.canceled) return null;
      rethrow;
    }
  }

  Future<void> signInWithGoogle() async {
    final credential = await _googleCredential();
    if (credential != null) await auth.signInWithCredential(credential);
  }

  Future<void> signOut() async {
    await auth.signOut();
    try {
      await _googleReady;
      await _google.signOut();
    } on Exception {
      // Firebase has already ended the session.
    }
  }

  Future<bool> confirmIdentity(User user, String? password) async {
    final credential = password == null
        ? await _googleCredential()
        : EmailAuthProvider.credential(email: user.email!, password: password);
    if (credential == null) return false;
    await user.reauthenticateWithCredential(credential);
    return true;
  }
}
