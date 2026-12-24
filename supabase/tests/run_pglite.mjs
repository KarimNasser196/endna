import fs from 'node:fs';
import path from 'node:path';
import { PGlite } from '@electric-sql/pglite';

const root = process.cwd();
const db = new PGlite();

const stub = `
create role anon;
create role authenticated;
create role service_role;
create schema auth;
create schema storage;
create table auth.users (
  id uuid primary key,
  email text,
  raw_user_meta_data jsonb not null default '{}'::jsonb
);
create or replace function auth.uid() returns uuid
language sql stable as $$
  select nullif(current_setting('app.uid', true), '')::uuid
$$;
create table storage.buckets (
  id text primary key,
  name text not null,
  public boolean not null default false,
  file_size_limit bigint,
  allowed_mime_types text[]
);
create table storage.objects (
  id uuid primary key default gen_random_uuid(),
  bucket_id text not null,
  name text not null,
  owner uuid
);
alter table storage.objects enable row level security;
create or replace function storage.foldername(name text) returns text[]
language sql immutable as $$
  select string_to_array(regexp_replace(name, '/[^/]*$', ''), '/')
$$;
create publication supabase_realtime;
create schema vault;
create table vault.decrypted_secrets(name text, decrypted_secret text);
create schema net;
create or replace function net.http_post(url text, headers jsonb, body jsonb, timeout_milliseconds integer)
returns bigint language sql as $$ select 1::bigint $$;
create schema cron;
create table cron.job(jobid bigint generated always as identity, jobname text, schedule text, command text);
create or replace function cron.schedule(jobname text, schedule text, command text)
returns bigint language sql as $$ insert into cron.job(jobname,schedule,command) values(jobname,schedule,command) returning jobid $$;
create or replace function cron.unschedule(jobname text)
returns boolean language sql as $$ delete from cron.job where jobname=$1 returning true $$;
` ;

await db.exec(stub);

const migrationDir = path.join(root, 'supabase/migrations');
for (const file of fs.readdirSync(migrationDir).filter((name) => name.endsWith('.sql')).sort()) {
  const sql = fs.readFileSync(path.join(migrationDir, file), 'utf8')
    .replace(/create extension if not exists (pg_net|pg_cron);/g, '');
  await db.exec(sql);
  console.log(`migration ok: ${file}`);
}

const ids = {
  admin: '00000000-0000-4000-8000-000000000001',
  owner: '00000000-0000-4000-8000-000000000002',
  customer: '00000000-0000-4000-8000-000000000003',
};

await db.exec(`
insert into auth.users(id, email, raw_user_meta_data) values
  ('${ids.admin}', 'admin@example.com', '{"full_name":"Admin","phone":"01000000001"}'),
  ('${ids.owner}', 'owner@example.com', '{"full_name":"Owner","phone":"01000000002"}'),
  ('${ids.customer}', 'customer@example.com', '{"full_name":"Customer","phone":"01000000003"}');
update public.profiles set role='admin' where id='${ids.admin}';
update public.profiles set role='restaurant_owner' where id='${ids.owner}';
`);

const restaurant = (await db.query(`
insert into public.restaurants(
  owner_id, name, slug, phone, status, is_open, accepts_orders,
  delivery_fee_piasters, minimum_order_piasters, commission_rate_bps
) values (
  '${ids.owner}', 'Test Restaurant', 'test-restaurant', '01000000002',
  'approved', true, true, 2000, 5000, 500
) returning id
`)).rows[0];

await db.exec(`
insert into public.restaurant_payment_methods(
  restaurant_id, provider, wallet_number, account_name, is_primary
) values ('${restaurant.id}', 'vodafone_cash', '01000000002', 'Owner', true);
`);

const item = (await db.query(`
insert into public.menu_items(restaurant_id, name, price_piasters)
values ('${restaurant.id}', 'Meal', 20000)
returning id
`)).rows[0];

async function asUser(id, sql) {
  await db.exec(`select set_config('app.uid', '${id}', false)`);
  return db.query(sql);
}

const topup = (await asUser(ids.owner, `
select * from public.request_commission_topup(
  '${restaurant.id}', 10000, 'cash'
)
`)).rows[0];

await asUser(ids.admin, `select * from public.admin_review_topup('${topup.id}', true)`);

