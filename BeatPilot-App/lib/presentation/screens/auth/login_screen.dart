import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/app_constants.dart';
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

  @override
  void initState() {
    super.initState();
    _loadInitialState();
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
    _usernameController.dispose();
    _mpinController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _handleSubmit() async {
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
      final auth = ref.read(authNotifierProvider);
      if (auth.mustChangePassword && auth.role != null) {
        _showForcePasswordChangeDialog(auth.role!);
      } else if (auth.role != null) {
        _navigateByRole(auth.role!);
      }
    } else if (mounted) {
      final error = ref.read(authNotifierProvider).error ?? '';
      if (error.contains('MPIN') || error.contains('No 6-digit MPIN')) {
        // Automatically suggest setting MPIN if not yet configured
        _showSetMpinBottomSheet(prefilledUsername: username);
      }
    }
  }

  void _showSetMpinBottomSheet({String? prefilledUsername}) {
    final setFormKey = GlobalKey<FormState>();
    final userCtrl = TextEditingController(text: prefilledUsername ?? _usernameController.text.trim());
    final newMpinCtrl = TextEditingController();
    final confirmMpinCtrl = TextEditingController();
    bool isSubmitting = false;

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
                          color: AppConstants.softOrangeTint,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(Icons.pin_rounded, color: AppConstants.primaryOrange, size: 24),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Set 6-Digit MPIN',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: context.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Create your secure 6-digit login PIN',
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
                      labelText: 'Username or Phone *',
                      prefixIcon: Icon(Icons.person_outline_rounded),
                    ),
                    validator: (val) {
                      if (val == null || val.trim().isEmpty) {
                        return 'Please enter your username';
                      }
                      return null;
                    },
                  ),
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
                      hintText: '••••••',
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
                      hintText: '••••••',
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

                            final ok = await ref.read(authNotifierProvider.notifier).setMpinAndLogin(
                              username: username,
                              mpin: mpin,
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
                                final err = ref.read(authNotifierProvider).error ?? 'Failed to set MPIN';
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

  void _showDemoRolePickerSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppConstants.softOrangeTint,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.rocket_launch_rounded, color: AppConstants.primaryOrange, size: 24),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Explore Interactive Demo',
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: context.textPrimary),
                        ),
                        Text(
                          'Select a profile to explore app features (No server needed)',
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

              // Executive Profile
              _buildDemoRoleTile(
                title: 'Field Sales Executive (Suresh Kumar)',
                subtitle: 'Daily beat route, retailer parties, shorthand product booking (.24), review & submit',
                icon: Icons.directions_walk_rounded,
                color: AppConstants.royalBlue,
                onTap: () {
                  Navigator.pop(ctx);
                  ref.read(authNotifierProvider.notifier).loginDemo('executive');
                },
              ),
              const SizedBox(height: 10),

              // Manager Profile
              _buildDemoRoleTile(
                title: 'Area Manager (Amit Patel)',
                subtitle: 'Team order approvals, daily summaries, product booking metrics',
                icon: Icons.supervised_user_circle_rounded,
                color: AppConstants.primaryOrange,
                onTap: () {
                  Navigator.pop(ctx);
                  ref.read(authNotifierProvider.notifier).loginDemo('manager');
                },
              ),
              const SizedBox(height: 10),

              // Admin Profile
              _buildDemoRoleTile(
                title: 'Head Office Admin (Rajesh Sharma)',
                subtitle: 'Master catalog, beat planning, distributor analytics, full control',
                icon: Icons.admin_panel_settings_rounded,
                color: const Color(0xFF16A34A),
                onTap: () {
                  Navigator.pop(ctx);
                  ref.read(authNotifierProvider.notifier).loginDemo('admin');
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDemoRoleTile({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withOpacity(0.35)),
          color: color.withOpacity(0.06),
        ),
        child: Row(
          children: [
            CircleAvatar(
              backgroundColor: color.withOpacity(0.15),
              child: Icon(icon, color: color, size: 22),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: context.textPrimary),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    style: TextStyle(fontSize: 11, color: context.textSecondary, height: 1.3),
                  ),
                ],
              ),
            ),
            Icon(Icons.arrow_forward_ios_rounded, size: 14, color: color),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authNotifierProvider);

    ref.listen<AuthState>(authNotifierProvider, (previous, next) {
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
                  // Official BeatPilot App Brand Icon
                  Center(
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(22),
                        boxShadow: [
                          BoxShadow(
                            color: AppConstants.deepBlue.withOpacity(0.25),
                            blurRadius: 18,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(22),
                        child: Image.asset(
                          'assets/icon/beatpilot_icon.png',
                          width: 80,
                          height: 80,
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'BeatPilot',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 30,
                      fontWeight: FontWeight.bold,
                      color: context.textPrimary,
                      letterSpacing: -0.5,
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

                  // Error Banner
                  if (authState.error != null) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEE2E2),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFFECACA)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.error_outline_rounded, color: AppConstants.errorRed, size: 20),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              authState.error!,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                                color: AppConstants.errorRed,
                              ),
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
                              labelText: 'Username or Phone',
                              hintText: 'e.g. MRPEXE01 or MRPATEL',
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
                                hintText: '••••••',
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
                            onPressed: authState.isLoading ? null : _handleSubmit,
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
                                    _useMpin ? 'Sign In with 6-Digit MPIN' : 'Sign In with Password',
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
                              foregroundColor: AppConstants.primaryOrange,
                              side: const BorderSide(color: AppConstants.primaryOrange),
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
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: AppConstants.royalBlue,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Quick Offline Interactive Demo Access
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: context.softBlue,
                      borderRadius: BorderRadius.circular(AppConstants.cardRadius),
                      border: Border.all(color: context.softBlueBorder),
                    ),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                color: context.brandPrimary.withOpacity(0.12),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Icon(Icons.rocket_launch_rounded, size: 18, color: context.brandPrimary),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Public Showcase / Demo Mode',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.bold,
                                      color: context.textPrimary,
                                    ),
                                  ),
                                  Text(
                                    'Explore full offline booking & dashboards without server',
                                    style: TextStyle(fontSize: 11, color: context.textSecondary),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            onPressed: _showDemoRolePickerSheet,
                            icon: const Icon(Icons.explore_outlined, size: 18),
                            label: const Text('Explore Interactive Demo'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppConstants.royalBlue,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 11),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Privacy Policy Link
                  Center(
                    child: TextButton.icon(
                      onPressed: _showPrivacyPolicyDialog,
                      icon: const Icon(Icons.shield_outlined, size: 15, color: AppConstants.royalBlue),
                      label: const Text(
                        'Privacy Policy & DPDP Data Rights',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppConstants.royalBlue,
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
}
