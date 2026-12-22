/// Puts skill names into one form so "JS", "javascript" and "Java Script"
/// match. Pure Dart, no AI.
abstract final class SkillNormalizer {
  /// Other names → the canonical name (all lower case).
  static const synonyms = <String, String>{
    'js': 'javascript',
    'java script': 'javascript',
    'ecmascript': 'javascript',
    'es6': 'javascript',
    'ts': 'typescript',
    'py': 'python',
    'python3': 'python',
    'reactjs': 'react',
    'react.js': 'react',
    'react js': 'react',
    'node': 'node.js',
    'nodejs': 'node.js',
    'node js': 'node.js',
    'vuejs': 'vue',
    'vue.js': 'vue',
    'angularjs': 'angular',
    'golang': 'go',
    'c sharp': 'c#',
    'csharp': 'c#',
    'cpp': 'c++',
    'k8s': 'kubernetes',
    'postgres': 'postgresql',
    'mongo': 'mongodb',
    'mssql': 'sql server',
    'ml': 'machine learning',
    'nlp': 'natural language processing',
    'ux': 'ux design',
    'ui': 'ui design',
    'ui/ux': 'ui/ux design',
    'ux/ui': 'ui/ux design',
    'user experience': 'ux design',
    'html5': 'html',
    'css3': 'css',
    'rest': 'rest apis',
    'restful': 'rest apis',
    'rest api': 'rest apis',
    'restful apis': 'rest apis',
    'aws': 'amazon web services',
    'gcp': 'google cloud',
    'google cloud platform': 'google cloud',
    'ms excel': 'excel',
    'microsoft excel': 'excel',
    'cicd': 'ci/cd',
    'github': 'git',
    'gitlab': 'git',
    'oop': 'object-oriented programming',
    'powerbi': 'power bi',
    'customer service': 'customer support',
  };

  /// The canonical, lower-case form of [skill].
  static String normalize(String skill) {
    final s = skill
        .toLowerCase()
        .trim()
        .replaceAll(RegExp(r'\s+'), ' ')
        .replaceAll(RegExp(r'[.,;:]+$'), '');
    return synonyms[s] ?? s;
  }

  /// Which of the [wanted] skills (any spelling) appear in free [text], for
  /// example in experience descriptions. Returns canonical names.
  static Set<String> findIn(String text, Iterable<String> wanted) {
    final hay = ' ${text.toLowerCase().replaceAll(RegExp(r'\s+'), ' ')} ';
    final targets = {for (final w in wanted) normalize(w)};
    final spellings = <String, String>{
      for (final t in targets) t: t,
      for (final w in wanted) w.toLowerCase().trim(): normalize(w),
      for (final e in synonyms.entries)
        if (targets.contains(e.value)) e.key: e.value,
    };
    final found = <String>{};
    for (final MapEntry(key: term, value: canonical) in spellings.entries) {
      if (term.length < 2) continue;
      final pattern = RegExp('(^|[^a-z0-9+#])${RegExp.escape(term)}(?=\$|[^a-z0-9+#])');
      if (pattern.hasMatch(hay)) found.add(canonical);
    }
    return found;
  }
}
