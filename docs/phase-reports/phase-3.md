# Phase 3 report: Device Integrations (`v0.3.0-devices`)

## Delivered

| Task | Member | Delivered |
|---|---|---|
| 3.1 | Lawk Zaniar | Shared permission flow (explain, ask, blocked → Settings) for camera, microphone and location; biometric unlock with `local_auth`, capability checks, settings, device-credential fallback and an app PIN (PBKDF2 hash) for devices with no screen lock |
| 3.5 | Lawk Zaniar | Encrypted vault (AES-256-GCM, key in secure storage, encrypted index), versions and folders, view, share as PDF, export, copy back, delete, auto-lock on leave/background, vault included in account deletion |
| 3.3 | Hananeh Mohsen | `parseResumeText` (OCR text → validated sections with uncertain fields), AI analysis and a rewritten version of scanned resumes that keeps every fact |
| 3.7 | Hananeh Mohsen | Live speech-to-text with pause/timeout handling and editing, reused for interview answers |
| 3.2 | Pasha Mariwan | Camera capture with retake and multiple pages, gallery import, on-device ML Kit OCR, poor-image and empty-result guidance |
| 3.6 | Pasha Mariwan | Editable scan review highlighting uncertain fields, create a new resume or merge into an existing one |
| 3.4 | Fatemeh Kamal | GPS (approximate), disabled-service handling, manual place search, OpenStreetMap map with attribution, clustered markers, cached Nominatim geocoding marked approximate |
| 3.8 | Fatemeh Kamal | Radius selection and distances, offer to widen when few jobs are near, cached last results and clear offline messages |

## Tests

`flutter analyze`: no issues. `flutter test`: 129 tests pass. Rules tests: 32 pass. Proxy tests: 9 pass.

## Known issues

- Device checks for this phase were done on the Android emulator (see the handoff); the Phase 3
  Definition of Done asks the team to repeat them on a physical phone.
