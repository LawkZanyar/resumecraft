# Phase 2 report: Backend, Data, and Core AI (`v0.2.0-backend`)

## Delivered

| Task | Member | Delivered |
|---|---|---|
| 2.1 | Lawk Zaniar | Firebase Auth repository, Emulator Suite (`demo-resumecraft`), demo `firebase_options.dart`, App Check activation for real projects, persistent sessions, route protection, `docs/setup.md` |
| 2.5 | Lawk Zaniar | Firestore rules (owner-only data, read-only `jobs`) with 32 emulator tests, Firestore profile, account deletion across all collections |
| 2.2 | Pasha Mariwan | Firestore resume repository, debounced autosave with save status, rule-based completion percentage on Home and resume cards |
| 2.6 | Pasha Mariwan | On-device PDF for all 3 templates x 2 layouts x 3 fonts, preview, save to device, share and print |
| 2.3 | Hananeh Mohsen | Firebase AI Logic service (Gemini Developer API), versioned prompt registry, JSON schemas, response validation, timeouts, retries with backoff, typed errors, AI consent screen |
| 2.7 | Hananeh Mohsen | Description generation, rewriting, grammar, skill suggestions with evidence, 100-point analysis saved on the resume, fabrication check with confirmation before saving |
| 2.4 | Fatemeh Kamal | Firestore jobs (seeded sample database) and saved jobs, Firestore applications, seed script |
| 2.8 | Fatemeh Kamal | Cloudflare Worker proxy holding the Jooble key, response mapping, pagination, source labels, automatic fallback to the labeled sample database, open application links |

## Tests

- `flutter analyze`: no issues. `flutter test`: 101 tests pass.
- Firestore rules: `npm --prefix test/firestore test`, 32 pass.
- Proxy: `npm --prefix proxy test`, 9 pass (mocked Jooble).
- Seed script verified against the Firestore emulator (18 sample jobs).

## Known issues

- No real Firebase project or Jooble key was available, so live Gemini and live Jooble calls were
  tested offline with scripted replies and mocked HTTP. Real mode against the Emulator Suite uses the
  offline sample AI engine, because Firebase AI Logic has no emulator.
