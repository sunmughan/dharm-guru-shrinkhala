import 'package:flutter/material.dart';

import '../core/input_validation.dart';
import '../core/theme/design_tokens.dart';
import '../services/auth_service.dart';
import '../services/sound_service.dart';
import '../widgets/brand_mark.dart';
import '../widgets/motion.dart';

/// Email and password checks live in InputValidation, the one
/// validator used at every trust boundary. These two names
/// stay so the admin screens that import them keep working.
String? validateEmail(String value) => InputValidation.email(value);

String? validatePassword(String value) => InputValidation.password(value);

String? validatePasswordMatch(String password, String confirm) {
  if (password != confirm) {
    return 'Passwords do not match.';
  }
  return null;
}

enum _AuthMode { signIn, signUp, forgot, phone }

/// Sign in gate screen. Email and password sign in, sign up with
/// email and password, forgot password by reset email, and Google
/// sign in. Phone OTP stays in AuthService with no screen yet.
/// On success the auth state stream flips and the app shell takes
/// over, so this screen navigates nowhere itself.
/// allowSignUp false hides account creation and phone sign in:
/// the admin app signs in only, registration happens on the
/// admin setup screen behind the invite code.
class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key, this.authService, this.allowSignUp = true});

  final AuthService? authService;
  final bool allowSignUp;

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _codeController = TextEditingController();

  _AuthMode _mode = _AuthMode.signIn;
  String? _error;
  String? _notice;
  String? _resetSentTo;
  String? _verificationId;
  bool _codeSent = false;
  bool _busy = false;
  bool _obscurePassword = true;

  AuthService get _auth => widget.authService ?? AuthService();

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    _phoneController.dispose();
    _codeController.dispose();
    super.dispose();
  }

  void _showMode(_AuthMode mode) {
    setState(() {
      _mode = mode;
      _error = null;
      _notice = null;
      _resetSentTo = null;
      _codeSent = false;
      _verificationId = null;
    });
  }

  Future<void> _submitEmail() async {
    final String email = _emailController.text.trim();
    final String password = _passwordController.text;
    final String? emailError = validateEmail(email);
    if (emailError != null) {
      setState(() => _error = emailError);
      return;
    }
    if (_mode == _AuthMode.forgot) {
      setState(() {
        _busy = true;
        _error = null;
      });
      try {
        await _auth.sendPasswordResetEmail(email);
        setState(() => _resetSentTo = email);
      } catch (error) {
        setState(() => _error = AuthService.plainError(error));
      } finally {
        setState(() => _busy = false);
      }
      return;
    }
    final String? passwordError = validatePassword(password);
    if (passwordError != null) {
      setState(() => _error = passwordError);
      return;
    }
    if (_mode == _AuthMode.signUp) {
      final String? matchError = validatePasswordMatch(
        password,
        _confirmController.text,
      );
      if (matchError != null) {
        setState(() => _error = matchError);
        return;
      }
    }
    setState(() {
      _busy = true;
      _error = null;
      _notice = null;
    });
    try {
      if (_mode == _AuthMode.signUp) {
        await _auth.signUpWithEmailAndPassword(
          email: email,
          password: password,
        );
      } else {
        await _auth.signInWithEmailAndPassword(
          email: email,
          password: password,
        );
      }
      // A Google sign in earlier found this email on an existing
      // account. The password sign in just succeeded, so link the
      // Google account to it now: one account, both sign in
      // methods, never two accounts for the same person.
      if (_auth.hasPendingGoogleLink) {
        try {
          await _auth.linkPendingGoogleCredential();
          if (mounted) {
            setState(() {
              _notice = 'Google account linked to this account.';
            });
          }
        } catch (error) {
          if (mounted) {
            setState(() => _error = AuthService.plainError(error));
          }
        }
      }
    } catch (error) {
      setState(() => _error = AuthService.plainError(error));
    } finally {
      setState(() => _busy = false);
    }
  }

  Future<void> _submitPhone() async {
    if (!_codeSent) {
      final String phone = _phoneController.text.trim();
      if (!phone.startsWith('+') || phone.length < 10) {
        setState(() => _error = 'Enter your phone number with country code, for example +91 98765 43210.');
        return;
      }
      setState(() {
        _busy = true;
        _error = null;
      });
      try {
        await _auth.verifyPhoneNumber(
          phoneNumber: phone,
          onAutoVerified: (credential) async {
            await _auth.signInWithPhoneCredential(credential);
          },
          onFailed: (error) {
            if (mounted) {
              setState(() => _error = AuthService.plainError(error));
            }
          },
          onCodeSent: (String verificationId, int? resendToken) {
            if (mounted) {
              setState(() => _verificationId = verificationId);
            }
          },
        );
        if (mounted) {
          setState(() {
            _codeSent = _verificationId != null;
            if (_codeSent) {
              _notice = 'Code sent. Enter the 6 digit code.';
            } else {
              _error = 'Could not send the code. Check the number and try again.';
            }
          });
        }
      } catch (error) {
        if (mounted) {
          setState(() => _error = AuthService.plainError(error));
        }
      } finally {
        if (mounted) {
          setState(() => _busy = false);
        }
      }
      return;
    }
    final String code = _codeController.text.trim();
    final String? verificationId = _verificationId;
    if (code.length < 6 || verificationId == null) {
      setState(() => _error = 'Enter the 6 digit code sent to your phone.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await _auth.signInWithSmsCode(
        verificationId: verificationId,
        smsCode: code,
      );
    } catch (error) {
      if (mounted) {
        setState(() => _error = AuthService.plainError(error));
      }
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
      _notice = null;
    });
    try {
      await _auth.signInWithGoogle();
    } on GoogleLinkNeededException catch (error) {
      // This Google email already has an email and password
      // account. Prefill that email and ask for the password once;
      // _submitEmail links the Google account right after.
      if (mounted) {
        setState(() {
          _mode = _AuthMode.signIn;
          if (error.email != null) {
            _emailController.text = error.email!;
          }
          _error =
              'An account already exists for this email. Sign in with '
              'your password once to link Google to it.';
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() => _error = AuthService.plainError(error));
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final String title = switch (_mode) {
      _AuthMode.signIn => 'Sign in',
      _AuthMode.signUp => 'Create account',
      _AuthMode.forgot => 'Forgot password',
      _AuthMode.phone => 'Sign in with phone',
    };
    final String submitLabel = switch (_mode) {
      _AuthMode.signIn => 'Sign In',
      _AuthMode.signUp => 'Create Account',
      _AuthMode.forgot => 'Send reset link',
      _AuthMode.phone => _codeSent ? 'Verify code' : 'Send code',
    };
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
                    title,
                    textAlign: TextAlign.center,
                    style: AppTextStyles.title.copyWith(
                      color: Colors.white,
                      fontSize: 28,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Vedic Kundli • Panchang • Matchmaking',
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
          if (_mode == _AuthMode.phone) ...<Widget>[
            TextField(
              controller: _phoneController,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                labelText: 'Phone number',
                hintText: '+91 98765 43210',
                prefixIcon: Icon(Icons.phone_outlined),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            if (_codeSent)
              TextField(
                controller: _codeController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'SMS code',
                  prefixIcon: Icon(Icons.sms_outlined),
                ),
              ),
            if (_codeSent) const SizedBox(height: AppSpacing.md),
            if (_error != null) ...<Widget>[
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
                  style: AppTextStyles.themed(context, AppTextStyles.bodySmall)
                      .copyWith(color: Theme.of(context).colorScheme.error),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
            ],
            if (_notice != null) ...<Widget>[
              Text(
                _notice!,
                style: AppTextStyles.themed(context, AppTextStyles.bodySmall),
              ),
              const SizedBox(height: AppSpacing.md),
            ],
            ElevatedButton(
              onPressed: _busy
                  ? null
                  : () {
                      SoundService.instance.playTap();
                      _submitPhone();
                    },
              child: Text(submitLabel),
            ),
          ] else if (_mode == _AuthMode.forgot && _resetSentTo != null)
            Text(
              'Reset link sent to $_resetSentTo. Open your email, tap the link, and set a new password. Then sign in with the new password.',
              style: AppTextStyles.themed(context, AppTextStyles.body),
            )
          else ...<Widget>[
            TextField(
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(
                labelText: 'Email',
                prefixIcon: Icon(Icons.email_outlined),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            if (_mode != _AuthMode.forgot) ...<Widget>[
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
                      () => _obscurePassword = !_obscurePassword,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              if (_mode == _AuthMode.signUp)
                TextField(
                  controller: _confirmController,
                  obscureText: _obscurePassword,
                  decoration: const InputDecoration(
                    labelText: 'Confirm password',
                    prefixIcon: Icon(Icons.lock_reset_outlined),
                  ),
                ),
              if (_mode == _AuthMode.signUp)
                const SizedBox(height: AppSpacing.md),
            ],
            if (_error != null) ...<Widget>[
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
                  style: AppTextStyles.themed(context, AppTextStyles.bodySmall)
                      .copyWith(color: Theme.of(context).colorScheme.error),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
            ],
            if (_notice != null) ...<Widget>[
              Text(
                _notice!,
                style: AppTextStyles.themed(context, AppTextStyles.bodySmall),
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
              child: Text(submitLabel),
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          if (_mode != _AuthMode.forgot && _mode != _AuthMode.phone) ...<Widget>[
            OutlinedButton.icon(
              onPressed: _busy
                  ? null
                  : () {
                      SoundService.instance.playTap();
                      _submitGoogle();
                    },
              icon: const Icon(Icons.account_circle_outlined),
              label: const Text('Continue with Google'),
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
          if (_mode == _AuthMode.signIn)
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                Flexible(
                  child: TextButton(
                    onPressed:
                        _busy ? null : () => _showMode(_AuthMode.forgot),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: const Text(
                      'Forgot password?',
                      softWrap: false,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                if (widget.allowSignUp)
                  Flexible(
                    child: TextButton(
                      onPressed:
                          _busy ? null : () => _showMode(_AuthMode.signUp),
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      child: const Text(
                        'Create account',
                        softWrap: false,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
              ],
            ),
          if (_mode == _AuthMode.signIn && widget.allowSignUp)
            TextButton.icon(
              onPressed: _busy ? null : () => _showMode(_AuthMode.phone),
              icon: const Icon(Icons.phone_android, size: 18),
              label: const Text('Sign in with phone instead'),
            ),
          if (_mode != _AuthMode.signIn)
            TextButton(
              onPressed: _busy ? null : () => _showMode(_AuthMode.signIn),
              child: const Text('Back to sign in'),
            ),
          const Divider(height: AppSpacing.lg),
          Text(
            'Sign in is needed to use the app. No kundli, matching or remedies open without it.',
            textAlign: TextAlign.center,
            style: AppTextStyles.themed(context, AppTextStyles.caption),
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
