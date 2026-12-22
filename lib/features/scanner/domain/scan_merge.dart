import '../../../shared/domain/domain.dart';

/// Merges scanned content into an existing resume without overwriting what
/// the user already wrote, and without duplicating entries.
Resume mergeScanned(Resume target, Resume scanned) {
  String pick(String current, String incoming) => current.trim().isEmpty ? incoming : current;
  final p = target.personalInformation;
  final s = scanned.personalInformation;
  bool sameExp(Experience a, Experience b) =>
      a.company.toLowerCase().trim() == b.company.toLowerCase().trim() &&
      a.role.toLowerCase().trim() == b.role.toLowerCase().trim();
  bool sameEdu(Education a, Education b) =>
      a.institution.toLowerCase().trim() == b.institution.toLowerCase().trim();
  final skills = {for (final k in target.skills) k.toLowerCase()};
  return target.copyWith(
    personalInformation: p.copyWith(
      fullName: pick(p.fullName, s.fullName),
      jobTitle: pick(p.jobTitle, s.jobTitle),
      email: pick(p.email, s.email),
      phone: pick(p.phone, s.phone),
      location: pick(p.location, s.location),
      website: pick(p.website, s.website),
      summary: pick(p.summary, s.summary),
    ),
    experience: [
      ...target.experience,
      for (final e in scanned.experience)
        if (!target.experience.any((t) => sameExp(t, e))) e,
    ],
    education: [
      ...target.education,
      for (final e in scanned.education)
        if (!target.education.any((t) => sameEdu(t, e))) e,
    ],
    skills: [
      ...target.skills,
      for (final k in scanned.skills)
        if (!skills.contains(k.toLowerCase())) k,
    ],
    certifications: [...target.certifications, ...scanned.certifications],
    projects: [...target.projects, ...scanned.projects],
    languages: [
      ...target.languages,
      for (final l in scanned.languages)
        if (!target.languages.any((t) => t.name.toLowerCase() == l.name.toLowerCase())) l,
    ],
  );
}
