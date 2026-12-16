import 'package:flutter/material.dart';

/// Renders a form label, coloring a trailing `*` in institutional red (#B42318).
class RequiredLabelText extends StatelessWidget {
  const RequiredLabelText(
    this.text, {
    super.key,
    this.style,
    this.maxLines,
    this.overflow,
  });

  static const Color asteriskColor = Color(0xFFB42318);

  final String text;
  final TextStyle? style;
  final int? maxLines;
  final TextOverflow? overflow;

  @override
  Widget build(BuildContext context) {
    if (!text.endsWith('*')) {
      return Text(text, style: style, maxLines: maxLines, overflow: overflow);
    }
    final prefix = text.substring(0, text.length - 1);
    return Text.rich(
      TextSpan(
        style: style,
        children: [
          TextSpan(text: prefix),
          TextSpan(
            text: '*',
            style: (style ?? const TextStyle()).copyWith(color: asteriskColor),
          ),
        ],
      ),
      maxLines: maxLines,
      overflow: overflow,
    );
  }
}
