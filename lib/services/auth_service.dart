import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/services.dart';
import 'package:google_sign_in/google_sign_in.dart';

/// Thrown when Google sign in finds an existing email and
/// password account for the same email. The app must sign in
/// with the password once, then link the Google account to it,
/// so one Firebase user ends up with both sign in methods.
/// Carries the email so the UI can prefill the sign in form.
class GoogleLinkNeededException implements Exception {
  GoogleLinkNeededException(this.email);

  final String? email;
}

/// An error with a plain message for the user, for cases the
/// Firebase error codes do not cover. PlainError returns the
/// message as is.
class AuthMessageException implements Exception {
  AuthMessageException(this.message);

  final String message;
}

/// Auth service: email and password, phone sign in and Google sign in.
/// Phone verification uses Firebase Auth. No custom backend.
class AuthService {
  AuthService({FirebaseAuth? auth}) : _auth = auth;

  /// Web OAuth client for this Firebase project, shared by the
  /// user and admin apps. Passed as serverClientId so the native
  /// Google sign in requests an ID token. Without it the plugin
  /// falls back to the default_web_client_id string resource,
  /// which does not exist in the APK because the google-services
  /// Gradle plugin is not applied. With neither, sign in opens
  /// the account picker and then fails with no token. This is a
  /// public client identifier, not a secret.
  static const String _webClientId =
      '987289079284-50u9u48eanvlama6bqvlffm3sd3cqiph.apps.googleusercontent.com';

  /// Google sign in wired to the project web client, so the
  /// native side always requests an ID token.
  GoogleSignIn _googleSignIn() =>
      GoogleSignIn(serverClientId: _webClientId);

  // Nullable on purpose: tests subclass AuthService and override the
  // stream and methods below, so FirebaseAuth.instance is never
  // touched when no real auth object is passed in.
  final FirebaseAuth? _auth;

  FirebaseAuth get _firebaseAuth => _auth ?? FirebaseAuth.instance;

  /// Google credential kept when sign in found an existing email
  /// account for the same email. Linked to that account right
  /// after the password sign in, through
  /// linkPendingGoogleCredential. Null when nothing is pending.
  OAuthCredential? _pendingGoogleCredential;

  /// Email the pending Google credential belongs to.
  String? _pendingLinkEmail;

  /// True when a Google sign in is waiting to be linked to the
  /// account that just signed in with a password.
  bool get hasPendingGoogleLink => _pendingGoogleCredential != null;

  /// Email the pending Google link belongs to, or null.
  String? get pendingLinkEmail => _pendingLinkEmail;

  Stream<User?> get userChanges => _firebaseAuth.authStateChanges();

  /// True when a user is signed in, false otherwise.
  Stream<bool> get signedIn =>
      userChanges.map((User? user) => user != null);

  User? get currentUser => _firebaseAuth.currentUser;

  /// Signed in user id and email, or null. Separate getters so
  /// tests can override them without building a fake Firebase
  /// User object.
  String? get currentUserId => _firebaseAuth.currentUser?.uid;

  String? get currentUserEmail => _firebaseAuth.currentUser?.email;

  /// True when the signed in account has Google linked as a
  /// sign in method.
  bool get currentUserHasGoogleProvider =>
      _firebaseAuth.currentUser?.providerData.any(
            (UserInfo info) => info.providerId == 'google.com',
          ) ??
      false;

  /// True when the signed in account has email and password
  /// as a sign in method.
  bool get currentUserHasPasswordProvider =>
      _firebaseAuth.currentUser?.providerData.any(
            (UserInfo info) => info.providerId == 'password',
          ) ??
      false;

  /// Anonymous sign in, used only by the admin setup flow so
  /// a fresh install can read the setup config before any
  /// admin exists. The anonymous user holds no access: the
  /// admin gate treats anonymous sign in as signed out.
  Future<void> signInAnonymously() async {
    await _firebaseAuth.signInAnonymously();
  }

  /// True when the signed in user is an anonymous user.
  bool get currentUserIsAnonymous =>
      _firebaseAuth.currentUser?.isAnonymous ?? false;

