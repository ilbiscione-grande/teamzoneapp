// Städjobb för filer (2026-12-03): Storage objects in contract-files and
// travel-receipts without a row, older than a day, are listed for removal.
// node supabase/tests/storage_file_cleanup.local.mjs
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { PGlite } from '../../.tmp-search-test/node_modules/@electric-sql/pglite/dist/index.js';
const read = p => readFileSync(new URL('../../' + p, import.meta.url), 'utf8');
const db = new PGlite();
await db.exec(`create role anon; create role authenticated; create role service_role;
create schema internal; create schema core; create schema storage; create schema api; create schema vault; create schema net;
create table storage.objects(bucket_id text, name text, created_at timestamptz default now() - interval '2 days');
create table core.contract_files(object_key text);
create table core.travel_receipts(object_key text);
create table vault.decrypted_secrets(name text, decrypted_secret text);
create table net.calls(url text, headers jsonb);
create function net.http_post(url text, headers jsonb, body jsonb, timeout_milliseconds int) returns bigint
 language sql as $$ insert into net.calls values (url, headers); select 7::bigint $$;
insert into storage.objects(bucket_id,name) values
 ('contract-files','c/kept.pdf'),('contract-files','c/orphan.pdf'),
 ('travel-receipts','r/kept.jpg'),('travel-receipts','r/orphan.jpg'),
 ('activity-files','a/other.pdf'),
 ('contract-files','r/kept.jpg');
insert into storage.objects(bucket_id,name,created_at) values ('contract-files','c/fresh.pdf',now());
insert into core.contract_files values ('c/kept.pdf');
insert into core.travel_receipts values ('r/kept.jpg');`);
await db.exec(read('supabase/migrations/20270513090000_storage_file_cleanup.sql'));
const orphans = async (n = 200) => (await db.query('select api.orphan_storage_files($1) v', [n])).rows[0].v;
const names = list => list.map(f => `${f.bucket_id}:${f.name}`).sort();

// Only the two buckets, only without a row in the bucket's own table, only
// older than a day. A receipt's key in contract-files is no row there.
assert.deepEqual(names(await orphans()),
  ['contract-files:c/orphan.pdf', 'contract-files:r/kept.jpg', 'travel-receipts:r/orphan.jpg']);
assert.equal((await orphans(1)).length, 1);
assert.equal((await orphans(0)).length, 1, 'at least one');

// The worker is started only when there is something, and only configured.
const invoke = async () => (await db.query('select internal.invoke_storage_cleanup_worker() v')).rows[0].v;
assert.equal(await invoke(), null, 'no vault secrets');
await db.exec(`insert into vault.decrypted_secrets values ('project_url','https://p.example/'),('support_email_worker_token','tok')`);
assert.equal(await invoke(), 7);
const call = (await db.query('select * from net.calls')).rows[0];
assert.equal(call.url, 'https://p.example/functions/v1/storage-cleanup-worker');
assert.equal(call.headers['x-teamzone-worker-token'], 'tok');
await db.exec(`delete from storage.objects where name in ('c/orphan.pdf','r/orphan.jpg','r/kept.jpg') and bucket_id<>'activity-files'
 and not (bucket_id='travel-receipts' and name='r/kept.jpg')`);
assert.deepEqual(await orphans(), []);
assert.equal(await invoke(), null, 'nothing left: not started');

// Not for the app's users.
const denied = async role => {
  await db.exec(`set role ${role}`);
  try { await db.query('select api.orphan_storage_files(1)'); return false; }
  catch (e) { return /permission denied/.test(e.message); }
  finally { await db.exec('reset role'); }
};
await db.exec('grant usage on schema api, internal to anon, authenticated, service_role');
assert.equal(await denied('authenticated'), true);
assert.equal(await denied('anon'), true);
console.log('storage_file_cleanup: ok');
