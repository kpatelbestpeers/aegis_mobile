import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme.dart';
import '../providers/auth_provider.dart';

class SignupScreen extends ConsumerStatefulWidget {
  final bool canCancel;

  const SignupScreen({super.key, this.canCancel = false});

  @override
  ConsumerState<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends ConsumerState<SignupScreen> {
  final _nicknameController = TextEditingController();
  final _pinController = TextEditingController();
  bool _enablePin = false;

  @override
  void dispose() {
    _nicknameController.dispose();
    _pinController.dispose();
    super.dispose();
  }

  void _handleRegister() {
    final nickname = _nicknameController.text.trim();
    final pin = _enablePin ? _pinController.text.trim() : null;

    if (nickname.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a display nickname for this account.')),
      );
      return;
    }

    if (_enablePin && (pin == null || pin.length < 4)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('PIN must be at least 4 digits.')),
      );
      return;
    }

    ref.read(authProvider.notifier).registerZeroKnowledgeAccount(
      nickname: nickname,
      pin: pin,
    );
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authProvider);

    return Scaffold(
      appBar: widget.canCancel
          ? AppBar(
              backgroundColor: Colors.transparent,
              elevation: 0,
              leading: IconButton(
                icon: const Icon(Icons.arrow_back_ios, color: AppTheme.accentCyan),
                onPressed: () => Navigator.of(context).pop(),
              ),
              title: const Text('New Account Profile', style: TextStyle(fontSize: 16)),
            )
          : null,
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF0F172A), AppTheme.background],
          ),
        ),
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 20.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: AppTheme.accentCyan.withOpacity(0.5), width: 2),
                      boxShadow: [
                        BoxShadow(
                          color: AppTheme.accentCyan.withOpacity(0.2),
                          blurRadius: 30,
                          spreadRadius: 5,
                        ),
                      ],
                    ),
                    child: const Icon(
                      Icons.shield_outlined,
                      size: 54,
                      color: AppTheme.accentCyan,
                    ),
                  ),
                ),
                const SizedBox(height: 18),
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
                const SizedBox(height: 6),
                const Text(
                  'Zero-Metadata • E2EE • Spatial Calling',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13,
                    color: AppTheme.textSecondary,
                    letterSpacing: 1.2,
                  ),
                ),
                const SizedBox(height: 24),
                if (authState.isLoading) ...[
                  _buildPoWProgress(authState),
                ] else ...[
                  // Account Setup Card
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: AppTheme.surfaceElevated,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppTheme.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text(
                          'Create Cryptographic Identity',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
                        ),
                        const SizedBox(height: 14),
                        TextField(
                          controller: _nicknameController,
                          style: const TextStyle(color: AppTheme.textPrimary, fontSize: 14),
                          decoration: InputDecoration(
                            labelText: 'Account Nickname (e.g. Alice / Bob)',
                            labelStyle: const TextStyle(color: AppTheme.textSecondary, fontSize: 13),
                            prefixIcon: const Icon(Icons.person_outline, color: AppTheme.accentCyan, size: 20),
                            filled: true,
                            fillColor: AppTheme.surface,
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                        ),
                        const SizedBox(height: 14),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Protect with PIN / Passcode', style: TextStyle(fontSize: 13, color: AppTheme.textPrimary)),
                          subtitle: const Text('Require a local PIN to decrypt chats on app launch', style: TextStyle(fontSize: 11, color: AppTheme.textSecondary)),
                          value: _enablePin,
                          activeColor: AppTheme.accentCyan,
                          onChanged: (val) => setState(() => _enablePin = val),
                        ),
                        if (_enablePin) ...[
                          const SizedBox(height: 10),
                          TextField(
                            controller: _pinController,
                            obscureText: true,
                            keyboardType: TextInputType.number,
                            style: const TextStyle(color: AppTheme.textPrimary, fontSize: 16, letterSpacing: 4),
                            decoration: InputDecoration(
                              labelText: 'Security PIN (4+ digits)',
                              labelStyle: const TextStyle(color: AppTheme.textSecondary, fontSize: 13, letterSpacing: 0),
                              prefixIcon: const Icon(Icons.pin, color: AppTheme.accentCyan, size: 20),
                              filled: true,
                              fillColor: AppTheme.surface,
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  _buildFeatureBullet(Icons.no_accounts, 'No phone number, email, or central password needed'),
                  const SizedBox(height: 10),
                  _buildFeatureBullet(Icons.lock_clock, 'Client-side Proof-of-Work anti-sybil cryptographic challenge'),
                  const SizedBox(height: 10),
                  _buildFeatureBullet(Icons.save_outlined, 'Chats & keys safely preserved locally on this device'),
                  const SizedBox(height: 24),
                  ElevatedButton(
                    onPressed: _handleRegister,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.accentCyan,
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      elevation: 8,
                    ),
                    child: const Text(
                      'INITIALIZE CRYPTOGRAPHIC IDENTITY',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1,
                      ),
                    ),
                  ),
                ],
                if (authState.errorMessage != null) ...[
                  const SizedBox(height: 16),
                  Text(
                    authState.errorMessage!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: AppTheme.accentRed, fontSize: 13),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFeatureBullet(IconData icon, String text) {
    return Row(
      children: [
        Icon(icon, size: 18, color: AppTheme.accentCyan),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(color: AppTheme.textSecondary, fontSize: 12),
          ),
        ),
      ],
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
                'Solving Proof-of-Work...',
                style: TextStyle(fontWeight: FontWeight.w600, color: AppTheme.textPrimary),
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
