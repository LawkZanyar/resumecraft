# Sprint 4 report: Analytics and Advanced Features

**Goal:** push notifications triggered from the cloud, AI job recommendations, analytics charts
with trends, offline support, and a finished, documented release.

## Delivered

| Member | Round 1 (21 Dec) | Round 2 (28 Dec) |
|---|---|---|
| Lawk | Push notifications with FCM in MVVM (`PushViewModel`): permission, device tokens in `users/{uid}.fcmTokens` (rules: at most 10), in-app banner for foreground messages, background messages, tapping opens the chat or the application; Firebase console test documented; notification settings and reminders in MVVM | The push Worker on Cloudflare (`backend/push-worker`, TypeScript, tests with mocked Google APIs): verifies the Firebase ID token, checks the caller, sends with FCM HTTP v1; the app calls it after a chat message; release build docs; CI runs the Worker tests |
| Hananeh | AI job recommendations: skill normalizer (synonyms such as JS = JavaScript), `JobMatcher` (required skills above nice-to-have, bonus for title and location), "Recommended for you", one AI request explaining the top 3 (cached per resume per day), applicant ranking for employers | Adaptive interview engine (`AdaptiveInterview`: weak answers get a follow-up), the report, and the interview history with a score trend |
| Fatemeh | Seeker statistics with charts (`fl_chart`): status breakdown, applications per week, response rate, days to first answer, trend summary; recommendations placed in Jobs and the employer's post details | Employer analytics (funnel, applicants per job, new applicants per week, time to first answer), reminders and the AI follow-up sheet in MVVM, the status-change push trigger |
| Pasha | Offline support: app-wide banner (offline, syncing), cached data, "Waiting to sync" on resumes, the Home "Recommended for you" section | Final polish: accessibility tests (tap targets, labels, contrast, large text) in light and dark mode, README, this report, the integration test for both roles, release cleanup |

## How it works

- **Push**: the sender's app writes the chat message or the status as usual, then calls the push
  Worker with its Firebase ID token. The Worker checks the token and that the caller belongs to the
  chat or owns the job, looks up the other person's device tokens and sends through FCM. Without
  `PUSH_WORKER_URL` the app skips this step. The Firebase console can send a test message to a
  device token without the Worker.
- **Recommendations**: skills are taken from the resume's skills section and from experience and
  projects, normalized (case, synonyms) and compared with each open job. Score = 65% required
  skills + 20% nice-to-have + 10% title + 5% location. Only the top 3 go to the AI, in one request,
  for "why it fits" and "what to learn next"; the answer is cached for the day.
- **Analytics**: all numbers are computed on the phone from live data and redrawn when anything
  changes. Charts use the theme's colors, so they read in light and dark mode.
- **Offline**: Firestore keeps the last data and queues changes. The banner says "You're offline",
  then "Back online. Sending your changes…" until the queued changes are sent. Items not sent yet
  say "Waiting to sync". AI and sign-in explain that they need a connection.
- **Adaptive interview**: an answer scoring under 85 gets one follow-up question, at most two per
  session; the report summarizes all answers and the history shows the trend over sessions.

## Testing

- `flutter analyze`: no issues. `flutter test`: all tests pass, including the matcher and
  synonyms, AI explanation caching, push routing and token storage, analytics numbers and charts,
  offline states, the adaptive engine, switching accounts on one phone, and accessibility.
- Firestore rules tests (50) on the emulator, job proxy tests and push Worker tests (11) pass.
- Integration tests on the Android emulator: the job seeker journey, and both roles together
  (employer posts, seeker applies and chats, employer changes the status and answers).

## Demo script

1. Sign in as **Sara**: Home shows "Recommended for you" with match percentages and chips; open
   one to see matched and missing skills and the AI explanation.
2. Jobs > Tracker > Statistics: the charts and the trend summary.
3. In LIVE mode, turn on airplane mode: the banner appears; edit a resume ("Waiting to sync");
   turn it off ("Back online. Sending your changes…", then the banner goes).
4. Practice interview with a short answer: a follow-up question appears; finish and open the
   history.
5. Sign in as **Omar** on a second phone: the applicants of a post are ranked by match; change
   Sara's status and send a chat message. Sara's phone shows the notifications; tapping one opens
   the application or the chat.
6. Dashboard > Analytics: funnel, applicants per job and weekly applicants.

## Release

See `docs/release.md`. The project is complete: every "Available in Sprint N" label is gone.
