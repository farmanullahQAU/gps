import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/app_theme.dart';

/// Professional, reusable, theme-adaptive empty-state ("No Data") widget
/// for Reports, Attendance, Student Directory, Insights, and Certificates.
class AppEmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;
  final String? badgeText;
  final Color? accentColor;
  final String? primaryActionLabel;
  final IconData? primaryActionIcon;
  final VoidCallback? onPrimaryAction;
  final String? secondaryActionLabel;
  final IconData? secondaryActionIcon;
  final VoidCallback? onSecondaryAction;
  final bool compact;

  const AppEmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.badgeText,
    this.accentColor,
    this.primaryActionLabel,
    this.primaryActionIcon,
    this.onPrimaryAction,
    this.secondaryActionLabel,
    this.secondaryActionIcon,
    this.onSecondaryAction,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final dark = AppTheme.isDark(context);
    final surface = AppTheme.surface(context);
    final border = AppTheme.bentoBorder(context);
    final headline = AppTheme.headline(context);
    final muted = AppTheme.muted(context);
    final accent = accentColor ?? AppTheme.brand(context);

    final hasPrimary = primaryActionLabel != null && onPrimaryAction != null;
    final hasSecondary = secondaryActionLabel != null && onSecondaryAction != null;

    final content = ConstrainedBox(
      constraints: BoxConstraints(maxWidth: compact ? 320 : 380),
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 20 : 26,
          vertical: compact ? 22 : 28,
        ),
        decoration: BoxDecoration(
          color: surface,
          borderRadius: BorderRadius.circular(compact ? 18 : 22),
          border: Border.all(color: border),
          boxShadow: dark
              ? null
              : [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.03),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Layered institutional icon emblem
            Container(
              width: compact ? 64 : 78,
              height: compact ? 64 : 78,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: accent.withValues(alpha: dark ? 0.14 : 0.08),
              ),
              alignment: Alignment.center,
              child: Container(
                width: compact ? 48 : 58,
                height: compact ? 48 : 58,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: dark ? 0.22 : 0.12),
                  borderRadius: BorderRadius.circular(compact ? 14 : 16),
                  border: Border.all(
                    color: accent.withValues(alpha: dark ? 0.35 : 0.22),
                    width: 1.1,
                  ),
                ),
                child: Icon(
                  icon,
                  size: compact ? 24 : 30,
                  color: accent,
                ),
              ),
            ),

            if (badgeText != null && badgeText!.trim().isNotEmpty) ...[
              SizedBox(height: compact ? 12 : 16),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: dark ? 0.18 : 0.09),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: accent.withValues(alpha: dark ? 0.32 : 0.18),
                  ),
                ),
                child: Text(
                  badgeText!.trim().toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.7,
                    color: accent,
                  ),
                ),
              ),
            ],

            SizedBox(height: compact ? 10 : 14),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: compact ? 15 : 17,
                fontWeight: FontWeight.w800,
                color: headline,
                letterSpacing: -0.25,
                height: 1.25,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: compact ? 12 : 12.8,
                fontWeight: FontWeight.w500,
                color: muted,
                height: 1.48,
              ),
            ),

            if (hasPrimary || hasSecondary) ...[
              SizedBox(height: compact ? 16 : 22),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 10,
                runSpacing: 10,
                children: [
                  if (hasPrimary)
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.primaryCtaBg(context),
                        foregroundColor: AppTheme.primaryCtaFg(context),
                        elevation: 0,
                        padding: EdgeInsets.symmetric(
                          horizontal: compact ? 16 : 20,
                          vertical: compact ? 10 : 12,
                        ),
                        shape: const StadiumBorder(),
                      ),
                      icon: primaryActionIcon != null
                          ? Icon(primaryActionIcon, size: 17)
                          : const SizedBox.shrink(),
                      label: Text(
                        primaryActionLabel!,
                        style: const TextStyle(
                          fontSize: 12.8,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.1,
                        ),
                      ),
                      onPressed: () {
                        HapticFeedback.selectionClick();
                        onPrimaryAction?.call();
                      },
                    ),
                  if (hasSecondary)
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: headline,
                        side: BorderSide(color: border, width: 1.2),
                        backgroundColor: AppTheme.canvas(context),
                        padding: EdgeInsets.symmetric(
                          horizontal: compact ? 14 : 18,
                          vertical: compact ? 10 : 12,
                        ),
                        shape: const StadiumBorder(),
                      ),
                      icon: secondaryActionIcon != null
                          ? Icon(secondaryActionIcon, size: 17, color: accent)
                          : const SizedBox.shrink(),
                      label: Text(
                        secondaryActionLabel!,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      onPressed: () {
                        HapticFeedback.selectionClick();
                        onSecondaryAction?.call();
                      },
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );

    if (compact) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: content,
        ),
      );
    }

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        child: content,
      ),
    );
  }
}