const order = (await asUser(ids.customer, `
select * from public.create_order(
  '${restaurant.id}',
  '[{"menu_item_id":"${item.id}","quantity":1}]'::jsonb,
  'Customer', '01000000003', 'Main street 1', null, null,
  'wallet', 'test-order-0001'
)
`)).rows[0];

if (Number(order.total_piasters) !== 22000 || Number(order.commission_piasters) !== 1000) {
  throw new Error(`Unexpected totals: ${JSON.stringify(order)}`);
}

await asUser(ids.customer, `
select * from public.submit_wallet_payment(
  '${order.id}', '01000000003', 'TXN-1'
)
`);
await asUser(ids.owner, `
select * from public.restaurant_review_wallet_payment(
  '${order.id}', 'confirm_and_accept'
)
`);

let wallet = (await db.query(`
select * from public.restaurant_commission_wallets
where restaurant_id='${restaurant.id}'
`)).rows[0];
if (Number(wallet.available_balance_piasters) !== 9000 || Number(wallet.held_balance_piasters) !== 1000) {
  throw new Error(`Hold failed: ${JSON.stringify(wallet)}`);
}

await asUser(ids.owner, `select * from public.restaurant_update_order_status('${order.id}', 'preparing')`);
await asUser(ids.owner, `select * from public.restaurant_update_order_status('${order.id}', 'out_for_delivery')`);
await asUser(ids.owner, `select * from public.restaurant_update_order_status('${order.id}', 'delivered')`);

wallet = (await db.query(`
select * from public.restaurant_commission_wallets
where restaurant_id='${restaurant.id}'
`)).rows[0];
if (Number(wallet.available_balance_piasters) !== 9000 || Number(wallet.held_balance_piasters) !== 0) {
  throw new Error(`Capture failed: ${JSON.stringify(wallet)}`);
}

const secondOrder = (await asUser(ids.customer, `
select * from public.create_order(
  '${restaurant.id}',
  '[{"menu_item_id":"${item.id}","quantity":1}]'::jsonb,
  'Customer', '01000000003', 'Main street 1', null, null,
  'cash', 'test-order-0002'
)
`)).rows[0];
await asUser(ids.owner, `select * from public.restaurant_accept_order('${secondOrder.id}')`);
await asUser(ids.owner, `
select * from public.restaurant_update_order_status(
  '${secondOrder.id}', 'preparing'
)
`);
await asUser(ids.owner, `
select * from public.restaurant_update_order_status(
  '${secondOrder.id}', 'failed_delivery', 'Restaurant issue', 'restaurant'
)
`);

wallet = (await db.query(`
select * from public.restaurant_commission_wallets
where restaurant_id='${restaurant.id}'
`)).rows[0];
if (Number(wallet.available_balance_piasters) !== 9000 || Number(wallet.held_balance_piasters) !== 0) {
  throw new Error(`Release failed: ${JSON.stringify(wallet)}`);
}


await db.exec(`
insert into public.restaurant_delivery_zones(
  restaurant_id, area_name, delivery_fee_piasters,
  minimum_order_piasters, estimated_minutes_min, estimated_minutes_max
) values ('${restaurant.id}', 'Inshas', 2000, 5000, 30, 45);
`);

async function expectError(promise, expected) {
  try {
    await promise;
  } catch (error) {
    if (!String(error.message).includes(expected)) throw error;
    return;
  }
  throw new Error(`Expected error containing ${expected}`);
}

await expectError(asUser(ids.customer, `
select * from public.create_order(
  '${restaurant.id}',
  '[{"menu_item_id":"${item.id}","quantity":1}]'::jsonb,
  'Customer', '01000000003', 'Main street 1', null, null,
  'wallet', 'test-order-no-area'
)
`), 'DELIVERY_AREA_REQUIRED');

