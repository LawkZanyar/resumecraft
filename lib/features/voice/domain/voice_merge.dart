import '../../../shared/domain/domain.dart';
import '../../ai/domain/ai_models.dart';

/// Merges reviewed voice content into [resume] without overwriting what the
/// user already wrote.
Resume mergeVoiceDraft(Resume resume, VoiceResumeDraft draft) {
  final have = resume.skills.map((s) => s.toLowerCase()).toSet();
  final p = resume.personalInformation;
  return resume.copyWith(
    personalInformation: p.summary.trim().isEmpty && draft.summary.isNotEmpty
        ? p.copyWith(summary: draft.summary)
        : p,
    experience: [...resume.experience, ...draft.experience],
    education: [...resume.education, ...draft.education],
    skills: [
      ...resume.skills,
      for (final s in draft.skills)
        if (!have.contains(s.toLowerCase())) s,
    ],
  );
}
