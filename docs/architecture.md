# Architecture

ResumeCraft AI is a Flutter app with a Firebase backend, built with **MVVM** (Model, View,
ViewModel), Riverpod for state and go_router for navigation. It serves two user groups:
**job seekers** and **employers**.

## MVVM in this project

```mermaid
flowchart LR
  subgraph View["View (presentation/views, widgets)"]
    S1["Screens: Home, Resumes, Assistant,<br/>Jobs, Dashboard, Chat, Analytics ..."]
  end
  subgraph VM["ViewModel (presentation/viewmodels)"]
    V1["...ViewModel Notifiers<br/>(state + actions)"]
  end
  subgraph Model["Model (data/ + domain/ + shared/domain)"]
    R["Repositories<br/>auth, profile, resume, jobs, job posts,<br/>applications, chat, interview, notifications"]
    SV["Services<br/>AI, push, connectivity, location,<br/>OCR, speech, biometrics, vault"]
    D["Pure logic (domain/)<br/>JobMatcher, analytics, adaptive interview,<br/>motion gestures, merges"]
  end
  FB[("Firebase Auth, Firestore<br/>(offline cache), AI Logic")]
  CF[("Cloudflare Workers<br/>job proxy, push Worker")]
  FK[("In-memory fakes<br/>labeled sample data")]
  S1 -- "watch state / call actions" --> V1
  V1 --> R
  V1 --> SV
  V1 --> D
  R -- "USE_FAKES=false" --> FB
  SV -- "HTTPS + ID token" --> CF
  R -- "USE_FAKES=true" --> FK
```

| MVVM part | Where | Rules |
|---|---|---|
| **Model** | `lib/shared/domain/` (entities and repository contracts), `lib/features/<f>/data/` (repository and service implementations, and the providers that choose fake or live), `lib/features/<f>/domain/` (pure logic) | No Flutter widgets. Returns `Result<T>` with a typed `Failure` instead of throwing. |
| **ViewModel** | `lib/features/<f>/presentation/viewmodels/` | Riverpod `Notifier`/`AsyncNotifier` classes named `...ViewModel`, plus small derived providers. Hold screen state, call repositories and services. Never build widgets or navigate. |
| **View** | `lib/features/<f>/presentation/views/` (screens) and `presentation/widgets/` | `ConsumerWidget`s that watch ViewModels and call their methods. Keep only UI state (text controllers, animations). Navigation, dialogs and snack bars happen here. |

Example: the login screen (`auth/presentation/views/login_screen.dart`) watches
`loginViewModelProvider`. `LoginViewModel.signIn` calls `AuthRepository.signIn`, which is
`FakeAuthRepository` or `FirebaseAuthRepository`. The View shows a spinner while the state is
loading and a message when it is an error.

Shared base: `lib/core/mvvm/action_view_model.dart` (`ActionViewModel`) for screens that run one
action at a time (sign in, save, delete), exposing loading and error states.

## Features and their MVVM parts

| Feature (`lib/features/`) | Model (`data/`, `domain/`) | ViewModels (`presentation/viewmodels/`) | Main views |
|---|---|---|---|
| `auth` | `FirebaseAuthRepository`, `FirestoreProfileRepository`, `AccountDeletionService` | `LoginViewModel`, `RegisterViewModel`, `ResetPasswordViewModel`, `SessionViewModel`, `DeleteAccountViewModel` | login, register, reset, splash |
| `onboarding` | preferences | `OnboardingViewModel` | onboarding with role intro |
| `profile` | `AvatarService` | `ProfileViewModel`, `EditProfileViewModel`, `AppearanceViewModel` | profile, edit, appearance |
| `home` | (reads other features) | `HomeViewModel` | seeker Home |
| `resume` | `FirestoreResumeRepository`, `ResumePdfBuilder`, completion, templates | `ResumeListViewModel`, `ResumeEditorViewModel` | list, editor, preview, PDF |
| `ai` / `ai_assistant` | `AiService` (`Fake`, `Firebase`, `Checked`), prompts, schemas, fabrication check | `AiConsentViewModel`, `AnalysisViewModel`, `ImproveResumeViewModel`, `SkillsViewModel`, `CompatibilityViewModel` | assistant hub, analysis, improve, skills, compatibility |
| `interview` | `FirestoreInterviewRepository`, `AdaptiveInterview` | `InterviewViewModel` | setup, session, report, history |
| `voice` | `SpeechService`, `voice_merge` | `SpeechViewModel`, `VoiceDraftViewModel` | voice to resume |
| `scanner` | `OcrService`, `scan_merge` | `ScanViewModel`, `ScanReviewViewModel` | scanner, review |
| `jobs` | `FirestoreJobRepository`, `JoobleJobRepository`, `FirestoreJobPostRepository`, `JobCache`, location, geocoding, `MotionSensors`, `TiltDetector`, `ShakeDetector` | `JobSearchViewModel`, `JobDetailsViewModel`, `NearbyJobsViewModel`, `PlaceSearchViewModel`, `SwipeDeckViewModel` | jobs hub, search, details, nearby map, swipe deck, job pin |
| `recommendations` | `SkillNormalizer`, `JobMatcher`, `ExplanationCache` | `RecommendationsViewModel` | "Recommended for you", recommended jobs |
| `applications` | `FirestoreApplicationRepository`, application reminders | `TrackerViewModel`, `ApplicationDetailsViewModel`, `ApplyViewModel`, `FollowUpMessageViewModel` | tracker, details, statistics, apply sheet |
| `employer` | (job posts and applications repositories) | `EmployerDashboardViewModel`, `MyJobsViewModel`, `JobPostFormViewModel`, `JobPostDetailsViewModel`, `ApplicantsViewModel`, `ApplicantDetailsViewModel`, `CompanyProfileViewModel` | dashboard, My Jobs, post form and details, applicants |
| `analytics` | `SeekerAnalytics`, `EmployerAnalytics`, `weeklyCounts` | `SeekerAnalyticsViewModel`, `EmployerAnalyticsViewModel` | charts on statistics, employer analytics |
| `chat` | `FirestoreChatRepository` | `ConversationListViewModel`, `ChatViewModel`, `StartChatViewModel` | messages, chat |
| `push` | `PushMessaging` (FCM), `PushTokenStore`, `PushTrigger` | `PushViewModel` | in-app banner |
| `notifications` | `NotificationService` (local), `ReminderScheduler`, `FirestoreNotificationRepository` | `NotificationSettingsViewModel`, `RemindersViewModel` | settings, reminders |
| `offline` | `ConnectivityService`, `waitForSync` | `OfflineViewModel` | offline banner |
| `vault` | `EncryptedVaultRepository`, `VaultCrypto`, `BiometricService` | `VaultViewModel` | vault, vault item |

