// Worker tests with mocked Google APIs: Google's public keys, the OAuth token
// endpoint, Firestore REST and FCM. A test RSA key pair stands in for both
// Google's ID-token key and the service account key.
import { beforeAll, beforeEach, describe, expect, it } from 'vitest';
import { FIREBASE_JWKS_URL, resetKeyCache, verifyIdToken } from '../src/auth';
import { fromFirestore, resetTokenCache } from '../src/google';
import { handle, type Env } from '../src/index';
import { base64UrlEncode, signJwt } from '../src/jwt';

const PROJECT = 'demo-resumecraft';
let keys: CryptoKeyPair;
let publicJwk: JsonWebKey;
let pem: string;

beforeAll(async () => {
  keys = (await crypto.subtle.generateKey(
    { name: 'RSASSA-PKCS1-v1_5', modulusLength: 2048, publicExponent: new Uint8Array([1, 0, 1]), hash: 'SHA-256' },
    true,
    ['sign', 'verify'],
  )) as CryptoKeyPair;
  publicJwk = { ...(await crypto.subtle.exportKey('jwk', keys.publicKey)), kid: 'k1', alg: 'RS256' } as JsonWebKey;
  const pkcs8 = await crypto.subtle.exportKey('pkcs8', keys.privateKey);
  const b64 = base64UrlEncode(pkcs8).replace(/-/g, '+').replace(/_/g, '/');
  pem = `-----BEGIN PRIVATE KEY-----\n${b64}\n-----END PRIVATE KEY-----\n`;
});

beforeEach(() => {
  resetKeyCache();
  resetTokenCache();
});

const now = () => Math.floor(Date.now() / 1000);

async function idToken(uid: string, over: Record<string, unknown> = {}, kid = 'k1'): Promise<string> {
  return signJwt(
    { alg: 'RS256', kid, typ: 'JWT' },
    {
      aud: PROJECT,
      iss: `https://securetoken.google.com/${PROJECT}`,
      sub: uid,
      iat: now() - 10,
      exp: now() + 3600,
      ...over,
    },
    keys.privateKey,
  );
}

// ---- A fake Google ----------------------------------------------------------

type Doc = Record<string, unknown>;

function toFs(v: unknown): unknown {
  if (typeof v === 'string') return { stringValue: v };
  if (typeof v === 'number') return { integerValue: String(v) };
  if (typeof v === 'boolean') return { booleanValue: v };
  if (Array.isArray(v)) return { arrayValue: { values: v.map(toFs) } };
  if (v && typeof v === 'object') {
    return { mapValue: { fields: Object.fromEntries(Object.entries(v).map(([k, x]) => [k, toFs(x)])) } };
  }
  return { nullValue: null };
}

class FakeGoogle {
  docs = new Map<string, Doc>();
  sent: { token: string; title: string; body: string; data: Record<string, string> }[] = [];
  removed: string[] = [];
  unregistered = new Set<string>();

  fetch: typeof fetch = async (input, init) => {
    const url = typeof input === 'string' ? input : (input as Request).url;
    if (url === FIREBASE_JWKS_URL) {
      return new Response(JSON.stringify({ keys: [publicJwk] }), {
        headers: { 'cache-control': 'public, max-age=600' },
      });
    }
    if (url === 'https://oauth2.googleapis.com/token') {
      expect(String(init?.body)).toContain('grant_type=urn%3Aietf%3Aparams%3Aoauth%3Agrant-type%3Ajwt-bearer');
      return Response.json({ access_token: 'google-access', expires_in: 3600 });
    }
    const fsMatch = /documents\/(.+)$/.exec(url);
    if (url.startsWith('https://firestore.googleapis.com') && url.endsWith(':commit')) {
      const body = JSON.parse(String(init?.body));
      for (const v of body.writes[0].transform.fieldTransforms[0].removeAllFromArray.values) {
        this.removed.push(v.stringValue);
      }
      return Response.json({});
    }
    if (url.startsWith('https://firestore.googleapis.com') && fsMatch) {
      expect((init?.headers as Record<string, string>).Authorization).toBe('Bearer google-access');
      const doc = this.docs.get(decodeURIComponent(fsMatch[1]));
      if (!doc) return new Response('{}', { status: 404 });
      return Response.json({ fields: (toFs(doc) as { mapValue: { fields: unknown } }).mapValue.fields });
    }
    if (url === `https://fcm.googleapis.com/v1/projects/${PROJECT}/messages:send`) {
      const m = JSON.parse(String(init?.body)).message;
      if (this.unregistered.has(m.token)) {
        return new Response('{"error":{"status":"NOT_FOUND","details":[{"errorCode":"UNREGISTERED"}]}}', { status: 404 });
      }
      this.sent.push({ token: m.token, ...m.notification, data: m.data });
      return Response.json({ name: 'projects/x/messages/1' });
    }
    throw new Error(`unexpected request ${url}`);
  };
}

let google: FakeGoogle;
let env: Env;

