import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme.dart';
import '../../auth/providers/auth_provider.dart';
import '../utils/image_picker_stub.dart'
    if (dart.library.html) '../utils/image_picker_web.dart';
import 'widgets/user_avatar_widget.dart';

class EditProfileScreen extends ConsumerStatefulWidget {
  const EditProfileScreen({super.key});

  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _nicknameController;
  late TextEditingController _emailController;
  late TextEditingController _phoneController;
  String? _avatarUrl;
  bool _isSaving = false;

  // Preset cyber avatars
  static const List<String> _presetAvatars = [
    'https://api.dicebear.com/7.x/bottts/png?seed=Cipher',
    'https://api.dicebear.com/7.x/bottts/png?seed=Valkyrie',
    'https://api.dicebear.com/7.x/bottts/png?seed=Ghost',
    'https://api.dicebear.com/7.x/bottts/png?seed=Neo',
    'https://api.dicebear.com/7.x/bottts/png?seed=Shadow',
    'https://api.dicebear.com/7.x/bottts/png?seed=Phoenix',
  ];

  @override
  void initState() {
    super.initState();
    final account = ref.read(authProvider).currentAccount;
    _nicknameController = TextEditingController(text: account?.nickname ?? '');
    _emailController = TextEditingController(text: account?.email ?? '');
    _phoneController = TextEditingController(text: account?.phoneNumber ?? '');
    _avatarUrl = account?.avatarUrl;
  }

  @override
  void dispose() {
    _nicknameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _handleSave() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSaving = true);
    final nickname = _nicknameController.text.trim();
    final email = _emailController.text.trim();
    final phone = _phoneController.text.trim();

    final success = await ref.read(authProvider.notifier).updateProfile(
      nickname: nickname.isNotEmpty ? nickname : null,
      avatarUrl: _avatarUrl,
      email: email.isNotEmpty ? email : null,
      phoneNumber: phone.isNotEmpty ? phone : null,
    );

    if (!mounted) return;
    setState(() => _isSaving = false);

