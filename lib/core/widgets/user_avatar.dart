import 'package:flutter/material.dart';
import '../constants/api_constants.dart';
import '../theme/app_colors.dart';

/// Glowing ring avatar with optimized network image decoding (`cacheWidth`)
/// and graceful initial fallback.
class UserAvatar extends StatelessWidget {
  final String? photoUrl;
  final String displayName;
  final double size;
  final double ringWidth;
  final bool showGlow;

  const UserAvatar({
    super.key,
    required this.displayName,
    this.photoUrl,
    this.size = 44,
    this.ringWidth = 2,
    this.showGlow = false,
  });

  @override
  Widget build(BuildContext context) {
    final resolved = ApiConstants.resolveUrl(photoUrl);
    final decodePx = (size * 2.5).round();

    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(ringWidth),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: AppColors.primaryGradient,
        boxShadow: showGlow
            ? [
                BoxShadow(
                  color: AppColors.primary.withValues(alpha: 0.32),
                  blurRadius: 18,
                  spreadRadius: 2,
                ),
              ]
            : null,
      ),
      child: Container(
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          color: AppColors.surfaceCard,
        ),
        clipBehavior: Clip.antiAlias,
        child: resolved != null
            ? Image.network(
                resolved,
                fit: BoxFit.cover,
                width: size,
                height: size,
                cacheWidth: decodePx,
                cacheHeight: decodePx,
                errorBuilder: (_, _, _) => _initialWidget(),
              )
            : _initialWidget(),
      ),
    );
  }

  Widget _initialWidget() {
    final trimmed = displayName.trim();
    final initial = trimmed.isNotEmpty ? trimmed[0].toUpperCase() : 'U';
    return Center(
      child: Text(
        initial,
        style: TextStyle(
          color: AppColors.primary,
          fontSize: size * 0.38,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}
