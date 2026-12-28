import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../theme/app_theme.dart';
import 'app_html_view.dart';

/// Book-style interactive line/sentence highlighter for Suchi & Broad Questions.
/// When [highlightMode] is enabled, tapping or dragging over lines highlights/unhighlights
/// them in warm yellow and persists selections locally per item.
class HighlightableTextView extends StatefulWidget {
  final String moduleKey;
  final int itemId;
  final String html;
  final bool isDark;
  final bool highlightMode;
  final double fontSize;

  const HighlightableTextView({
    super.key,
    required this.moduleKey,
    required this.itemId,
    required this.html,
    required this.isDark,
    required this.highlightMode,
    this.fontSize = 14.0,
  });

  @override
  State<HighlightableTextView> createState() => _HighlightableTextViewState();
}

class _HighlightableTextViewState extends State<HighlightableTextView> {
  Set<int> _highlightedLines = {};
  late List<String> _lines;
  final List<GlobalKey> _lineKeys = [];
  int? _lastDraggedIdx;
  bool _dragMarkValue = true;

  @override
  void initState() {
    super.initState();
    _parseLines();
    _loadHighlights();
  }

  @override
  void didUpdateWidget(covariant HighlightableTextView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.html != widget.html || oldWidget.itemId != widget.itemId) {
      _parseLines();
      _loadHighlights();
    }
  }

  void _parseLines() {
    // Preserve ordered list numbering (<ol>) vs unordered bullets (<ul>)
    var processed = widget.html.replaceAllMapped(
      RegExp(r'<ol([^>]*)>(.*?)</ol>', caseSensitive: false, dotAll: true),
      (match) {
        final attrs = match.group(1) ?? '';
        final body = match.group(2) ?? '';
        final isAlpha = attrs.contains('type="a"') || attrs.contains("type='a'");
        const bnDigits = ['০', '১', '২', '৩', '৪', '৫', '৬', '৭', '৮', '৯'];
        const bnAlpha = ['ক', 'খ', 'গ', 'ঘ', 'ঙ', 'চ', 'ছ', 'জ', 'ঝ', 'ঞ'];
        int idx = 0;
        return body.replaceAllMapped(
          RegExp(r'<li[^>]*>(.*?)</li>', caseSensitive: false, dotAll: true),
          (liMatch) {
            idx++;
            final label = isAlpha && idx <= bnAlpha.length
                ? '(${bnAlpha[idx - 1]}) '
                : '${idx.toString().split('').map((d) => bnDigits[int.tryParse(d) ?? 0]).join()}. ';
            return '<p>$label${liMatch.group(1) ?? ''}</p>';
          },
        );
      },
    );

    final normalized = processed
        .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
        .replaceAll(RegExp(r'</(p|div|li|h[1-6]|tr)>', caseSensitive: false), '\n')
        .replaceAll(RegExp(r'<li[^>]*>', caseSensitive: false), '• ')
        .replaceAll(RegExp(r'<[^>]+>'), '')
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&amp;', '&')
        .replaceAll('&quot;', '"');
    _lines = normalized
        .split('\n')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    _lineKeys.clear();
    for (int i = 0; i < _lines.length; i++) {
      _lineKeys.add(GlobalKey());
    }
  }

  String get _prefsKey => 'hl_${widget.moduleKey}_${widget.itemId}';

  Future<void> _loadHighlights() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getStringList(_prefsKey) ?? [];
      if (mounted) {
        setState(() {
          _highlightedLines = saved.map((e) => int.tryParse(e) ?? -1).where((e) => e >= 0).toSet();
        });
      }
    } catch (_) {}
  }

  Future<void> _saveHighlights() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_prefsKey, _highlightedLines.map((e) => e.toString()).toList());
    } catch (_) {}
  }

  void _toggleLine(int idx, {bool? forceValue}) {
    setState(() {
      final shouldHighlight = forceValue ?? !_highlightedLines.contains(idx);
      if (shouldHighlight) {
        _highlightedLines.add(idx);
      } else {
        _highlightedLines.remove(idx);
      }
    });
    _saveHighlights();
  }

  int? _hitTestLine(Offset globalPosition) {
    for (int i = 0; i < _lineKeys.length; i++) {
      final ctx = _lineKeys[i].currentContext;
      if (ctx == null) continue;
      final box = ctx.findRenderObject() as RenderBox?;
      if (box == null || !box.hasSize) continue;
      final topLeft = box.localToGlobal(Offset.zero);
      final rect = topLeft & box.size;
      if (rect.contains(globalPosition)) return i;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    // If no highlights saved AND highlight mode is OFF, render standard AppHtmlView
    if (!widget.highlightMode && _highlightedLines.isEmpty) {
      return AppHtmlView(html: widget.html, isDark: widget.isDark, fontSize: widget.fontSize);
    }

    return GestureDetector(
      onPanStart: widget.highlightMode
          ? (details) {
              final idx = _hitTestLine(details.globalPosition);
              if (idx != null) {
                _dragMarkValue = !_highlightedLines.contains(idx);
                _lastDraggedIdx = idx;
                _toggleLine(idx, forceValue: _dragMarkValue);
              }
            }
          : null,
      onPanUpdate: widget.highlightMode
          ? (details) {
              final idx = _hitTestLine(details.globalPosition);
              if (idx != null && idx != _lastDraggedIdx) {
                _lastDraggedIdx = idx;
                _toggleLine(idx, forceValue: _dragMarkValue);
              }
            }
          : null,
      onPanEnd: widget.highlightMode ? (_) => _lastDraggedIdx = null : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (int i = 0; i < _lines.length; i++)
            InkWell(
              key: _lineKeys[i],
              onTap: widget.highlightMode ? () => _toggleLine(i) : null,
              borderRadius: BorderRadius.circular(5),
              child: Container(
                margin: const EdgeInsets.only(bottom: 5),
                padding: EdgeInsets.symmetric(
                  horizontal: _highlightedLines.contains(i) ? 6 : 2,
                  vertical: _highlightedLines.contains(i) ? 3 : 1,
                ),
                decoration: BoxDecoration(
                  color: _highlightedLines.contains(i)
                      ? Colors.amber.withValues(alpha: widget.isDark ? 0.32 : 0.38)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(5),
                ),
                child: Text(
                  _lines[i],
                  style: AppTheme.bnStyle(
                    fontSize: widget.fontSize,
                    height: 1.55,
                    color: widget.isDark ? Colors.white.withValues(alpha: 0.92) : Colors.black87,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
