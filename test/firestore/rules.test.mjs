// Firestore security rules tests (Task 2.5).
// Run from the project root:  npm --prefix test/firestore test
// (starts the Firestore emulator, runs these tests, then stops it).
import { readFileSync } from 'node:fs';
import { after, before, beforeEach, describe, it } from 'node:test';
import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} from '@firebase/rules-unit-testing';
import { deleteDoc, doc, getDoc, getDocs, collection, query, setDoc, updateDoc, where } from 'firebase/firestore';

let env;

before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-resumecraft',
    firestore: { rules: readFileSync('firestore/firestore.rules', 'utf8') },
  });
});

after(async () => {
  await env?.cleanup();
});

beforeEach(async () => {
  await env.clearFirestore();
  // Seed data with rules disabled, like the seed script does.
  await env.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    await setDoc(doc(db, 'users/alice'), {
      userId: 'alice', role: 'seeker', fullName: 'Alice', email: 'a@example.com',
    });
    // Created before roles existed: no role field yet.
    await setDoc(doc(db, 'users/legacy'), { userId: 'legacy', fullName: 'Old Account' });
    await setDoc(doc(db, 'resumes/r-alice'), { resumeId: 'r-alice', userId: 'alice', title: 'Mine' });
    await setDoc(doc(db, 'applications/a-alice'), { applicationId: 'a-alice', userId: 'alice' });
    await setDoc(doc(db, 'interviewSessions/s-alice'), { sessionId: 's-alice', userId: 'alice' });
    await setDoc(doc(db, 'notifications/n-alice'), { notificationId: 'n-alice', userId: 'alice' });
    await setDoc(doc(db, 'users/alice/savedJobs/j1'), { jobId: 'j1' });
    await setDoc(doc(db, 'jobs/sample-01'), { jobId: 'sample-01', title: 'Dev', isSample: true });
    // Sprint 2: an employer, a job seeker, posts, an in-app application and a chat.
    await setDoc(doc(db, 'users/omar'), { userId: 'omar', role: 'employer' });
    await setDoc(doc(db, 'users/sara'), { userId: 'sara', role: 'seeker' });
    await setDoc(doc(db, 'users/zed'), { userId: 'zed', role: 'employer' });
    await setDoc(doc(db, 'jobs/post-1'), { jobId: 'post-1', employerId: 'omar', status: 'open', title: 'Dev' });
    await setDoc(doc(db, 'jobs/post-2'), { jobId: 'post-2', employerId: 'omar', status: 'closed', title: 'Old' });
    await setDoc(doc(db, 'applications/inapp-1'), {
      applicationId: 'inapp-1', userId: 'sara', employerId: 'omar', jobId: 'post-1', status: 'applied', notes: '',
      employerNotes: '',
    });
    await setDoc(doc(db, 'conversations/post-1_sara'), {
      id: 'post-1_sara', participants: ['sara', 'omar'], seekerId: 'sara', employerId: 'omar', jobId: 'post-1',
      unread: { omar: 1 }, lastRead: {},
    });
    await setDoc(doc(db, 'conversations/post-1_sara/messages/m1'), {
      id: 'm1', senderId: 'sara', text: 'Hi', sentAt: '2026-11-25T09:00:00Z', deleted: false,
    });
  });
});

const alice = () => env.authenticatedContext('alice').firestore();
const bob = () => env.authenticatedContext('bob').firestore();
const anon = () => env.unauthenticatedContext().firestore();
const sara = () => env.authenticatedContext('sara').firestore();
const omar = () => env.authenticatedContext('omar').firestore();
const zed = () => env.authenticatedContext('zed').firestore();

const privateCollections = ['resumes', 'applications', 'interviewSessions', 'notifications'];
const ids = { resumes: 'r-alice', applications: 'a-alice', interviewSessions: 's-alice', notifications: 'n-alice' };

