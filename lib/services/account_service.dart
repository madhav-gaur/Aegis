import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

class AccountService {
  AccountService({FirebaseAuth? auth, FirebaseFirestore? firestore})
    : _auth = auth ?? FirebaseAuth.instance,
      _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;

  Future<void> deleteAccount({String? password}) async {
    final user = _auth.currentUser;
    if (user == null || user.email == null) {
      throw StateError('Sign in again before deleting your account.');
    }

    final providers = user.providerData.map((info) => info.providerId).toSet();
    AuthCredential credential;
    if (providers.contains(EmailAuthProvider.PROVIDER_ID)) {
      if (password == null || password.isEmpty) {
        throw StateError('Enter your password to confirm account deletion.');
      }
      credential = EmailAuthProvider.credential(
        email: user.email!,
        password: password,
      );
    } else if (providers.contains(GoogleAuthProvider.PROVIDER_ID)) {
      final googleSignIn = GoogleSignIn();
      await googleSignIn.signOut();
      final googleUser = await googleSignIn.signIn();
      if (googleUser == null) {
        throw StateError('Google account verification was cancelled.');
      }
      final googleAuth = await googleUser.authentication;
      credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );
    } else {
      throw StateError('This sign-in method cannot reverify your account.');
    }

    await user.reauthenticateWithCredential(credential);

    final userDoc = _firestore.collection('users').doc(user.uid);
    for (final collectionName in ['alerts', 'contacts', 'mobile-contacts']) {
      final documents = await userDoc.collection(collectionName).get();
      for (var start = 0; start < documents.docs.length; start += 400) {
        final batch = _firestore.batch();
        for (final document in documents.docs.skip(start).take(400)) {
          batch.delete(document.reference);
        }
        await batch.commit();
      }
    }

    await userDoc.delete();
    await user.delete();
  }
}
