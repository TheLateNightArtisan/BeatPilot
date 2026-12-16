import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/demo/demo_data.dart';
import '../../providers/auth_provider.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();
  final _mpinController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _useMpin = true;
  bool _obscureMpin = true;
  bool _obscurePassword = true;
  Timer? _countdownTimer;
  int _lockRemainingSeconds = 0;

  @override
  void initState() {
    super.initState();
    _loadInitialState();
  }

  void _syncLockoutTimer(DateTime? lockoutUntil) {
    _countdownTimer?.cancel();
    if (lockoutUntil == null) {
      if (_lockRemainingSeconds != 0 && mounted) {
        setState(() => _lockRemainingSeconds = 0);
      }
      return;
    }

    int calcRemaining() => lockoutUntil.difference(DateTime.now()).inSeconds;
    final initial = calcRemaining();
    if (initial <= 0) {
      if (_lockRemainingSeconds != 0 && mounted) {
        setState(() => _lockRemainingSeconds = 0);
      }
      return;
    }

    if (mounted) {
      setState(() => _lockRemainingSeconds = initial);
    }
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      final left = calcRemaining();
      if (left <= 0) {
        timer.cancel();
        setState(() => _lockRemainingSeconds = 0);
      } else {
        setState(() => _lockRemainingSeconds = left);
      }
    });
  }

  String _formatCountdown(int seconds) {
    final mins = seconds ~/ 60;
    final secs = seconds % 60;
    if (mins > 0) {
      return '${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
    }
    return '${secs}s';
  }

  Future<void> _loadInitialState() async {
    final storage = ref.read(secureStorageProvider);
    final lastUser = await storage.getLastUsername();
    if (lastUser != null && lastUser.isNotEmpty && mounted) {
      _usernameController.text = lastUser;
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final auth = ref.read(authNotifierProvider);
      if (auth.isAuthenticated && auth.role != null && auth.token != null && auth.token!.isNotEmpty) {
        _navigateByRole(auth.role!);
      }
    });
  }

  void _navigateByRole(String role) {
    if (role == 'super_admin' || role == 'admin') {
      context.go('/admin');
    } else if (role == 'manager') {
      context.go('/manager');
    } else {
      context.go('/executive');
    }
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _usernameController.dispose();
    _mpinController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _handleSubmit() async {
    if (_lockRemainingSeconds > 0) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final username = _usernameController.text.trim();
    bool success = false;

    if (_useMpin) {
      final mpin = _mpinController.text.trim();
      success = await ref.read(authNotifierProvider.notifier).loginWithMpin(
        username: username,
        mpin: mpin,
      );
    } else {
      final password = _passwordController.text;
      success = await ref.read(authNotifierProvider.notifier).login(
        username,
        password,
      );
    }

    if (success && mounted) {
      _countdownTimer?.cancel();
      final auth = ref.read(authNotifierProvider);
      if (auth.mustChangePassword && auth.role != null) {
        _showForcePasswordChangeDialog(auth.role!);
      } else if (auth.role != null) {
        _navigateByRole(auth.role!);
      }
    } else if (mounted) {
      final auth = ref.read(authNotifierProvider);
      if (auth.errorCode == 'MPIN_NOT_SET') {
        _showSetMpinBottomSheet(prefilledUsername: username);
      }
    }
  }

  void _showSetMpinBottomSheet({String? prefilledUsername}) {
    final setFormKey = GlobalKey<FormState>();
    final userCtrl = TextEditingController(text: prefilledUsername ?? _usernameController.text.trim());
    final passCtrl = TextEditingController();
    final newMpinCtrl = TextEditingController();
    final confirmMpinCtrl = TextEditingController();
    bool isSubmitting = false;
    bool requiresPassword = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (bCtx) => StatefulBuilder(
        builder: (ctx, setModalState) => Container(
          decoration: BoxDecoration(
            color: context.cardBg,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          padding: EdgeInsets.only(
            left: 24,
            right: 24,
            top: 24,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: Form(
            key: setFormKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: context.softOrange,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: context.softOrangeBorder),
                        ),
                        child: Icon(Icons.pin_rounded, color: context.softOrangeText, size: 24),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Set First-Time 6-Digit MPIN',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: context.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'For new accounts without an existing MPIN',
                              style: TextStyle(fontSize: 12, color: context.textSecondary),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () => Navigator.pop(ctx),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  // Username / ID
                  TextFormField(
                    controller: userCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Username *',
                      hintText: 'Enter username',
                      prefixIcon: Icon(Icons.person_outline_rounded),
                    ),
                    validator: (val) {
                      if (val == null || val.trim().isEmpty) {
                        return 'Please enter your username';
                      }
                      return null;
                    },
                  ),
                  if (requiresPassword) ...[
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: passCtrl,
                      obscureText: true,
                      decoration: const InputDecoration(
                        labelText: 'Current Account Password *',
                        hintText: 'Enter account password to verify',
                        prefixIcon: Icon(Icons.lock_outline_rounded),
                      ),
                      validator: (val) {
                        if (requiresPassword && (val == null || val.isEmpty)) {
                          return 'Please enter your account password';
                        }
                        return null;
                      },
                    ),
                  ],
                  const SizedBox(height: 14),

                  // 6-Digit MPIN
                  TextFormField(
                    controller: newMpinCtrl,
                    keyboardType: TextInputType.number,
                    maxLength: 6,
                    obscureText: true,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(
                      labelText: 'New 6-Digit MPIN *',
                      hintText: 'Enter 6-digit PIN',
                      prefixIcon: Icon(Icons.lock_clock_outlined),
                      counterText: '',
                    ),
                    validator: (val) {
                      if (val == null || val.trim().length != 6) {
                        return 'MPIN must be exactly 6 digits';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 14),

                  // Confirm 6-Digit MPIN
                  TextFormField(
                    controller: confirmMpinCtrl,
                    keyboardType: TextInputType.number,
                    maxLength: 6,
                    obscureText: true,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(
                      labelText: 'Confirm 6-Digit MPIN *',
                      hintText: 'Re-enter 6-digit PIN',
                      prefixIcon: Icon(Icons.check_circle_outline_rounded),
                      counterText: '',
                    ),
                    validator: (val) {
                      if (val != newMpinCtrl.text.trim()) {
                        return '6-digit MPIN does not match';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 20),

                  ElevatedButton(
                    onPressed: isSubmitting
                        ? null
                        : () async {
                            if (!(setFormKey.currentState?.validate() ?? false)) return;
                            setModalState(() => isSubmitting = true);

                            final username = userCtrl.text.trim();
                            final mpin = newMpinCtrl.text.trim();
                            final password = passCtrl.text;

                            final ok = await ref.read(authNotifierProvider.notifier).setMpinAndLogin(
                              username: username,
                              mpin: mpin,
                              password: password.isNotEmpty ? password : null,
                            );

                            if (mounted) {
                              setModalState(() => isSubmitting = false);
                              if (ok) {
                                Navigator.pop(ctx);
                                _usernameController.text = username;
                                _mpinController.text = mpin;
                                final role = ref.read(authNotifierProvider).role;
                                if (role != null) {
                                  _navigateByRole(role);
                                }
                              } else {
                                final auth = ref.read(authNotifierProvider);
                                if (auth.errorCode == 'PASSWORD_REQUIRED') {
                                  setModalState(() => requiresPassword = true);
                                }
                                final err = auth.error ?? 'Failed to set MPIN';
                                ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
                              }
                            }
                          },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppConstants.deepBlue,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    child: isSubmitting
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                          )
                        : const Text(
                            'Save MPIN & Sign In',
                            style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Colors.white),
                          ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _showForcePasswordChangeDialog(String role) {
    final formKey = GlobalKey<FormState>();
    final passCtrl = TextEditingController();
    final confirmCtrl = TextEditingController();
    bool isSubmitting = false;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppConstants.cardRadius)),
          title: const Row(
            children: [
              Icon(Icons.lock_reset_rounded, color: AppConstants.primaryOrange, size: 24),
              SizedBox(width: 8),
              Expanded(
                child: Text('Password Change Required', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              ),
            ],
          ),
          content: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Your administrator requires you to set a new password on your first sign-in before accessing the system.',
                  style: TextStyle(fontSize: 12, color: AppConstants.textSecondary, height: 1.3),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: passCtrl,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'New Password *',
                    hintText: 'Minimum 6 characters',
                    prefixIcon: Icon(Icons.lock_outline_rounded),
                  ),
                  validator: (val) {
                    if (val == null || val.length < 6) {
                      return 'Password must be at least 6 characters';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: confirmCtrl,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Confirm Password *',
                    hintText: 'Re-enter new password',
                    prefixIcon: Icon(Icons.check_circle_outline_rounded),
                  ),
                  validator: (val) {
                    if (val != passCtrl.text) {
                      return 'Passwords do not match';
                    }
                    return null;
                  },
                ),
              ],
            ),
          ),
          actions: [
            ElevatedButton(
              onPressed: isSubmitting
                  ? null
                  : () async {
                      if (!(formKey.currentState?.validate() ?? false)) return;
                      setDialogState(() => isSubmitting = true);

                      final ok = await ref.read(authNotifierProvider.notifier).forceChangePassword(passCtrl.text);

                      if (mounted) {
                        setDialogState(() => isSubmitting = false);
                        if (ok) {
                          Navigator.pop(ctx);
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Password updated successfully! Welcome to BeatPilot.'),
                              backgroundColor: AppConstants.successGreen,
                            ),
                          );
                          _navigateByRole(role);
                        } else {
                          final err = ref.read(authNotifierProvider).error ?? 'Failed to update password.';
                          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
                        }
                      }
                    },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppConstants.deepBlue,
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              child: isSubmitting
                  ? const SizedBox(
                      height: 18,
                      width: 18,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : const Text('Save & Continue', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }

  void _showPrivacyPolicyDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppConstants.cardRadius)),
        title: const Row(
          children: [
            Icon(Icons.shield_outlined, color: AppConstants.royalBlue, size: 22),
            SizedBox(width: 8),
            Text('Privacy & DPDP Notice', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'BeatPilot complies with India\'s Digital Personal Data Protection Act, 2023 (DPDP Act) and Google Play user data safety guidelines.',
                style: TextStyle(fontSize: 12, height: 1.4, color: context.textSecondary),
              ),
              const SizedBox(height: 10),
              Text(
                '• Purpose: Field sales order booking, route management, and offline sync.\n'
                '• Data Collected: Name, phone number, retailer shop details, device identifier.\n'
                '• Security: AES-256 / SQLCipher encrypted storage, TLS 1.3 transit encryption.\n'
                '• Data Rights: Right to access, export, and account deletion under Section 12.\n'
                '• Statutory Retention: 72 months for sales invoices under Indian GST regulations.',
                style: TextStyle(fontSize: 11, height: 1.4, color: context.textPrimary),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authNotifierProvider);

    ref.listen<AuthState>(authNotifierProvider, (previous, next) {
      if (previous?.lockoutUntil != next.lockoutUntil) {
        _syncLockoutTimer(next.lockoutUntil);
      }
      if (next.isAuthenticated && next.role != null && !next.mustChangePassword) {
        _navigateByRole(next.role!);
      }
    });

    if (!authState.isSessionChecked || (authState.isAuthenticated && authState.role != null && !authState.mustChangePassword)) {
      if (authState.isAuthenticated && authState.role != null && !authState.mustChangePassword) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _navigateByRole(authState.role!);
        });
      }
      return Scaffold(
        backgroundColor: context.surfaceBg,
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: Image.asset(
                  'assets/icon/beatpilot_icon.png',
                  width: 72,
                  height: 72,
                  fit: BoxFit.cover,
                ),
              ),
              const SizedBox(height: 24),
              const SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(strokeWidth: 2.5, color: AppConstants.royalBlue),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: context.surfaceBg,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Official BeatPilot Brand Lockup (Brand Kit)
                  Center(
                    child: context.isDark
                        ? Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Image.asset(
                                'assets/icon/beatpilot_emblem.png',
                                width: 136,
                                height: 64,
                                fit: BoxFit.contain,
                              ),
                              const SizedBox(height: 8),
                              const Text(
                                'BeatPilot',
                                style: TextStyle(
                                  fontSize: 30,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                  letterSpacing: -0.5,
                                ),
                              ),
                            ],
                          )
                        : Image.asset(
                            'assets/icon/beatpilot_logo.png',
                            height: 112,
                            fit: BoxFit.contain,
                          ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Field Sales & Route Navigation',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: context.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 28),

                  // Error / Lockout Banner
                  if (authState.error != null || _lockRemainingSeconds > 0) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      decoration: BoxDecoration(
                        color: context.softRed,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: context.softRedBorder),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            _lockRemainingSeconds > 0 ? Icons.lock_clock_rounded : Icons.error_outline_rounded,
                            color: context.softRedText,
                            size: 20,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  authState.error ?? 'Temporarily locked due to repeated attempts.',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500,
                                    color: context.softRedText,
                                  ),
                                ),
                                if (_lockRemainingSeconds > 0) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    'Try again in ${_formatCountdown(_lockRemainingSeconds)}',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                      color: AppConstants.errorRed,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],

                  // Card Container for Inputs
                  Card(
                    color: context.cardBg,
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _useMpin ? 'MPIN Sign In' : 'Password Sign In',
                                    style: TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                      color: context.textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    _useMpin ? 'Enter your 6-digit MPIN' : 'Enter your account password',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: context.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: _useMpin ? context.softOrange : context.softBlue,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: _useMpin ? context.softOrangeBorder : context.softBlueBorder,
                                  ),
                                ),
                                child: Text(
                                  _useMpin ? '6-Digit MPIN' : 'Password',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    color: _useMpin ? context.softOrangeText : context.softBlueText,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 18),

                          // Username / Phone Field
                          TextFormField(
                            controller: _usernameController,
                            keyboardType: TextInputType.text,
                            textInputAction: TextInputAction.next,
                            decoration: const InputDecoration(
                              labelText: 'Username',
                              hintText: 'Enter username',
                              prefixIcon: Icon(Icons.person_outline_rounded),
                            ),
                            validator: (val) {
                              if (val == null || val.trim().isEmpty) {
                                return 'Please enter your username';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 16),

                          // MPIN or Password Field
                          if (_useMpin) ...[
                            TextFormField(
                              controller: _mpinController,
                              keyboardType: TextInputType.number,
                              maxLength: 6,
                              obscureText: _obscureMpin,
                              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                              textInputAction: TextInputAction.done,
                              onFieldSubmitted: (_) => _handleSubmit(),
                              decoration: InputDecoration(
                                labelText: '6-Digit MPIN',
                                hintText: 'Enter 6-digit MPIN',
                                prefixIcon: const Icon(Icons.pin_rounded),
                                counterText: '',
                                suffixIcon: IconButton(
                                  icon: Icon(
                                    _obscureMpin ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                                    color: context.textSecondary,
                                  ),
                                  onPressed: () {
                                    setState(() => _obscureMpin = !_obscureMpin);
                                  },
                                ),
                              ),
                              validator: (val) {
                                if (val == null || val.trim().length != 6) {
                                  return 'Enter your 6-digit MPIN';
                                }
                                return null;
                              },
                            ),
                          ] else ...[
                            TextFormField(
                              controller: _passwordController,
                              obscureText: _obscurePassword,
                              textInputAction: TextInputAction.done,
                              onFieldSubmitted: (_) => _handleSubmit(),
                              decoration: InputDecoration(
                                labelText: 'Password',
                                hintText: 'Enter password',
                                prefixIcon: const Icon(Icons.lock_outline_rounded),
                                suffixIcon: IconButton(
                                  icon: Icon(
                                    _obscurePassword ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                                    color: context.textSecondary,
                                  ),
                                  onPressed: () {
                                    setState(() => _obscurePassword = !_obscurePassword);
                                  },
                                ),
                              ),
                              validator: (val) {
                                if (val == null || val.isEmpty) {
                                  return 'Please enter your password';
                                }
                                return null;
                              },
                            ),
                          ],
                          const SizedBox(height: 20),

                          // Sign In Button
                          ElevatedButton(
                            onPressed: (authState.isLoading || _lockRemainingSeconds > 0) ? null : _handleSubmit,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppConstants.deepBlue,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            child: authState.isLoading
                                ? const SizedBox(
                                    height: 22,
                                    width: 22,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.5,
                                      valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                                    ),
                                  )
                                : Text(
                                    _lockRemainingSeconds > 0
                                        ? 'Locked (${_formatCountdown(_lockRemainingSeconds)})'
                                        : (_useMpin ? 'Sign In with 6-Digit MPIN' : 'Sign In with Password'),
                                    style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.white,
                                    ),
                                  ),
                          ),
                          const SizedBox(height: 12),

                          // Set / Reset MPIN action
                          OutlinedButton.icon(
                            onPressed: () => _showSetMpinBottomSheet(),
                            icon: const Icon(Icons.lock_reset_rounded, size: 18),
                            label: const Text('First Time? Set 6-Digit MPIN'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: context.softOrangeText,
                              side: BorderSide(color: context.softOrangeBorder),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                          ),
                          const SizedBox(height: 10),

                          // Toggle Mode
                          TextButton(
                            onPressed: () {
                              setState(() {
                                _useMpin = !_useMpin;
                              });
                            },
                            child: Text(
                              _useMpin ? 'Or sign in using Password' : 'Or sign in using 6-Digit MPIN',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: context.brandPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (AppConstants.isDemoAvailable) ...[
                    const SizedBox(height: 16),
                    _buildDemoShowcaseCard(context),
                  ],
                  const SizedBox(height: 16),

                  // Privacy Policy Link
                  Center(
                    child: TextButton.icon(
                      onPressed: _showPrivacyPolicyDialog,
                      icon: Icon(Icons.shield_outlined, size: 15, color: context.brandPrimary),
                      label: Text(
                        'Privacy Policy & DPDP Data Rights',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: context.brandPrimary,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _fillDemoCredentials(String username) {
    setState(() {
      _usernameController.text = username;
      _mpinController.text = MockDemoData.demoPinDefault;
      _passwordController.text = MockDemoData.demoPasswordDefault;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Filled $username (${_useMpin ? 'PIN: ${MockDemoData.demoPinDefault}' : 'Password: ${MockDemoData.demoPasswordDefault}'}). Tap Sign In or Launch.',
        ),
      ),
    );
  }

  Widget _buildDemoShowcaseCard(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.cardBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: context.softBlueBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: context.softOrange,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: context.softOrangeBorder),
                ),
                child: Icon(Icons.explore_outlined, size: 18, color: context.softOrangeText),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Interactive Demo Mode',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: context.textPrimary,
                      ),
                    ),
                    Text(
                      'Dummy data only • PIN: ${MockDemoData.demoPinDefault} • Pass: ${MockDemoData.demoPasswordDefault}',
                      style: TextStyle(fontSize: 11, color: context.textSecondary),
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: Icon(Icons.restart_alt_rounded, size: 19, color: context.textSecondary),
                tooltip: 'Reset Demo Sandbox',
                visualDensity: VisualDensity.compact,
                onPressed: () {
                  MockDemoData.reset();
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Demo dataset reset to fresh sample state.')),
                  );
                },
              ),
            ],
          ),
          const SizedBox(height: 12),
          _buildDemoRoleOption(
            context,
            role: 'admin',
            username: 'demo_admin',
            title: 'Head Office Admin',
            subtitle: 'Master catalog, analytics, quarantine review & multi-exec register export',
            icon: Icons.admin_panel_settings_rounded,
            color: context.softGreenText,
            bgColor: context.softGreen,
            borderColor: context.softGreenBorder,
          ),
          const SizedBox(height: 8),
          _buildDemoRoleOption(
            context,
            role: 'manager',
            username: 'demo_manager',
            title: 'Distributor Manager',
            subtitle: 'Team KPIs, notifications, staff controls & PDF/Excel reporting',
            icon: Icons.supervised_user_circle_rounded,
            color: context.softOrangeText,
            bgColor: context.softOrange,
            borderColor: context.softOrangeBorder,
          ),
          const SizedBox(height: 8),
          _buildDemoRoleOption(
            context,
            role: 'executive',
            username: 'demo_exec',
            title: 'Booking Executive',
            subtitle: 'Beat routes, optional area, shorthand qty (.24), ₹ collection & offline export',
            icon: Icons.directions_walk_rounded,
            color: context.softBlueText,
            bgColor: context.softBlue,
            borderColor: context.softBlueBorder,
          ),
        ],
      ),
    );
  }

  Widget _buildDemoRoleOption(
    BuildContext context, {
    required String role,
    required String username,
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
    required Color bgColor,
    required Color borderColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: context.surfaceBg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: context.cardBorder),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: bgColor,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: borderColor),
            ),
            child: Icon(icon, size: 18, color: color),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$title ($username)',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: context.textPrimary),
                ),
                Text(
                  subtitle,
                  style: TextStyle(fontSize: 10.5, color: context.textSecondary),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          TextButton(
            onPressed: () => _fillDemoCredentials(username),
            style: TextButton.styleFrom(
              minimumSize: const Size(44, 34),
              padding: const EdgeInsets.symmetric(horizontal: 8),
            ),
            child: const Text('Fill', style: TextStyle(fontSize: 12)),
          ),
          ElevatedButton(
            onPressed: () => ref.read(authNotifierProvider.notifier).loginDemo(role),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppConstants.deepBlue,
              foregroundColor: Colors.white,
              minimumSize: const Size(64, 34),
              padding: const EdgeInsets.symmetric(horizontal: 10),
              textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
            ),
            child: const Text('Open'),
          ),
        ],
      ),
    );
  }
}
