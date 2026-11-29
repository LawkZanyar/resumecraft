import 'map_utils.dart';

/// The signed-in account, as reported by the authentication provider.
class AuthUser {
  const AuthUser({required this.uid, required this.email, this.displayName});

  final String uid;
  final String email;
  final String? displayName;

  @override
  bool operator ==(Object other) =>
      other is AuthUser &&
      other.uid == uid &&
      other.email == email &&
      other.displayName == displayName;

  @override
  int get hashCode => Object.hash(uid, email, displayName);
}

/// The two user groups. Chosen once at registration and stored in
/// `users/{uid}.role`; the security rules stop the app from changing it.
enum UserRole {
  seeker('Job seeker'),
  employer('Employer');

  const UserRole(this.label);
  final String label;
}

/// `users` collection document.
class UserProfile {
  const UserProfile({
    required this.userId,
    required this.fullName,
    required this.email,
    required this.createdAt,
    this.role = UserRole.seeker,
    this.profileImage,
    this.location,
    this.aiConsentAt,
    this.companyName = '',
    this.companyLocation = '',
    this.companyDescription = '',
    this.fcmTokens = const [],
  });

  final String userId;
  final String fullName;
  final String email;

  /// Seeker or employer. Older documents without a role are seekers.
  final UserRole role;

  /// Avatar: a small base64 JPEG (at most about 100 KB) or a preset id such
  /// as `preset:3`. Null means initials are shown.
  final String? profileImage;
  final String? location;

  /// When the user agreed to send resume text to AI; null means no consent.
  final DateTime? aiConsentAt;
  final DateTime createdAt;

  /// Employer only: shown on job posts and in chats.
  final String companyName;
  final String companyLocation;
  final String companyDescription;

  /// Firebase Cloud Messaging tokens of the user's devices.
  final List<String> fcmTokens;

  bool get hasAiConsent => aiConsentAt != null;
  bool get isEmployer => role == UserRole.employer;

  /// Company name, or the person's name when no company is set yet.
  String get displayCompany => companyName.isNotEmpty ? companyName : fullName;

  UserProfile copyWith({
    String? fullName,
    String? email,
    String? profileImage,
    String? location,
    DateTime? aiConsentAt,
    String? companyName,
    String? companyLocation,
    String? companyDescription,
    List<String>? fcmTokens,
    bool clearAiConsent = false,
    bool clearProfileImage = false,
  }) => UserProfile(
    userId: userId,
    role: role,
    fullName: fullName ?? this.fullName,
    email: email ?? this.email,
    profileImage: clearProfileImage ? null : profileImage ?? this.profileImage,
    location: location ?? this.location,
    aiConsentAt: clearAiConsent ? null : aiConsentAt ?? this.aiConsentAt,
    createdAt: createdAt,
    companyName: companyName ?? this.companyName,
    companyLocation: companyLocation ?? this.companyLocation,
    companyDescription: companyDescription ?? this.companyDescription,
    fcmTokens: fcmTokens ?? this.fcmTokens,
  );

  Map<String, Object?> toMap() => {
    'userId': userId,
    'role': role.name,
    'fullName': fullName,
    'email': email,
    'profileImage': profileImage,
    'location': location,
    'aiConsentAt': dateToStr(aiConsentAt),
    'createdAt': dateToStr(createdAt),
    'companyName': companyName,
    'companyLocation': companyLocation,
    'companyDescription': companyDescription,
    'fcmTokens': fcmTokens,
  };

  factory UserProfile.fromMap(Map<String, Object?> m) => UserProfile(
    userId: str(m['userId']),
    role: enumOf(UserRole.values, m['role'], UserRole.seeker),
    fullName: str(m['fullName']),
    email: str(m['email']),
    profileImage: strOrNull(m['profileImage']),
    location: strOrNull(m['location']),
    aiConsentAt: dateOrNull(m['aiConsentAt']),
    createdAt: dateOf(m['createdAt']),
    companyName: str(m['companyName']),
    companyLocation: str(m['companyLocation']),
    companyDescription: str(m['companyDescription']),
    fcmTokens: strList(m['fcmTokens']),
  );
}
