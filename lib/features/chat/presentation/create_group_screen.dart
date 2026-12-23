import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme.dart';
import '../providers/chat_provider.dart';
import 'chat_screen.dart';

class CreateGroupScreen extends ConsumerStatefulWidget {
  const CreateGroupScreen({super.key});

  @override
  ConsumerState<CreateGroupScreen> createState() => _CreateGroupScreenState();
}

class _CreateGroupScreenState extends ConsumerState<CreateGroupScreen> {
  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _descCtrl = TextEditingController();
  final TextEditingController _manualInviteCtrl = TextEditingController();
  final Set<String> _selectedIds = {};
  final List<String> _manualIdentifiers = [];
  bool _isCreating = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _descCtrl.dispose();
    _manualInviteCtrl.dispose();
    super.dispose();
  }

  void _addManualInvite() {
    final val = _manualInviteCtrl.text.trim();
    if (val.isEmpty) return;
    if (!_manualIdentifiers.contains(val)) {
      setState(() => _manualIdentifiers.add(val));
    }
    _manualInviteCtrl.clear();
  }

  Future<void> _submitCreateGroup() async {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a group name')),
      );
      return;
    }

    final allInviteIds = <String>{..._selectedIds, ..._manualIdentifiers}.toList();
    setState(() => _isCreating = true);

    try {
      final group = await ref.read(chatProvider.notifier).createGroup(
        name: name,
        description: _descCtrl.text.trim(),
        memberIds: allInviteIds,
      );

      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => ChatScreen(group: group)),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceFirst(RegExp(r'^Exception:\s*'), '')),
          backgroundColor: AppTheme.accentRed,
        ),
      );
    } finally {
      if (mounted) setState(() => _isCreating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final contactsAsync = ref.watch(contactsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('New Encrypted Group'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppTheme.surfaceElevated,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppTheme.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.admin_panel_settings_outlined, size: 18, color: AppTheme.accentCyan),
                    SizedBox(width: 8),
                    Text(
                      'You will be the Group Admin',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.accentCyan,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _nameCtrl,
                  style: const TextStyle(color: AppTheme.textPrimary),
                  decoration: const InputDecoration(
                    labelText: 'Group Name *',
                    hintText: 'e.g. Core Engineering, Family',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _descCtrl,
                  style: const TextStyle(color: AppTheme.textPrimary),
                  decoration: const InputDecoration(
                    labelText: 'Description (Optional)',
                    hintText: 'Group purpose or topic',
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          const Text(
            'Invite Members (They can Join or Reject)',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _manualInviteCtrl,
                  style: const TextStyle(color: AppTheme.textPrimary, fontSize: 13),
                  decoration: const InputDecoration(
                    hintText: 'Invite by @username or User ID',
                  ),
                  onSubmitted: (_) => _addManualInvite(),
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton(
                onPressed: _addManualInvite,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.surfaceElevated,
                  foregroundColor: AppTheme.accentCyan,
                ),
                child: const Text('Add'),
              ),
            ],
          ),
          if (_manualIdentifiers.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: _manualIdentifiers.map((id) {
                return Chip(
                  label: Text(id, style: const TextStyle(fontSize: 12, color: AppTheme.textPrimary)),
                  backgroundColor: AppTheme.surfaceElevated,
                  deleteIconColor: AppTheme.textSecondary,
                  onDeleted: () => setState(() => _manualIdentifiers.remove(id)),
                );
              }).toList(),
            ),
          ],
          const SizedBox(height: 14),
          contactsAsync.when(
            data: (contacts) {
              if (contacts.isEmpty) {
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Text(
                    'No saved contacts yet — invite users above by @username or User ID.',
                    style: TextStyle(color: AppTheme.textSecondary, fontSize: 13),
                  ),
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Select from Contacts',
                    style: TextStyle(fontSize: 12, color: AppTheme.textSecondary),
                  ),
                  const SizedBox(height: 6),
                  ...contacts.map((c) {
                    final checked = _selectedIds.contains(c.id);
                    return CheckboxListTile(
                      value: checked,
                      activeColor: AppTheme.accentCyan,
                      checkColor: Colors.black,
                      title: Text(c.nickname, style: const TextStyle(color: AppTheme.textPrimary)),
                      subtitle: Text(
                        c.username != null ? '@${c.username}' : c.id,
                        style: const TextStyle(color: AppTheme.textSecondary, fontSize: 11),
                      ),
                      onChanged: (val) {
                        setState(() {
                          if (val == true) {
                            _selectedIds.add(c.id);
                          } else {
                            _selectedIds.remove(c.id);
                          }
                        });
                      },
                    );
                  }),
                ],
              );
            },
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, __) => const SizedBox.shrink(),
          ),
          const SizedBox(height: 24),
          ElevatedButton.icon(
            onPressed: _isCreating ? null : _submitCreateGroup,
            icon: _isCreating
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black),
                  )
                : const Icon(Icons.group_add_rounded, color: Colors.black),
            label: Text(
              _isCreating ? 'Creating Group...' : 'Create Group & Send Invitations',
              style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.black),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.accentCyan,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
        ],
      ),
    );
  }
}
