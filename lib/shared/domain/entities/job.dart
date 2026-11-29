import 'map_utils.dart';

/// Where a job listing came from. The UI always shows this label.
enum JobSource {
  sample('Sample'),
  jooble('Jooble'),

  /// Posted in the app by an employer account.
  employer('Posted in app');

  const JobSource(this.label);
  final String label;
}

/// Whether an employer's job post accepts applications.
enum JobStatus {
  open('Open'),
  closed('Closed');

  const JobStatus(this.label);
  final String label;
}

/// `jobs` collection document, or a listing returned by the job proxy.
///
/// Sample jobs and employer posts share this model. Employer posts have an
/// [employerId] and a [status]; [requirements] are the required skills.
class Job {
  const Job({
    required this.jobId,
    required this.title,
    required this.company,
    required this.location,
    required this.source,
    this.latitude,
    this.longitude,
    this.locationIsApproximate = false,
    this.description = '',
    this.requirements = const [],
    this.niceToHave = const [],
    this.applicationUrl = '',
    this.category = '',
    this.employmentType = '',
    this.salary,
    this.salaryMin,
    this.salaryMax,
    this.postedAt,
    this.updatedAt,
    this.isSample = false,
    this.employerId,
    this.status = JobStatus.open,
  });

  final String jobId;
  final String title;
  final String company;
  final String location;
  final double? latitude;
  final double? longitude;

  /// True when the position comes from city geocoding rather than the listing.
  final bool locationIsApproximate;
  final String description;

  /// Required skills (tags).
  final List<String> requirements;

  /// Nice-to-have skills (tags), weighted lower when matching.
  final List<String> niceToHave;
  final String applicationUrl;
  final JobSource source;
  final String category;

  /// Job type, for example "Full-time" or "Internship".
  final String employmentType;

  /// Free-text salary from sample or Jooble listings.
  final String? salary;

  /// Optional monthly salary range in USD for employer posts.
  final int? salaryMin;
  final int? salaryMax;
  final DateTime? postedAt;
  final DateTime? updatedAt;

  /// Sample records use fictional companies and always show a "Sample" label.
  final bool isSample;

  /// Owner of an in-app post; null for sample and Jooble listings.
  final String? employerId;
  final JobStatus status;

  bool get hasPosition => latitude != null && longitude != null;
  bool get isEmployerPost => employerId != null;
  bool get isOpen => status == JobStatus.open;

  /// Salary text for the UI, from the range or the free-text field.
  String? get salaryText {
    if (salaryMin != null && salaryMax != null) return '\$$salaryMin–\$$salaryMax / month';
    if (salaryMin != null) return 'From \$$salaryMin / month';
    if (salaryMax != null) return 'Up to \$$salaryMax / month';
    return salary;
  }

  Job copyWith({
    String? title,
    String? company,
    String? location,
    double? latitude,
    double? longitude,
    bool? locationIsApproximate,
    bool clearPosition = false,
    String? description,
    List<String>? requirements,
    List<String>? niceToHave,
    String? employmentType,
    int? salaryMin,
    int? salaryMax,
    bool clearSalary = false,
    DateTime? updatedAt,
    JobStatus? status,
  }) => Job(
    jobId: jobId,
    title: title ?? this.title,
    company: company ?? this.company,
    location: location ?? this.location,
    source: source,
    latitude: clearPosition ? null : latitude ?? this.latitude,
    longitude: clearPosition ? null : longitude ?? this.longitude,
    locationIsApproximate: locationIsApproximate ?? this.locationIsApproximate,
    description: description ?? this.description,
    requirements: requirements ?? this.requirements,
    niceToHave: niceToHave ?? this.niceToHave,
    applicationUrl: applicationUrl,
    category: category,
    employmentType: employmentType ?? this.employmentType,
    salary: salary,
    salaryMin: clearSalary ? null : salaryMin ?? this.salaryMin,
    salaryMax: clearSalary ? null : salaryMax ?? this.salaryMax,
    postedAt: postedAt,
    updatedAt: updatedAt ?? this.updatedAt,
    isSample: isSample,
    employerId: employerId,
    status: status ?? this.status,
  );

  Map<String, Object?> toMap() => {
    'jobId': jobId,
    'title': title,
    'company': company,
    'location': location,
    'latitude': latitude,
    'longitude': longitude,
    'locationIsApproximate': locationIsApproximate,
    'description': description,
    'requirements': requirements,
    'niceToHave': niceToHave,
    'applicationUrl': applicationUrl,
    'source': source.name,
    'category': category,
    'employmentType': employmentType,
    'salary': salary,
    'salaryMin': salaryMin,
    'salaryMax': salaryMax,
    'postedAt': dateToStr(postedAt),
    'updatedAt': dateToStr(updatedAt),
    'isSample': isSample,
    'employerId': employerId,
    'status': status.name,
  };

  factory Job.fromMap(Map<String, Object?> m) => Job(
    jobId: str(m['jobId']),
    title: str(m['title']),
    company: str(m['company']),
    location: str(m['location']),
    latitude: doubleOrNull(m['latitude']),
    longitude: doubleOrNull(m['longitude']),
    locationIsApproximate: boolOf(m['locationIsApproximate']),
    description: str(m['description']),
    requirements: strList(m['requirements']),
    niceToHave: strList(m['niceToHave']),
    applicationUrl: str(m['applicationUrl']),
    source: enumOf(JobSource.values, m['source'], JobSource.sample),
    category: str(m['category']),
    employmentType: str(m['employmentType']),
    salary: strOrNull(m['salary']),
    salaryMin: intOrNull(m['salaryMin']),
    salaryMax: intOrNull(m['salaryMax']),
    postedAt: dateOrNull(m['postedAt']),
    updatedAt: dateOrNull(m['updatedAt']),
    isSample: boolOf(m['isSample']),
    employerId: strOrNull(m['employerId']),
    status: enumOf(JobStatus.values, m['status'], JobStatus.open),
  );
}
