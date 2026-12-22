# Sprint 3 report: Mobile UI and Hardware

**Goal:** use the phone's hardware (camera, GPS, movement sensors, fingerprint/face) and mobile
gestures, and make every screen work in portrait and landscape.

## Delivered

| Member | Round 1 (14 Dec) | Round 2 (17 Dec) |
|---|---|---|
| Lawk | Biometric vault in MVVM (`VaultViewModel`: unlock with fingerprint, face, screen lock or the vault PIN; lock; save, move, restore, delete encrypted versions); permission helpers | Landscape shell (side navigation rail), shared responsive widgets (`TwoPane`, `MaxWidth`), swipe-to-delete with Undo (`SwipeToDelete`), long-press on cards, chat list and chat side by side in landscape, landscape tests for the shell |
| Hananeh | Voice to resume in MVVM (`SpeechViewModel`, `VoiceDraftViewModel`) | Voice answers in the interview, landscape for the AI screens, long-press menu on chat messages (copy, delete) |
| Fatemeh | GPS nearby jobs map, place search, a map pin on job posts (shown on job details and on the nearby map) | Job swipe deck, gyroscope "Tilt to swipe", shake to undo, swipe-to-delete on the tracker and My Jobs, long-press on job cards and posts, applicants side by side in landscape |
| Pasha | Camera scanner, on-device OCR and review in MVVM (`ScanViewModel`, `ScanReviewViewModel`) | Swipe-to-delete with Undo and a long-press menu on resumes, pinch zoom on the preview, pull to refresh, scanner "Apply these suggestions", landscape for resume screens, this report |

## How it works

- **Swipe deck** (Jobs > Swipe jobs): right saves the job, left skips it, up opens it; buttons do
  the same. Each swipe is kept in a history so **Undo** (button or shaking the phone) puts the card
  back and un-saves it.
- **Tilt to swipe** uses the gyroscope (`sensors_plus`). The rotation speed around the phone's long
  axis is added up into an angle; past about 25 degrees it counts as a tilt (right = save,
  left = skip). After a tilt, new tilts are ignored for 0.9 s (cool-down), the phone vibrates, and
  a bar at the top shows how far the phone is tilted. Slow drift is ignored. Without a gyroscope
  the switch explains that the feature is not available.
- **Shake to undo** uses the accelerometer without gravity: three strong movements within 0.8 s.
- **Swipe to delete with Undo** (resumes, tracker, My Jobs): the item disappears at once and a
  snack bar offers Undo for 5 seconds; only then is it really deleted.
- **Long-press** opens a menu: resumes (rename, duplicate, export, delete), job cards (open, save,
  add to tracker), the employer's posts (edit, close/reopen, delete), chat messages (copy, delete).
- **Pinch to zoom** on the resume preview (up to 4x, drag while zoomed, double-tap to reset).
- **Landscape**: on a phone turned sideways the tabs become a rail on the left; Messages and
  Applicants show the list and the open item side by side. Long cards cut text instead of
  overflowing.
- **Map pin**: employers can drop a pin for a job (tap the map, search a place or use GPS); job
  seekers see it on the job and on the nearby jobs map.

## Testing

- `flutter analyze`: no issues. `flutter test`: all tests pass, including the tilt and shake
  detectors, the swipe deck (drag, buttons, tilt, shake, no gyroscope), swipe-to-delete with Undo,
  long-press menus, pinch zoom, and landscape tests for the main screens of both roles.
- On the emulator: Extended controls > Virtual sensors to rotate the phone (tilt) and to shake it.

## Demo script

1. Jobs > **Swipe jobs**: swipe right (saved), left (skipped), tap Undo.
2. Turn on **Tilt to swipe** and rotate the emulator in Virtual sensors; then shake to undo.
3. My Resumes: swipe a resume to the left, tap **Undo**; long-press a resume > Duplicate.
4. Preview a resume and pinch to zoom.
5. Rotate the phone: the tabs move to the side; as the employer, Messages shows the chat beside the
   list.
6. Employer: post a job with a **map pin**; the job seeker sees it on Jobs > Nearby.

## Next (Sprint 4)

Push notifications (FCM through a Cloudflare Worker), AI job recommendations and applicant ranking,
analytics charts, offline support, the adaptive interview with history, reminders and follow-up
messages, and the final documentation.
