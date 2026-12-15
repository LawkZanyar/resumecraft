// Proxy tests with a mocked Jooble API (no network, no key needed).
// Run: npm --prefix proxy test
import assert from 'node:assert/strict';
import { afterEach, describe, it } from 'node:test';
import worker, { mapJob, parseQuery, stripHtml } from '../src/index.js';

const env = { JOOBLE_API_KEY: 'test-key' };
const realFetch = globalThis.fetch;
let lastUpstream;

function mockJooble(response) {
  globalThis.fetch = async (url, init) => {
    lastUpstream = { url: String(url), init };
    if (response instanceof Error) throw response;
    return response;
  };
}

function search(body, init = {}) {
  return new Request('https://proxy.example/search', {
    method: 'POST',
    headers: { 'content-type': 'application/json' },
    body: typeof body === 'string' ? body : JSON.stringify(body),
    ...init,
  });
}

afterEach(() => {
  globalThis.fetch = realFetch;
  lastUpstream = undefined;
});

describe('helpers', () => {
  it('strips HTML from snippets', () => {
    assert.equal(stripHtml('<b>Flutter</b>&nbsp;developer &amp; tester'), 'Flutter developer & tester');
  });
  it('validates queries', () => {
    assert.ok(parseQuery(null).error);
    assert.ok(parseQuery({ keywords: 'x'.repeat(101) }).error);
    assert.ok(parseQuery({ page: 0 }).error);
    assert.deepEqual(parseQuery({ keywords: ' dev ', location: 'Berlin', page: 2, radius: 25 }).query, {
      keywords: 'dev', location: 'Berlin', page: 2, radius: '25',
    });
  });
  it('keeps only https application links', () => {
    assert.equal(mapJob({ id: 1, title: 't', link: 'http://bad' }).link, '');
    assert.equal(mapJob({ id: 1, title: 't', link: 'https://jooble.org/x' }).link, 'https://jooble.org/x');
  });
});

describe('POST /search', () => {
  it('forwards the query with the secret key and maps results', async () => {
    mockJooble(Response.json({
      totalCount: 42,
      jobs: [
        { id: 7, title: '<b>Flutter Developer</b>', company: 'Acme', location: 'Berlin', snippet: 'Build <i>apps</i>', salary: '', type: 'Full-time', link: 'https://jooble.org/desc/7', updated: '2026-11-01T00:00:00' },
        { id: null, title: '' },
      ],
    }));
    const res = await worker.fetch(search({ keywords: 'flutter', location: 'Berlin', page: 1 }), env);
    assert.equal(res.status, 200);
    const body = await res.json();
    assert.equal(lastUpstream.url, 'https://jooble.org/api/test-key');
    assert.deepEqual(JSON.parse(lastUpstream.init.body), { keywords: 'flutter', location: 'Berlin', page: 1 });
    assert.equal(body.totalCount, 42);
    assert.equal(body.source, 'jooble');
    assert.equal(body.jobs.length, 1);
    assert.equal(body.jobs[0].title, 'Flutter Developer');
    assert.equal(body.jobs[0].snippet, 'Build apps');
  });

  it('never returns the API key to the app', async () => {
    mockJooble(Response.json({ totalCount: 0, jobs: [] }));
    const text = await (await worker.fetch(search({ keywords: 'x' }), env)).text();
    assert.ok(!text.includes('test-key'));
  });

  it('reports a missing key as not configured', async () => {
    const res = await worker.fetch(search({ keywords: 'x' }), {});
    assert.equal(res.status, 503);
  });

  it('rejects bad input', async () => {
    assert.equal((await worker.fetch(search('not json'), env)).status, 400);
    assert.equal((await worker.fetch(search({ page: 99 }), env)).status, 400);
    assert.equal((await worker.fetch(new Request('https://proxy.example/search'), env)).status, 405);
    assert.equal((await worker.fetch(new Request('https://proxy.example/other'), env)).status, 404);
  });

  it('maps upstream failures to 502', async () => {
    mockJooble(new Response('nope', { status: 500 }));
    assert.equal((await worker.fetch(search({ keywords: 'x' }), env)).status, 502);
    mockJooble(new TypeError('network down'));
    assert.equal((await worker.fetch(search({ keywords: 'x' }), env)).status, 502);
    mockJooble(new Response('<html>', { status: 200 }));
    assert.equal((await worker.fetch(search({ keywords: 'x' }), env)).status, 502);
  });

  it('answers health checks', async () => {
    const res = await worker.fetch(new Request('https://proxy.example/health'), env);
    assert.deepEqual(await res.json(), { ok: true, configured: true });
  });
});