beforeEach(() => {
  google = new FakeGoogle();
  env = {
    FIREBASE_PROJECT_ID: PROJECT,
    GOOGLE_SERVICE_ACCOUNT: JSON.stringify({ client_email: 'push@demo.iam.gserviceaccount.com', private_key: pem }),
  };
  google.docs.set('conversations/job1_sara', {
    participants: ['sara', 'omar'],
    seekerId: 'sara',
    employerId: 'omar',
    seekerName: 'Sara Ahmed',
    companyName: 'Nova Tech HR',
    jobTitle: 'Mobile Developer',
    lastMessage: { text: 'Hello, is the job still open?', senderId: 'sara', deleted: false },
  });
  google.docs.set('applications/app1', {
    userId: 'sara',
    employerId: 'omar',
    status: 'interviewScheduled',
    jobSnapshot: { title: 'Mobile Developer', company: 'Nova Tech HR' },
  });
  google.docs.set('users/omar', { fcmTokens: ['omar-phone', 'omar-old'] });
  google.docs.set('users/sara', { fcmTokens: ['sara-phone'] });
});

async function call(body: unknown, token?: string, method = 'POST'): Promise<Response> {
  return handle(
    new Request('https://push.example.workers.dev/notify', {
      method,
      headers: token ? { Authorization: `Bearer ${token}` } : {},
      body: method === 'POST' ? JSON.stringify(body) : undefined,
    }),
    env,
    google.fetch,
  );
}

describe('ID tokens', () => {
  it('a valid token gives the user id', async () => {
    expect(await verifyIdToken(await idToken('sara'), PROJECT, google.fetch)).toBe('sara');
  });
  it('rejects another project, an expired token, an unknown key and a forged signature', async () => {
    await expect(verifyIdToken(await idToken('sara', { aud: 'other' }), PROJECT, google.fetch)).rejects.toThrow();
    await expect(verifyIdToken(await idToken('sara', { exp: now() - 5 }), PROJECT, google.fetch)).rejects.toThrow();
    await expect(verifyIdToken(await idToken('sara', {}, 'k2'), PROJECT, google.fetch)).rejects.toThrow();
    const [h, , s] = (await idToken('sara')).split('.');
    const forged = `${h}.${base64UrlEncode(JSON.stringify({ aud: PROJECT, iss: `https://securetoken.google.com/${PROJECT}`, sub: 'omar', iat: now(), exp: now() + 60 }))}.${s}`;
    await expect(verifyIdToken(forged, PROJECT, google.fetch)).rejects.toThrow('Bad signature');
  });
});

describe('POST /notify', () => {
  it('needs a valid ID token', async () => {
    expect((await call({ type: 'chat', conversationId: 'job1_sara' })).status).toBe(401);
    expect((await call({ type: 'chat', conversationId: 'job1_sara' }, 'not.a.token')).status).toBe(401);
  });

  it('only accepts POST to /notify with a known body', async () => {
    expect((await call(null, await idToken('sara'), 'GET')).status).toBe(405);
    expect((await call({ type: 'nope' }, await idToken('sara'))).status).toBe(400);
  });

  it('a chat message is pushed to the other participant', async () => {
    const r = await call({ type: 'chat', conversationId: 'job1_sara' }, await idToken('sara'));
    expect(r.status).toBe(200);
    expect(await r.json()).toEqual({ sent: 2, removed: 0, failed: 0 });
    expect(google.sent.map((s) => s.token)).toEqual(['omar-phone', 'omar-old']);
    expect(google.sent[0].title).toBe('Sara Ahmed · Mobile Developer');
    expect(google.sent[0].body).toBe('Hello, is the job still open?');
    expect(google.sent[0].data).toEqual({ type: 'chat', conversationId: 'job1_sara' });
  });

  it('someone outside the chat cannot trigger a push', async () => {
    const r = await call({ type: 'chat', conversationId: 'job1_sara' }, await idToken('mallory'));
    expect(r.status).toBe(403);
    expect(google.sent).toHaveLength(0);
  });

  it('a status change by the employer is pushed to the job seeker', async () => {
    const r = await call({ type: 'status', applicationId: 'app1' }, await idToken('omar'));
    expect(r.status).toBe(200);
    expect(google.sent).toEqual([
      {
        token: 'sara-phone',
        title: 'Nova Tech HR',
        body: 'Your application for Mobile Developer is now: Interview scheduled',
        data: { type: 'status', applicationId: 'app1' },
      },
    ]);
  });

  it('only the job’s employer can push a status change', async () => {
    expect((await call({ type: 'status', applicationId: 'app1' }, await idToken('sara'))).status).toBe(403);
    expect((await call({ type: 'status', applicationId: 'missing' }, await idToken('omar'))).status).toBe(404);
  });

  it('tokens FCM no longer knows are removed from the profile', async () => {
    google.unregistered.add('omar-old');
    const r = await call({ type: 'chat', conversationId: 'job1_sara' }, await idToken('sara'));
    expect(await r.json()).toEqual({ sent: 1, removed: 1, failed: 0 });
    expect(google.removed).toEqual(['omar-old']);
  });

  it('a user without devices simply gets nothing', async () => {
    google.docs.set('users/omar', {});
    const r = await call({ type: 'chat', conversationId: 'job1_sara' }, await idToken('sara'));
    expect(await r.json()).toEqual({ sent: 0, removed: 0, failed: 0 });
  });
});

describe('Firestore values', () => {
  it('converts REST values to plain JSON', () => {
    expect(
      fromFirestore({
        mapValue: {
          fields: {
            a: { stringValue: 'x' },
            n: { integerValue: '3' },
            l: { arrayValue: { values: [{ booleanValue: true }] } },
          },
        },
      }),
    ).toEqual({ a: 'x', n: 3, l: [true] });
  });
});
