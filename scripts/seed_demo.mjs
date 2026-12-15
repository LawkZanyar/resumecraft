// Creates (or refreshes) the two made-up demo accounts in a Firebase project and fills them
// with the labeled sample data the app's sample mode uses:
//   - job seeker Sara Ahmed   sara.ahmed@example.com / Demo1234!
//   - employer   Omar Haddad  omar.haddad@example.com / Demo1234!  (Nova Tech HR, made up)
// Sara gets resumes and tracker entries; Omar gets 4 open job posts; Sara has applied to two of
// them in the app (different statuses), two made-up applicants applied too, and Sara and Omar
// have one short conversation. Everything is labeled "Sample".
//
// Run from the project root, after "dart run scripts/export_demo_account.dart":
//   $env:GOOGLE_APPLICATION_CREDENTIALS = "C:\keys\resumecraft-admin.json"   (never in the repo)
//   $env:SEED_PROJECT_ID = "<your-project-id>"
//   node scripts/seed_demo.mjs
// Against the local emulators instead (no key needed):
//   $env:FIRESTORE_EMULATOR_HOST = "localhost:8080"; $env:FIREBASE_AUTH_EMULATOR_HOST = "localhost:9099"
//   $env:SEED_PROJECT_ID = "resumecraft-ai-d3239"; node scripts/seed_demo.mjs
// Running it again resets both accounts to the same starting data (idempotent).
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { dirname, join } from 'node:path';
import { initializeApp, applicationDefault } from 'firebase-admin/app';
import { getAuth } from 'firebase-admin/auth';
import { getFirestore } from 'firebase-admin/firestore';

const PASSWORD = 'Demo1234!';
const ACCOUNTS = {
  seeker: { email: 'sara.ahmed@example.com', name: 'Sara Ahmed' },
  employer: { email: 'omar.haddad@example.com', name: 'Omar Haddad' },
};

const projectId = process.env.SEED_PROJECT_ID;
const emulator = !!process.env.FIRESTORE_EMULATOR_HOST;
if (!projectId || (!emulator && !process.env.GOOGLE_APPLICATION_CREDENTIALS)) {
  console.error('Set SEED_PROJECT_ID, and GOOGLE_APPLICATION_CREDENTIALS unless you use the emulators.');
  process.exit(1);
}
const here = dirname(fileURLToPath(import.meta.url));
let raw;
try {
  raw = readFileSync(join(here, 'demo_account.json'), 'utf8');
} catch {
  console.error('scripts/demo_account.json is missing. Run: dart run scripts/export_demo_account.dart');
  process.exit(1);
}

initializeApp(emulator ? { projectId } : { credential: applicationDefault(), projectId });
const auth = getAuth();
const db = getFirestore();

async function account({ email, name }) {
  try {
    const u = await auth.getUserByEmail(email);
    await auth.updateUser(u.uid, { password: PASSWORD, displayName: name, emailVerified: true });
    return u.uid;
  } catch (e) {
    if (e.code !== 'auth/user-not-found') throw e;
    const u = await auth.createUser({ email, password: PASSWORD, displayName: name, emailVerified: true });
    return u.uid;
  }
}

const uid = await account(ACCOUNTS.seeker);
const employerUid = await account(ACCOUNTS.employer);
const data = JSON.parse(raw.split('__EMPLOYER_UID__').join(employerUid).split('__UID__').join(uid));

// Clear old documents of both accounts so a re-run starts clean.
async function clear(query) {
  for (const d of (await query.get()).docs) {
    if (d.ref.parent.id === 'conversations') {
      for (const m of (await d.ref.collection('messages').get()).docs) await m.ref.delete();
    }
    await d.ref.delete();
  }
}
for (const col of ['resumes', 'applications', 'interviewSessions', 'notifications']) {
  await clear(db.collection(col).where('userId', '==', uid));
}
await clear(db.collection('applications').where('employerId', '==', employerUid));
await clear(db.collection('jobs').where('employerId', '==', employerUid));
await clear(db.collection('conversations').where('participants', 'array-contains', uid));
await clear(db.collection('conversations').where('participants', 'array-contains', employerUid));

const batch = db.batch();
batch.set(db.collection('users').doc(uid), { ...data.profile, role: 'seeker' }, { merge: true });
batch.set(db.collection('users').doc(employerUid), data.employerProfile, { merge: true });
for (const r of data.resumes) batch.set(db.collection('resumes').doc(r.resumeId), r);
for (const j of data.jobPosts) batch.set(db.collection('jobs').doc(j.jobId), j);
for (const a of data.applications) batch.set(db.collection('applications').doc(a.applicationId), a);
for (const { messages, ...c } of data.conversations) {
  const ref = db.collection('conversations').doc(c.id);
  batch.set(ref, c);
  for (const m of messages) batch.set(ref.collection('messages').doc(m.id), m);
}
await batch.commit();

console.log(`Demo accounts ready in ${projectId}${emulator ? ' (emulators)' : ''}:`);
console.log(`  Job seeker: ${ACCOUNTS.seeker.email} / ${PASSWORD}`);
console.log(`  Employer:   ${ACCOUNTS.employer.email} / ${PASSWORD}`);
console.log(`  ${data.resumes.length} resumes, ${data.jobPosts.length} job posts, ` +
  `${data.applications.length} applications, ${data.conversations.length} conversation.`);
