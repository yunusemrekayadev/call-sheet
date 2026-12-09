import { createServer } from 'node:http';
import { createHash, timingSafeEqual } from 'node:crypto';
import { pathToFileURL } from 'node:url';
import { ApiError, config, createCouch } from './couch.mjs';

const digest = (value) => createHash('sha256').update(value).digest();
const time = /^([01]\d|2[0-3]):[0-5]\d$/;
const rev = /^\d+-[a-f0-9]{32}$/;
const operation = /^[a-f0-9]{32}$/;

function invalid() {
  throw new ApiError(400, 'invalid');
}

function text(value, max, min = 1) {
  const clean = typeof value === 'string' ? value.trim() : '';
  if (typeof value !== 'string' || clean.length < min || clean.length > max) invalid();
  return clean;
}

export function validatePlan(value) {
  if (!value || typeof value !== 'object') invalid();
  const date = text(value.date, 10);
  const day = new Date(date + 'T00:00:00.000Z');
  if (!/^20\d{2}-\d{2}-\d{2}$/.test(date) || Number.isNaN(+day) ||
      day.toISOString().slice(0, 10) !== date) invalid();
  const callTime = text(value.callTime, 5);
  if (!time.test(callTime) || !Array.isArray(value.blocks) ||
      value.blocks.length === 0 || value.blocks.length > 12) invalid();
  let previous = callTime;
  const blocks = value.blocks.map((block) => {
    if (!block || typeof block !== 'object') invalid();
    const at = text(block.time, 5);
    if (!time.test(at) || at < previous) invalid();
    previous = at;
    return { time: at, task: text(block.task, 100) };
  });
  return { title: text(value.title, 100), date, venue: text(value.venue, 100),
    address: text(value.address, 180), callTime, notes: text(value.notes, 500, 0), blocks };
}

async function json(req) {
  if (req.headers['content-type']?.split(';')[0] !== 'application/json') invalid();
  const chunks = [];
  let size = 0;
  for await (const chunk of req) {
    size += chunk.length;
    if (size > 24_576) throw new ApiError(413, 'invalid');
    chunks.push(chunk);
  }
  try { return JSON.parse(Buffer.concat(chunks).toString('utf8')); } catch { invalid(); }
}

const published = (doc) => ({ revision: doc._rev, publishedAt: doc.publishedAt, operation: doc.operation, plan: doc.plan });

export function createGateway(couch, { crew, editor }) {
  if (typeof crew !== 'string' || typeof editor !== 'string' ||
      !/^[A-Za-z0-9_-]{24,128}$/.test(crew) || !/^[A-Za-z0-9_-]{24,128}$/.test(editor) ||
      crew === editor) throw new Error('Supply two distinct access tokens of 24 to 128 URL-safe characters.');
  const crewHash = digest(crew);
  const editorHash = digest(editor);
  return createServer({ requestTimeout: 18_000, headersTimeout: 7_000 }, async (req, res) => {
    const send = (status, value) => {
      if (res.destroyed) return;
      res.writeHead(status, { 'Content-Type': 'application/json; charset=utf-8',
        'Cache-Control': 'no-store', 'X-Content-Type-Options': 'nosniff' });
      res.end(JSON.stringify(value));
    };
    try {
      if (req.method === 'GET' && req.url === '/health') return send(200, { ok: true });
      const token = req.headers.authorization?.match(/^Bearer ([A-Za-z0-9_-]{24,128})$/)?.[1];
      if (!token) throw new ApiError(401, 'unauthorized');
      const hash = digest(token);
      const isEditor = timingSafeEqual(hash, editorHash);
      if (!isEditor && !timingSafeEqual(hash, crewHash)) throw new ApiError(401, 'unauthorized');
      if (req.url === '/access' && req.method === 'GET') return send(200, { role: isEditor ? 'editor' : 'crew' });
      if (req.url === '/sheet' && req.method === 'GET') return send(200, published(await couch.read()));
      if (req.url !== '/sheet' || req.method !== 'PUT') throw new ApiError(404, 'missing');
      if (!isEditor) throw new ApiError(403, 'unauthorized');
      const data = await json(req);
      if (!data || typeof data.baseRevision !== 'string' || !rev.test(data.baseRevision) ||
          typeof data.operation !== 'string' || !operation.test(data.operation)) invalid();
      return send(200, published(await couch.publish({
        plan: validatePlan(data.plan), baseRevision: data.baseRevision, operation: data.operation,
      })));
    } catch (error) {
      const status = error instanceof ApiError ? error.status : 503;
      const clientError = status === 409 || status === 400 || status === 413 || error.code === 'unauthorized';
      send(clientError ? status : status === 404 ? 404 : 503, {
        error: clientError ? error.code : status === 404 ? 'missing' : 'unavailable',
      });
    }
  });
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  createGateway(createCouch(config()), {
    crew: process.env.CREW_ACCESS_TOKEN, editor: process.env.EDITOR_ACCESS_TOKEN,
  }).listen(Number(process.env.CALL_SHEET_PORT ?? 8790), process.env.CALL_SHEET_BIND ?? '127.0.0.1',
    () => console.log('Call Sheet gateway is listening.'));
}
