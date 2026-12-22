# ResumeCraft AI

An AI-powered resume builder and career assistant for **job seekers**, with a hiring side for
**employers**: post jobs, receive in-app applications, chat with applicants and follow the numbers.
Built with Flutter for Android (code kept portable to iOS) and Firebase on the free Spark plan.

**Team:** Lawk Zaniar (platform, security, chat, push), Hananeh Mohsen (AI, voice, profile),
Fatemeh Kamal (jobs, employer, tracker, maps, analytics), Pasha Mariwan (resumes, scanner, seeker
Home, offline, docs).

## Run it

```bash
flutter pub get
flutter run                     # sample data (USE_FAKES=true is the default), no accounts needed
```

The login screen offers a sample job seeker and a sample employer. Everything in sample mode is
labeled "Sample".

Other modes (details in [docs/setup.md](docs/setup.md)):

```bash
flutter run --dart-define=USE_FAKES=false --dart-define=USE_EMULATORS=true   # local Firebase emulators
flutter run --dart-define=USE_FAKES=false                                     # live project resumecraft-ai-d3239
```

Optional: `--dart-define=JOB_PROXY_URL=...` (live Jooble jobs), `--dart-define=PUSH_WORKER_URL=...`
(push sending), `--dart-define=AI_MODEL=...`. VS Code has all three modes in `.vscode/launch.json`.

Demo accounts for the live project or the emulators (`node scripts/seed_demo.mjs`, all made up):

| Role | Email | Password |
|---|---|---|
| Job seeker Sara Ahmed | `sara.ahmed@example.com` | `Demo1234!` |
| Employer Omar Haddad, Nova Tech HR | `omar.haddad@example.com` | `Demo1234!` |

## Features

**Job seeker**

- **Resumes**: multi-step editor with autosave, 3 templates, colors, fonts and sections, preview
  with pinch zoom, on-device PDF export, swipe to delete with Undo, long-press menu.
- **AI assistant**: 100-point analysis, rewriting, skill suggestions, compatibility with a job,
  adaptive interview simulator (typed or spoken answers, follow-up questions, report, history with
  score trend). AI never invents facts; every change is reviewed and fact-checked.
- **Scanner and voice**: scan a paper resume (camera, on-device OCR) or dictate one.
- **Jobs**: employer posts and labeled sample jobs, search, nearby map (GPS or place search),
  swipe deck with gyroscope "Tilt to swipe" and shake to undo, **Recommended for you** (match
  percentage, matched and missing skills, AI "why it fits" for the top 3).
- **Apply in the app** with a snapshot of the chosen resume, follow the status in the tracker, chat
  with the employer, reminders and AI follow-up messages.
- **Statistics**: status breakdown, applications per week, response rate, days to first answer,
  and a short trend summary.
- **Secure vault**: biometric unlock, AES-256 encrypted resume versions.

**Employer**

- Dashboard, company profile, job posts (create, edit, close, delete, map pin, required skills).
- Applicants per job ranked by the same skill match, status changes and notes, chat.
- Analytics: hiring funnel, applicants per job, new applicants per week, time to first answer.

**Both**

- Realtime chat with read status and unread badges; push notifications for new messages and
  status changes (FCM through a Cloudflare Worker), opening the right screen when tapped.
- Works offline: banner, cached data, "Waiting to sync" on changes not sent yet.
- Portrait and landscape (side navigation and two panes), light and dark mode.

## Documentation

- [Setup](docs/setup.md): tools, emulator, Firebase, seeding, job proxy, push Worker, FCM test
- [Architecture](docs/architecture.md): MVVM, features, push, recommendations, analytics, offline
- [Security review](docs/security-review.md)
- [Release guide](docs/release.md)
- Sprint reports: [1](docs/sprint-reports/sprint-1.md), [2](docs/sprint-reports/sprint-2.md),
  [3](docs/sprint-reports/sprint-3.md), [4](docs/sprint-reports/sprint-4.md)
- [Push Worker](backend/push-worker/README.md), [job proxy](proxy/README.md),
  [scripts](scripts/README.md)

## Architecture

MVVM with Riverpod and go_router, one folder per feature:

```text
lib/
  app/        app widget, router with role guard, routes, theme, role shells
  core/       config, Result/Failure, MVVM base, permissions, responsive and shared widgets
  shared/     domain entities + repository contracts, fakes and labeled sample data
  features/<feature>/
    data/                    Model: repositories and services (fake or live)
    domain/                  Model: pure logic
    presentation/views/      View: screens
    presentation/viewmodels/ ViewModel: ...ViewModel notifiers
    presentation/widgets/    View: reusable pieces
backend/push-worker/  Cloudflare Worker that sends FCM notifications
proxy/                Cloudflare Worker for job listings (keeps the Jooble key server-side)
firestore/            security rules and indexes (tests in test/firestore)
```

## Checks

```bash
flutter analyze
flutter test
npm --prefix test/firestore test         # Firestore rules (needs the Firebase CLI)
npm --prefix proxy test                  # job proxy
npm --prefix backend/push-worker test    # push Worker
flutter test integration_test -d <device>   # both roles end to end
```

CI (`.github/workflows/ci.yml`) runs analyze, the Flutter tests and the Worker tests on every pull
request.