  Future<void> signUpWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    await _firebaseAuth.createUserWithEmailAndPassword(
      email: email,
      password: password,
    );
  }

  Future<void> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    await _firebaseAuth.signInWithEmailAndPassword(
      email: email,
      password: password,
    );
  }

  /// Sends the Firebase password reset email. The user taps the link
  /// in that email and sets a new password on the Firebase page.
  Future<void> sendPasswordResetEmail(String email) async {
    await _firebaseAuth.sendPasswordResetEmail(email: email);
  }

  /// Firebase error codes in plain words, so the UI never shows
  /// raw codes like invalid-credential to the user.
  static String plainError(Object error) {
    if (error is AuthMessageException) {
      return error.message;
    }
    if (error is GoogleLinkNeededException) {
      return 'An account already exists for this email. Sign in with '
          'your password once to link Google to it.';
    }
    if (error is PlatformException) {
      // Google sign in fails on the native side when the app has
      // no OAuth client set up for it, for example when the
      // signing certificate was never added in the Firebase
      // console. The account picker still opens, then the token
      // request fails. Say so plainly instead of the generic line.
      if (error.code == 'sign_in_failed') {
        return 'Google sign in could not finish. The app setup for '
            'Google sign in is incomplete. Sign in with email and '
            'password for now and tell the app team.';
      }
      return 'Something went wrong. Try again.';
    }
    if (error is! FirebaseAuthException) {
      return 'Something went wrong. Try again.';
    }
    return switch (error.code) {
      'invalid-email' =>
        'That email address does not look right. Check it and try again.',
      'user-not-found' =>
        'No account exists for that email. Create an account first.',
      'wrong-password' =>
        'The password is wrong. Try again or reset it.',
      'invalid-credential' =>
        'The email or password is wrong. Try again or reset your password.',
      'email-already-in-use' =>
        'An account already exists for that email. Sign in instead.',
      'weak-password' =>
        'Choose a stronger password with at least 6 characters.',
      'too-many-requests' =>
        'Too many tries. Wait a little while and try again.',
      'network-request-failed' =>
        'No internet connection. Check your connection and try again.',
      'operation-not-allowed' =>
        'Email sign in is not switched on yet. Ask the app team to enable it.',
      'user-disabled' => 'This account has been disabled.',
      'account-exists-with-different-credential' =>
        'An account already exists for this email. Sign in with your '
            'password once to link Google to it.',
      'credential-already-in-use' =>
        'This Google account is already linked to a different account.',
      'requires-recent-login' =>
        'For safety, sign out and sign in again, then try this change.',
      _ => 'Something went wrong. Try again.',
    };
  }

  /// Google sign in. When nobody is signed in, signs in with the
  /// Google account. When a user is already signed in, links the
  /// Google account to that user instead, so the same account
  /// opens with Google and with email and password both.
  /// When the Google email already has an email and password
  /// account, throws GoogleLinkNeededException and keeps the
  /// credential pending: the caller signs in with the password
  /// once and then calls linkPendingGoogleCredential, so the two
  /// sign in methods end up on the same Firebase user and no
  /// second account is created.
  Future<void> signInWithGoogle() async {
    final GoogleSignInAccount? account =
        await _googleSignIn().signIn();
    if (account == null) {
      return;
    }
    final GoogleSignInAuthentication googleAuth =
        await account.authentication;
    // No tokens at all means the native side could not issue one,
    // which happens when the app has no OAuth client set up for
    // it. Fail with the honest reason instead of handing Firebase
    // an empty credential and showing a generic error.
    if (googleAuth.accessToken == null && googleAuth.idToken == null) {
      throw AuthMessageException(
        'Google sign in could not finish. The app setup for Google '
        'sign in is incomplete. Sign in with email and password for '
        'now and tell the app team.',
      );
    }
    final OAuthCredential credential = GoogleAuthProvider.credential(
      accessToken: googleAuth.accessToken,
      idToken: googleAuth.idToken,
    );
    final User? current = _firebaseAuth.currentUser;
    if (current != null) {
      try {
        await current.linkWithCredential(credential);
      } on FirebaseAuthException catch (error) {
        if (error.code == 'provider-already-linked') {
          return;
        }
        rethrow;
      }
      return;
    }
    try {
      await _firebaseAuth.signInWithCredential(credential);
    } on FirebaseAuthException catch (error) {
      if (error.code == 'account-exists-with-different-credential') {
        _pendingGoogleCredential = credential;
        _pendingLinkEmail = error.email;
        throw GoogleLinkNeededException(error.email);
      }
      rethrow;
    }
  }

  /// Links the Google credential kept by a failed sign in to the
  /// account that just signed in with a password. Clears the
  /// pending credential either way. Does nothing when nothing
  /// is pending or nobody is signed in.
  Future<void> linkPendingGoogleCredential() async {
    final OAuthCredential? credential = _pendingGoogleCredential;
    final User? current = _firebaseAuth.currentUser;
    _pendingGoogleCredential = null;
    _pendingLinkEmail = null;
    if (credential == null || current == null) {
      return;
    }
    try {
      await current.linkWithCredential(credential);
    } on FirebaseAuthException catch (error) {
      if (error.code == 'provider-already-linked') {
        return;
      }
      rethrow;
    }
  }

  /// Changes the signed in account email. Reauthenticates first,
  /// as Firebase requires: with the current password when the
  /// account has one, otherwise with a fresh Google sign in.
  /// Sends a verification link to the new email; the email only
  /// changes after the user taps that link. Callers must say so.
  Future<void> updateEmailAddress({
    required String newEmail,
    String? currentPassword,
  }) async {
    final User? user = _firebaseAuth.currentUser;
    if (user == null) {
      throw AuthMessageException('Nobody is signed in.');
    }
    final String? email = user.email;
    if (email == null) {
      throw AuthMessageException('This account has no email address.');
    }
    if (currentUserHasPasswordProvider) {
      if (currentPassword == null || currentPassword.isEmpty) {
        throw AuthMessageException(
          'Enter your current password to change the email.',
        );
      }
      final AuthCredential credential = EmailAuthProvider.credential(
        email: email,
        password: currentPassword,
      );
      await user.reauthenticateWithCredential(credential);
    } else {
      final GoogleSignInAccount? account =
          await _googleSignIn().signIn();
      if (account == null) {
        return;
      }
      final GoogleSignInAuthentication googleAuth =
          await account.authentication;
      final OAuthCredential credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );
      await user.reauthenticateWithCredential(credential);
    }
    await user.verifyBeforeUpdateEmail(newEmail);
  }

  /// Changes the signed in account password. Reauthenticates
  /// with the current password first, as Firebase requires.
  /// Google only accounts have no password to change: the
  /// caller shows the reset email path instead.
  Future<void> updateAccountPassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final User? user = _firebaseAuth.currentUser;
    if (user == null) {
      throw AuthMessageException('Nobody is signed in.');
    }
    if (!currentUserHasPasswordProvider) {
      throw AuthMessageException(
        'This account signs in with Google and has no password yet. '
        'Use Forgot password on the sign in screen to set one.',
      );
    }
    final String? email = user.email;
    if (email == null) {
      throw AuthMessageException('This account has no email address.');
    }
    final AuthCredential credential = EmailAuthProvider.credential(
      email: email,
      password: currentPassword,
    );
    await user.reauthenticateWithCredential(credential);
    await user.updatePassword(newPassword);
  }

  Future<void> verifyPhoneNumber({
    required String phoneNumber,
    required void Function(PhoneAuthCredential credential) onAutoVerified,
    required void Function(FirebaseAuthException error) onFailed,
    required void Function(String verificationId, int? resendToken) onCodeSent,
  }) async {
    await _firebaseAuth.verifyPhoneNumber(
      phoneNumber: phoneNumber,
      verificationCompleted: onAutoVerified,
      verificationFailed: onFailed,
      codeSent: onCodeSent,
      codeAutoRetrievalTimeout: (String verificationId) {},
    );
  }

  Future<void> signInWithSmsCode({
    required String verificationId,
    required String smsCode,
  }) async {
    final PhoneAuthCredential credential = PhoneAuthProvider.credential(
      verificationId: verificationId,
      smsCode: smsCode,
    );
    await _firebaseAuth.signInWithCredential(credential);
  }

  /// Sends the Firebase email verification link to the signed
  /// in user. Throws AuthMessageException when nobody is
  /// signed in or the account has no email.
  Future<void> sendEmailVerification() async {
    final User? user = _firebaseAuth.currentUser;
    if (user == null) {
      throw AuthMessageException('Nobody is signed in.');
    }
    if (user.email == null) {
      throw AuthMessageException('This account has no email address.');
    }
    await user.sendEmailVerification();
  }

  /// True when the signed in user already verified the email.
  bool get isEmailVerified =>
      _firebaseAuth.currentUser?.emailVerified ?? false;

  /// Account creation and last sign in time, ISO text, or null
  /// when nobody is signed in. Shown on the Settings screen
  /// as the session record, never as a list of other sessions:
  /// Firebase Auth has no client API to list sessions.
  String? get accountCreatedAt =>
      _firebaseAuth.currentUser?.metadata.creationTime?.toIso8601String();

  String? get lastSignInAt =>
      _firebaseAuth.currentUser?.metadata.lastSignInTime?.toIso8601String();

  /// Deletes the signed in Firebase account and signs out of
  /// Google too. Callers must delete the Firestore profile
  /// first and confirm with the user, because this cannot be
  /// undone.
  Future<void> deleteAccount() async {
    final User? user = _firebaseAuth.currentUser;
    if (user == null) {
      throw AuthMessageException('Nobody is signed in.');
    }
    await user.delete();
    await GoogleSignIn().signOut();
  }

  /// Signs in with a phone credential after auto verification.
  Future<void> signInWithPhoneCredential(
    PhoneAuthCredential credential,
  ) async {
    await _firebaseAuth.signInWithCredential(credential);
  }

  Future<void> signOut() async {
    await GoogleSignIn().signOut();
    await _firebaseAuth.signOut();
  }
}
