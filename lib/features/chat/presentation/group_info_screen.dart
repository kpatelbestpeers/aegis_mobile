import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/models/group_model.dart';
import '../../../core/theme/app_theme.dart';
import '../../auth/providers/auth_provider.dart';
import '../../profile/presentation/widgets/user_avatar_widget.dart';
import '../providers/chat_provider.dart';

class GroupInfoScreen extends ConsumerStatefulWidget {
  final GroupModel group;

  const GroupInfoScreen({super.key, required this.group});

  @override
  ConsumerState<GroupInfoScreen> createState() => _GroupInfoScreenState();
}

class _GroupInfoScreenState extends ConsumerState<GroupInfoScreen> {
  late GroupModel _group;
  List<GroupMemberModel> _members = [];
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _group = widget.group;
    _loadDetails();
  }

  Future<void> _loadDetails() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final res = await ref.read(apiClientProvider).fetchGroupDetails(_group.id);
      final groupJson = Map<String, dynamic>.from(res['group'] as Map);
      final rawMembers = res['members'] as List<dynamic>? ?? [];
      if (!mounted) return;
      setState(() {
        _group = GroupModel.fromJson(groupJson);
        _members = rawMembers
            .map((e) => GroupMemberModel.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceFirst(RegExp(r'^Exception:\s*'), '');
        _isLoading = false;
      });
    }
  }

  Future<void> _showInviteDialog() async {
    final identifierCtrl = TextEditingController();
    final contacts = await ref.read(contactsProvider.future);
    final existingIds = _members.map((m) => m.userId).toSet();
    final candidates = contacts.where((c) => !existingIds.contains(c.id)).toList();
    final selected = <String>{};

    if (!mounted) return;
    await showDialog(
      context: context,
      builder: (dCtx) => StatefulBuilder(
        builder: (dCtx, setDialogState) => AlertDialog(
          backgroundColor: AppTheme.surfaceElevated,
          title: const Text('Invite Members', style: TextStyle(color: AppTheme.textPrimary, fontSize: 16)),
          content: SizedBox(
            width: 340,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: identifierCtrl,
                    style: const TextStyle(color: AppTheme.textPrimary, fontSize: 13),
                    decoration: const InputDecoration(
                      labelText: 'Username or User ID',
                      hintText: '@username or UUID',
                    ),
                  ),
                  if (candidates.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    const Text('Or select contacts:', style: TextStyle(color: AppTheme.textSecondary, fontSize: 12)),
                    ...candidates.map((c) => CheckboxListTile(
                          dense: true,
                          value: selected.contains(c.id),
                          activeColor: AppTheme.accentCyan,
                          title: Text(c.nickname, style: const TextStyle(color: AppTheme.textPrimary, fontSize: 13)),
                          onChanged: (v) {
                            setDialogState(() {
                              if (v == true) {
                                selected.add(c.id);
                              } else {
                                selected.remove(c.id);
                              }
                            });
                          },
                        )),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dCtx).pop(),
              child: const Text('Cancel', style: TextStyle(color: AppTheme.textSecondary)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: AppTheme.accentCyan),
              onPressed: () async {
                final ids = <String>{
                  ...selected,
                  if (identifierCtrl.text.trim().isNotEmpty) identifierCtrl.text.trim(),
                }.toList();
                if (ids.isEmpty) return;
                Navigator.of(dCtx).pop();
                try {
                  await ref.read(chatProvider.notifier).inviteToGroup(_group.id, ids);
                  await _loadDetails();
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Group invitation(s) sent!')),
                    );
                  }
                } catch (e) {
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(e.toString()), backgroundColor: AppTheme.accentRed),
                    );
                  }
                }
              },
              child: const Text('Send Invite', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showEditGroupDialog() async {
    final nameCtrl = TextEditingController(text: _group.name);
    final descCtrl = TextEditingController(text: _group.description ?? '');

    await showDialog(
      context: context,
      builder: (dCtx) => AlertDialog(
        backgroundColor: AppTheme.surfaceElevated,
        title: const Text('Edit Group', style: TextStyle(color: AppTheme.textPrimary, fontSize: 16)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              style: const TextStyle(color: AppTheme.textPrimary),
              decoration: const InputDecoration(labelText: 'Group Name'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: descCtrl,
              style: const TextStyle(color: AppTheme.textPrimary),
              decoration: const InputDecoration(labelText: 'Description'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dCtx).pop(),
            child: const Text('Cancel', style: TextStyle(color: AppTheme.textSecondary)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.accentCyan),
            onPressed: () async {
              final newName = nameCtrl.text.trim();
              if (newName.isEmpty) return;
              Navigator.of(dCtx).pop();
              try {
                await ref.read(apiClientProvider).updateGroup(
                  _group.id,
                  name: newName,
                  description: descCtrl.text.trim(),
                );
                await ref.read(chatProvider.notifier).syncGroupsFromServer();
                await _loadDetails();
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(e.toString()), backgroundColor: AppTheme.accentRed),
                  );
                }
              }
            },
            child: const Text('Save', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final myUserId = ref.watch(authProvider).userId ?? '';
    final isAdmin = _group.isAdmin;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Group Info'),
        actions: [
          if (isAdmin)
            IconButton(
              icon: const Icon(Icons.edit_outlined, color: AppTheme.accentCyan),
              tooltip: 'Edit Group',
              onPressed: _showEditGroupDialog,
            ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(child: Text(_error!, style: const TextStyle(color: AppTheme.accentRed)))
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    // Header Card
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: AppTheme.surfaceElevated,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppTheme.border),
                      ),
                      child: Column(
                        children: [
                          CircleAvatar(
                            radius: 34,
                            backgroundColor: AppTheme.accentCyan.withOpacity(0.16),
                            child: const Icon(Icons.groups_rounded, size: 36, color: AppTheme.accentCyan),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            _group.name,
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                          if (_group.description != null && _group.description!.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Text(
                              _group.description!,
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: AppTheme.textSecondary, fontSize: 13),
                            ),
                          ],
                          const SizedBox(height: 8),
                          Text(
                            '${_members.where((m) => !m.isInvited).length} active member(s)${isAdmin ? ' • You are Admin' : ''}',
                            style: TextStyle(
                              fontSize: 12,
                              color: isAdmin ? AppTheme.accentNeonGreen : AppTheme.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    if (isAdmin) ...[
                      ElevatedButton.icon(
                        onPressed: _showInviteDialog,
                        icon: const Icon(Icons.person_add_alt_1_rounded, color: Colors.black),
                        label: const Text(
                          'Invite Members (Admin)',
                          style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.accentCyan,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                    const Text(
                      'Members & Invitations',
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
                    ),
                    const SizedBox(height: 8),
                    ..._members.map((m) {
                      final isSelf = m.userId == myUserId;
                      return Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        decoration: BoxDecoration(
                          color: AppTheme.surfaceElevated,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppTheme.border),
                        ),
                        child: ListTile(
                          leading: Stack(
                            clipBehavior: Clip.none,
                            children: [
                              UserAvatarWidget(
                                avatarUrl: m.avatarUrl,
                                fallbackText: m.nickname,
                                radius: 20,
                              ),
                              if (!m.isInvited)
                                Positioned(
                                  right: -1,
                                  bottom: -1,
                                  child: Container(
                                    width: 11,
                                    height: 11,
                                    decoration: BoxDecoration(
                                      color: m.online ? AppTheme.accentNeonGreen : AppTheme.textSecondary,
                                      shape: BoxShape.circle,
                                      border: Border.all(color: AppTheme.background, width: 1.5),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          title: Row(
                            children: [
                              Flexible(
                                child: Text(
                                  isSelf ? '${m.nickname} (You)' : m.nickname,
                                  style: const TextStyle(color: AppTheme.textPrimary, fontWeight: FontWeight.w600),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: 8),
                              if (m.isAdmin)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: AppTheme.accentCyan.withOpacity(0.18),
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(color: AppTheme.accentCyan.withOpacity(0.5)),
                                  ),
                                  child: const Text(
                                    'ADMIN',
                                    style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: AppTheme.accentCyan),
                                  ),
                                )
                              else if (m.isInvited)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: AppTheme.accentPurple.withOpacity(0.18),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: const Text(
                                    'INVITED',
                                    style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: AppTheme.accentPurple),
                                  ),
                                ),
                            ],
                          ),
                          subtitle: m.username != null
                              ? Text('@${m.username}', style: const TextStyle(color: AppTheme.textSecondary, fontSize: 12))
                              : null,
                          trailing: (isAdmin && !isSelf)
                              ? PopupMenuButton<String>(
                                  icon: const Icon(Icons.more_vert, color: AppTheme.textSecondary),
                                  color: AppTheme.surfaceElevated,
                                  onSelected: (action) async {
                                    try {
                                      if (action == 'toggle_admin') {
                                        final newRole = m.isAdmin ? 'member' : 'admin';
                                        await ref.read(chatProvider.notifier).updateGroupMemberRole(_group.id, m.userId, newRole);
                                      } else if (action == 'remove') {
                                        await ref.read(chatProvider.notifier).removeGroupMember(_group.id, m.userId);
                                      }
                                      await _loadDetails();
                                    } catch (e) {
                                      if (mounted) {
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          SnackBar(content: Text(e.toString()), backgroundColor: AppTheme.accentRed),
                                        );
                                      }
                                    }
                                  },
                                  itemBuilder: (_) => [
                                    if (!m.isInvited)
                                      PopupMenuItem(
                                        value: 'toggle_admin',
                                        child: Text(
                                          m.isAdmin ? 'Dismiss as Admin' : 'Make Group Admin',
                                          style: const TextStyle(color: AppTheme.textPrimary),
                                        ),
                                      ),
                                    const PopupMenuItem(
                                      value: 'remove',
                                      child: Text(
                                        'Remove from Group',
                                        style: TextStyle(color: AppTheme.accentRed),
                                      ),
                                    ),
                                  ],
                                )
                              : null,
                        ),
                      );
                    }),
                    const SizedBox(height: 18),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.exit_to_app, color: AppTheme.accentRed),
                      label: const Text('Leave Group', style: TextStyle(color: AppTheme.accentRed)),
                      onPressed: () async {
                        try {
                          await ref.read(chatProvider.notifier).removeGroupMember(_group.id, myUserId);
                          if (mounted) {
                            Navigator.of(context).popUntil((route) => route.isFirst);
                          }
                        } catch (e) {
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text(e.toString()), backgroundColor: AppTheme.accentRed),
                            );
                          }
                        }
                      },
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: AppTheme.accentRed),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                    ),
                  ],
                ),
    );
  }
}
