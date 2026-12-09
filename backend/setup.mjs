import { readFile } from 'node:fs/promises';
import { ApiError, config, createCouch, fixture } from './couch.mjs';
import { validatePlan } from './server.mjs';

const settings = config();
const { request } = createCouch(settings);
const database = '/' + settings.database;

async function create(path, data, allowed) {
  try {
    await request(path, { method: 'PUT', data });
  } catch (error) {
    if (!(error instanceof ApiError) || !allowed.includes(error.status)) throw error;
  }
}

await create(database, undefined, [412]);
if (process.env.COUCH_GATEWAY_USER || process.env.COUCH_GATEWAY_PASSWORD) {
  const user = process.env.COUCH_GATEWAY_USER;
  const password = process.env.COUCH_GATEWAY_PASSWORD;
  if (!user || !password || !/^[a-z][a-z0-9_]{2,31}$/.test(user) || user === settings.user || password.length < 16) {
    throw new Error('Provide a separate gateway username and password of at least 16 characters.');
  }
  await create('/_users/org.couchdb.user:' + user, { name: user, password, roles: [], type: 'user' }, [409]);
  await request(database + '/_security', {
    method: 'PUT',
    data: { admins: { names: [], roles: [] }, members: { names: [user], roles: [] } },
  });
}
const initialPlan = process.env.CALL_SHEET_INITIAL_PLAN;
if (initialPlan || process.env.CALL_SHEET_SEED_FIXTURE === '1') {
  const plan = initialPlan ? JSON.parse(await readFile(initialPlan, 'utf8')) : fixture;
  await create(database + '/published', {
    plan: validatePlan(plan), operation: 'setup', publishedAt: new Date().toISOString(),
  }, [409]);
}
console.log('Call Sheet database is ready.');
