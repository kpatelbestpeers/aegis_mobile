import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/models/contact_model.dart';
import '../../../core/theme/app_theme.dart';
import '../providers/chat_provider.dart';
import 'chat_screen.dart';

class HoldFolderScreen extends ConsumerWidget {
  const HoldFolderScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final airGappedContactsAsync = ref.watch(airGappedContactsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Air-Gapped Hold Folder'),
      ),
      body: airGappedContactsAsync.when(
        data: (contacts) {
          if (contacts.isEmpty) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.shield_outlined, size: 64, color: AppTheme.accentNeonGreen.withOpacity(0.4)),
                  const SizedBox(height: 16),
                  const Text(
                    'No Air-Gapped Requests',
                    style: TextStyle(color: AppTheme.textPrimary, fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'All unknown incoming messages remain sandboxed here\nuntil you explicitly accept them.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppTheme.textSecondary, fontSize: 12),
                  ),
                ],
              ),
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: contacts.length,
            separatorBuilder: (_, __) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final contact = contacts[index];
              return _buildAirGappedCard(context, ref, contact);
            },
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text('Error: $err', style: const TextStyle(color: AppTheme.accentRed))),
      ),
    );
  }

  Widget _buildAirGappedCard(BuildContext context, WidgetRef ref, ContactModel contact) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.surfaceElevated,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                backgroundColor: AppTheme.accentPurple.withOpacity(0.2),
                child: const Icon(Icons.lock_clock, color: AppTheme.accentPurple, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      contact.nickname,
                      style: const TextStyle(
                        color: AppTheme.textPrimary,
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                    Text(
                      'ID: ${contact.publicIdentityKey.substring(0, 12)}...',
                      style: const TextStyle(color: AppTheme.textSecondary, fontSize: 11, fontFamily: 'monospace'),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: AppTheme.accentRed.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: const Text(
                  'SANDBOXED',
                  style: TextStyle(color: AppTheme.accentRed, fontSize: 10, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppTheme.surface,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              contact.lastMessagePreview ?? '[Encrypted Content Blurred]',
              style: const TextStyle(color: AppTheme.textSecondary, fontSize: 13, fontStyle: FontStyle.italic),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              OutlinedButton(
                onPressed: () {
                  // Block or Delete
                },
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppTheme.accentRed,
                  side: const BorderSide(color: AppTheme.accentRed),
                ),
                child: const Text('Block & Discard'),
              ),
              const SizedBox(width: 10),
              ElevatedButton(
                onPressed: () async {
                  await ref.read(chatProvider.notifier).acceptContact(contact.id);
                  if (context.mounted) {
                    Navigator.of(context).pop();
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => ChatScreen(contact: contact.copyWith(isAirGapped: false)),
                      ),
                    );
                  }
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.accentCyan,
                  foregroundColor: Colors.black,
                ),
                child: const Text('Accept & Decrypt'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
