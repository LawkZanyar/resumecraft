import '../../../shared/domain/domain.dart';

/// One rule of the completion checklist.
class CompletionItem {
  const CompletionItem(this.label, this.weight, this.done);

  final String label;
  final int weight;
  final bool done;
}

/// Rule-based completion percentage. This is not an AI score: it only checks
/// that the important parts of a resume are filled in.
class ResumeCompletion {
  ResumeCompletion(Resume r)
    : items = [
        CompletionItem('Full name', 10, r.personalInformation.fullName.trim().isNotEmpty),
        CompletionItem(
          'Contact (email or phone)',
          10,
          r.personalInformation.email.trim().isNotEmpty ||
              r.personalInformation.phone.trim().isNotEmpty,
        ),
        CompletionItem('Job title', 5, r.personalInformation.jobTitle.trim().isNotEmpty),
        CompletionItem(
          'Professional summary',
          15,
          r.personalInformation.summary.trim().length >= 40,
        ),
        CompletionItem('At least one experience', 20, r.experience.isNotEmpty),
        CompletionItem(
          'Experience descriptions',
          10,
          r.experience.isNotEmpty && r.experience.every((e) => e.description.trim().isNotEmpty),
        ),
        CompletionItem('Education', 15, r.education.isNotEmpty),
        CompletionItem('At least 3 skills', 10, r.skills.length >= 3),
        CompletionItem(
          'Projects, certifications or languages',
          5,
          r.projects.isNotEmpty || r.certifications.isNotEmpty || r.languages.isNotEmpty,
        ),
      ];

  final List<CompletionItem> items;

  int get percent {
    final total = items.fold(0, (n, i) => n + i.weight);
    final done = items.where((i) => i.done).fold(0, (n, i) => n + i.weight);
    return (done * 100 / total).round();
  }

  List<String> get missing => [
    for (final i in items)
      if (!i.done) i.label,
  ];
}