describe('user profiles', () => {
  it('owner can read and update their profile', async () => {
    await assertSucceeds(getDoc(doc(alice(), 'users/alice')));
    await assertSucceeds(updateDoc(doc(alice(), 'users/alice'), { fullName: 'Alice A' }));
  });
  it('other users and guests cannot read a profile', async () => {
    await assertFails(getDoc(doc(bob(), 'users/alice')));
    await assertFails(getDoc(doc(anon(), 'users/alice')));
  });
  it('cannot create a profile for someone else', async () => {
    await assertFails(setDoc(doc(bob(), 'users/alice2'), { userId: 'alice2', role: 'seeker' }));
    await assertFails(setDoc(doc(bob(), 'users/bob'), { userId: 'alice', role: 'seeker' }));
    await assertSucceeds(setDoc(doc(bob(), 'users/bob'), { userId: 'bob', role: 'employer' }));
  });
  it('a new profile needs a valid role', async () => {
    await assertFails(setDoc(doc(bob(), 'users/bob'), { userId: 'bob' }));
    await assertFails(setDoc(doc(bob(), 'users/bob'), { userId: 'bob', role: 'admin' }));
    await assertSucceeds(setDoc(doc(bob(), 'users/bob'), { userId: 'bob', role: 'seeker' }));
  });
  it('the role cannot be changed after creation', async () => {
    await assertFails(updateDoc(doc(alice(), 'users/alice'), { role: 'employer' }));
    await assertSucceeds(updateDoc(doc(alice(), 'users/alice'), { companyName: 'x' }));
  });
  it('an account created before roles may set its role once', async () => {
    const legacy = env.authenticatedContext('legacy').firestore();
    await assertFails(updateDoc(doc(legacy, 'users/legacy'), { role: 'admin' }));
    await assertSucceeds(updateDoc(doc(legacy, 'users/legacy'), { role: 'employer' }));
    await assertFails(updateDoc(doc(legacy, 'users/legacy'), { role: 'seeker' }));
  });
  it('only the owner can add device tokens', async () => {
    await assertSucceeds(updateDoc(doc(alice(), 'users/alice'), { fcmTokens: ['t1'] }));
    await assertFails(updateDoc(doc(bob(), 'users/alice'), { fcmTokens: ['t2'] }));
  });
  it('device tokens are a short list', async () => {
    const many = Array.from({ length: 11 }, (_, i) => `t${i}`);
    await assertFails(updateDoc(doc(alice(), 'users/alice'), { fcmTokens: many }));
    await assertFails(updateDoc(doc(alice(), 'users/alice'), { fcmTokens: 'not-a-list' }));
    await assertSucceeds(updateDoc(doc(alice(), 'users/alice'), { fcmTokens: ['a', 'b'] }));
  });
  it('saved jobs are private', async () => {
    await assertSucceeds(getDoc(doc(alice(), 'users/alice/savedJobs/j1')));
    await assertFails(getDoc(doc(bob(), 'users/alice/savedJobs/j1')));
    await assertFails(setDoc(doc(bob(), 'users/alice/savedJobs/j2'), { jobId: 'j2' }));
  });
});

for (const name of privateCollections) {
  describe(`${name} isolation`, () => {
    it('owner can read, update and delete', async () => {
      const ref = doc(alice(), `${name}/${ids[name]}`);
      await assertSucceeds(getDoc(ref));
      await assertSucceeds(updateDoc(ref, { note: 'x' }));
      await assertSucceeds(deleteDoc(ref));
    });
    it('another user cannot read, update or delete', async () => {
      const ref = doc(bob(), `${name}/${ids[name]}`);
      await assertFails(getDoc(ref));
      await assertFails(updateDoc(ref, { note: 'x' }));
      await assertFails(deleteDoc(ref));
    });
    it('guests cannot read', async () => {
      await assertFails(getDoc(doc(anon(), `${name}/${ids[name]}`)));
    });
    it('cannot create a document owned by someone else', async () => {
      await assertFails(setDoc(doc(bob(), `${name}/new`), { userId: 'alice' }));
      await assertSucceeds(setDoc(doc(bob(), `${name}/new`), { userId: 'bob' }));
    });
    it('cannot transfer ownership', async () => {
      await assertFails(updateDoc(doc(alice(), `${name}/${ids[name]}`), { userId: 'bob' }));
    });
    it('queries must be limited to the caller', async () => {
      await assertSucceeds(getDocs(query(collection(alice(), name), where('userId', '==', 'alice'))));
      await assertFails(getDocs(query(collection(bob(), name), where('userId', '==', 'alice'))));
      await assertFails(getDocs(collection(bob(), name)));
    });
  });
}

