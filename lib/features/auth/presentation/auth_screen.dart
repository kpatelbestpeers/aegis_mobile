import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme.dart';
import '../providers/auth_provider.dart';

class AuthScreen extends ConsumerStatefulWidget {
  final bool initialIsSignUp;

  const AuthScreen({super.key, this.initialIsSignUp = false});

  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;

  // Sign In controllers
  final _signInUsernameController = TextEditingController();
  final _signInPasscodeController = TextEditingController();
  bool _signInObscure = true;

  // Sign Up controllers
  final _signUpUsernameController = TextEditingController();
  final _signUpNicknameController = TextEditingController();
  final _signUpPasscodeController = TextEditingController();
  final _signUpConfirmPasscodeController = TextEditingController();
  bool _signUpObscure = true;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 2,
      vsync: this,
      initialIndex: widget.initialIsSignUp ? 1 : 0,
    );
    _tabController.addListener(() {
      if (_tabController.indexIsChanging) {
        ref.read(authProvider.notifier).clearError();
        if (_tabController.index == 0) {
          ref.read(authProvider.notifier).reloadSavedAccounts();
        }
      }
      setState(() {});
    });

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await ref.read(authProvider.notifier).reloadSavedAccounts();
      final accounts = ref.read(authProvider).savedAccounts;
      if (mounted && _signInUsernameController.text.isEmpty && accounts.isNotEmpty) {
        setState(() {
          _signInUsernameController.text = accounts.first.username;
        });
      }
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    _signInUsernameController.dispose();
    _signInPasscodeController.dispose();
    _signUpUsernameController.dispose();
    _signUpNicknameController.dispose();
    _signUpPasscodeController.dispose();
    _signUpConfirmPasscodeController.dispose();
    super.dispose();
  }

  Future<void> _handleSignIn() async {
    final username = _signInUsernameController.text.trim();
    final passcode = _signInPasscodeController.text.trim();

    if (username.isEmpty || passcode.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter both username and passcode.')),
      );
      return;
    }

    final success = await ref.read(authProvider.notifier).signIn(
      username: username,
      passcode: passcode,
    );
    if (!success && mounted) {
      final err = ref.read(authProvider).errorMessage;
      if (err != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppTheme.accentRed,
            content: Text(err),
          ),
        );
      }
    }
  }

  Future<void> _handleSignUp() async {
    final username = _signUpUsernameController.text.trim();
    final nickname = _signUpNicknameController.text.trim();
    final passcode = _signUpPasscodeController.text.trim();
    final confirm = _signUpConfirmPasscodeController.text.trim();

    if (username.isEmpty || passcode.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a username and passcode.')),
      );
      return;
    }

    if (passcode.length < 4) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Passcode must be at least 4 characters.')),
      );
      return;
    }

    if (passcode != confirm) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Passcodes do not match.')),
      );
      return;
    }

    final success = await ref.read(authProvider.notifier).signUp(
      username: username,
      passcode: passcode,
      nickname: nickname.isNotEmpty ? nickname : username,
    );
    if (!success && mounted) {
      final err = ref.read(authProvider).errorMessage;
      if (err != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppTheme.accentRed,
            content: Text(err),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authProvider);

    return Scaffold(
      backgroundColor: const Color(0xFF070A0E),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF0D1524), Color(0xFF070A0E)],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 20.0),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Shield Icon & Title
                    Center(
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: AppTheme.accentCyan.withOpacity(0.5), width: 2),
                          boxShadow: [
                            BoxShadow(
                              color: AppTheme.accentCyan.withOpacity(0.2),
                              blurRadius: 24,
                              spreadRadius: 4,
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.shield_outlined,
                          size: 46,
                          color: AppTheme.accentCyan,
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      'AEGIS',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 4,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Zero-Metadata • E2EE • Spatial Calling',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        color: AppTheme.textSecondary,
                        letterSpacing: 1.2,
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Error Message
                    if (authState.errorMessage != null) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                          color: AppTheme.accentRed.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppTheme.accentRed.withOpacity(0.4)),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.error_outline, color: AppTheme.accentRed, size: 18),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                authState.errorMessage!,
                                style: const TextStyle(color: AppTheme.accentRed, fontSize: 13),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],

                    if (authState.isLoading) ...[
                      _buildPoWProgress(authState),
                    ] else ...[
                      // Tab Bar
                      Container(
                        decoration: BoxDecoration(
                          color: AppTheme.surfaceElevated,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppTheme.border),
                        ),
                        child: TabBar(
                          controller: _tabController,
                          indicator: BoxDecoration(
                            color: AppTheme.accentCyan,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          labelColor: Colors.black,
                          unselectedLabelColor: AppTheme.textSecondary,
                          labelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                          tabs: const [
                            Tab(text: 'SIGN IN'),
                            Tab(text: 'SIGN UP'),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),

                      // Tab View Form
                      Container(
                        padding: const EdgeInsets.all(22),
                        decoration: BoxDecoration(
                          color: AppTheme.surfaceElevated,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: AppTheme.border),
                        ),
                        child: SizedBox(
                          height: _tabController.index == 0 ? 340 : 440,
                          child: TabBarView(
                            controller: _tabController,
                            children: [
                              _buildSignInForm(authState),
                              _buildSignUpForm(authState),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSignInForm(AuthState authState) {
    final savedAccounts = authState.savedAccounts;

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Saved accounts quick chips
          if (savedAccounts.isNotEmpty) ...[
            const Text(
              'Saved on this device:',
              style: TextStyle(fontSize: 11, color: AppTheme.textSecondary, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: savedAccounts.map((acc) {
                final isSelected = _signInUsernameController.text.trim().toLowerCase() == acc.username.toLowerCase();
                return ActionChip(
                  avatar: CircleAvatar(
                    radius: 10,
                    backgroundColor: isSelected ? Colors.black : AppTheme.accentCyan,
                    child: Text(
                      acc.username.isNotEmpty ? acc.username[0].toUpperCase() : '?',
                      style: TextStyle(
                        fontSize: 10,
                        color: isSelected ? AppTheme.accentCyan : Colors.black,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  label: Text(
                    acc.username,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                      color: isSelected ? Colors.black : AppTheme.textPrimary,
                    ),
                  ),
                  backgroundColor: isSelected ? AppTheme.accentCyan : AppTheme.surface,
                  side: BorderSide(color: isSelected ? AppTheme.accentCyan : AppTheme.border),
                  onPressed: () {
                    setState(() {
                      _signInUsernameController.text = acc.username;
                    });
                  },
                );
              }).toList(),
            ),
            const SizedBox(height: 12),
          ],

          TextField(
            controller: _signInUsernameController,
            style: const TextStyle(color: AppTheme.textPrimary, fontSize: 14),
            decoration: InputDecoration(
              labelText: 'Username',
              labelStyle: const TextStyle(color: AppTheme.textSecondary, fontSize: 13),
              prefixIcon: const Icon(Icons.person_outline, color: AppTheme.accentCyan, size: 20),
              filled: true,
              fillColor: AppTheme.surface,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
          const SizedBox(height: 12),

          TextField(
            controller: _signInPasscodeController,
            obscureText: _signInObscure,
            style: const TextStyle(color: AppTheme.textPrimary, fontSize: 14),
            decoration: InputDecoration(
              labelText: 'Passcode / Password',
              labelStyle: const TextStyle(color: AppTheme.textSecondary, fontSize: 13),
              prefixIcon: const Icon(Icons.lock_outline, color: AppTheme.accentCyan, size: 20),
              suffixIcon: IconButton(
                icon: Icon(_signInObscure ? Icons.visibility_off : Icons.visibility, color: AppTheme.textSecondary, size: 18),
                onPressed: () => setState(() => _signInObscure = !_signInObscure),
              ),
              filled: true,
              fillColor: AppTheme.surface,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onSubmitted: (_) => _handleSignIn(),
          ),
          const SizedBox(height: 20),

          ElevatedButton(
            onPressed: _handleSignIn,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.accentCyan,
              foregroundColor: Colors.black,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              elevation: 4,
            ),
            child: const Text('SIGN IN', style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1)),
          ),
          const SizedBox(height: 10),

          Center(
            child: TextButton(
              onPressed: () {
                _tabController.animateTo(1);
              },
              child: const Text(
                "Don't have an account? Sign Up",
                style: TextStyle(color: AppTheme.accentCyan, fontSize: 12),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSignUpForm(AuthState authState) {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _signUpUsernameController,
            style: const TextStyle(color: AppTheme.textPrimary, fontSize: 14),
            decoration: InputDecoration(
              labelText: 'Username (unique handle, e.g. alice)',
              labelStyle: const TextStyle(color: AppTheme.textSecondary, fontSize: 13),
              prefixIcon: const Icon(Icons.alternate_email, color: AppTheme.accentCyan, size: 20),
              filled: true,
              fillColor: AppTheme.surface,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
          const SizedBox(height: 10),

          TextField(
            controller: _signUpNicknameController,
            style: const TextStyle(color: AppTheme.textPrimary, fontSize: 14),
            decoration: InputDecoration(
              labelText: 'Display Nickname (optional, e.g. Alice)',
              labelStyle: const TextStyle(color: AppTheme.textSecondary, fontSize: 13),
              prefixIcon: const Icon(Icons.person_outline, color: AppTheme.accentCyan, size: 20),
              filled: true,
              fillColor: AppTheme.surface,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
          const SizedBox(height: 10),

          TextField(
            controller: _signUpPasscodeController,
            obscureText: _signUpObscure,
            style: const TextStyle(color: AppTheme.textPrimary, fontSize: 14),
            decoration: InputDecoration(
              labelText: 'Passcode / Password (4+ chars)',
              labelStyle: const TextStyle(color: AppTheme.textSecondary, fontSize: 13),
              prefixIcon: const Icon(Icons.lock_outline, color: AppTheme.accentCyan, size: 20),
              suffixIcon: IconButton(
                icon: Icon(_signUpObscure ? Icons.visibility_off : Icons.visibility, color: AppTheme.textSecondary, size: 18),
                onPressed: () => setState(() => _signUpObscure = !_signUpObscure),
              ),
              filled: true,
              fillColor: AppTheme.surface,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
          const SizedBox(height: 10),

          TextField(
            controller: _signUpConfirmPasscodeController,
            obscureText: _signUpObscure,
            style: const TextStyle(color: AppTheme.textPrimary, fontSize: 14),
            decoration: InputDecoration(
              labelText: 'Confirm Passcode',
              labelStyle: const TextStyle(color: AppTheme.textSecondary, fontSize: 13),
              prefixIcon: const Icon(Icons.lock_clock, color: AppTheme.accentCyan, size: 20),
              filled: true,
              fillColor: AppTheme.surface,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onSubmitted: (_) => _handleSignUp(),
          ),
          const SizedBox(height: 16),

          ElevatedButton(
            onPressed: _handleSignUp,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.accentCyan,
              foregroundColor: Colors.black,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              elevation: 4,
            ),
            child: const Text('CREATE ACCOUNT & SIGN UP', style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1)),
          ),
          const SizedBox(height: 6),

          Center(
            child: TextButton(
              onPressed: () {
                _tabController.animateTo(0);
              },
              child: const Text(
                'Already registered? Sign In',
                style: TextStyle(color: AppTheme.accentCyan, fontSize: 12),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPoWProgress(AuthState state) {
    final progress = state.powProgress;
    final pct = progress?.estimatedProgress ?? 0.0;
    final hps = progress?.hashesPerSecond ?? 0;
    final attempts = progress?.attempts ?? 0;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppTheme.surfaceElevated,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.border),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Generating Identity & Solving PoW...',
                style: TextStyle(fontWeight: FontWeight.w600, color: AppTheme.textPrimary, fontSize: 13),
              ),
              Text(
                '${(pct * 100).toInt()}%',
                style: const TextStyle(color: AppTheme.accentCyan, fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: pct,
              minHeight: 8,
              backgroundColor: AppTheme.background,
              valueColor: const AlwaysStoppedAnimation<Color>(AppTheme.accentCyan),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Hashes: $attempts',
                style: const TextStyle(color: AppTheme.textSecondary, fontSize: 12),
              ),
              Text(
                '$hps H/s',
                style: const TextStyle(color: AppTheme.accentNeonGreen, fontSize: 12, fontFamily: 'monospace'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
