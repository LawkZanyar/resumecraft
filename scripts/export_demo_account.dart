// Exports the demo accounts' data to scripts/demo_account.json for seed_demo.mjs: the same
// labeled sample data the app's sample mode uses.
// - Job seeker Sara Ahmed: profile, sample resumes, tracker entries.
// - Employer Omar Haddad (Nova Tech HR, made up): profile, 4 open job posts, the in-app
//   applications to them (2 from Sara in different statuses, 2 from made-up applicants)
//   and one short conversation with Sara.
// Run from the project root:
//   dart run scripts/export_demo_account.dart
import 'dart:convert';
import 'dart:io';

import 'package:resumecraft/features/chat/data/fake_chat_repository.dart';
import 'package:resumecraft/shared/data/sample/sample_employer.dart';
import 'package:resumecraft/shared/data/sample/sample_jobs.dart';
import 'package:resumecraft/shared/data/sample/sample_resumes.dart';
import 'package:resumecraft/shared/domain/domain.dart';

// Replaced with the real account ids by seed_demo.mjs.
const uid = '__UID__';
const employerUid = '__EMPLOYER_UID__';

Future<void> main() async {
  final now = DateTime.now();
  final chat = FakeChatRepository(clock: () => now);
  final conversations = await chat.watchConversations(sampleSeekerId).first;
  final data = {
    'profile': UserProfile(
      userId: sampleSeekerId,
      fullName: 'Sara Ahmed',
      email: 'sara.ahmed@example.com',
      location: 'Erbil, Iraq',
      createdAt: now.subtract(const Duration(days: 21)),
    ).toMap(),
    'resumes': sampleResumes(sampleSeekerId, now).map((r) => r.toMap()).toList(),
    'applications': [
      ...sampleApplications(sampleSeekerId, now).map((a) => a.toMap()),
      ...sampleEmployerApplications(now).map((a) => a.toMap()),
    ],
    'employerProfile': UserProfile(
      userId: sampleEmployerId,
      role: UserRole.employer,
      fullName: sampleEmployerName,
      email: 'omar.haddad@example.com',
      location: 'Erbil, Iraq',
      companyName: sampleCompanyName,
      companyLocation: 'Erbil, Iraq',
      companyDescription: 'A made-up HR technology company used for demos.',
      createdAt: now.subtract(const Duration(days: 30)),
    ).toMap(),
    'jobPosts': sampleEmployerPosts.map((j) => j.toMap()).toList(),
    'conversations': [
      for (final c in conversations)
        {
          ...c.toMap(),
          'messages': [for (final m in await chat.watchMessages(c.id).first) m.toMap()],
        },
    ],
  };
  // The app's sample ids become placeholders for the real account ids.
  final text = const JsonEncoder.withIndent(
    '  ',
  ).convert(data).replaceAll(sampleSeekerId, uid).replaceAll(sampleEmployerId, employerUid);
  File('scripts/demo_account.json').writeAsStringSync('$text\n');
  stdout.writeln(
    'Wrote the demo data to scripts/demo_account.json '
    '(${(data['resumes'] as List).length} resumes, '
    '${(data['applications'] as List).length} applications, '
    '${(data['jobPosts'] as List).length} job posts, '
    '${(data['conversations'] as List).length} conversation).',
  );
}
