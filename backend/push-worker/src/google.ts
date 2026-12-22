// Google APIs with the service account: an OAuth access token, Firestore REST
// and FCM HTTP v1. The service account JSON is a Worker secret only.

import { importPrivateKey, signJwt } from './jwt';

type Fetch = typeof fetch;

export interface ServiceAccount {
  client_email: string;
  private_key: string;
  token_uri?: string;
}

const SCOPES = [
  'https://www.googleapis.com/auth/datastore',
  'https://www.googleapis.com/auth/firebase.messaging',
].join(' ');

let cachedToken: { token: string; until: number } | null = null;

export function resetTokenCache(): void {
  cachedToken = null;
}

/** OAuth 2 access token for the service account (JWT bearer grant). */
export async function accessToken(
  sa: ServiceAccount,
  fetchImpl: Fetch = fetch,
  now: number = Math.floor(Date.now() / 1000),
): Promise<string> {
  if (cachedToken && cachedToken.until > now + 60) return cachedToken.token;
  const tokenUri = sa.token_uri ?? 'https://oauth2.googleapis.com/token';
  const assertion = await signJwt(
    { alg: 'RS256', typ: 'JWT' },
    { iss: sa.client_email, scope: SCOPES, aud: tokenUri, iat: now, exp: now + 3600 },
    await importPrivateKey(sa.private_key),
  );
  const r = await fetchImpl(tokenUri, {
    method: 'POST',
    headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
    body: `grant_type=${encodeURIComponent('urn:ietf:params:oauth:grant-type:jwt-bearer')}&assertion=${assertion}`,
  });
  if (!r.ok) throw new Error(`Token request failed: ${r.status}`);
  const body = (await r.json()) as { access_token: string; expires_in?: number };
  cachedToken = { token: body.access_token, until: now + (body.expires_in ?? 3600) };
  return body.access_token;
}

// ---- Firestore REST ------------------------------------------------------

type FsValue = {
  stringValue?: string;
  integerValue?: string;
  doubleValue?: number;
  booleanValue?: boolean;
  nullValue?: null;
  timestampValue?: string;
  arrayValue?: { values?: FsValue[] };
  mapValue?: { fields?: Record<string, FsValue> };
};

/** Converts a Firestore REST value to plain JSON. */
export function fromFirestore(v: FsValue | undefined): unknown {
  if (!v) return null;
  if (v.stringValue !== undefined) return v.stringValue;
  if (v.integerValue !== undefined) return Number(v.integerValue);
  if (v.doubleValue !== undefined) return v.doubleValue;
  if (v.booleanValue !== undefined) return v.booleanValue;
  if (v.timestampValue !== undefined) return v.timestampValue;
  if (v.arrayValue) return (v.arrayValue.values ?? []).map(fromFirestore);
  if (v.mapValue) {
    const out: Record<string, unknown> = {};
    for (const [k, f] of Object.entries(v.mapValue.fields ?? {})) out[k] = fromFirestore(f);
    return out;
  }
  return null;
}

export class Firestore {
  constructor(
    private readonly projectId: string,
    private readonly token: string,
    private readonly fetchImpl: Fetch = fetch,
  ) {}

  private get base(): string {
    return `https://firestore.googleapis.com/v1/projects/${this.projectId}/databases/(default)/documents`;
  }

  /** A document as plain JSON, or null when it does not exist. */
  async get(path: string): Promise<Record<string, unknown> | null> {
    const r = await this.fetchImpl(`${this.base}/${path}`, {
      headers: { Authorization: `Bearer ${this.token}` },
    });
    if (r.status === 404) return null;
    if (!r.ok) throw new Error(`Firestore read failed: ${r.status}`);
    const doc = (await r.json()) as { fields?: Record<string, FsValue> };
    return fromFirestore({ mapValue: { fields: doc.fields ?? {} } }) as Record<string, unknown>;
  }

  /** Removes stale device tokens from `users/{uid}.fcmTokens`. */
  async removeTokens(uid: string, tokens: string[]): Promise<void> {
    if (tokens.length === 0) return;
    const name = `projects/${this.projectId}/databases/(default)/documents/users/${uid}`;
    await this.fetchImpl(`${this.base}:commit`, {
      method: 'POST',
      headers: { Authorization: `Bearer ${this.token}`, 'Content-Type': 'application/json' },
      body: JSON.stringify({
        writes: [
          {
            transform: {
              document: name,
              fieldTransforms: [
                {
                  fieldPath: 'fcmTokens',
                  removeAllFromArray: { values: tokens.map((t) => ({ stringValue: t })) },
                },
              ],
            },
          },
        ],
      }),
    });
  }
}

// ---- FCM HTTP v1 ---------------------------------------------------------

export interface Notification {
  title: string;
  body: string;
  data: Record<string, string>;
}

export type SendResult = 'sent' | 'unregistered' | 'failed';

/** Sends one notification to one device token. */
export async function sendFcm(
  projectId: string,
  token: string,
  deviceToken: string,
  n: Notification,
  fetchImpl: Fetch = fetch,
): Promise<SendResult> {
  const r = await fetchImpl(`https://fcm.googleapis.com/v1/projects/${projectId}/messages:send`, {
    method: 'POST',
    headers: { Authorization: `Bearer ${token}`, 'Content-Type': 'application/json' },
    body: JSON.stringify({
      message: {
        token: deviceToken,
        notification: { title: n.title, body: n.body },
        data: n.data,
        android: { priority: 'HIGH' },
      },
    }),
  });
  if (r.ok) return 'sent';
  // The app was uninstalled or the token expired: forget it.
  if (r.status === 404 || r.status === 400) {
    const text = await r.text();
    if (text.includes('UNREGISTERED') || text.includes('registration token')) return 'unregistered';
  }
  return 'failed';
}
