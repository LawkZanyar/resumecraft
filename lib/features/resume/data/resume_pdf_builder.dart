import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../shared/domain/domain.dart';

/// Builds an A4 PDF on the device for every template and customization.
/// Layout mirrors `ResumeDocument` so the PDF matches the preview.
class ResumePdfBuilder {
  ResumePdfBuilder(this.resume);

  final Resume resume;

  static const _sidebarSections = {
    ResumeSection.skills,
    ResumeSection.languages,
    ResumeSection.certifications,
  };

  ResumeCustomization get _c => resume.customization;
  PdfColor get _accent => PdfColor.fromInt(_c.accentColor);
  static const _muted = PdfColor.fromInt(0xFF6B7280);
  static const _ink = PdfColor.fromInt(0xFF222831);

  pw.ThemeData get _theme => switch (_c.font) {
    ResumeFont.sans => pw.ThemeData.withFont(
      base: pw.Font.helvetica(),
      bold: pw.Font.helveticaBold(),
      italic: pw.Font.helveticaOblique(),
    ),
    ResumeFont.serif => pw.ThemeData.withFont(
      base: pw.Font.times(),
      bold: pw.Font.timesBold(),
      italic: pw.Font.timesItalic(),
    ),
    ResumeFont.mono => pw.ThemeData.withFont(
      base: pw.Font.courier(),
      bold: pw.Font.courierBold(),
      italic: pw.Font.courierOblique(),
    ),
  };

  /// The built-in PDF fonts cover Latin-1 only, so replace typographic
  /// characters with safe equivalents and drop anything unsupported.
  static String clean(String s) => s
      .replaceAll(RegExp('[–—]'), '-')
      .replaceAll(RegExp('[‘’]'), "'")
      .replaceAll(RegExp('[“”]'), '"')
      .replaceAll('•', '-')
      .replaceAll('…', '...')
      .replaceAll(RegExp(r'[^\x09\x0A\x0D\x20-\x7E\xA0-\xFF]'), '');

