import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../core/input_validation.dart';
import '../core/theme/design_tokens.dart';
import '../services/auth_service.dart';
import '../services/firestore_service.dart';
import '../services/sound_service.dart';
import '../widgets/brand_mark.dart';
import '../widgets/motion.dart';

/// Admin setup screen. Shown on a fresh admin install while
/// a slot is free. The invite code is checked first: only
/// then can an account be created, by email and password or
/// by Google, and only for one of the two allowlisted emails.
/// The claimed slot is the admin record; the Firestore rules
/// enforce the same checks on the write, so a tampered app
/// that skips this screen still cannot register.
/// On success the auth state stream flips and the admin gate
/// opens the panel, so this screen navigates nowhere itself.
class AdminSetupScreen extends StatefulWidget {
  const AdminSetupScreen({
    super.key,
    required this.setup,
    required this.authService,
    required this.firestoreService,
    required this.onShowSignIn,
  });

  final AdminSetup setup;
  final AuthService authService;
  final FirestoreService firestoreService;
  final VoidCallback onShowSignIn;

  @override
  State<AdminSetupScreen> createState() => _AdminSetupScreenState();
}

class _AdminSetupScreenState extends State<AdminSetupScreen> {
  final TextEditingController _codeController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmController = TextEditingController();

  bool _codeChecked = false;
  bool _signingIn = false;
  bool _busy = false;
  bool _obscurePassword = true;
  String? _error;

  AuthService get _auth => widget.authService;
  FirestoreService get _firestore => widget.firestoreService;

