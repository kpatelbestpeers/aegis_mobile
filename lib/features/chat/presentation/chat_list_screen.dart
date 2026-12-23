import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/security/secure_keystore.dart';
import '../../auth/providers/auth_provider.dart';
import '../providers/chat_provider.dart';
import '../../calls/presentation/spatial_call_canvas.dart';
import '../../vault/presentation/vault_screen.dart';
import 'chat_screen.dart';
import 'create_group_screen.dart';
import 'hold_folder_screen.dart';
import '../../../core/models/contact_model.dart';
import '../../../core/models/group_model.dart';
import '../../profile/presentation/edit_profile_screen.dart';
import '../../profile/presentation/widgets/user_avatar_widget.dart';

class ChatListScreen extends ConsumerWidget {
  const ChatListScreen({super.key});

  void _showAddContactModal(BuildContext context, WidgetRef ref) async {
    final authState = ref.read(authProvider);
    final myUserId = authState.userId ?? await SecureKeystore.getUserId() ?? '';

    if (!context.mounted) return;

    if (myUserId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Identity not found. Please initialize cryptographic identity first.')),
      );
      return;
    }

    final nicknameCtrl = TextEditingController();
    final userIdCtrl = TextEditingController();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.surfaceElevated,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 24,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Add / Invite Contact',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, color: AppTheme.textSecondary),
                    onPressed: () => Navigator.of(ctx).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              // Share Your Identity Section
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppTheme.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppTheme.accentCyan.withOpacity(0.3)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.share, size: 16, color: AppTheme.accentCyan),
                        SizedBox(width: 8),
                        Text(
                          'Your Cryptographic Identity ID',
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppTheme.accentCyan),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      myUserId,
                      style: const TextStyle(fontSize: 12, fontFamily: 'monospace', color: AppTheme.textPrimary),
                    ),
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          visualDensity: VisualDensity.compact,
                        ),
                        icon: const Icon(Icons.copy, size: 14, color: AppTheme.accentCyan),
                        label: const Text('Copy ID to Share', style: TextStyle(fontSize: 11, color: AppTheme.accentCyan)),
                        onPressed: () {
                          Clipboard.setData(ClipboardData(text: myUserId));
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Your User ID copied to clipboard!')),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              const Text(
                'Connect to Peer',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppTheme.textPrimary),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: nicknameCtrl,
                style: const TextStyle(color: AppTheme.textPrimary, fontSize: 14),
                decoration: InputDecoration(
                  labelText: 'Display Nickname (Optional)',
                  labelStyle: const TextStyle(color: AppTheme.textSecondary, fontSize: 13),
                  filled: true,
                  fillColor: AppTheme.surface,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: userIdCtrl,
                style: const TextStyle(color: AppTheme.textPrimary, fontSize: 14),
                decoration: InputDecoration(
                  labelText: 'Peer @username or User UUID *',
                  labelStyle: const TextStyle(color: AppTheme.textSecondary, fontSize: 13),
                  filled: true,
                  fillColor: AppTheme.surface,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: () async {
                  final nickname = nicknameCtrl.text.trim();
                  final targetId = userIdCtrl.text.trim();

                  if (targetId.isEmpty) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Please enter a @username or User UUID')),
                    );
                    return;
                  }

                  try {
                    final newContact = await ref.read(chatProvider.notifier).addContact(
                      nickname: nickname,
                      targetUserId: targetId,
                    );

                    if (context.mounted) {
                      Navigator.of(ctx).pop();
                      Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => ChatScreen(contact: newContact)),
                      );
                    }
                  } catch (e) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(e.toString().replaceFirst(RegExp(r'^Exception:\s*'), '')),
                          backgroundColor: AppTheme.accentRed,
                        ),
                      );
                    }
                  }
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.accentCyan,
                  foregroundColor: Colors.black,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: const Text('START SECURE CHAT', style: TextStyle(fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        );
      },
    );
  }

  void _showAccountProfileModal(BuildContext context, WidgetRef ref) async {
    final authState = ref.read(authProvider);
    final account = authState.currentAccount;
    if (account == null) return;

    showModalBottomSheet(
      context: context,
      backgroundColor: AppTheme.surfaceElevated,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  UserAvatarWidget(
                    avatarUrl: account.avatarUrl,
                    fallbackText: account.nickname,
                    radius: 30,
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          account.nickname,
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
                        ),
                        Text(
                          '@${account.username}',
                          style: const TextStyle(fontSize: 13, color: AppTheme.accentCyan, fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Container(
                              width: 8,
                              height: 8,
                              decoration: const BoxDecoration(
                                color: AppTheme.accentNeonGreen,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 6),
                            const Text(
                              'Identity Active • E2EE Encrypted',
                              style: TextStyle(fontSize: 11, color: AppTheme.accentNeonGreen),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, color: AppTheme.textSecondary),
                    onPressed: () => Navigator.of(ctx).pop(),
                  ),
                ],
              ),
              if (account.email != null && account.email!.isNotEmpty || account.phoneNumber != null && account.phoneNumber!.isNotEmpty) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: AppTheme.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppTheme.border),
                  ),
                  child: Column(
                    children: [
                      if (account.email != null && account.email!.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2.0),
                          child: Row(
                            children: [
                              const Icon(Icons.email_outlined, size: 16, color: AppTheme.accentCyan),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(account.email!, style: const TextStyle(fontSize: 13, color: AppTheme.textPrimary)),
                              ),
                            ],
                          ),
                        ),
                      if (account.phoneNumber != null && account.phoneNumber!.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2.0),
                          child: Row(
                            children: [
                              const Icon(Icons.phone_outlined, size: 16, color: AppTheme.accentCyan),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(account.phoneNumber!, style: const TextStyle(fontSize: 13, color: AppTheme.textPrimary)),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 14),
              // Edit Profile Button
              ElevatedButton.icon(
                icon: const Icon(Icons.edit_outlined, size: 18, color: Colors.black),
                label: const Text('Edit Profile (Picture, Email, Mobile)', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.black)),
                onPressed: () {
                  Navigator.of(ctx).pop();
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const EditProfileScreen()),
                  );
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.accentCyan,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
              ),
              const SizedBox(height: 18),
              // User ID Card
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppTheme.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppTheme.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Your Cryptographic User ID', style: TextStyle(fontSize: 11, color: AppTheme.textSecondary)),
                    const SizedBox(height: 4),
                    Text(
                      account.userId,
                      style: const TextStyle(fontSize: 12, fontFamily: 'monospace', color: AppTheme.textPrimary),
                    ),
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        icon: const Icon(Icons.copy, size: 14, color: AppTheme.accentCyan),
                        label: const Text('Copy ID', style: TextStyle(fontSize: 11, color: AppTheme.accentCyan)),
                        onPressed: () {
                          Clipboard.setData(ClipboardData(text: account.userId));
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('User ID copied to clipboard!')),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              // Backup Key Button
              OutlinedButton.icon(
                icon: const Icon(Icons.vpn_key_outlined, size: 18, color: AppTheme.accentPurple),
                label: const Text('Export Private Key Backup', style: TextStyle(color: AppTheme.accentPurple)),
                onPressed: () {
                  showDialog(
                    context: context,
                    builder: (dCtx) => AlertDialog(
                      backgroundColor: AppTheme.surfaceElevated,
                      title: const Text('Account Backup Key', style: TextStyle(color: AppTheme.textPrimary)),
                      content: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Keep this private key safe. Anyone with this key can decrypt your end-to-end encrypted identity.',
                            style: TextStyle(color: AppTheme.accentRed, fontSize: 12),
                          ),
                          const SizedBox(height: 12),
                          SelectableText(
                            account.privateKey,
                            style: const TextStyle(fontFamily: 'monospace', fontSize: 11, color: AppTheme.textPrimary),
                          ),
                        ],
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.of(dCtx).pop(),
                          child: const Text('Close'),
                        ),
                        ElevatedButton.icon(
                          icon: const Icon(Icons.copy, size: 14),
                          label: const Text('Copy Key'),
                          style: ElevatedButton.styleFrom(backgroundColor: AppTheme.accentPurple),
                          onPressed: () {
                            Clipboard.setData(ClipboardData(text: account.privateKey));
                            Navigator.of(dCtx).pop();
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Private key copied to clipboard')),
                            );
                          },
                        ),
                      ],
                    ),
                  );
                },
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: AppTheme.accentPurple),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
              ),
              const SizedBox(height: 12),
              // Switch Account / Sign Out Button
              ElevatedButton.icon(
                icon: const Icon(Icons.logout, size: 18, color: Colors.white),
                label: const Text('Switch Account / Lock', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
                onPressed: () {
                  Navigator.of(ctx).pop();
                  ref.read(authProvider.notifier).logout();
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.accentRed.withOpacity(0.85),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authProvider);
    final account = authState.currentAccount;
    final nickname = account?.nickname ?? 'User';
    final contactsAsync = ref.watch(contactsProvider);
    final airGappedContactsAsync = ref.watch(airGappedContactsProvider);
    final airGappedCount = airGappedContactsAsync.value?.length ?? 0;
    final onlineStatuses = ref.watch(chatProvider.select((s) => s.onlineStatuses));
    final groups = ref.watch(chatProvider.select((s) => s.groups));
    final invitations = ref.watch(chatProvider.select((s) => s.groupInvitations));

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: AppTheme.accentCyan.withOpacity(0.15),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.shield, color: AppTheme.accentCyan, size: 20),
            ),
            const SizedBox(width: 10),
            const Text('AEGIS SECURE'),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.group_add_outlined, color: AppTheme.accentCyan),
            tooltip: 'New Group',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const CreateGroupScreen()),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.lock_rounded, color: AppTheme.accentPurple),
            tooltip: 'Secret Vault',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const VaultScreen()),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.radar, color: AppTheme.accentNeonGreen),
            tooltip: 'Spatial Mesh Call',
            onPressed: () {
              final myId = ref.read(authProvider).userId ?? 'me';
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => SpatialCallCanvas(
                    roomId: 'aegis-global-mesh-room',
                    currentUserId: myId,
                  ),
                ),
              );
            },
          ),
          InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: () => _showAccountProfileModal(context, ref),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              child: Row(
                children: [
                  UserAvatarWidget(
                    avatarUrl: account?.avatarUrl,
                    fallbackText: nickname,
                    radius: 14,
                  ),
                  const SizedBox(width: 6),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 80),
                    child: Text(
                      nickname,
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppTheme.textPrimary),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        children: [
          // Pending Group Invitations
          if (invitations.isNotEmpty)
            Container(
              margin: const EdgeInsets.fromLTRB(12, 10, 12, 4),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppTheme.accentCyan.withOpacity(0.10),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppTheme.accentCyan.withOpacity(0.35)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.group_add_rounded, size: 18, color: AppTheme.accentCyan),
                      const SizedBox(width: 8),
                      Text(
                        'Group Invitation${invitations.length > 1 ? 's' : ''} (${invitations.length})',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: AppTheme.accentCyan,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ...invitations.map((inv) => Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          decoration: BoxDecoration(
                            color: AppTheme.surface,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: AppTheme.border),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      inv.groupName,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        color: AppTheme.textPrimary,
                                        fontSize: 14,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      'Invited by ${inv.invitedByName} • ${inv.memberCount} member(s)',
                                      style: const TextStyle(color: AppTheme.textSecondary, fontSize: 11),
                                    ),
                                  ],
                                ),
                              ),
                              TextButton(
                                onPressed: () async {
                                  await ref.read(chatProvider.notifier).rejectGroupInvitation(inv.groupId);
                                },
                                child: const Text('Reject', style: TextStyle(color: AppTheme.accentRed, fontSize: 12)),
                              ),
                              const SizedBox(width: 4),
                              ElevatedButton(
                                onPressed: () async {
                                  await ref.read(chatProvider.notifier).acceptGroupInvitation(inv.groupId);
                                },
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppTheme.accentNeonGreen,
                                  foregroundColor: Colors.black,
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                  minimumSize: Size.zero,
                                ),
                                child: const Text('Join', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                              ),
                            ],
                          ),
                        ),
                      )),
                ],
              ),
            ),
          // Air-Gapped Hold Folder Banner
          if (airGappedCount > 0)
            GestureDetector(
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const HoldFolderScreen()),
                );
              },
              child: Container(
                margin: const EdgeInsets.all(12),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: AppTheme.accentPurple.withOpacity(0.18),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppTheme.accentPurple.withOpacity(0.4)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.folder_special, color: AppTheme.accentPurple),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Hold Folder (Air-Gapped)',
                            style: TextStyle(fontWeight: FontWeight.bold, color: AppTheme.textPrimary, fontSize: 14),
                          ),
                          Text(
                            '$airGappedCount untrusted contact request(s)',
                            style: const TextStyle(color: AppTheme.textSecondary, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right, color: AppTheme.textSecondary),
                  ],
                ),
              ),
            ),
          // Contacts & Groups List
          Expanded(
            child: contactsAsync.when(
              data: (contacts) {
                final items = <_ChatListItem>[
                  for (final g in groups) _ChatListItem.group(g),
                  for (final c in contacts) _ChatListItem.contact(c),
                ]..sort((a, b) => b.sortTime.compareTo(a.sortTime));

                if (items.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.lock_open_outlined, size: 60, color: AppTheme.textSecondary.withOpacity(0.4)),
                        const SizedBox(height: 16),
                        const Text(
                          'No Active Conversations',
                          style: TextStyle(color: AppTheme.textPrimary, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Tap + to add a contact or tap the Group icon to create a group',
                          style: TextStyle(color: AppTheme.textSecondary, fontSize: 13),
                        ),
                      ],
                    ),
                  );
                }

                return ListView.separated(
                  itemCount: items.length,
                  separatorBuilder: (_, __) => const Divider(height: 1, color: AppTheme.border),
                  itemBuilder: (context, index) {
                    final item = items[index];
                    if (item.group != null) {
                      final group = item.group!;
                      return ListTile(
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        leading: CircleAvatar(
                          backgroundColor: AppTheme.accentCyan.withOpacity(0.16),
                          child: const Icon(Icons.groups_rounded, color: AppTheme.accentCyan),
                        ),
                        title: Row(
                          children: [
                            Flexible(
                              child: Text(
                                group.name,
                                style: const TextStyle(fontWeight: FontWeight.w600, color: AppTheme.textPrimary),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 8),
                            if (group.isAdmin)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: AppTheme.accentCyan.withOpacity(0.18),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: const Text(
                                  'ADMIN',
                                  style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: AppTheme.accentCyan),
                                ),
                              ),
                            const SizedBox(width: 6),
                            Text(
                              '${group.memberCount} members',
                              style: const TextStyle(color: AppTheme.textSecondary, fontSize: 11),
                            ),
                          ],
                        ),
                        subtitle: Text(
                          group.lastMessagePreview ?? 'Encrypted Group Channel',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: AppTheme.textSecondary, fontSize: 13),
                        ),
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(builder: (_) => ChatScreen(group: group)),
                          );
                        },
                      );
                    }

                    final contact = item.contact!;
                    final isOnline = onlineStatuses[contact.id] ?? false;
                    return ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      leading: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          UserAvatarWidget(
                            avatarUrl: contact.avatarUrl,
                            fallbackText: contact.nickname,
                            radius: 20,
                          ),
                          Positioned(
                            right: -1,
                            bottom: -1,
                            child: Container(
                              width: 12,
                              height: 12,
                              decoration: BoxDecoration(
                                color: isOnline ? AppTheme.accentNeonGreen : AppTheme.textSecondary,
                                shape: BoxShape.circle,
                                border: Border.all(color: AppTheme.background, width: 2),
                              ),
                            ),
                          ),
                        ],
                      ),
                      title: Row(
                        children: [
                          Flexible(
                            child: Text(
                              contact.nickname,
                              style: const TextStyle(fontWeight: FontWeight.w600, color: AppTheme.textPrimary),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            isOnline ? 'Online' : 'Offline',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                              color: isOnline ? AppTheme.accentNeonGreen : AppTheme.textSecondary,
                            ),
                          ),
                        ],
                      ),
                      subtitle: Text(
                        contact.lastMessagePreview ?? 'E2EE Encrypted Channel Established',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: AppTheme.textSecondary, fontSize: 13),
                      ),
                      trailing: contact.unreadCount > 0
                          ? Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: AppTheme.accentCyan,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                '${contact.unreadCount}',
                                style: const TextStyle(
                                  color: Colors.black,
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            )
                          : null,
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(builder: (_) => ChatScreen(contact: contact)),
                        );
                      },
                    );
                  },
                );
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, _) => Center(child: Text('Error: $err', style: const TextStyle(color: AppTheme.accentRed))),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: AppTheme.accentCyan,
        foregroundColor: Colors.black,
        child: const Icon(Icons.add_comment_rounded),
        onPressed: () => _showAddContactModal(context, ref),
      ),
    );
  }
}

class _ChatListItem {
  final ContactModel? contact;
  final GroupModel? group;

  _ChatListItem.contact(this.contact) : group = null;
  _ChatListItem.group(this.group) : contact = null;

  DateTime get sortTime {
    if (group != null) {
      return group!.lastMessageTimestamp ?? group!.createdAt;
    }
    return contact!.lastMessageTimestamp ?? contact!.createdAt;
  }
}
