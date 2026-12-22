// ResumeCraft AI push Worker (Sprint 4).
//
// POST /notify  with  Authorization: Bearer <Firebase ID token>
//   {"type": "chat", "conversationId": "..."}   after sending a chat message
//   {"type": "status", "applicationId": "..."}  after an employer changes a status
//
// 1. Verifies the ID token (who is calling).
// 2. Reads the conversation or application in Firestore (service account) and
//    checks the caller is a participant / the job's employer.
// 3. Looks up the other person's device tokens in users/{uid}.fcmTokens.
// 4. Sends through the FCM HTTP v1 API and forgets tokens FCM no longer knows.

import { AuthError, verifyIdToken } from './auth';
import { Firestore, accessToken, sendFcm, type Notification, type ServiceAccount } from './google';

export interface Env {
  FIREBASE_PROJECT_ID: string;
  /** The service account JSON (a Worker secret, never in the repository). */
  GOOGLE_SERVICE_ACCOUNT: string;
}

type Fetch = typeof fetch;

const STATUS_LABELS: Record<string, string> = {
  interested: 'Interested',
  applied: 'Applied',
  underReview: 'Under review',
  interviewScheduled: 'Interview scheduled',
  accepted: 'Accepted',
  rejected: 'Not selected',
};

function json(status: number, body: unknown): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { 'Content-Type': 'application/json' },
  });
}

const str = (v: unknown): string => (typeof v === 'string' ? v : '');

function preview(text: string): string {
  return text.length > 120 ? `${text.slice(0, 117)}...` : text;
}

/** Who gets the notification and what it says, or an error response. */
async function plan(
  fs: Firestore,
  caller: string,
  body: Record<string, unknown>,
): Promise<{ to: string; n: Notification } | Response> {
  if (body.type === 'chat' && typeof body.conversationId === 'string') {
    const c = await fs.get(`conversations/${body.conversationId}`);
    if (!c) return json(404, { error: 'conversation not found' });
    const participants = (c.participants as string[] | null) ?? [];
    if (!participants.includes(caller)) return json(403, { error: 'not a participant' });
    const to = participants.find((p) => p !== caller);
    if (!to) return json(400, { error: 'no recipient' });
    const last = (c.lastMessage as Record<string, unknown> | null) ?? {};
    const fromSeeker = caller === str(c.seekerId);
    const sender = fromSeeker
      ? str(c.seekerName) || 'A job seeker'
      : str(c.companyName) || str(c.employerName) || 'The employer';
    return {
      to,
      n: {
        title: `${sender} · ${str(c.jobTitle) || 'Message'}`,
        body: last.deleted ? 'Message deleted' : preview(str(last.text)) || 'New message',
        data: { type: 'chat', conversationId: body.conversationId },
      },
    };
  }
  if (body.type === 'status' && typeof body.applicationId === 'string') {
    const a = await fs.get(`applications/${body.applicationId}`);
    if (!a) return json(404, { error: 'application not found' });
    if (str(a.employerId) !== caller) return json(403, { error: 'not the employer of this job' });
    const job = (a.jobSnapshot as Record<string, unknown> | null) ?? {};
    const status = STATUS_LABELS[str(a.status)] ?? str(a.status);
    return {
      to: str(a.userId),
      n: {
        title: str(job.company) || 'Application update',
        body: `Your application for ${str(job.title) || 'the job'} is now: ${status}`,
        data: { type: 'status', applicationId: body.applicationId },
      },
    };
  }
  return json(400, { error: 'expected {type: "chat", conversationId} or {type: "status", applicationId}' });
}

export async function handle(request: Request, env: Env, fetchImpl: Fetch = fetch): Promise<Response> {
  const url = new URL(request.url);
  if (url.pathname !== '/notify') return json(404, { error: 'not found' });
  if (request.method !== 'POST') return json(405, { error: 'use POST' });

  const bearer = /^Bearer (.+)$/.exec(request.headers.get('Authorization') ?? '')?.[1];
  if (!bearer) return json(401, { error: 'missing ID token' });
  let caller: string;
  try {
    caller = await verifyIdToken(bearer, env.FIREBASE_PROJECT_ID, fetchImpl);
  } catch (e) {
    if (e instanceof AuthError) return json(401, { error: 'invalid ID token' });
    throw e;
  }

  let body: Record<string, unknown>;
  try {
    body = (await request.json()) as Record<string, unknown>;
  } catch {
    return json(400, { error: 'invalid JSON' });
  }

  const sa = JSON.parse(env.GOOGLE_SERVICE_ACCOUNT) as ServiceAccount;
  const token = await accessToken(sa, fetchImpl);
  const fs = new Firestore(env.FIREBASE_PROJECT_ID, token, fetchImpl);
  const target = await plan(fs, caller, body);
  if (target instanceof Response) return target;

  const user = await fs.get(`users/${target.to}`);
  const devices = ((user?.fcmTokens as string[] | null) ?? []).filter((t) => typeof t === 'string');
  const results = await Promise.all(
    devices.map((d) => sendFcm(env.FIREBASE_PROJECT_ID, token, d, target.n, fetchImpl)),
  );
  const stale = devices.filter((_, i) => results[i] === 'unregistered');
  await fs.removeTokens(target.to, stale);
  return json(200, {
    sent: results.filter((r) => r === 'sent').length,
    removed: stale.length,
    failed: results.filter((r) => r === 'failed').length,
  });
}

export default {
  fetch: (request: Request, env: Env): Promise<Response> => handle(request, env),
};
