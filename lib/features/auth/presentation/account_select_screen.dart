import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/models/account_model.dart';
import '../providers/auth_provider.dart';
import 'auth_screen.dart';

class AccountSelectScreen extends ConsumerStatefulWidget {
  const AccountSelectScreen({super.key});

  @override
  ConsumerState<AccountSelectScreen> createState() => _AccountSelectScreenState();
}

class _AccountSelectScreenState extends ConsumerState<AccountSelectScreen> {
  void _promptPinAndLogin(AccountProfile account) {
    if (!account.hasPin) {
      ref.read(authProvider.notifier).loginToAccount(account);
      return;
    }

    final pinController = TextEditingController();
    String? pinError;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            backgroundColor: AppTheme.surfaceElevated,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: Row(
              children: [
                const Icon(Icons.lock_outline, color: AppTheme.accentCyan, size: 22),
                const SizedBox(width: 10),
                Text('Unlock ${account.nickname}', style: const TextStyle(fontSize: 17, color: AppTheme.textPrimary)),
              ],
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Enter your security PIN or passcode to decrypt and unlock your local message history.',
                  style: TextStyle(color: AppTheme.textSecondary, fontSize: 13),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: pinController,
                  autofocus: true,
                  obscureText: true,
                  keyboardType: TextInputType.number,
                  style: const TextStyle(color: AppTheme.textPrimary, fontSize: 18, letterSpacing: 6),
                  decoration: InputDecoration(
                    labelText: 'Passcode / PIN',
                    labelStyle: const TextStyle(color: AppTheme.textSecondary, letterSpacing: 0),
                    errorText: pinError,
                    filled: true,
                    fillColor: AppTheme.surface,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  onSubmitted: (_) async {
                    final pin = pinController.text.trim();
                    final success = await ref.read(authProvider.notifier).loginToAccount(account, pin: pin);
                    if (success) {
                      if (ctx.mounted) Navigator.of(ctx).pop();
                    } else {
                      setDialogState(() => pinError = 'Incorrect PIN');
                    }
                  },
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('Cancel', style: TextStyle(color: AppTheme.textSecondary)),
              ),
              ElevatedButton(
                onPressed: () async {
                  final pin = pinController.text.trim();
                  final success = await ref.read(authProvider.notifier).loginToAccount(account, pin: pin);
                  if (success) {
                    if (ctx.mounted) Navigator.of(ctx).pop();
                  } else {
                    setDialogState(() => pinError = 'Incorrect PIN');
                  }
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.accentCyan,
                  foregroundColor: Colors.black,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
                child: const Text('Unlock & Enter', style: TextStyle(fontWeight: FontWeight.bold)),
              ),
            ],
          );
        },
      ),
    );
  }

  void _confirmDeleteAccount(AccountProfile account) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surfaceElevated,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Delete Account Profile?', style: TextStyle(color: AppTheme.accentRed)),
        content: Text(
          'Are you sure you want to remove "${account.nickname}" from this device? All local chat history and cryptographic keys for this identity will be permanently deleted.',
          style: const TextStyle(color: AppTheme.textSecondary, fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel', style: TextStyle(color: AppTheme.textSecondary)),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              ref.read(authProvider.notifier).deleteAccount(account.userId);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.accentRed,
              foregroundColor: Colors.white,
            ),
            child: const Text('Delete Permanently'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authProvider);
    final accounts = authState.savedAccounts;

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF0F172A), AppTheme.background],
          ),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 24.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 16),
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
                      size: 48,
                      color: AppTheme.accentCyan,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'AEGIS',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 4,
                    color: AppTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Select Account Profile to Decrypt Chats',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13,
                    color: AppTheme.textSecondary,
                  ),
                ),
                const SizedBox(height: 24),
                Expanded(
                  child: ListView.separated(
                    itemCount: accounts.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      final acc = accounts[index];
                      final lastActiveStr = DateFormat('MMM d, HH:mm').format(acc.lastActiveAt);

                      return Material(
                        color: Colors.transparent,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(16),
                          onTap: () => _promptPinAndLogin(acc),
                          child: Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: AppTheme.surfaceElevated,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: AppTheme.border),
                            ),
                            child: Row(
                              children: [
                                CircleAvatar(
                                  radius: 24,
                                  backgroundColor: AppTheme.surface,
                                  child: Text(
                                    acc.nickname.isNotEmpty ? acc.nickname.substring(0, 1).toUpperCase() : '?',
                                    style: const TextStyle(
                                      color: AppTheme.accentCyan,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 18,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Flexible(
                                            child: Text(
                                              acc.nickname,
                                              style: const TextStyle(
                                                fontSize: 16,
                                                fontWeight: FontWeight.bold,
                                                color: AppTheme.textPrimary,
                                              ),
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                          if (acc.hasPin) ...[
                                            const SizedBox(width: 6),
                                            const Icon(Icons.lock, size: 14, color: AppTheme.accentPurple),
                                          ],
                                        ],
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        'ID: ${acc.userId.length > 12 ? acc.userId.substring(0, 12) : acc.userId}...',
                                        style: const TextStyle(
                                          fontSize: 11,
                                          fontFamily: 'monospace',
                                          color: AppTheme.textSecondary,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        'Active: $lastActiveStr',
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: AppTheme.textSecondary.withOpacity(0.7),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.delete_outline, color: AppTheme.textSecondary, size: 20),
                                  tooltip: 'Delete Account',
                                  onPressed: () => _confirmDeleteAccount(acc),
                                ),
                                const Icon(Icons.arrow_forward_ios, size: 14, color: AppTheme.accentCyan),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 16),
                OutlinedButton.icon(
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const AuthScreen(initialIsSignUp: true)),
                    );
                  },
                  icon: const Icon(Icons.person_add_outlined, color: AppTheme.accentCyan),
                  label: const Text(
                    'CREATE NEW ACCOUNT',
                    style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 0.5),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppTheme.accentCyan,
                    side: const BorderSide(color: AppTheme.accentCyan),
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
                const SizedBox(height: 12),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