describe('jobs', () => {
  it('signed-in users can read jobs', async () => {
    await assertSucceeds(getDoc(doc(bob(), 'jobs/sample-01')));
    await assertSucceeds(getDocs(collection(alice(), 'jobs')));
  });
  it('guests cannot read jobs', async () => {
    await assertFails(getDoc(doc(anon(), 'jobs/sample-01')));
  });
  it('sample jobs cannot be written from the app', async () => {
    await assertFails(setDoc(doc(omar(), 'jobs/sample-01'), { title: 'Changed' }));
    await assertFails(deleteDoc(doc(omar(), 'jobs/sample-01')));
  });
  it('an employer can create their own post; a job seeker cannot', async () => {
    const post = { jobId: 'post-9', employerId: 'omar', status: 'open', title: 'Dev' };
    await assertSucceeds(setDoc(doc(omar(), 'jobs/post-9'), post));
    await assertFails(setDoc(doc(sara(), 'jobs/post-8'), { ...post, jobId: 'post-8', employerId: 'sara' }));
    await assertFails(setDoc(doc(omar(), 'jobs/post-7'), { ...post, jobId: 'post-7', employerId: 'zed' }));
    await assertFails(setDoc(doc(omar(), 'jobs/post-6'), { ...post, jobId: 'post-6', status: 'deleted' }));
  });
  it('only the owner can edit, close or delete a post', async () => {
    await assertSucceeds(updateDoc(doc(omar(), 'jobs/post-1'), { status: 'closed' }));
    await assertFails(updateDoc(doc(zed(), 'jobs/post-1'), { status: 'open' }));
    await assertFails(updateDoc(doc(omar(), 'jobs/post-1'), { employerId: 'zed' }));
    await assertFails(deleteDoc(doc(zed(), 'jobs/post-1')));
    await assertSucceeds(deleteDoc(doc(omar(), 'jobs/post-1')));
  });
});

describe('in-app applications', () => {
  const app = (id, extra = {}) => ({
    applicationId: id, userId: 'sara', employerId: 'omar', jobId: 'post-1', status: 'applied', ...extra,
  });
  it('a job seeker can apply to an open post of that employer', async () => {
    await assertSucceeds(setDoc(doc(sara(), 'applications/a1'), app('a1')));
  });
  it('cannot apply to a closed post or name the wrong employer', async () => {
    await assertFails(setDoc(doc(sara(), 'applications/a2'), app('a2', { jobId: 'post-2' })));
    await assertFails(setDoc(doc(sara(), 'applications/a3'), app('a3', { employerId: 'zed' })));
  });
  it('the seeker and the job\'s employer can read it; others cannot', async () => {
    await assertSucceeds(getDoc(doc(sara(), 'applications/inapp-1')));
    await assertSucceeds(getDoc(doc(omar(), 'applications/inapp-1')));
    await assertFails(getDoc(doc(zed(), 'applications/inapp-1')));
    await assertSucceeds(getDocs(query(collection(omar(), 'applications'), where('employerId', '==', 'omar'))));
    await assertFails(getDocs(query(collection(zed(), 'applications'), where('employerId', '==', 'omar'))));
  });
  it('the employer can change only the status, notes and response time', async () => {
    const ref = doc(omar(), 'applications/inapp-1');
    await assertSucceeds(updateDoc(ref, { status: 'underReview', employerNotes: 'Call her', updatedAt: 'x' }));
    await assertFails(updateDoc(ref, { notes: 'not mine' }));
    await assertFails(updateDoc(ref, { userId: 'omar' }));
  });
  it('the seeker can edit their notes but not the in-app status', async () => {
    const ref = doc(sara(), 'applications/inapp-1');
    await assertSucceeds(updateDoc(ref, { notes: 'Bring portfolio' }));
    await assertFails(updateDoc(ref, { status: 'accepted' }));
    await assertFails(updateDoc(ref, { employerNotes: 'x' }));
  });
});

