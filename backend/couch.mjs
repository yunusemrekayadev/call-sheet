import { readFile } from 'node:fs/promises';
import { isDeepStrictEqual } from 'node:util';

export const fixture = JSON.parse(await readFile(new URL('fixture.json', import.meta.url), 'utf8'));

export class ApiError extends Error {
  constructor(status, code) {
    super(code);
    this.status = status;
    this.code = code;
  }
}

export function createCouch({ url, user, password, database }) {
  const base = new URL(url);
  if (base.username || base.password || base.search || base.hash ||
      !(base.protocol === 'https:' ||
        base.protocol === 'http:' && ['127.0.0.1', 'localhost'].includes(base.hostname)) ||
      !user || !password || !/^call_sheet(?:_[a-z0-9_]+)?$/.test(database)) {
    throw new Error('Set a valid CouchDB URL, account, and database.');
  }
  const authorization = 'Basic ' + Buffer.from(`${user}:${password}`).toString('base64');

  async function request(path, { method = 'GET', data } = {}) {
    const res = await fetch(new URL(path, base), {
      method, redirect: 'error', signal: AbortSignal.timeout(5_000),
      headers: { Authorization: authorization, ...(data && { 'Content-Type': 'application/json' }) },
      body: data && JSON.stringify(data),
    });
    const value = await res.json();
    if (!res.ok) {
      const status = res.status;
      throw new ApiError(status, status === 409 ? 'conflict' : status === 404 ? 'missing' : 'unavailable');
    }
    return value;
  }
  const path = `/${database}/published`;
  return {
    request,
    async read() { return request(path); },
    async publish({ plan, baseRevision, operation }) {
      try {
        const publishedAt = new Date().toISOString();
        const saved = await request(path, {
          method: 'PUT',
          data: { _rev: baseRevision, plan, operation, publishedAt },
        });
        return { _rev: saved.rev, plan, operation, publishedAt };
      } catch (error) {
        if (error.status !== 409) throw error;
        const current = await request(path);
        if (current.operation === operation &&
            isDeepStrictEqual(current.plan, plan)) return current;
        throw error;
      }
    },
  };
}

export function config() {
  return {
    url: process.env.COUCH_URL,
    user: process.env.COUCH_USER,
    password: process.env.COUCH_PASSWORD,
    database: process.env.COUCH_DATABASE ?? 'call_sheet',
  };
}
