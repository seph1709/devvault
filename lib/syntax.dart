import 'package:flutter/widgets.dart';
import 'package:syntax_highlight/syntax_highlight.dart';

HighlighterTheme? syntaxTheme;

TextSpan highlightCode(String language, String code) {
  final theme = syntaxTheme;
  if (theme == null) return TextSpan(text: code);
  try {
    return Highlighter(language: language.toLowerCase(), theme: theme).highlight(code);
  } catch (_) {
    return TextSpan(text: code);
  }
}