describe('chat', () => {
  const conv = {
    id: 'post-1_sara', participants: ['sara', 'omar'], seekerId: 'sara', employerId: 'omar',
    jobId: 'post-1',
  };
  it('a participant can start the chat about the employer\'s post', async () => {
    await env.withSecurityRulesDisabled((ctx) => deleteDoc(doc(ctx.firestore(), 'conversations/post-1_sara')));
    await assertSucceeds(setDoc(doc(sara(), 'conversations/post-1_sara'), conv));
  });
  it('cannot start a chat with the wrong employer or id', async () => {
    await assertFails(setDoc(doc(sara(), 'conversations/post-1_x'), { ...conv, id: 'post-1_x' }));
    await assertFails(setDoc(doc(sara(), 'conversations/post-3_sara'),
      { ...conv, id: 'post-3_sara', jobId: 'post-3', employerId: 'zed', participants: ['sara', 'zed'] }));
  });
  it('only participants can read the chat and its messages', async () => {
    await assertSucceeds(getDoc(doc(omar(), 'conversations/post-1_sara')));
    await assertFails(getDoc(doc(zed(), 'conversations/post-1_sara')));
    await assertSucceeds(getDocs(collection(sara(), 'conversations/post-1_sara/messages')));
    await assertFails(getDocs(collection(zed(), 'conversations/post-1_sara/messages')));
    await assertSucceeds(getDocs(query(collection(sara(), 'conversations'), where('participants', 'array-contains', 'sara'))));
  });
  it('participants can send messages only as themselves', async () => {
    const m = { id: 'm2', senderId: 'omar', text: 'Hello', sentAt: '2026-11-25T10:00:00Z', deleted: false };
    await assertSucceeds(setDoc(doc(omar(), 'conversations/post-1_sara/messages/m2'), m));
    await assertFails(setDoc(doc(omar(), 'conversations/post-1_sara/messages/m3'), { ...m, id: 'm3', senderId: 'sara' }));
    await assertFails(setDoc(doc(zed(), 'conversations/post-1_sara/messages/m4'), { ...m, id: 'm4', senderId: 'zed' }));
  });
  it('participants update the summary but cannot change who is in the chat', async () => {
    const ref = doc(sara(), 'conversations/post-1_sara');
    await assertSucceeds(updateDoc(ref, { 'unread.sara': 0, 'lastRead.sara': 'now' }));
    await assertFails(updateDoc(ref, { participants: ['sara', 'zed'] }));
  });
  it('only the sender can delete a message, and only by marking it deleted', async () => {
    await assertFails(updateDoc(doc(omar(), 'conversations/post-1_sara/messages/m1'), { deleted: true, text: '' }));
    await assertFails(updateDoc(doc(sara(), 'conversations/post-1_sara/messages/m1'), { text: 'edited' }));
    await assertSucceeds(updateDoc(doc(sara(), 'conversations/post-1_sara/messages/m1'), { deleted: true, text: '' }));
  });
});

describe('unknown collections', () => {
  it('are closed', async () => {
    await assertFails(setDoc(doc(alice(), 'other/x'), { userId: 'alice' }));
  });
});
