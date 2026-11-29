import '../../domain/domain.dart';
import 'sample_resumes.dart';

/// Labeled sample data for the employer side. The company, the people and
/// the job posts are made up; every name carries "(Sample)" where it is shown.

/// The sample employer account (fake mode) and its company.
const sampleEmployerId = 'sample-employer';
const sampleEmployerName = 'Omar Haddad';
const sampleCompanyName = 'Nova Tech HR (Sample)';

/// The sample job seeker account (fake mode) that applies to these posts.
const sampleSeekerId = 'sample-user';

Job _post(
  String id,
  String title,
  String city,
  double lat,
  double lng,
  String type,
  List<String> required,
  List<String> nice,
  String description, {
  int? min,
  int? max,
  int daysAgo = 2,
}) => Job(
  jobId: 'nova-$id',
  title: title,
  company: sampleCompanyName,
  location: city,
  latitude: lat,
  longitude: lng,
  source: JobSource.employer,
  isSample: true,
  category: 'Software',
  employmentType: type,
  requirements: required,
  niceToHave: nice,
  description: description,
  salaryMin: min,
  salaryMax: max,
  employerId: sampleEmployerId,
  postedAt: DateTime(2026, 11, 20).subtract(Duration(days: daysAgo)),
);

/// Four open sample posts from the sample employer.
final sampleEmployerPosts = <Job>[
  _post(
    '01',
    'Mobile Developer (Flutter)',
    'Erbil, Iraq',
    36.1911,
    44.0092,
    'Full-time',
    ['Flutter', 'Dart', 'Firebase', 'Git'],
    ['REST APIs', 'Figma'],
    'Build features for a fictional HR app used by small companies. Sample post.',
    min: 800,
    max: 1100,
    daysAgo: 1,
  ),
  _post(
    '02',
    'UI/UX Designer',
    'Erbil, Iraq',
    36.2063,
    44.0089,
    'Full-time',
    ['Figma', 'User Research', 'Prototyping'],
    ['Design Systems', 'Usability Testing'],
    'Design clear screens for a made-up recruiting product. Sample post.',
    min: 700,
    max: 950,
    daysAgo: 3,
  ),
  _post(
    '03',
    'Junior Data Analyst',
    'Sulaymaniyah, Iraq',
    35.5613,
    45.4373,
    'Full-time',
    ['SQL', 'Excel', 'Data Visualization'],
    ['Python', 'Power BI'],
    'Turn sample hiring data into simple weekly reports. Sample post.',
    min: 600,
    max: 850,
    daysAgo: 5,
  ),
  _post(
    '04',
    'IT Support Intern',
    'Duhok, Iraq',
    36.8669,
    42.9503,
    'Internship',
    ['Communication', 'Troubleshooting', 'Windows'],
    ['Networking'],
    'Help a fictional office keep laptops and accounts working. Sample post.',
    daysAgo: 7,
  ),
];

Resume _applicantResume(
  String id,
  String name,
  String title,
  String summary,
  List<String> skills,
  DateTime now,
) => Resume(
  resumeId: 'sample-resume-$id',
  userId: 'sample-seeker-$id',
  title: '$name (Sample)',
  isSample: true,
  createdAt: now.subtract(const Duration(days: 30)),
  updatedAt: now.subtract(const Duration(days: 4)),
  personalInformation: PersonalInfo(
    fullName: name,
    jobTitle: title,
    email: '$id@example.com',
    location: 'Erbil, Iraq',
    summary: summary,
  ),
  skills: skills,
);

/// Sample applications to the sample employer's posts: two from the sample
/// job seeker (in different statuses) and two from made-up applicants.
List<JobApplication> sampleEmployerApplications(DateTime now) {
  final sara = sampleResumes(sampleSeekerId, now).first;
  final lana = _applicantResume(
    'lana',
    'Lana Karim',
    'Junior Flutter Developer',
    'Computer science graduate who built two small Flutter apps. Sample applicant.',
    ['Flutter', 'Dart', 'Git'],
    now,
  );
  final ahmed = _applicantResume(
    'ahmed',
    'Ahmed Saleh',
    'Data Analyst',
    'Business graduate who prepares Excel and SQL reports. Sample applicant.',
    ['SQL', 'Excel', 'Python'],
    now,
  );
  JobApplication app(
    String id,
    Job job,
    Resume resume,
    String seekerId,
    String name,
    ApplicationStatus status,
    int daysAgo, {
    int? respondedDaysAgo,
  }) => JobApplication(
    applicationId: 'sample-inapp-$id',
    userId: seekerId,
    jobId: job.jobId,
    jobSnapshot: job,
    status: status,
    employerId: sampleEmployerId,
    resumeId: resume.resumeId,
    resumeSnapshot: resume.toMap(),
    seekerName: name,
    applicationDate: now.subtract(Duration(days: daysAgo)),
    createdAt: now.subtract(Duration(days: daysAgo)),
    updatedAt: now.subtract(Duration(days: respondedDaysAgo ?? daysAgo)),
    firstResponseAt: respondedDaysAgo == null
        ? null
        : now.subtract(Duration(days: respondedDaysAgo)),
    notes: 'Sample application.',
  );
  return [
    app(
      'sara-1',
      sampleEmployerPosts[1],
      sara,
      sampleSeekerId,
      'Sara Ahmed',
      ApplicationStatus.interviewScheduled,
      6,
      respondedDaysAgo: 4,
    ),
    app(
      'sara-2',
      sampleEmployerPosts[0],
      sara,
      sampleSeekerId,
      'Sara Ahmed',
      ApplicationStatus.underReview,
      2,
      respondedDaysAgo: 1,
    ),
    app(
      'lana-1',
      sampleEmployerPosts[0],
      lana,
      'sample-seeker-lana',
      'Lana Karim (Sample)',
      ApplicationStatus.applied,
      1,
    ),
    app(
      'ahmed-1',
      sampleEmployerPosts[2],
      ahmed,
      'sample-seeker-ahmed',
      'Ahmed Saleh (Sample)',
      ApplicationStatus.applied,
      3,
    ),
  ];
}
