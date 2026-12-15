import 'ai_models.dart';

/// Flags names, dates, employers, degrees and numbers in AI output that do
/// not appear in the user's own input (F1 AI honesty rule).
abstract final class FabricationChecker {
  static const _months = {
    'january',
    'february',
    'march',
    'april',
    'may',
    'june',
    'july',
    'august',
    'september',
    'october',
    'november',
    'december',
    'jan',
    'feb',
    'mar',
    'apr',
    'jun',
    'jul',
    'aug',
    'sep',
    'sept',
    'oct',
    'nov',
    'dec',
  };

  static const _degrees = {
    'bsc',
    'msc',
    'ba',
    'ma',
    'mba',
    'phd',
    'bachelor',
    "bachelor's",
    'master',
    "master's",
    'doctorate',
    'diploma',
    'associate',
    'certificate',
    'certified',
  };

  /// Common capitalized words that are not names.
  static const _common = {
    'i',
    'a',
    'an',
    'the',
    'and',
    'or',
    'with',
    'for',
    'to',
    'of',
    'in',
    'on',
    'at',
    'by',
    'add',
    'present',
    'situation',
    'action',
    'result',
    'task',
  };

  static String _norm(String s) => s.toLowerCase().replaceAll(RegExp(r'[^a-z0-9%.+#]'), '');

  /// Returns flags for tokens in [output] that are not supported by [source].
  static List<FabricationFlag> check({required String source, required String output}) {
    final src = source.toLowerCase();
    final srcWords = src.split(RegExp(r'[^a-z0-9%.+#]+')).where((w) => w.isNotEmpty).toSet();
    // Ignore bracketed gaps such as "[add a result]": they are requests, not claims.
    final text = output.replaceAll(RegExp(r'\[[^\]]*\]'), ' ');
    final flags = <String, FabricationFlag>{};

    void flag(String token, String reason) =>
        flags.putIfAbsent(token.toLowerCase(), () => FabricationFlag(text: token, reason: reason));

    for (final m in RegExp(r'\d[\d,.]*%?').allMatches(text)) {
      final n = m.group(0)!.replaceAll(RegExp(r'[.,]$'), '');
      if (!src.contains(n.toLowerCase())) flag(n, 'This number or date is not in your text.');
    }

    final sentences = text.split(RegExp(r'(?<=[.!?:\n])\s*'));
    for (final sentence in sentences) {
      final words = sentence.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
      for (var i = 0; i < words.length; i++) {
        final raw = words[i].replaceAll(RegExp(r'^[^A-Za-z0-9]+|[^A-Za-z0-9%+#]+$'), '');
        if (raw.isEmpty) continue;
        final lower = _norm(raw);
        if (lower.isEmpty || srcWords.contains(lower) || src.contains(raw.toLowerCase())) continue;
        if (_months.contains(lower)) {
          flag(raw, 'This date is not in your text.');
        } else if (_degrees.contains(lower)) {
          flag(raw, 'This qualification is not in your text.');
        } else if (i > 0 && RegExp(r'^[A-Z][a-zA-Z]+').hasMatch(raw) && !_common.contains(lower)) {
          // A capitalized word mid-sentence is likely a name, employer or place.
          flag(raw, 'This name, employer or place is not in your text.');
        }
      }
    }
    return flags.values.toList();
  }

  /// Adds flags to a suggestion, comparing it with [source].
  static TextSuggestion apply(TextSuggestion s, String source) =>
      s.withFlags([...s.flags, ...check(source: source, output: s.suggestion)]);
}
