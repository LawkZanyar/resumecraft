// Verifies a Firebase ID token (the user's sign-in proof sent by the app).
// https://firebase.google.com/docs/auth/admin/verify-id-tokens#verify_id_tokens_using_a_third-party_jwt_library

import { decodeJson, verifyRs256 } from './jwt';

export const FIREBASE_JWKS_URL =
  'https://www.googleapis.com/service_accounts/v1/jwk/securetoken@system.gserviceaccount.com';

interface JwtHeader {
  alg?: string;
  kid?: string;
}

interface IdTokenClaims {
  aud?: string;
  iss?: string;
  sub?: string;
  exp?: number;
  iat?: number;
  auth_time?: number;
}

export class AuthError extends Error {}

type Fetch = typeof fetch;

let cachedKeys: { keys: JsonWebKey[]; until: number } | null = null;

/** For tests: forget cached Google keys. */
export function resetKeyCache(): void {
  cachedKeys = null;
}

async function googleKeys(fetchImpl: Fetch, now: number): Promise<JsonWebKey[]> {
  if (cachedKeys && cachedKeys.until > now) return cachedKeys.keys;
  const r = await fetchImpl(FIREBASE_JWKS_URL);
  if (!r.ok) throw new AuthError('Could not load Google public keys');
  const maxAge = /max-age=(\d+)/.exec(r.headers.get('cache-control') ?? '')?.[1];
  const body = (await r.json()) as { keys: JsonWebKey[] };
  cachedKeys = { keys: body.keys, until: now + (maxAge ? Number(maxAge) : 3600) };
  return body.keys;
}

/** Returns the user id (uid) of a valid ID token for [projectId], or throws. */
export async function verifyIdToken(
  token: string,
  projectId: string,
  fetchImpl: Fetch = fetch,
  nowSeconds: number = Math.floor(Date.now() / 1000),
): Promise<string> {
  const parts = token.split('.');
  if (parts.length !== 3) throw new AuthError('Malformed token');
  let header: JwtHeader;
  let claims: IdTokenClaims;
  try {
    header = decodeJson<JwtHeader>(parts[0]);
    claims = decodeJson<IdTokenClaims>(parts[1]);
  } catch {
    throw new AuthError('Malformed token');
  }
  if (header.alg !== 'RS256' || !header.kid) throw new AuthError('Wrong algorithm');
  if (claims.aud !== projectId) throw new AuthError('Wrong audience');
  if (claims.iss !== `https://securetoken.google.com/${projectId}`) throw new AuthError('Wrong issuer');
  if (!claims.sub) throw new AuthError('No subject');
  if (!claims.exp || claims.exp <= nowSeconds) throw new AuthError('Expired');
  if (!claims.iat || claims.iat > nowSeconds + 300) throw new AuthError('Issued in the future');
  const key = (await googleKeys(fetchImpl, nowSeconds)).find(
    (k) => (k as { kid?: string }).kid === header.kid,
  );
  if (!key) throw new AuthError('Unknown key');
  if (!(await verifyRs256(token, key))) throw new AuthError('Bad signature');
  return claims.sub;
}
