import '../../../shared/domain/domain.dart';
import '../domain/ai_models.dart';
import 'text_rules.dart';

/// Rule-based parser for OCR text of a paper resume (offline sample engine).
/// It only moves text into sections; anything it guesses is marked uncertain.
class ResumeTextParser {
  ResumeTextParser(this.raw);

  final String raw;
  final Set<String> _uncertain = {};

  static final _email = RegExp(r'[\w.+-]+@[\w-]+(\.[\w-]+)+');
  static final _phone = RegExp(r'(\+?\d[\d\s().-]{6,}\d)');
  static final _web = RegExp(
    r'((https?://)?(www\.)?[\w-]+\.(com|org|net|io|dev|me|iq)(/\S*)?)',
    caseSensitive: false,
  );
  static const _month =
      r'(?:jan(?:uary)?|feb(?:ruary)?|mar(?:ch)?|apr(?:il)?|may|june?|july?|aug(?:ust)?|sep(?:t(?:ember)?)?|oct(?:ober)?|nov(?:ember)?|dec(?:ember)?)';
  static final _dateRange = RegExp(
    r'(\b' +
        _month +
        r'\.?\s+)?\b(\d{4})\s*(?:-|–|—|to)\s*((?:\b' +
        _month +
        r'\.?\s+)?\d{4}|present|current|now)',
    caseSensitive: false,
  );

  static const _headings = <String, String>{
    'summary': 'summary',
    'profile': 'summary',
    'objective': 'summary',
    'about me': 'summary',
    'experience': 'experience',
    'work experience': 'experience',
    'employment': 'experience',
    'work history': 'experience',
    'professional experience': 'experience',
    'education': 'education',
    'academic background': 'education',
    'skills': 'skills',
    'technical skills': 'skills',
    'key skills': 'skills',
    'projects': 'projects',
    'certifications': 'certifications',
    'certificates': 'certifications',
    'courses': 'certifications',
    'languages': 'languages',
    'contact': 'contact',
  };

  static const _degreeWords = [
    'bsc',
    'msc',
    'ba ',
    'ma ',
    'mba',
    'phd',
    'bachelor',
    'master',
    'diploma',
    'degree',
    'high school',
  ];

  String? _heading(String line) {
    final key = line.toLowerCase().replaceAll(RegExp(r'[^a-z ]'), '').trim();
    return _headings[key];
  }

  ParsedResume parse() {
    final lines = raw
        .split(RegExp(r'\r?\n'))
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();
    final sections = <String, List<String>>{};
    final header = <String>[];
    String? current;
    for (final l in lines) {
      final h = _heading(l);
      if (h != null) {
        current = h;
        sections.putIfAbsent(h, () => []);
      } else if (current == null) {
        header.add(l);
      } else {
        sections[current]!.add(l);
      }
    }

    final all = lines.join('\n');
    final email = _email.firstMatch(all)?.group(0) ?? '';
    final phone = _phone.firstMatch(all.replaceAll(_email, ''))?.group(0)?.trim() ?? '';
    final web =
        _web.allMatches(all.replaceAll(_email, '')).map((m) => m.group(0)!).firstOrNull ?? '';

    // Name: first header line that looks like 2-4 words of letters.
    var name = '';
    var jobTitle = '';
    for (final l in header) {
      if (_email.hasMatch(l) || RegExp(r'\d').hasMatch(l)) continue;
      final words = l.split(RegExp(r'\s+'));
      if (name.isEmpty &&
          words.length >= 2 &&
          words.length <= 4 &&
          words.every((w) => RegExp(r"^[A-Za-z'.-]+$").hasMatch(w))) {
        // "LANA AZIZ" or "lana aziz" -> "Lana Aziz".
        name = words.map((w) => TextRules.capitalize(w.toLowerCase())).join(' ');
      } else if (name.isNotEmpty && jobTitle.isEmpty && words.length <= 6) {
        jobTitle = l;
      }
    }
    if (name.isEmpty) _uncertain.add('personal.fullName');
    if (jobTitle.isNotEmpty) _uncertain.add('personal.jobTitle');
    final location =
        header
            .where((l) => l.contains(',') && !_email.hasMatch(l) && !RegExp(r'\d{3}').hasMatch(l))
            .firstOrNull ??
        '';
    if (location.isNotEmpty) _uncertain.add('personal.location');

    return ParsedResume(
      rawText: raw,
      personal: PersonalInfo(
        fullName: name,
        jobTitle: jobTitle,
        email: email,
        phone: phone,
        location: location,
        website: web,
        summary: (sections['summary'] ?? const []).join(' '),
      ),
      experience: _entries(sections['experience'] ?? const [], education: false).cast<Experience>(),
      education: _entries(sections['education'] ?? const [], education: true).cast<Education>(),
      skills: _list(sections['skills'] ?? const []),
      certifications: [
        for (var i = 0; i < (sections['certifications'] ?? const []).length; i++)
          Certification(
            id: 'scan-cert-$i',
            name: sections['certifications']![i].replaceAll(RegExp(r'^[-•*]\s*'), ''),
          ),
      ],
      projects: [
        for (var i = 0; i < (sections['projects'] ?? const []).length; i++)
          ResumeProject(
            id: 'scan-proj-$i',
            name: sections['projects']![i].replaceAll(RegExp(r'^[-•*]\s*'), ''),
          ),
      ],
      languages: [
        for (final (i, l) in _list(sections['languages'] ?? const []).indexed)
          LanguageSkill(
            id: 'scan-lang-$i',
            name: l.replaceAll(RegExp(r'\s*[(\-–:].*$'), '').trim(),
            level: RegExp(r'[(\-–:]\s*([A-Za-z ]+)\)?').firstMatch(l)?.group(1)?.trim() ?? '',
          ),
      ],
      uncertainFields: _uncertain,
    );
  }

