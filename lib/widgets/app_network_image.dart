import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../core/api/api_endpoints.dart';
import '../core/theme/app_theme.dart';

class AppNetworkImage extends StatelessWidget {
  final String? imageUrl;
  final double? width;
  final double? height;
  final BoxFit fit;
  final BorderRadius? borderRadius;
  final bool isCircle;
  final IconData fallbackIcon;
  final String? fallbackInitials;
  final Widget? placeholder;
  final Widget? errorWidget;

  const AppNetworkImage({
    super.key,
    required this.imageUrl,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.borderRadius,
    this.isCircle = false,
    this.fallbackIcon = Icons.person,
    this.fallbackInitials,
    this.placeholder,
    this.errorWidget,
  });

  /// Factory provider for CircleAvatar or DecorationImage
  static ImageProvider? provider(String? url) {
    if (url == null || url.trim().isEmpty) return null;
    final resolved = ApiEndpoints.resolveImageUrl(url);
    if (resolved.isEmpty) return null;
    return CachedNetworkImageProvider(resolved);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final resolvedUrl = ApiEndpoints.resolveImageUrl(imageUrl);

    Widget imageContent;

    if (resolvedUrl.isEmpty) {
      imageContent = errorWidget ?? _buildFallback(isDark);
    } else {
      imageContent = CachedNetworkImage(
        imageUrl: resolvedUrl,
        width: width,
        height: height,
        fit: fit,
        fadeInDuration: Duration.zero,
        fadeOutDuration: Duration.zero,
        useOldImageOnUrlChange: true,
        placeholder: (ctx, _) =>
            placeholder ??
            Container(
              width: width,
              height: height,
              color: isDark ? const Color(0xFF1E293B) : const Color(0xFFE2E8F0),
              child: const Center(
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            ),
        errorWidget: (ctx, err, stack) => errorWidget ?? _buildFallback(isDark),
      );
    }

    if (isCircle) {
      return ClipOval(child: imageContent);
    }

    if (borderRadius != null) {
      return ClipRRect(
        borderRadius: borderRadius!,
        child: imageContent,
      );
    }

    return imageContent;
  }

  Widget _buildFallback(bool isDark) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? [const Color(0xFF1E293B), const Color(0xFF0F172A)]
              : [const Color(0xFFE2E8F0), const Color(0xFFCBD5E1)],
        ),
      ),
      child: Center(
        child: (fallbackInitials != null && fallbackInitials!.trim().isNotEmpty)
            ? Text(
                fallbackInitials!.trim()[0],
                style: AppTheme.bnStyle(
                  fontSize: (height != null && height! > 40) ? (height! * 0.35) : 18,
                  fontWeight: FontWeight.bold,
                  color: isDark ? Colors.white60 : Colors.black45,
                ),
              )
            : Icon(
                fallbackIcon,
                size: (height != null && height! > 30) ? (height! * 0.45) : 24,
                color: isDark ? Colors.white38 : Colors.black26,
              ),
      ),
    );
  }
}
