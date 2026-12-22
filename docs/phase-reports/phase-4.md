# Phase 4 report: Career Intelligence and Final Release (`v1.0.0`)

## Delivered

| Task | Member | Delivered |
|---|---|---|
| 4.1 | Lawk Zaniar | `NotificationService` (local, timezone-aware), permission request, scheduling and cancellation, notification settings, stored reminder records, reboot restore, reminders screen, test reminder |
| 4.5 | Lawk Zaniar | Security review, signed release configuration (`key.properties`), adaptive app icon, splash (incl. Android 12+), release guide, architecture notes, README |
| 4.2 | Pasha Mariwan | Home on live data: completion, AI score, recent activity across resumes, applications and interviews, AI recommendations (checklist tips before consent) |
| 4.6 | Pasha Mariwan | Responsive quick actions, equal-height cards, document preview unaffected by system text size, thumbnail repaint isolation, small-screen, large-text and dark-mode checks |
| 4.3 | Hananeh Mohsen | Interview engine: questions from resume and tracked job, adaptive follow-ups (max 2), voice answers, per-answer scores and stronger answers, final report, sessions saved to Firestore |
| 4.7 | Hananeh Mohsen | `generateFollowUpMessage`; failure-case tests (timeout, offline, quota, invalid JSON, empty response, not configured) for all 14 AI operations; fabrication tests |
| 4.4 | Fatemeh Kamal | Job compatibility screen (score, matched and missing skills from the listing only, tips), match score saved to the tracker and shown on cards |
| 4.8 | Fatemeh Kamal | Interview and follow-up reminders through the notification service, quick follow-up dates, AI follow-up message (review, copy, email, save to notes), integration test of the main journey |

## Whole-team release work

- All "Available in Phase N" labels and the label widget removed; the Phase 1 tab placeholder removed.
- README, architecture notes, setup guide, security review and release guide completed.

## Tests

`flutter analyze`: no issues. `flutter test`: all tests pass. Firestore rules: 32 pass. Proxy: 9 pass.
Integration test (`integration_test/app_test.dart`): register, build a resume, analyze it, search
jobs, check compatibility, add to tracker, set a reminder.

## Known issues

- Live Gemini and live Jooble were not available while building; both paths are covered by offline
  tests with scripted replies and must be tried once real keys are configured.
- The Definition of Done asks for checks on physical phones; the build was verified on the Android
  emulator.