const unverifiedOrder = (await asUser(ids.customer, `
select * from public.create_order(
  '${restaurant.id}',
  '[{"menu_item_id":"${item.id}","quantity":1}]'::jsonb,
  'Customer', '01000000003', 'Main street 1', null, null,
  'wallet', 'test-order-unverified', 'Inshas'
)
`)).rows[0];
await asUser(ids.customer, `
select * from public.submit_wallet_payment(
  '${unverifiedOrder.id}', '01000000003', 'FAKE-TXN'
)
`);
const cancelledUnverified = (await asUser(ids.customer, `
select * from public.customer_cancel_order('${unverifiedOrder.id}', 'Changed mind')
`)).rows[0];
let refundCount = (await db.query(`
select count(*)::int as count from public.refunds
where order_id='${unverifiedOrder.id}'
`)).rows[0].count;
if (cancelledUnverified.payment_status !== 'payment_verification_required' || refundCount !== 0) {
  throw new Error(`Unverified transfer created a refund: ${JSON.stringify(cancelledUnverified)} refunds=${refundCount}`);
}
const ownerSaysNotReceived = (await asUser(ids.owner, `
select * from public.resolve_unverified_wallet_payment(
  '${unverifiedOrder.id}', false, 'Not in wallet'
)
`)).rows[0];
refundCount = (await db.query(`
select count(*)::int as count from public.refunds
where order_id='${unverifiedOrder.id}'
`)).rows[0].count;
if (ownerSaysNotReceived.payment_status !== 'payment_rejected' ||
    ownerSaysNotReceived.needs_admin_review !== true || refundCount !== 0) {
  throw new Error(`Not-received resolution failed: ${JSON.stringify(ownerSaysNotReceived)}`);
}
const adminVerifiesReceived = (await asUser(ids.admin, `
select * from public.resolve_unverified_wallet_payment(
  '${unverifiedOrder.id}', true, 'Customer proof verified'
)
`)).rows[0];
refundCount = (await db.query(`
select count(*)::int as count from public.refunds
where order_id='${unverifiedOrder.id}'
`)).rows[0].count;
if (adminVerifiesReceived.payment_status !== 'refund_pending' || refundCount !== 1) {
  throw new Error(`Verified transfer did not create refund: ${JSON.stringify(adminVerifiesReceived)}`);
}

const retryPaymentOrder = (await asUser(ids.customer, `
select * from public.create_order(
  '${restaurant.id}',
  '[{"menu_item_id":"${item.id}","quantity":1}]'::jsonb,
  'Customer', '01000000003', 'Main street 1', null, null,
  'wallet', 'test-order-retry-payment', 'Inshas'
)
`)).rows[0];
await asUser(ids.customer, `
select * from public.submit_wallet_payment(
  '${retryPaymentOrder.id}', '01000000003', 'TXN-RETRY'
)
`);
await db.exec(`
update public.orders
set restaurant_response_deadline_at = now() - interval '1 minute'
where id='${retryPaymentOrder.id}';
`);
const retryState = (await asUser(ids.owner, `
select * from public.restaurant_review_wallet_payment(
  '${retryPaymentOrder.id}', 'not_received', 'Transfer not received'
)
`)).rows[0];
if (retryState.restaurant_response_deadline_at !== null) {
  throw new Error(`Retry payment kept restaurant deadline: ${JSON.stringify(retryState)}`);
}
await db.exec(`select set_config('app.uid', '', false)`);
await db.query(`select public.expire_pending_orders()`);
const retryAfterExpire = (await db.query(`
select status, payment_status from public.orders where id='${retryPaymentOrder.id}'
`)).rows[0];
if (retryAfterExpire.status !== 'pending' || retryAfterExpire.payment_status !== 'payment_rejected') {
  throw new Error(`Retry payment order expired early: ${JSON.stringify(retryAfterExpire)}`);
}

await asUser(ids.customer, `
select * from public.create_order(
  '${restaurant.id}',
  '[{"menu_item_id":"${item.id}","quantity":1}]'::jsonb,
  'Customer', '01000000003', 'Main street 1', null, null,
  'cash', 'test-order-active-2', 'Inshas'
)
`);
await expectError(asUser(ids.customer, `
select * from public.create_order(
  '${restaurant.id}',
  '[{"menu_item_id":"${item.id}","quantity":1}]'::jsonb,
  'Customer', '01000000003', 'Main street 1', null, null,
  'cash', 'test-order-active-3', 'Inshas'
)
`), 'TOO_MANY_ACTIVE_ORDERS');

const reviewPrivilege = (await db.query(`
select has_column_privilege(
  'authenticated', 'public.reviews', 'is_hidden', 'update'
) as can_update_hidden
`)).rows[0];
if (reviewPrivilege.can_update_hidden) {
  throw new Error('Authenticated users can still update reviews.is_hidden');
}

const counts = (await db.query(`
select
  (select count(*)::int from public.orders) as orders,
  (select count(*)::int from public.commission_ledger) as ledger_entries,
  (select count(*)::int from public.notification_outbox) as notifications
`)).rows[0];

console.log('functional checks ok:', counts);
await db.close();