  List<String> _list(List<String> lines) => lines
      .expand((l) => l.split(RegExp(r'[,•|;·]')))
      .map((s) => s.replaceAll(RegExp(r'^[-*]\s*'), '').trim())
      .where((s) => s.isNotEmpty && s.length < 40)
      .toList();

  /// Splits a section into entries. A line with a date range starts an entry.
  List<Object> _entries(List<String> lines, {required bool education}) {
    final groups = <List<String>>[];
    for (final l in lines) {
      final bullet = RegExp(r'^[-•*]').hasMatch(l);
      if (groups.isEmpty ||
          (!bullet && _dateRange.hasMatch(l) && groups.last.any(_dateRange.hasMatch))) {
        groups.add([l]);
      } else if (!bullet &&
          groups.last.length > 1 &&
          !_dateRange.hasMatch(groups.last.last) &&
          _looksLikeHeader(l)) {
        groups.add([l]);
      } else {
        groups.last.add(l);
      }
    }
    final out = <Object>[];
    for (final (i, g) in groups.indexed) {
      final joined = g.join(' ');
      final dates = _dateRange.firstMatch(joined);
      final start = dates == null ? '' : '${dates.group(1) ?? ''}${dates.group(2)}'.trim();
      final end = dates?.group(3)?.trim() ?? '';
      bool isBullet(String l) => RegExp(r'^[-•*]').hasMatch(l);
      bool dateOnly(String l) =>
          l.replaceAll(_dateRange, '').replaceAll(RegExp(r'[|,–\-\s]'), '').isEmpty;
      String clean(String l) =>
          l.replaceAll(_dateRange, '').replaceAll(RegExp(r'[|,–-]\s*$'), '').trim();
      // Header: the entry's title line, plus a second title line only when the
      // first one does not already contain both parts. Everything else is the
      // description, because OCR often drops bullet symbols.
      final headerLines = <String>[];
      final bullets = <String>[];
      for (final l in g) {
        if (dateOnly(l)) continue;
        final canBeHeader =
            bullets.isEmpty &&
            !isBullet(l) &&
            (headerLines.isEmpty ||
                (headerLines.length == 1 &&
                    _split(headerLines.first).$2.isEmpty &&
                    _looksLikeHeader(l)));
        if (canBeHeader && clean(l).isNotEmpty) {
          headerLines.add(clean(l));
        } else {
          bullets.add(l.replaceAll(RegExp(r'^[-•*]\s*'), ''));
        }
      }
      final (a, b) = _split(headerLines.isEmpty ? '' : headerLines.first);
      final second = headerLines.length > 1 ? headerLines[1] : '';
      if (education) {
        final degreeFirst = _degreeWords.any((w) => '${a.toLowerCase()} '.contains(w));
        out.add(
          Education(
            id: 'scan-edu-$i',
            degree: degreeFirst ? a : (second.isNotEmpty ? second : b),
            institution: degreeFirst ? (b.isNotEmpty ? b : second) : a,
            startDate: start,
            endDate: end,
            description: bullets.join('\n'),
          ),
        );
        _uncertain.add('education.$i.degree');
      } else {
        out.add(
          Experience(
            id: 'scan-exp-$i',
            role: a,
            company: b.isNotEmpty ? b : second,
            startDate: start,
            endDate: RegExp('present|current|now', caseSensitive: false).hasMatch(end) ? '' : end,
            isCurrent: RegExp('present|current|now', caseSensitive: false).hasMatch(end),
            description: bullets.join('\n'),
          ),
        );
        // Role and company order differs between resumes, so ask the user to check.
        _uncertain.addAll(['experience.$i.role', 'experience.$i.company']);
      }
    }
    return out;
  }

  static bool _looksLikeHeader(String l) =>
      l.length < 60 && RegExp(r'^[A-Z]').hasMatch(l) && !l.endsWith('.');

  /// "Designer at Acme", "Designer, Acme", "Designer | Acme", "Designer - Acme".
  static (String, String) _split(String line) {
    final m = RegExp(
      r'^(.*?)(?:\s*,\s+|\s+(?:at|@|\||–|—|-)\s+)(.*)$',
      caseSensitive: false,
    ).firstMatch(line);
    if (m == null) return (line, '');
    return (m.group(1)!.trim(), m.group(2)!.trim());
  }
}
