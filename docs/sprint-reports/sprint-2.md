# Sprint 2 report: Core Operations and Realtime

**Goal:** full create, read, update and delete for the main entities, live Firestore updates, and
realtime in-app chat between job seekers and employers.

## Delivered

| Member | Round 1 (3 Dec) | Round 2 (9 Dec) |
|---|---|---|
| Lawk | Chat data layer (sample and Firestore), security rules and tests for job posts, applications and chat, the conversation list (live), App Check and AI packages | Chat screen (send, read ticks, unread badges, waiting-to-sync), starting a chat from jobs and applications, account deletion, demo seed for both roles, security review |
| Hananeh | Live AI services: analysis, improve, skills, "Apply these suggestions", consent, fact check | AI compatibility check and the interview simulator with typed answers |
| Fatemeh | Employer job posts: create, edit, close/reopen, delete (live); job seekers see open posts next to the sample jobs; recent chats on the dashboard | Apply in the app with a resume snapshot; applicant review with status and notes; the seeker's tracker updates live |
| Pasha | Resumes in Firestore (live), editor autosave, rename, duplicate, delete; Home messages entry | Templates, customize, preview, PDF export, this report |

## How it works

- **Job posts** live in `jobs` next to the read-only sample jobs, with `employerId`, `status`
  (open/closed), required and nice-to-have skills. Only employers can create posts; only the
  owner can change or delete them (security rules).
- **Applying in the app** creates an `applications` document with the employer's id, the chosen
  resume's id and a **copy of the resume** at that moment, so later edits do not change what the
  employer received. The employer changes only the status and notes; the job seeker's tracker shows
  the new status at once (Firestore snapshot listener).
- **Chat**: `conversations/{jobId_seekerId}` holds the two participants, the job, the last message,
  unread counts and when each person last read the chat; messages are a subcollection. Sending
  writes the message and the summary in one batch. Messages written offline show "Waiting to sync"
  until Firestore confirms them.

## Testing

- `flutter analyze`: no issues. `flutter test`: all tests pass (chat, job posts, applying,
  applicant review, the employer's status change reaching the tracker).
- Security rules tests on the emulator: employer-only posts, shared applications, participant-only
  chats, sender-only message deletion.
- Demo seed checked twice on the emulators (same result both times).

## Demo script

1. Employer (Omar): My Jobs > **Post a new job** with required skills > Publish.
2. Job seeker (Sara): Jobs > **Posted in the app** > the new job > **Apply with my resume**.
3. Employer: Applicants > Sara > change the status to *Interview*, add a note > Save.
4. Job seeker: Jobs > Tracker: the status changed by itself. Tap **Message the employer**, send a
   message; the employer sees the unread badge on Messages and replies.

## Next (Sprint 3)

Camera scanner and OCR, voice to resume, GPS and the jobs map, the biometric vault, the job swipe
deck with gyroscope tilt and shake to undo, gestures, and landscape layouts.