  Future<Uint8List> build() async {
    final doc = pw.Document(
      title: clean(resume.title),
      author: clean(resume.personalInformation.fullName),
    );
    final visible = _c.visibleSections;
    final sidebar = _c.layout == ResumeLayout.sidebar;
    final main = sidebar ? visible.where((s) => !_sidebarSections.contains(s)) : visible;
    final side = sidebar ? visible.where(_sidebarSections.contains) : const <ResumeSection>[];

    doc.addPage(
      pw.MultiPage(
        theme: _theme.copyWith(
          defaultTextStyle: const pw.TextStyle(fontSize: 9.5, color: _ink, lineSpacing: 1.5),
        ),
        pageFormat: PdfPageFormat.a4,
        margin: pw.EdgeInsets.zero,
        header: (ctx) => ctx.pageNumber == 1 ? _header() : pw.SizedBox(height: 30),
        footer: (ctx) => pw.Container(
          alignment: pw.Alignment.centerRight,
          padding: const pw.EdgeInsets.fromLTRB(36, 0, 36, 16),
          child: pw.Text(
            '${ctx.pageNumber} / ${ctx.pagesCount}',
            style: const pw.TextStyle(fontSize: 8, color: _muted),
          ),
        ),
        build: (ctx) => [
          pw.Padding(
            padding: const pw.EdgeInsets.fromLTRB(36, 8, 36, 12),
            child: sidebar
                ? pw.Row(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.SizedBox(
                        width: 150,
                        child: pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.start,
                          children: [for (final s in side) ..._section(s)],
                        ),
                      ),
                      pw.SizedBox(width: 20),
                      pw.Expanded(
                        child: pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.start,
                          children: [for (final s in main) ..._section(s)],
                        ),
                      ),
                    ],
                  )
                : pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [for (final s in main) ..._section(s)],
                  ),
          ),
        ],
      ),
    );
    return doc.save();
  }

  pw.Widget _header() {
    final p = resume.personalInformation;
    final name = clean(p.fullName.isEmpty ? 'Your Name' : p.fullName);
    final contact = clean(
      [p.email, p.phone, p.location, p.website].where((s) => s.trim().isNotEmpty).join('  |  '),
    );
    final title = clean(p.jobTitle);
    switch (resume.templateId) {
      case 'modern':
        return pw.Container(
          // Full-width band, as in the on-screen template.
          width: PdfPageFormat.a4.width,
          color: _accent,
          padding: const pw.EdgeInsets.fromLTRB(36, 30, 36, 22),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                name,
                style: pw.TextStyle(
                  fontSize: 24,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.white,
                ),
              ),
              if (title.isNotEmpty)
                pw.Text(title, style: const pw.TextStyle(fontSize: 12, color: PdfColors.white)),
              if (contact.isNotEmpty) ...[
                pw.SizedBox(height: 6),
                pw.Text(contact, style: const pw.TextStyle(fontSize: 8.5, color: PdfColors.white)),
              ],
            ],
          ),
        );
      case 'minimal':
        return pw.Padding(
          padding: const pw.EdgeInsets.fromLTRB(36, 36, 36, 8),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(name, style: const pw.TextStyle(fontSize: 22, letterSpacing: 0.5)),
              if (title.isNotEmpty)
                pw.Text(title, style: pw.TextStyle(fontSize: 11.5, color: _accent)),
              if (contact.isNotEmpty)
                pw.Text(contact, style: const pw.TextStyle(fontSize: 8.5, color: _muted)),
            ],
          ),
        );
      default:
        return pw.Padding(
          padding: const pw.EdgeInsets.fromLTRB(36, 32, 36, 8),
          child: pw.Column(
            children: [
              pw.Text(
                name,
                style: pw.TextStyle(fontSize: 22, fontWeight: pw.FontWeight.bold, color: _accent),
              ),
              if (title.isNotEmpty) pw.Text(title, style: const pw.TextStyle(fontSize: 11.5)),
              if (contact.isNotEmpty) ...[
                pw.SizedBox(height: 4),
                pw.Text(
                  contact,
                  textAlign: pw.TextAlign.center,
                  style: const pw.TextStyle(fontSize: 8.5),
                ),
              ],
              pw.SizedBox(height: 8),
              pw.Container(height: 1.4, color: _accent),
            ],
          ),
        );
    }
  }

  pw.Widget _title(String text) {
    final style = pw.TextStyle(
      fontSize: 10.5,
      fontWeight: pw.FontWeight.bold,
      letterSpacing: 1.1,
      color: _accent,
    );
    final child = switch (resume.templateId) {
      'modern' => pw.Row(
        children: [
          pw.Container(
            width: 4,
            height: 12,
            color: _accent,
            margin: const pw.EdgeInsets.only(right: 6),
          ),
          pw.Text(text.toUpperCase(), style: style),
        ],
      ),
      'minimal' => pw.Text(text, style: style.copyWith(letterSpacing: 0.3, fontSize: 11.5)),
      _ => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          pw.Text(text.toUpperCase(), style: style),
          pw.Container(height: 0.8, color: _accent, margin: const pw.EdgeInsets.only(top: 2)),
        ],
      ),
    };
    return pw.Padding(padding: const pw.EdgeInsets.only(top: 12, bottom: 4), child: child);
  }

  pw.Widget _bullet(String text) => pw.Row(
    crossAxisAlignment: pw.CrossAxisAlignment.start,
    children: [
      pw.Container(
        width: 3,
        height: 3,
        margin: const pw.EdgeInsets.only(top: 5, right: 6),
        decoration: const pw.BoxDecoration(color: _ink, shape: pw.BoxShape.circle),
      ),
      pw.Expanded(child: pw.Text(clean(text))),
    ],
  );

  pw.Widget _entry(String head, String sub, String dates, String body) => pw.Padding(
    padding: const pw.EdgeInsets.only(bottom: 6),
    child: pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Row(
          children: [
            pw.Expanded(
              child: pw.Text(clean(head), style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
            ),
            if (dates.isNotEmpty)
              pw.Text(clean(dates), style: const pw.TextStyle(fontSize: 8.5, color: _muted)),
          ],
        ),
        if (sub.isNotEmpty)
          pw.Text(clean(sub), style: pw.TextStyle(fontStyle: pw.FontStyle.italic)),
        for (final line in body.split('\n').where((l) => l.trim().isNotEmpty)) _bullet(line.trim()),
      ],
    ),
  );

  static String _range(String a, String b, {bool current = false}) =>
      [a, current ? 'Present' : b].where((x) => x.isNotEmpty).join(' - ');

  List<pw.Widget> _section(ResumeSection s) {
    final r = resume;
    switch (s) {
      case ResumeSection.summary:
        final t = r.personalInformation.summary;
        return t.isEmpty ? const [] : [_title(s.label), pw.Text(clean(t))];
      case ResumeSection.experience:
        if (r.experience.isEmpty) return const [];
        return [
          _title(s.label),
          for (final e in r.experience)
            _entry(
              e.role,
              [e.company, e.location].where((x) => x.isNotEmpty).join(', '),
              _range(e.startDate, e.endDate, current: e.isCurrent),
              e.description,
            ),
        ];
      case ResumeSection.education:
        if (r.education.isEmpty) return const [];
        return [
          _title(s.label),
          for (final e in r.education)
            _entry(
              [e.degree, e.field].where((x) => x.isNotEmpty).join(', '),
              e.institution,
              _range(e.startDate, e.endDate),
              e.description,
            ),
        ];
      case ResumeSection.skills:
        return r.skills.isEmpty
            ? const []
            : [_title(s.label), pw.Text(clean(r.skills.join('  |  ')))];
      case ResumeSection.projects:
        if (r.projects.isEmpty) return const [];
        return [
          _title(s.label),
          for (final p in r.projects) _entry(p.name, p.link, '', p.description),
        ];
      case ResumeSection.certifications:
        if (r.certifications.isEmpty) return const [];
        return [
          _title(s.label),
          for (final c in r.certifications)
            pw.Text(clean([c.name, c.issuer, c.date].where((x) => x.isNotEmpty).join(' - '))),
        ];
      case ResumeSection.languages:
        if (r.languages.isEmpty) return const [];
        return [
          _title(s.label),
          for (final l in r.languages)
            pw.Text(clean(l.level.isEmpty ? l.name : '${l.name} (${l.level})')),
        ];
    }
  }
}
