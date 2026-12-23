import 'package:flutter/material.dart';
import '../../../core/models/message_model.dart';
import '../../../core/theme/app_theme.dart';

class AbuseReportDialog extends StatefulWidget {
  final MessageModel message;
  final Function(String reason) onConfirmReport;

  const AbuseReportDialog({
    super.key,
    required this.message,
    required this.onConfirmReport,
  });

  @override
  State<AbuseReportDialog> createState() => _AbuseReportDialogState();
}

class _AbuseReportDialogState extends State<AbuseReportDialog> {
  String _selectedReason = 'Harassment or Threats';
  bool _isSubmitting = false;

  final List<String> _reasons = [
    'Harassment or Threats',
    'Spam or Phishing',
    'Illegal or Harmful Content',
    'Impersonation',
  ];

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: AppTheme.surfaceElevated,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.security_outlined, color: AppTheme.accentRed, size: 24),
                const SizedBox(width: 10),
                const Text(
                  'Report Abuse',
                  style: TextStyle(
                    color: AppTheme.textPrimary,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            const Text(
              'Zero-Metadata Abuse Verification:\nOnly this specific message chain and its sender signature will be verified by the backend. No other messages or identity keys will be exposed.',
              style: TextStyle(color: AppTheme.textSecondary, fontSize: 12, height: 1.4),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppTheme.surface,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppTheme.border),
              ),
              child: Text(
                '"${widget.message.content}"',
                style: const TextStyle(
                  color: AppTheme.textPrimary,
                  fontStyle: FontStyle.italic,
                  fontSize: 13,
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Reason for Report:',
              style: TextStyle(color: AppTheme.textPrimary, fontSize: 13, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              value: _selectedReason,
              dropdownColor: AppTheme.surfaceElevated,
              decoration: InputDecoration(
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
              ),
              items: _reasons.map((r) => DropdownMenuItem(value: r, child: Text(r, style: const TextStyle(fontSize: 13)))).toList(),
              onChanged: (val) {
                if (val != null) setState(() => _selectedReason = val);
              },
            ),
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Cancel', style: TextStyle(color: AppTheme.textSecondary)),
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  onPressed: _isSubmitting
                      ? null
                      : () async {
                          setState(() => _isSubmitting = true);
                          await widget.onConfirmReport(_selectedReason);
                          if (mounted) Navigator.of(context).pop();
                        },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.accentRed,
                    foregroundColor: Colors.white,
                  ),
                  child: _isSubmitting
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Text('Submit Cryptographic Proof'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
