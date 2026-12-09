import assert from 'node:assert/strict';
import { once } from 'node:events';
import { test } from 'node:test';
import { randomBytes } from 'node:crypto';
import { ApiError, config, createCouch, fixture } from './couch.mjs';
import { createGateway, validatePlan } from './server.mjs';

const crew = 'local-fixture-crew-access-key';
const editor = 'local-fixture-editor-access-key';
const operation = () => randomBytes(16).toString('hex');

test('calendar validation rejects invalid dates and inconsistent call times', () => {
  assert.deepEqual(validatePlan(fixture), fixture);
  for (const plan of [
    { ...fixture, date: '2027-02-29' },
    { ...fixture, callTime: '15:00' },
    { ...fixture, blocks: [] },
    { ...fixture, notes: [] },
    { ...fixture, blocks: [{ time: '09:00', task: 'First' }, { time: '08:00', task: 'Second' }] },
  ]) assert.throws(() => validatePlan(plan), { status: 400, code: 'invalid' });
});

async function start(t, couch) {
  const gateway = createGateway(couch, { crew, editor }).listen(0, '127.0.0.1');
  await once(gateway, 'listening');
  t.after(() => gateway.close());
  const origin = `http://127.0.0.1:${gateway.address().port}`;
  return (path, key, data) => fetch(origin + path, {
    method: data ? 'PUT' : 'GET',
    headers: { ...(key && { Authorization: 'Bearer ' + key }),
      ...(data && { 'Content-Type': 'application/json' }) },
    body: data && JSON.stringify(data),
  });
}

test('the gateway limits publishing to editors and sanitizes backend errors', async (t) => {
  const call = await start(t, {
    read: () => { throw new ApiError(401, 'unavailable'); },
    publish: () => { throw new Error('Database internals'); },
  });
  assert.equal((await call('/sheet')).status, 401);
  assert.equal((await call('/sheet', crew, {})).status, 403);
  assert.deepEqual(await (await call('/access', crew)).json(), { role: 'crew' });
  assert.deepEqual(await (await call('/access', editor)).json(), { role: 'editor' });
  assert.equal((await call('/sheet', editor, {})).status, 400);
  const unavailable = await call('/sheet', crew);
  assert.equal(unavailable.status, 503);
  assert.deepEqual(await unavailable.json(), { error: 'unavailable' });
});

test('CouchDB allows one concurrent publish, rejects a stale draft, and returns the original revision on retry',
  { skip: process.env.CALL_SHEET_LIVE_TEST !== '1' }, async (t) => {
    const couch = createCouch(config());
    const call = await start(t, couch);
    const previous = await (await call('/sheet', crew)).json();
    assert.ok(previous.revision);
    const draft = (title) => ({ baseRevision: previous.revision, operation: operation(), plan: { ...fixture, title } });
    const drafts = [draft('Unit A plan'), draft('Unit B plan')];
    const results = await Promise.all(drafts.map((data) => call('/sheet', editor, data)));
    assert.deepEqual(results.map((result) => result.status).sort(), [200, 409]);
    const winner = results.findIndex((result) => result.ok);
    const published = await results[winner].json();
    const retry = await call('/sheet', editor, drafts[winner]);
    assert.equal(retry.status, 200);
    assert.equal((await retry.json()).revision, published.revision);
    assert.equal((await call('/sheet', crew, drafts[winner])).status, 403);
    const next = await (await call('/sheet', crew)).json();
    assert.equal(next.plan.title, published.plan.title);
    assert.equal((await call('/sheet', editor, { ...drafts[winner], plan: fixture })).status, 409);
  });
