# Architecture

ResumeCraft AI is a Flutter app with a Firebase backend, built with **MVVM** (Model, View,
ViewModel), Riverpod for state and go_router for navigation. It serves two user groups:
**job seekers** and **employers**.

## MVVM in this project

```mermaid
flowchart LR
  V["View<br/>presentation/views/*_screen.dart<br/>presentation/widgets/"]
  VM["ViewModel<br/>presentation/viewmodels/*_view_model.dart<br/>Riverpod Notifier ...ViewModel"]
  M["Model<br/>data/ repositories + services<br/>shared/domain entities + contracts"]
  FB[("Firebase Auth<br/>Cloud Firestore<br/>Firebase AI Logic")]
  F[("In-memory fakes<br/>labeled sample data")]
  V -- "watches state, calls actions" --> VM
  VM -- "reads and writes" --> M
  M -- "USE_FAKES=false" --> FB
  M -- "USE_FAKES=true" --> F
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

## Data model (Firestore)

| Collection | Main fields | Who can access |
|---|---|---|
| `users/{uid}` (+ `savedJobs`) | role, fullName, email, profileImage (base64 avatar or `preset:N`), location, aiConsentAt, companyName, companyLocation, companyDescription, fcmTokens | The user |
| `resumes` | userId, sections, template, aiScore | The owner |
| `jobs` | sample jobs (read-only) and employer posts: employerId, status open/closed, requirements (required skills), niceToHave, employmentType, salaryMin/Max, latitude/longitude | Signed-in users read; employers write their own posts |
| `applications` | userId (seeker), jobId, jobSnapshot, status, dates, notes; in-app: employerId, resumeId, resumeSnapshot, seekerName, employerNotes, firstResponseAt | The seeker; the employer of the job |
| `conversations/{jobId_seekerId}` (+ `messages`) | participants, names, job title, lastMessage, unread{uid}, lastRead{uid}; messages: senderId, text, sentAt, deleted | The two participants |
| `interviewSessions`, `notifications` | userId, ... | The owner |

Dates are UTC ISO-8601 strings. Employers' status labels (Applied, Reviewing, Interview, Offer,
Rejected) map onto the seeker's tracker statuses.

## Device-only data

The encrypted vault, scheduled reminders, the job cache and preferences stay on the phone.
