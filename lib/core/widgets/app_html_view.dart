import 'package:flutter/material.dart';
import 'package:flutter_widget_from_html/flutter_widget_from_html.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';

class AppHtmlView extends StatelessWidget {
  final String html;
  final TextStyle? textStyle;
  final bool? isDark;
  final double fontSize;

  const AppHtmlView({
    super.key,
    required this.html,
    this.textStyle,
    this.isDark,
    this.fontSize = 16.0,
  });

  @override
  Widget build(BuildContext context) {
    final raw = html.trim();
    if (raw.isEmpty) return const SizedBox.shrink();

    final effectiveDark = isDark ?? (Theme.of(context).brightness == Brightness.dark);

    // 1. Strip MS Word XML blocks, comments, and style tags
    String sanitized = raw
        .replaceAll(RegExp(r'<!--[\s\S]*?-->'), '')
        .replaceAll(RegExp(r'<xml[\s\S]*?<\/xml>', caseSensitive: false), '')
        .replaceAll(RegExp(r'<style[\s\S]*?<\/style>', caseSensitive: false), '')
        // 2. Sanitize Bootstrap variables and web editor artifacts
        .replaceAll(RegExp(r'var\(--bs-[^)]+\)'), 'inherit')
        .replaceAll(RegExp(r'background-color\s*:\s*[^;"]+;?', caseSensitive: false), '')
        .replaceAll(RegExp(r'font-family\s*:\s*[^;"]+;?', caseSensitive: false), '')
        .replaceAll('&nbsp;', ' ')
        .trim();

    // 3. Prevent invisible text due to dark/light color clashing from admin Summernote editor
    if (effectiveDark) {
      // In dark mode, strip dark text colors so it inherits crisp white/light text
      sanitized = sanitized.replaceAll(
        RegExp(r'color\s*:\s*(#000000|#000|#111111|#111|#212529|#1a202c|#333333|#333|#4a5568|#555|rgb\(\s*33\s*,\s*37\s*,\s*41\s*\)|black)\s*;?', caseSensitive: false),
        '',
      );
    } else {
      // In light mode, strip white text colors so it inherits dark text
      sanitized = sanitized.replaceAll(
        RegExp(r'color\s*:\s*(#ffffff|#fff|#f8f9fa|white|rgb\(\s*255\s*,\s*255\s*,\s*255\s*\))\s*;?', caseSensitive: false),
        '',
      );
    }

    final defaultStyle = textStyle ??
        AppTheme.bnStyle(
          fontSize: fontSize,
          color: effectiveDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
          height: 1.6,
        );

    return HtmlWidget(
      sanitized,
      textStyle: defaultStyle,
      customStylesBuilder: (element) {
        final styles = <String, String>{};
        styles['background-color'] = 'transparent';
        styles['font-family'] = AppTheme.fontBengali;
        switch (element.localName) {
          case 'p':
            styles['margin-top'] = '0';
            styles['margin-bottom'] = '8px';
            break;
          case 'ul':
          case 'ol':
            styles['padding-left'] = '18px';
            styles['margin-top'] = '4px';
            styles['margin-bottom'] = '8px';
            break;
          case 'li':
            styles['margin-bottom'] = '6px';
            break;
        }
        return styles;
      },
    );
  }
}