    if (success) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: AppTheme.accentNeonGreen,
          content: Text('Profile updated successfully!', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
        ),
      );
      Navigator.of(context).pop();
    } else {
      final err = ref.read(authProvider).errorMessage ?? 'Failed to update profile';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(backgroundColor: AppTheme.accentRed, content: Text(err)),
      );
    }
  }

  void _showAvatarOptions() {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppTheme.surfaceElevated,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Profile Picture',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
                ),
                const SizedBox(height: 16),
                ListTile(
                  leading: const Icon(Icons.file_upload_outlined, color: AppTheme.accentCyan),
                  title: const Text('Upload Photo from Device', style: TextStyle(color: AppTheme.textPrimary)),
                  onTap: () async {
                    Navigator.of(ctx).pop();
                    final base64Image = await PlatformImagePicker.pickImageAsBase64();
                    if (base64Image != null && mounted) {
                      setState(() {
                        _avatarUrl = base64Image;
                      });
                    }
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.link, color: AppTheme.accentCyan),
                  title: const Text('Enter Image URL', style: TextStyle(color: AppTheme.textPrimary)),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    _promptImageUrl();
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.smart_toy_outlined, color: AppTheme.accentPurple),
                  title: const Text('Choose Preset Cyber Avatar', style: TextStyle(color: AppTheme.textPrimary)),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    _showPresetAvatarPicker();
                  },
                ),
                if (_avatarUrl != null && _avatarUrl!.isNotEmpty)
                  ListTile(
                    leading: const Icon(Icons.delete_outline, color: AppTheme.accentRed),
                    title: const Text('Remove Photo', style: TextStyle(color: AppTheme.accentRed)),
                    onTap: () {
                      Navigator.of(ctx).pop();
                      setState(() => _avatarUrl = null);
                    },
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _promptImageUrl() {
    final urlController = TextEditingController(text: _avatarUrl?.startsWith('http') == true ? _avatarUrl : '');
    showDialog(
      context: context,
      builder: (dCtx) => AlertDialog(
        backgroundColor: AppTheme.surfaceElevated,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Enter Image URL', style: TextStyle(color: AppTheme.textPrimary)),
        content: TextField(
          controller: urlController,
          autofocus: true,
          style: const TextStyle(color: AppTheme.textPrimary, fontSize: 14),
          decoration: InputDecoration(
            labelText: 'Image Web Link (https://...)',
            labelStyle: const TextStyle(color: AppTheme.textSecondary),
            filled: true,
            fillColor: AppTheme.surface,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dCtx).pop(),
            child: const Text('Cancel', style: TextStyle(color: AppTheme.textSecondary)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.accentCyan, foregroundColor: Colors.black),
            onPressed: () {
              final text = urlController.text.trim();
              if (text.isNotEmpty) {
                setState(() => _avatarUrl = text);
              }
              Navigator.of(dCtx).pop();
            },
            child: const Text('Apply'),
          ),
        ],
      ),
    );
  }

  void _showPresetAvatarPicker() {
    showDialog(
      context: context,
      builder: (dCtx) => AlertDialog(
        backgroundColor: AppTheme.surfaceElevated,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Choose Avatar', style: TextStyle(color: AppTheme.textPrimary)),
        content: SizedBox(
          width: 320,
          child: Wrap(
            spacing: 16,
            runSpacing: 16,
            alignment: WrapAlignment.center,
            children: _presetAvatars.map((url) {
              return GestureDetector(
                onTap: () {
                  setState(() => _avatarUrl = url);
                  Navigator.of(dCtx).pop();
                },
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: _avatarUrl == url ? AppTheme.accentCyan : AppTheme.border,
                      width: _avatarUrl == url ? 3 : 1,
                    ),
                  ),
                  child: CircleAvatar(
                    radius: 36,
                    backgroundColor: AppTheme.surface,
                    backgroundImage: NetworkImage(url),
                  ),
                ),
              );
            }).toList(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dCtx).pop(),
            child: const Text('Close', style: TextStyle(color: AppTheme.textSecondary)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final account = ref.watch(authProvider).currentAccount;

    return Scaffold(
      backgroundColor: const Color(0xFF070A0E),
      appBar: AppBar(
        title: const Text('Edit Profile'),
        backgroundColor: AppTheme.surface,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios, color: AppTheme.accentCyan, size: 20),
          onPressed: () => Navigator.of(context).pop(),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12.0),
            child: TextButton.icon(
              icon: _isSaving
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2, color: AppTheme.accentCyan),
                    )
                  : const Icon(Icons.check, color: AppTheme.accentCyan, size: 20),
              label: Text(
                _isSaving ? 'Saving...' : 'Save',
                style: const TextStyle(color: AppTheme.accentCyan, fontWeight: FontWeight.bold, fontSize: 15),
              ),
              onPressed: _isSaving ? null : _handleSave,
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Avatar Preview with Edit Action
              Center(
                child: Stack(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: AppTheme.accentCyan.withOpacity(0.5), width: 2),
                        boxShadow: [
                          BoxShadow(
                            color: AppTheme.accentCyan.withOpacity(0.15),
                            blurRadius: 20,
                            spreadRadius: 2,
                          ),
                        ],
                      ),
                      child: UserAvatarWidget(
                        avatarUrl: _avatarUrl,
                        fallbackText: _nicknameController.text.isNotEmpty ? _nicknameController.text : (account?.username ?? 'U'),
                        radius: 54,
                      ),
                    ),
                    Positioned(
                      bottom: 0,
                      right: 0,
                      child: GestureDetector(
                        onTap: _showAvatarOptions,
                        child: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: AppTheme.accentCyan,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.black, width: 2),
                            boxShadow: [
                              BoxShadow(color: Colors.black.withOpacity(0.5), blurRadius: 4),
                            ],
                          ),
                          child: const Icon(Icons.camera_alt, color: Colors.black, size: 20),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Center(
                child: TextButton(
                  onPressed: _showAvatarOptions,
                  child: const Text('Change Photo', style: TextStyle(color: AppTheme.accentCyan, fontWeight: FontWeight.bold)),
                ),
              ),
              const SizedBox(height: 20),

              // Personal Information Section
              const Text(
                'PERSONAL DETAILS',
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppTheme.textSecondary, letterSpacing: 1.2),
              ),
              const SizedBox(height: 10),

              // Nickname field
              TextFormField(
                controller: _nicknameController,
                style: const TextStyle(color: AppTheme.textPrimary, fontSize: 15),
                decoration: InputDecoration(
                  labelText: 'Display Nickname',
                  hintText: 'e.g. Alice',
                  labelStyle: const TextStyle(color: AppTheme.textSecondary),
                  prefixIcon: const Icon(Icons.person_outline, color: AppTheme.accentCyan),
                  filled: true,
                  fillColor: AppTheme.surface,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: AppTheme.border),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: AppTheme.accentCyan),
                  ),
                ),
                validator: (val) {
                  if (val == null || val.trim().isEmpty) {
                    return 'Display nickname cannot be blank';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),

              // Email Address field
              TextFormField(
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                style: const TextStyle(color: AppTheme.textPrimary, fontSize: 15),
                decoration: InputDecoration(
                  labelText: 'Email Address',
                  hintText: 'e.g. user@example.com (optional)',
                  labelStyle: const TextStyle(color: AppTheme.textSecondary),
                  prefixIcon: const Icon(Icons.email_outlined, color: AppTheme.accentCyan),
                  filled: true,
                  fillColor: AppTheme.surface,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: AppTheme.border),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: AppTheme.accentCyan),
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Mobile Phone Number field
              TextFormField(
                controller: _phoneController,
                keyboardType: TextInputType.phone,
                style: const TextStyle(color: AppTheme.textPrimary, fontSize: 15),
                decoration: InputDecoration(
                  labelText: 'Mobile Phone Number',
                  hintText: 'e.g. +1 555-0199 (optional)',
                  labelStyle: const TextStyle(color: AppTheme.textSecondary),
                  prefixIcon: const Icon(Icons.phone_outlined, color: AppTheme.accentCyan),
                  filled: true,
                  fillColor: AppTheme.surface,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: AppTheme.border),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: AppTheme.accentCyan),
                  ),
                ),
              ),
              const SizedBox(height: 26),

              // Read-only Cryptographic Identity Info Card
              const Text(
                'CRYPTOGRAPHIC IDENTITY',
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppTheme.textSecondary, letterSpacing: 1.2),
              ),
              const SizedBox(height: 10),
              Container(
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
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Unique Username', style: TextStyle(color: AppTheme.textSecondary, fontSize: 12)),
                        Text(
                          '@${account?.username ?? 'user'}',
                          style: const TextStyle(color: AppTheme.accentCyan, fontWeight: FontWeight.bold, fontSize: 14),
                        ),
                      ],
                    ),
                    const Divider(color: AppTheme.border, height: 20),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('User UUID', style: TextStyle(color: AppTheme.textSecondary, fontSize: 12)),
                              SizedBox(height: 2),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.copy, size: 16, color: AppTheme.accentCyan),
                          tooltip: 'Copy UUID',
                          onPressed: () {
                            if (account?.userId != null) {
                              Clipboard.setData(ClipboardData(text: account!.userId));
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('User ID copied to clipboard!')),
                              );
                            }
                          },
                        ),
                      ],
                    ),
                    Text(
                      account?.userId ?? '',
                      style: const TextStyle(color: AppTheme.textPrimary, fontFamily: 'monospace', fontSize: 11),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 32),

              // Save Changes Button
              ElevatedButton.icon(
                onPressed: _isSaving ? null : _handleSave,
                icon: _isSaving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black),
                      )
                    : const Icon(Icons.save_outlined, color: Colors.black),
                label: Text(
                  _isSaving ? 'SAVING CHANGES...' : 'SAVE PROFILE CHANGES',
                  style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.black, letterSpacing: 0.5),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.accentCyan,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  elevation: 6,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
