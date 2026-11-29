// Firestore security rules tests.
// Run from the project root:  npm --prefix test/firestore test
// (starts the Firestore emulator, runs these tests, then stops it).
import { readFileSync } from 'node:fs';
import { after, before, beforeEach, describe, it } from 'node:test';
import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} from '@firebase/rules-unit-testing';
import { doc, getDoc, setDoc, updateDoc } from 'firebase/firestore';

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
  });
});

const alice = () => env.authenticatedContext('alice').firestore();
const bob = () => env.authenticatedContext('bob').firestore();
const anon = () => env.unauthenticatedContext().firestore();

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
});

describe('other collections', () => {
  it('are closed in Sprint 1', async () => {
    await assertFails(getDoc(doc(alice(), 'resumes/r1')));
    await assertFails(setDoc(doc(alice(), 'jobs/j1'), { title: 'x' }));
  });
});