  @override
  void dispose() {
    _codeController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  bool _emailAllowed(String email) =>
      widget.setup.allowedEmails.contains(email.trim().toLowerCase());

  void _checkCode() {
    final String entered = _codeController.text;
    if (entered.isEmpty) {
      setState(() => _error = 'Enter the invite code.');
      return;
    }
    if (adminInviteCodeHash(entered) != widget.setup.codeHash) {
      setState(() => _error = 'That invite code is not right. Try again.');
      return;
    }
    setState(() {
      _codeChecked = true;
      _error = null;
    });
  }

  /// Creates or signs in the account, then claims a free slot.
  /// A slot claim failure after a just created account deletes
  /// that account again, so a half registered account never
  /// lingers; a signed in account is only signed out, never
  /// deleted. The rules are the final check on the write.
  Future<void> _submitEmail() async {
    final String email = _emailController.text.trim();
    final String? emailError = InputValidation.email(email);
    if (emailError != null) {
      setState(() => _error = emailError);
      return;
    }
    if (!_emailAllowed(email)) {
      setState(
        () => _error =
            'This email cannot register as an admin. Only the two owner emails can.',
      );
      return;
    }
    final String password = _passwordController.text;
    final String? passwordError = InputValidation.password(password);
    if (passwordError != null) {
      setState(() => _error = passwordError);
      return;
    }
    if (!_signingIn && password != _confirmController.text) {
      setState(() => _error = 'Passwords do not match.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      // The anonymous setup session is done: sign it out
      // first so the new account is a clean sign in, never a
      // link onto the anonymous user.
      await _auth.signOut();
      if (_signingIn) {
        await _auth.signInWithEmailAndPassword(
          email: email,
          password: password,
        );
      } else {
        await _auth.signUpWithEmailAndPassword(
          email: email,
          password: password,
        );
      }
      // A claim failure deletes a just created account again
      // inside _claimSlot, so a half registered account never
      // lingers; a signed in account is only signed out.
      await _claimSlot();
    } on FirebaseAuthException catch (error) {
      if (error.code == 'email-already-in-use') {
        setState(() {
          _signingIn = true;
          _error =
              'An account already exists for this email. Sign in with it to claim the slot.';
        });
      } else {
        setState(() => _error = AuthService.plainError(error));
      }
    } catch (error) {
      setState(() => _error = _plainClaimError(error));
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _submitGoogle() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await _auth.signOut();
      await _auth.signInWithGoogle();
      if (_auth.currentUserId == null) {
        // The account picker was cancelled. Nothing to do.
        return;
      }
      final String? email = _auth.currentUserEmail;
      if (email == null || !_emailAllowed(email)) {
        await _removeJustMadeAccount();
        setState(
          () => _error =
              'This Google account cannot register as an admin. Only the two owner emails can.',
        );
        return;
      }
      await _claimSlot();
    } on GoogleLinkNeededException {
      setState(() {
        _signingIn = true;
        _error =
            'This Google account already has an email account. Sign in with email and password instead.';
      });
    } on FirebaseAuthException catch (error) {
      if (error.code == 'credential-already-in-use') {
        setState(() {
          _signingIn = true;
          _error =
              'This Google account already has an email account. Sign in with email and password instead.';
        });
      } else {
        setState(() => _error = AuthService.plainError(error));
      }
    } catch (error) {
      setState(() => _error = _plainClaimError(error));
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  /// Claims a free slot for the signed in account. On failure
  /// the account this screen just made is deleted again, so a
  /// half registered account never lingers. Returns true when
  /// the slot is claimed.
  Future<bool> _claimSlot() async {
    final String? uid = _auth.currentUserId;
    final String? email = _auth.currentUserEmail;
    if (uid == null || email == null) {
      setState(() => _error = 'Could not read the new account. Try again.');
      return false;
    }
    try {
      await _firestore.claimAdminSlot(uid: uid, email: email);
      return true;
    } catch (error) {
      await _removeJustMadeAccount();
      setState(() => _error = _plainClaimError(error));
      return false;
    }
  }

  /// Deletes the account this screen just made and signs out.
  /// Only an account created in the last two minutes is
  /// deleted: anything older is a real account that only needs
  /// a sign out. The gate denies it without a slot, so it
  /// cannot open the panel either way.
  Future<void> _removeJustMadeAccount() async {
    final String? createdAt = _auth.accountCreatedAt;
    final DateTime? created =
        createdAt == null ? null : DateTime.tryParse(createdAt);
    final bool justMade = created != null &&
        DateTime.now().difference(created).inMinutes < 2;
    if (justMade) {
      try {
        await _auth.deleteAccount();
      } catch (_) {
        // The account stays, but the gate denies it without a
        // slot. Sign out anyway.
      }
    }
    try {
      await _auth.signOut();
    } catch (_) {
      // Already signed out.
    }
  }

  String _plainClaimError(Object error) {
    if (error is StateError &&
        error.message.contains('Both admin slots are taken')) {
      return 'Both admin slots are taken. Setup is closed.';
    }
    return 'Could not finish admin setup. Check your connection and try again.';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: CustomScrollView(
        slivers: <Widget>[
          SliverToBoxAdapter(
            child: Container(
              padding: EdgeInsets.fromLTRB(
                AppSpacing.lg,
                MediaQuery.of(context).padding.top + AppSpacing.lg,
                AppSpacing.lg,
                AppSpacing.xl,
              ),
              decoration: const BoxDecoration(
                gradient: AppColors.heroGradient,
                borderRadius: BorderRadius.vertical(
                  bottom: Radius.circular(28),
                ),
              ),
              child: Column(
                children: <Widget>[
                  const SacredPulseGlow(child: BrandMark(size: 62)),
                  const SizedBox(height: AppSpacing.space3),
                  Text(
                    'DharmGuru Shrinkhala',
                    textAlign: TextAlign.center,
                    style: AppTextStyles.cardTitle.copyWith(
                      color: AppColors.cosmicGold,
                      fontSize: 18,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _codeChecked ? 'Register admin' : 'Admin setup',
                    textAlign: TextAlign.center,
                    style: AppTextStyles.title.copyWith(
                      color: Colors.white,
                      fontSize: 28,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _codeChecked
                        ? 'Only the two owner accounts can register.'
                        : 'Enter the invite code to register the admin.',
                    textAlign: TextAlign.center,
                    style: AppTextStyles.bodySmall.copyWith(
                      color: Colors.white70,
                    ),
                  ),
                ],
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.md,
              AppSpacing.md,
              AppSpacing.xl,
            ),
            sliver: SliverToBoxAdapter(
              child: SacredEntrance(
                child: Card(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(24),
                    side: const BorderSide(color: AppColors.line),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.space5),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        if (!_codeChecked) ...<Widget>[
                          TextField(
                            controller: _codeController,
                            obscureText: true,
                            decoration: const InputDecoration(
                              labelText: 'Invite code',
                              prefixIcon: Icon(Icons.key_outlined),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.md),
                          ElevatedButton(
                            onPressed: _busy
                                ? null
                                : () {
                                    SoundService.instance.playTap();
                                    _checkCode();
                                  },
                            child: const Text('Check code'),
                          ),
                        ] else ...<Widget>[
                          TextField(
                            controller: _emailController,
                            keyboardType: TextInputType.emailAddress,
                            decoration: const InputDecoration(
                              labelText: 'Email',
                              prefixIcon: Icon(Icons.email_outlined),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.md),
                          TextField(
                            controller: _passwordController,
                            obscureText: _obscurePassword,
                            decoration: InputDecoration(
                              labelText: 'Password',
                              prefixIcon: const Icon(Icons.lock_outline),
                              suffixIcon: IconButton(
                                icon: Icon(
                                  _obscurePassword
                                      ? Icons.visibility_outlined
                                      : Icons.visibility_off_outlined,
                                ),
                                onPressed: () => setState(
                                  () =>
                                      _obscurePassword = !_obscurePassword,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.md),
                          if (!_signingIn) ...<Widget>[
                            TextField(
                              controller: _confirmController,
                              obscureText: _obscurePassword,
                              decoration: const InputDecoration(
                                labelText: 'Confirm password',
                                prefixIcon:
                                    Icon(Icons.lock_reset_outlined),
                              ),
                            ),
                            const SizedBox(height: AppSpacing.md),
                          ],
                          ElevatedButton(
                            onPressed: _busy
                                ? null
                                : () {
                                    SoundService.instance.playTap();
                                    _submitEmail();
                                  },
                            child: Text(
                              _signingIn
                                  ? 'Sign in and claim a slot'
                                  : 'Create admin account',
                            ),
                          ),
                          const SizedBox(height: AppSpacing.md),
                          OutlinedButton.icon(
                            onPressed: _busy
                                ? null
                                : () {
                                    SoundService.instance.playTap();
                                    _submitGoogle();
                                  },
                            icon: const Icon(
                              Icons.account_circle_outlined,
                            ),
                            label: const Text('Continue with Google'),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          TextButton(
                            onPressed: _busy
                                ? null
                                : () => setState(
                                      () => _signingIn = !_signingIn,
                                    ),
                            child: Text(
                              _signingIn
                                  ? 'Create a new account instead'
                                  : 'I already have an account',
                            ),
                          ),
                        ],
                        if (_error != null) ...<Widget>[
                          const SizedBox(height: AppSpacing.md),
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: Theme.of(context)
                                  .colorScheme
                                  .error
                                  .withValues(alpha: 0.08),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              _error!,
                              style: AppTextStyles.themed(
                                context,
                                AppTextStyles.bodySmall,
                              ).copyWith(
                                color: Theme.of(
                                  context,
                                ).colorScheme.error,
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(height: AppSpacing.md),
                        TextButton(
                          onPressed: _busy ? null : widget.onShowSignIn,
                          child: const Text('Back to sign in'),
                        ),
                        const Divider(height: AppSpacing.lg),
                        Text(
                          'Two admin accounts only. A third registration has no slot to claim.',
                          textAlign: TextAlign.center,
                          style: AppTextStyles.themed(
                            context,
                            AppTextStyles.caption,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
