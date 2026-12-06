import 'dart:io';
import 'package:flutter/material.dart';
import '../services/cloud_storage_service.dart';
import '../theme/app_theme.dart';

/// Executive, offline-capable Faculty & Staff Avatar widget.
/// Features 2-letter monogram initials, gradient surface, subtle ring border,
/// and optional verified status dot indicator.
class StaffAvatar extends StatelessWidget {
  final String? avatarUrl;
  final String name;
  final double size;
  final double borderRadius;
  final Color? fallbackBgColor;
  final Color? fallbackTextColor;
  final BoxBorder? border;
  final bool showVerifiedDot;

  const StaffAvatar({
    super.key,
    required this.name,
    this.avatarUrl,
    this.size = 46,
    this.borderRadius = 14,
    this.fallbackBgColor,
    this.fallbackTextColor,
    this.border,
    this.showVerifiedDot = false,
  });

  String _extractInitials(String rawName) {
    final parts = rawName
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'FT';
    if (parts.length == 1) {
      final w = parts.first;
      return w.length >= 2 ? w.substring(0, 2).toUpperCase() : w[0].toUpperCase();
    }
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final initials = _extractInitials(name);
    final raw = (avatarUrl ?? '').trim();

    Widget content;
    if (raw.isNotEmpty && !raw.startsWith('preset_')) {
      final resolved = CloudStorageService.resolveUrlOrPath(raw);
      if (resolved.startsWith('http://') || resolved.startsWith('https://')) {
        content = FutureBuilder<File?>(
          key: ValueKey(resolved),
          future: CloudStorageService.instance.getCachedFileForRemoteUrl(resolved),
          builder: (context, snapshot) {
            if (snapshot.hasData && snapshot.data != null && snapshot.data!.existsSync()) {
              return Image.file(
                snapshot.data!,
                width: size,
                height: size,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => _buildMonogram(context, initials),
              );
            }
            return Image.network(
              resolved,
              width: size,
              height: size,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => _buildMonogram(context, initials),
            );
          },
        );
      } else {
        final file = File(resolved);
        if (file.existsSync()) {
          content = Image.file(
            file,
            key: ValueKey(resolved),
            width: size,
            height: size,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => _buildMonogram(context, initials),
          );
        } else {
          content = _buildMonogram(context, initials);
        }
      }
    } else {
      content = _buildMonogram(context, initials);
    }

    final effectiveBorder = border ??
        Border.all(
          color: AppTheme.bentoBorder(context),
          width: 1.5,
        );

    final avatarBox = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(borderRadius),
        border: effectiveBorder,
        boxShadow: [
          BoxShadow(
            color: AppColors.primaryDark.withValues(alpha: 0.12),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular((borderRadius - 1.5).clamp(0, 100)),
        child: content,
      ),
    );

    if (!showVerifiedDot) return avatarBox;

    final dotSize = (size * 0.26).clamp(10.0, 14.0);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        avatarBox,
        Positioned(
          right: -1,
          bottom: -1,
          child: Container(
            width: dotSize,
            height: dotSize,
            decoration: BoxDecoration(
              color: AppColors.present,
              shape: BoxShape.circle,
              border: Border.all(color: AppTheme.surface(context), width: 2),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMonogram(BuildContext context, String initials) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: fallbackBgColor,
        gradient: fallbackBgColor == null
            ? LinearGradient(
                colors: AppTheme.brandGradient(context),
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              )
            : null,
      ),
      alignment: Alignment.center,
      child: Text(
        initials,
        style: TextStyle(
          fontSize: size * 0.34,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.5,
          color: fallbackTextColor ?? Colors.white,
        ),
      ),
    );
  }
}
