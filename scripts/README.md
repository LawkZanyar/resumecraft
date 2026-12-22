# Scripts

## Sample job seed

`seed_jobs.mjs` writes the **labeled sample job database** (`sample_jobs.json`, 18 jobs at fictional
companies, `isSample: true`) into the Firestore `jobs` collection. App users can only read it.

```bash
npm --prefix scripts install
firebase emulators:start          # in another terminal
npm --prefix scripts run seed     # emulator, project resumecraft-ai-d3239 (as the app)
```

For a real project, see the comments at the top of `seed_jobs.mjs`. Never commit the service account
key; keep it outside the repository.

`sample_jobs.json` is generated from `lib/shared/data/sample/sample_jobs.dart`:

```bash
dart run scripts/export_sample_jobs.dart
```

## Demo accounts (job seeker and employer)

`seed_demo.mjs` creates or refreshes two **made-up** accounts and fills them with the same labeled
sample data as the app's sample mode:

| Role | Email | Password |
|---|---|---|
| Job seeker | `sara.ahmed@example.com` | `Demo1234!` |
| Employer (Nova Tech HR, made up) | `omar.haddad@example.com` | `Demo1234!` |

Sara gets two resumes and tracker entries. Omar gets four open job posts with required skills; Sara
has applied to two of them in the app (different statuses), two made-up applicants applied too, and
Sara and Omar have one short conversation. Running the script again resets everything (idempotent).

```bash
npm --prefix scripts install
dart run scripts/export_demo_account.dart        # writes scripts/demo_account.json
# Real project (service account key kept OUTSIDE the repository):
#   $env:GOOGLE_APPLICATION_CREDENTIALS = "C:\keys\resumecraft-admin.json"
#   $env:SEED_PROJECT_ID = "resumecraft-ai-d3239"
node scripts/seed_demo.mjs
# Local emulators instead (no key):
#   $env:FIRESTORE_EMULATOR_HOST = "localhost:8080"; $env:FIREBASE_AUTH_EMULATOR_HOST = "localhost:9099"
#   $env:SEED_PROJECT_ID = "resumecraft-ai-d3239"; node scripts/seed_demo.mjs
```
