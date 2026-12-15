// ResumeCraft AI job proxy (Cloudflare Worker).
//
// Keeps the Jooble API key on the server: the app calls POST /search on this
// worker, and the worker calls Jooble with the secret JOOBLE_API_KEY.
// Set the secret with:  npx wrangler secret put JOOBLE_API_KEY
//
// Request:  POST /search  {"keywords": "flutter", "location": "Berlin", "page": 1, "radius": 25}
// Response: {"totalCount": 123, "page": 1, "source": "jooble", "jobs": [ {id, title, company, ...} ]}

const JOOBLE_URL = 'https://jooble.org/api/';
const MAX_TEXT = 100;
const MAX_PAGE = 50;

const headers = {
  'content-type': 'application/json; charset=utf-8',
  'access-control-allow-origin': '*',
  'access-control-allow-methods': 'POST, GET, OPTIONS',
  'access-control-allow-headers': 'content-type',
  'cache-control': 'no-store',
};

function json(body, status = 200) {
  return new Response(JSON.stringify(body), { status, headers });
}

/** Removes HTML tags and entities from Jooble snippets. */
export function stripHtml(text) {
  return String(text ?? '')
    .replace(/<[^>]*>/g, ' ')
    .replace(/&nbsp;/g, ' ')
    .replace(/&amp;/g, '&')
    .replace(/&quot;/g, '"')
    .replace(/&#39;/g, "'")
    .replace(/&lt;/g, '<')
    .replace(/&gt;/g, '>')
    .replace(/\s+/g, ' ')
    .trim();
}

/** Validates and normalizes the app's search request. Returns {error} or {query}. */
export function parseQuery(body) {
  if (body === null || typeof body !== 'object') return { error: 'Body must be a JSON object.' };
  const keywords = typeof body.keywords === 'string' ? body.keywords.trim() : '';
  const location = typeof body.location === 'string' ? body.location.trim() : '';
  if (keywords.length > MAX_TEXT || location.length > MAX_TEXT) return { error: 'Search text is too long.' };
  const page = Number.isInteger(body.page) ? body.page : 1;
  if (page < 1 || page > MAX_PAGE) return { error: `page must be 1 to ${MAX_PAGE}.` };
  const query = { keywords, location, page };
  if (Number.isFinite(body.radius) && body.radius > 0) query.radius = String(Math.min(200, Math.round(body.radius)));
  return { query };
}

/** Maps one Jooble result to the app's format. */
export function mapJob(j) {
  return {
    id: String(j.id ?? ''),
    title: stripHtml(j.title),
    company: stripHtml(j.company),
    location: stripHtml(j.location),
    snippet: stripHtml(j.snippet),
    salary: stripHtml(j.salary),
    type: stripHtml(j.type),
    link: typeof j.link === 'string' && j.link.startsWith('https://') ? j.link : '',
    updated: typeof j.updated === 'string' ? j.updated : '',
  };
}

export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    if (request.method === 'OPTIONS') return new Response(null, { status: 204, headers });
    if (url.pathname === '/health') return json({ ok: true, configured: Boolean(env.JOOBLE_API_KEY) });
    if (url.pathname !== '/search') return json({ error: 'Not found.' }, 404);
    if (request.method !== 'POST') return json({ error: 'Use POST.' }, 405);
    if (!env.JOOBLE_API_KEY) return json({ error: 'not_configured' }, 503);

    let body;
    try {
      body = await request.json();
    } catch {
      return json({ error: 'Body must be JSON.' }, 400);
    }
    const { error, query } = parseQuery(body);
    if (error) return json({ error }, 400);

    let upstream;
    try {
      upstream = await fetch(JOOBLE_URL + env.JOOBLE_API_KEY, {
        method: 'POST',
        headers: { 'content-type': 'application/json' },
        body: JSON.stringify(query),
        signal: AbortSignal.timeout(10000),
      });
    } catch {
      return json({ error: 'upstream_unreachable' }, 502);
    }
    if (!upstream.ok) return json({ error: 'upstream_error', status: upstream.status }, 502);

    let data;
    try {
      data = await upstream.json();
    } catch {
      return json({ error: 'upstream_invalid' }, 502);
    }
    const jobs = Array.isArray(data?.jobs) ? data.jobs.map(mapJob).filter((j) => j.id && j.title) : [];
    return json({
      totalCount: Number.isFinite(data?.totalCount) ? data.totalCount : jobs.length,
      page: query.page,
      source: 'jooble',
      jobs,
    });
  },
};