Views never read a repository or service provider directly; they watch a ViewModel and call its
methods. Small derived values that several screens share (for example `aiIsSampleProvider`) live
next to the ViewModels. Providers that belong to the signed-in user (their resumes, applications,
saved jobs, chats, reminders, interview sessions, profile, the employer's posts and applicants, and
the ViewModels built on them) are `autoDispose`: they end when no screen uses them, so after signing
out a different account starts with fresh ones. (Riverpod pauses unused providers; an old paused
provider refreshed while the next account's screen is building makes Flutter throw "setState() or
markNeedsBuild() called during build". `test/app/switch_accounts_test.dart` switches accounts on
one phone through the main screens of both roles.)

## Folders

```text
lib/
  main.dart                 Bootstraps Firebase (live mode), notifications, preferences
  firebase_options.dart     Firebase project config (from `flutterfire configure`)
  app/                      App widget, router with role guard, route paths, theme, role shells
  core/                     Config (dart-defines), Result/Failure, MVVM base, validators,
                            formatters, permission flow, Firebase bootstrap, shared widgets
  shared/domain/            Entities and repository contracts used across features
  shared/data/              In-memory fakes and labeled sample data
  features/<feature>/
    data/                   Model: repositories, services, provider wiring (fake or live)
    domain/                 Model: feature logic without Flutter
    presentation/
      views/                View: screens
      viewmodels/           ViewModel: ...ViewModel notifiers and derived state
      widgets/              View: reusable pieces
      <feature>_routes.dart Routes of the feature
```

## Roles and navigation

- `users/{uid}.role` is `seeker` or `employer`. It is chosen on the register screen and the
  security rules stop the app from changing it.
- After sign-in the splash screen waits for the role, then opens the role's home. One
  `StatefulShellRoute` holds the branches of both roles; `RoleShell` shows the bottom bar for the
  signed-in role:

| Role | Tabs (router branch) |
|---|---|
| Job seeker (`SeekerShell`) | Home (0), My Resumes (1), AI Assistant (2), Jobs (3), Profile (4) |
| Employer (`EmployerShell`) | Dashboard (5), My Jobs (6), Applicants (7), Messages (8), Profile (4) |

- `authRedirect` in `app/router.dart` keeps signed-out users on the access screens, sends signed-in
  users to their role's home, and keeps each role out of the other role's areas
  (`Routes.seekerOnly`, `Routes.employerOnly`). Profile, chat, vault, account and notification
  screens are shared.

## Run modes

`--dart-define=USE_FAKES=true|false` picks the Model implementation inside each data provider:

| Contract | Fake (default) | Live |
|---|---|---|
| AuthRepository | `FakeAuthRepository` (sample seeker and employer) | `FirebaseAuthRepository` |
| ProfileRepository | `FakeProfileRepository` | `FirestoreProfileRepository` |
| ResumeRepository | `FakeResumeRepository` | `FirestoreResumeRepository` |
| JobRepository | `FakeJobRepository` (sample) | `FirestoreJobRepository` or `JoobleJobRepository` |
| JobPostRepository | `FakeJobPostRepository` (sample employer posts) | `FirestoreJobPostRepository` |
| ApplicationRepository | `FakeApplicationRepository` | `FirestoreApplicationRepository` |
| ChatRepository | `FakeChatRepository` (one sample chat) | `FirestoreChatRepository` |
| InterviewRepository | `FakeInterviewRepository` | `FirestoreInterviewRepository` |
| NotificationRepository | `FakeNotificationRepository` | `FirestoreNotificationRepository` |
| AiService | `FakeAiService` (labeled "Sample AI result") | `FirebaseAiService` (Gemini) |

