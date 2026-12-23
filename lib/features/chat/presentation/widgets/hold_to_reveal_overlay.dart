import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../core/theme/app_theme.dart';

class HoldToRevealOverlay extends StatefulWidget {
  final Widget revealedContent;
  final VoidCallback onBurnAfterReveal;
  final String label;

  const HoldToRevealOverlay({
    super.key,
    required this.revealedContent,
    required this.onBurnAfterReveal,
    this.label = 'Hold to Reveal View-Once Media',
  });

  @override
  State<HoldToRevealOverlay> createState() => _HoldToRevealOverlayState();
}

class _HoldToRevealOverlayState extends State<HoldToRevealOverlay> {
  bool _isHolding = false;
  bool _hasBeenRevealed = false;

  void _handleHoldStart() {
    HapticFeedback.heavyImpact();
    setState(() {
      _isHolding = true;
      _hasBeenRevealed = true;
    });
  }

  void _handleHoldEnd() {
    if (_isHolding) {
      HapticFeedback.mediumImpact();
      setState(() {
        _isHolding = false;
      });
      if (_hasBeenRevealed) {
        widget.onBurnAfterReveal();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onLongPressStart: (_) => _handleHoldStart(),
      onLongPressEnd: (_) => _handleHoldEnd(),
      onTapDown: (_) => _handleHoldStart(),
      onTapUp: (_) => _handleHoldEnd(),
      onTapCancel: () => _handleHoldEnd(),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppTheme.accentPurple, width: 1.5),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          alignment: Alignment.center,
          children: [
            widget.revealedContent,
            if (!_isHolding)
              BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 25, sigmaY: 25),
                child: Container(
                  color: Colors.black.withOpacity(0.75),
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 30),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.fingerprint, size: 48, color: AppTheme.accentPurple),
                      const SizedBox(height: 12),
                      Text(
                        widget.label,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: AppTheme.textPrimary,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Media burns immediately upon finger release',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: AppTheme.textSecondary,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
