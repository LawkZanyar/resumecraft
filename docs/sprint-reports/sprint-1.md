# Sprint 1 report: User Account Management

**Goal:** Firebase accounts for two user groups (job seekers and employers), profiles with an
avatar, tailored dashboards and navigation per role, and an explicit MVVM structure for the whole
app.

## Delivered

| Member | Round 1 (17 Nov) | Round 2 (30 Nov) |
|---|---|---|
| Lawk | App shell, navigation, sign-in screens, Home and Profile (sample data) | Firebase project and options, live sign-in, registration with a role, password reset, persistent login, role-based routing with a seeker shell and an employer shell, security rules for `users` with tests, MVVM base (`ActionViewModel`), `docs/architecture.md`, VS Code run options |
| Hananeh | AI assistant, voice and interview screens with sample AI | Profile for both roles, avatar from camera or gallery (square crop, at most 100 KB, stored in the user document) or a preset, appearance and AI consent settings, MVVM for profile and the AI assistant |
| Fatemeh | Job search, job details, nearby layout and application tracker | Employer dashboard (open jobs, new applicants, applicants by status), My Jobs, Applicants with a job filter, company details, MVVM for jobs and applications |
| Pasha | Resume list, editor, templates and preview | Job seeker Home (resume completion, recent applications, newest jobs, AI tips), onboarding with an introduction to both roles, MVVM for resumes and Home, this report |

## How it works

- **Roles.** The register screen shows two cards: *job seeker* and *employer*. The choice is saved
  in `users/{uid}.role`; the security rules refuse any later change. After sign-in the splash
  screen waits for the role and opens the role's home.
- **Two shells.** One router holds the tabs of both roles. The job seeker sees Home, My Resumes,
  AI Assistant, Jobs and Profile; the employer sees Dashboard, My Jobs, Applicants, Messages and
  Profile. A route guard keeps each role out of the other role's screens.
- **MVVM.** Screens (Views) watch ViewModels (Riverpod Notifiers named `...ViewModel`); ViewModels
  call repositories and services (the Model). See `docs/architecture.md`.
- **Two modes.** `USE_FAKES=true` (default) uses labeled sample data and two sample accounts.
  `USE_FAKES=false` uses Firebase Auth and Firestore; `USE_EMULATORS=true` points them at the local
  emulators.

## Testing

- `flutter analyze`: no issues. `flutter test`: all tests pass.
- Security rules tests (`npm --prefix test/firestore test`): profiles, roles, device tokens.
- Checked on the Android emulator: both sample accounts, registering a new employer against the
  local Firebase emulators, staying signed in after a restart.

## Demo script

1. Start the app, skip onboarding, tap **Fill in the sample job seeker**, sign in: the seeker Home.
2. Profile > Edit profile > choose a preset avatar or take a photo.
3. Sign out, tap **Fill in the sample employer**, sign in: the employer Dashboard with its own tabs.
4. Profile > Company details: change the company description and save.

## Next (Sprint 2)

Job post CRUD for employers, in-app applications with a resume snapshot, realtime tracker
updates, realtime chat between the two roles, live AI services, and resumes in Firestore.