Other switches: `USE_EMULATORS=true` connects Auth and Firestore to the local Emulator Suite,
`AI_MODEL`, `JOB_PROXY_URL`, `PUSH_WORKER_URL`. A `demo-` project id or `USE_EMULATORS` keeps the
offline AI engine, because Firebase AI Logic has no emulator.

## AI pipeline

```text
View -> ensureAiConsent -> ViewModel -> CheckedAiService -> FakeAiService | FirebaseAiService
                                              |                               |
                                   fabrication check,               prompt registry (versioned),
                                   evidence filters,                JSON schema, timeout, retries,
                                   uncertain-field marking          validation (AiJson), typed errors
```

Nothing produced by AI is saved until the user accepts it; flagged details need explicit
confirmation.

## Push notifications

```mermaid
sequenceDiagram
  participant A as Sender app
  participant W as Push Worker (Cloudflare)
  participant F as Firestore (REST)
  participant M as FCM HTTP v1
  participant B as Receiver phone
  A->>F: send message / change status (normal write)
  A->>W: POST /notify {type, id} + Firebase ID token
  W->>W: verify ID token (Google keys, audience, issuer)
  W->>F: read conversation or application, check the caller belongs to it
  W->>F: read the receiver's users/{uid}.fcmTokens
  W->>M: send the notification (service account, Worker secret)
  M-->>B: notification (tray, or in-app banner when open)
  B->>B: tap opens the chat or the application
  W->>F: remove tokens FCM reports as unregistered
```

`PushViewModel` asks permission after sign-in, stores the device token (`PushTokenStore`) and
removes it on sign-out. `PushTrigger` calls the Worker only when `PUSH_WORKER_URL` is set. The
Firebase console can send test messages to a token without the Worker.

## AI job recommendations

```text
Resume (skills + skills found in experience/projects) --SkillNormalizer--> seeker skills
Open jobs (employer posts + sample) ----------------------SkillNormalizer--> job skills
JobMatcher.score: 65% required skills + 20% nice-to-have + 10% title + 5% location
  -> ranked JobMatch list (percentage, matched and missing chips)       no AI call
  -> top 3 only: one AiService.explainMatches request ("why it fits", "what to learn")
     cached per resume per day (ExplanationCache), fact-checked, "Sample AI result" in fake mode
Employer: rankApplicants(job, applications) uses the same JobMatcher on each resume snapshot.
```

## Analytics

`analytics/domain/analytics.dart` turns applications (and the employer's posts) into numbers:
status breakdown, weekly counts for the last 8 weeks (Monday to Sunday), response rate, average
days to the first answer, the hiring funnel and applicants per job, plus a short text summary of
the trend. The ViewModels recompute them whenever the tracker or the applicants change; the views
draw them with `fl_chart` (`WeeklyChart`, `HorizontalBars`, `ShareRing`) using theme colors so they
read in light and dark mode.

## Offline

- Firestore offline persistence keeps the last resumes, jobs, applications and chats on the phone,
  so they open without a connection; writes are queued and sent later.
- `OfflineViewModel` (from `ConnectivityService`) is `online`, `offline` or `syncing` (connection
  back, Firestore still sending queued writes). `OfflineBanner` shows it above every screen.
- Documents with `hasPendingWrites` show "Waiting to sync" (resume cards, chat messages).
- The job search keeps a local cache (`JobCache`) for listings from the proxy.
- Actions that need the network (AI, sign-in) return a `Failure.offline` with a friendly message.

## Data model (Firestore)

| Collection | Main fields | Who can access |
|---|---|---|
| `users/{uid}` (+ `savedJobs`) | role, fullName, email, profileImage (base64 avatar or `preset:N`), location, aiConsentAt, companyName, companyLocation, companyDescription, fcmTokens | The user |
| `resumes` | userId, sections, template, aiScore | The owner |
| `jobs` | sample jobs (read-only) and employer posts: employerId, status open/closed, requirements (required skills), niceToHave, employmentType, salaryMin/Max, latitude/longitude | Signed-in users read; employers write their own posts |
| `applications` | userId (seeker), jobId, jobSnapshot, status, dates, notes; in-app: employerId, resumeId, resumeSnapshot, seekerName, employerNotes, firstResponseAt | The seeker; the employer of the job |
| `conversations/{jobId_seekerId}` (+ `messages`) | participants, names, job title, lastMessage, unread{uid}, lastRead{uid}; messages: senderId, text, sentAt, deleted | The two participants |
| `interviewSessions`, `notifications` | userId; questions, answers, scores and report; reminder title, text and time | The owner |

Dates are UTC ISO-8601 strings. Employers' status labels (Applied, Reviewing, Interview, Offer,
Rejected) map onto the seeker's tracker statuses.

## Device-only data

The encrypted vault, scheduled reminders, the job cache and preferences stay on the phone.
