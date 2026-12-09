import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_fonts.dart';

/// The one empty state used across the app: a soft cream medallion, a serif
/// line and one quiet sentence, with an optional action underneath.
///
/// Every screen that can come back with nothing now shows this instead of a
/// bare sentence, so an empty list reads as designed rather than broken.
class AppEmptyState extends StatelessWidget {
  const AppEmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.actionLabel,
    this.onAction,
    this.padding = const EdgeInsets.symmetric(horizontal: 32, vertical: 36),
    this.compact = false,
  });

  final IconData icon;
  final String title;
  final String? message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final EdgeInsets padding;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final medallion = compact ? 52.0 : 64.0;
    return Padding(
      padding: padding,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: medallion,
            height: medallion,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xFFFDFBF7),
              border: Border.all(color: const Color(0xFFF1D6A7), width: 1.4),
            ),
            child: Icon(
              icon,
              size: compact ? 22 : 26,
              color: const Color(0xFF711E20),
            ),
          ),
          SizedBox(height: compact ? 12 : 16),
          Text(
            title,
            textAlign: TextAlign.center,
            style: AppFonts.cormorantGaramond(
              fontSize: compact ? 19 : 22,
              fontWeight: FontWeight.w700,
              color: AppColors.primaryContainer,
              height: 1.2,
            ),
          ),
          if (message != null) ...[
            const SizedBox(height: 6),
            Text(
              message!,
              textAlign: TextAlign.center,
              style: AppFonts.manrope(
                fontSize: 12.5,
                height: 1.45,
                color: AppColors.onSurfaceVariant,
              ),
            ),
          ],
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 18),
            OutlinedButton(
              onPressed: onAction,
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.primary,
                side: const BorderSide(color: Color(0xFFF1D6A7), width: 1.2),
                padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(100)),
                textStyle: AppFonts.manrope(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.6,
                ),
              ),
              child: Text(actionLabel!.toUpperCase()),
            ),
          ],
        ],
      ),
    );
  }
}
