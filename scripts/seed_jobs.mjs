// Seeds the labeled sample job database into the Firestore `jobs` collection.
//
// Emulator (default, no credentials needed). Uses the app's project id, so the app's
// LOCAL EMULATORS run option (USE_EMULATORS=true) sees the jobs:
//   firebase emulators:start            (in another terminal)
//   npm --prefix scripts run seed
//
// Real project (Spark plan): download a service account key from the Firebase console,
// keep it OUTSIDE the repository, then:
//   set GOOGLE_APPLICATION_CREDENTIALS=C:\keys\resumecraft-admin.json
//   set SEED_PROJECT_ID=<your-project-id>
//   npm --prefix scripts run seed:prod
//
// Every record is fictional, has isSample: true and source "sample".
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { dirname, join } from 'node:path';
import { initializeApp, applicationDefault } from 'firebase-admin/app';
import { getFirestore } from 'firebase-admin/firestore';

const here = dirname(fileURLToPath(import.meta.url));
const jobs = JSON.parse(readFileSync(join(here, 'sample_jobs.json'), 'utf8'));
const prod = process.argv.includes('--prod');

if (!prod && !process.env.FIRESTORE_EMULATOR_HOST) {
  process.env.FIRESTORE_EMULATOR_HOST = '127.0.0.1:8080';
}
const projectId = prod
  ? process.env.SEED_PROJECT_ID
  : process.env.SEED_PROJECT_ID || 'resumecraft-ai-d3239';
if (!projectId) {
  console.error('Set SEED_PROJECT_ID for --prod seeding.');
  process.exit(1);
}

for (const job of jobs) {
  if (job.isSample !== true || job.source !== 'sample') {
    console.error(`Refusing to seed ${job.jobId}: every seeded job must be labeled sample.`);
    process.exit(1);
  }
}

initializeApp(prod ? { credential: applicationDefault(), projectId } : { projectId });
const db = getFirestore();
const batch = db.batch();
for (const job of jobs) batch.set(db.collection('jobs').doc(job.jobId), job);
await batch.commit();
console.log(`Seeded ${jobs.length} sample jobs into ${prod ? projectId : `the emulator (${projectId})`}.`);
