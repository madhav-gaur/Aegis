import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  Future<UserCredential> signup({
    required String name,
    required String email,
    required String password,
    required String phoneNumber,
  }) async {
    final credential = await _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    final user = credential.user;
    if (user == null || user.email == null) {
      throw StateError('Firebase did not return the newly created user.');
    }

    await _firestore.collection('users').doc(user.uid).set({
      'uid': user.uid,
      'name': name.trim(),
      'email': user.email,
      'phoneNumber': phoneNumber.trim(),
    });
    return credential;
  }

  Future<UserCredential> signin({
    required String email,
    required String password,
  }) {
    return _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
  }

  Future<UserCredential?> signInWithGoogle() async {
    final googleSignIn = GoogleSignIn();
    await googleSignIn.signOut();
    final googleUser = await googleSignIn.signIn();
    if (googleUser == null) return null;

    final googleAuth = await googleUser.authentication;
    final credential = GoogleAuthProvider.credential(
      accessToken: googleAuth.accessToken,
      idToken: googleAuth.idToken,
    );
    final userCredential = await _auth.signInWithCredential(credential);
    final user = userCredential.user;
    if (user != null) {
      final profile = _firestore.collection('users').doc(user.uid);
      final snapshot = await profile.get();
      if (!snapshot.exists) {
        final email = user.email ?? '';
        final displayName = user.displayName?.trim() ?? '';
        final emailName = email.split('@').first;
        await profile.set({
          'uid': user.uid,
          'name': displayName.length >= 2
              ? displayName
              : emailName.length >= 2
              ? emailName
              : 'Google user',
          'email': email,
          'phoneNumber': user.phoneNumber ?? '',
        });
      }
    }
    return userCredential;
  }
}
