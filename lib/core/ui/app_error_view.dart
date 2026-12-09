import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_fonts.dart';

/// The one failed-request state used across the app. It shows the sentence the
/// API failure produced, and offers a retry when the screen can reload.
class AppErrorView extends StatelessWidget {
  const AppErrorView({
    super.key,
    required this.message,
    this.onRetry,
    this.retryLabel = 'Try again',
    this.padding = const EdgeInsets.symmetric(horizontal: 28, vertical: 32),
    this.compact = false,
  });

  final String message;
  final VoidCallback? onRetry;
  final String retryLabel;
  final EdgeInsets padding;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: compact ? 48 : 58,
            height: compact ? 48 : 58,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xFFFDF7F7),
              border: Border.all(color: AppColors.error.withValues(alpha: 0.25), width: 1.2),
            ),
            child: Icon(
              Icons.cloud_off_outlined,
              size: compact ? 22 : 26,
              color: AppColors.error,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            message,
            textAlign: TextAlign.center,
            style: AppFonts.manrope(
              fontSize: 12.5,
              height: 1.45,
              color: AppColors.onSurfaceVariant,
            ),
          ),
          if (onRetry != null) ...[
            const SizedBox(height: 16),
            TextButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh, size: 16, color: AppColors.primary),
              label: Text(
                retryLabel.toUpperCase(),
                style: AppFonts.manrope(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.6,
                  color: AppColors.primary,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
