# Security review

Reviewed by the Platform and Security Lead (first in Task 4.5, updated in Sprint 2 for the two
roles, job posts, in-app applications and chat, and in Sprint 4 for push notifications, the push
Worker, recommendations and offline data). Each item lists what was checked and where it
lives.

| Area | Result | Evidence |
|---|---|---|
| Roles | `users/{uid}.role` is `seeker` or `employer`, set at registration; the rules refuse any later change (older accounts may set it once). The router keeps each role out of the other role's screens, and the rules enforce the same on the data | `firestore/firestore.rules`, `lib/app/router.dart` (`authRedirect`) |
| Firestore rules | Private documents are readable and writable only by the user whose `userId` they carry; ownership cannot be transferred. Only employers create job posts and only the owner edits or deletes them; sample jobs are read-only. In-app applications are readable by the seeker and the job's employer; the employer may change only status, notes and response time, the seeker cannot change an in-app status, and applying needs an open post of that employer. Conversations and messages are readable only by their two participants; messages are sent only as yourself and can only be marked deleted by their sender. Everything else is closed | `firestore/firestore.rules`; emulator tests in `test/firestore/rules.test.mjs` |
| Secrets | No API keys, service accounts, keystores or `.env` files in the repository. The Jooble key is a Cloudflare secret. `firebase_options.dart` holds only public project identifiers; `google-services.json` and service-account files are git-ignored | `.gitignore`, `proxy/README.md`, `docs/setup.md` |
| Authentication | Firebase Auth email/password; the app never stores passwords; password re-entry before account deletion; friendly errors that do not reveal whether an email exists | `lib/features/auth/data/firebase_auth_repository.dart` |
| Logging | No resume, transcript or answer text is logged. `avoid_print` is enforced by the analyzer; the only `debugPrint` calls report setup problems | `analysis_options.yaml` |
| Permissions | Camera, microphone and location are requested only when the feature is used, after an explanation; denial keeps the app usable (gallery, typing, place search) | `lib/core/permissions/` |
| Network | HTTPS everywhere (Firebase, proxy, OpenStreetMap tiles, Nominatim). Plain HTTP is allowed only in debug builds and only to the local emulator hosts | `android/app/src/debug/res/xml/network_security_config.xml` |
| AI | Consent screen before any text is sent; prompts forbid invented facts; every AI text passes the fabrication check; changes need user review | `lib/features/ai/` |
| App Check | Activated for real projects (Play Integrity in release, debug provider in debug) to protect the AI quota | `lib/core/firebase/firebase_bootstrap.dart` |
| Vault | AES-256-GCM files and index, random key in Android Keystore-backed secure storage, per-account keys, biometric or device-credential unlock, PBKDF2-hashed fallback PIN, auto-lock on leave and background | `lib/features/vault/` |
| Data deletion | One action removes resumes, applications, saved jobs, interview sessions, reminders, the profile, local vault files and key, scheduled notifications, and finally the auth account. Chats stay for the other participant | `lib/features/auth/data/account_deletion_service.dart` |
| Shared data between roles | An employer sees only what the seeker sends: a snapshot of the chosen resume inside the application, and the seeker's name. Employers cannot read seekers' profiles, other resumes or tracker entries | `firestore/firestore.rules`, `ApplyViewModel` |
| Push tokens | Device tokens are stored only in the owner's `users/{uid}.fcmTokens` (a list of at most 10, checked by the rules); added after sign-in, removed on sign-out and when FCM reports them unregistered. Other users never read them | `firestore/firestore.rules` (`validTokens`), `lib/features/push/data/push_providers.dart` |
| Push Worker | Accepts only `POST /notify` with a Firebase ID token, verified against Google's public keys with the project as audience and issuer (expired, wrong-project or malformed tokens get 401). The caller must be a participant of the conversation, or the employer of the application's job (403 otherwise). Notifications carry only the sender name, job title, a 120-character message preview or the new status, and the id to open. The service account is a Worker secret, never in the repository; the app only knows the Worker URL | `backend/push-worker/src/`, tests in `backend/push-worker/test/` |
| Recommendations | Matching runs on the phone from the user's own resume and job data; only the top 3 matches (skills and job text, no contact details) go to the AI in one request, after AI consent, cached for the day. Employers see a match score computed from the resume snapshot the seeker chose to send | `lib/features/recommendations/` |
| Offline data | Firestore's offline cache lives in the app's private storage; nothing extra is written. Queued changes are sent with the user's own credentials when the connection returns, so the rules still apply | `lib/features/offline/` |
| Release build | Signed with the team key from a git-ignored `android/key.properties`; HTTPS-only network config | `android/app/build.gradle.kts`, `docs/release.md` |

## Residual risks

- Firebase's free tier: inputs to Gemini may be reviewed by Google. Users are told this on the
  consent screen; demos must use made-up resumes.
- The proxy is open to anyone who knows its URL. Cloudflare's free rate limiting should be enabled
  before sharing the app widely.
- Local data on a rooted phone is only as safe as the device's secure storage.
- Chat messages are stored in Firestore readable by both participants and by the project's
  administrators; the app says chats are for job-related messages.
- The push Worker URL is public. It refuses calls without a valid ID token, but a signed-in user
  could send repeated notifications about their own chats; Cloudflare rate limiting should be
  enabled before a wide release.
- Notification previews appear on the lock screen; users can hide them in Android settings.
