-- Endna MVP schema
-- Money is always stored as integer piasters (1 EGP = 100 piasters).
-- Order status and payment status are intentionally separate.

create schema if not exists private;

create table public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  role text not null default 'customer'
    check (role in ('customer', 'restaurant_owner', 'admin')),
  full_name text not null default '',
  phone text check (phone is null or phone ~ '^01[0125][0-9]{8}$'),
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.restaurants (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references public.profiles(id) on delete restrict,
  name text not null check (length(trim(name)) between 2 and 120),
  slug text not null unique check (slug ~ '^[a-z0-9]+(?:-[a-z0-9]+)*$'),
  description text not null default '',
  category text not null default 'مطعم',
  phone text not null check (phone ~ '^01[0125][0-9]{8}$'),
  address text not null default '',
  image_path text,
  cover_image_path text,
  status text not null default 'pending'
    check (status in ('pending', 'approved', 'suspended', 'rejected')),
  is_open boolean not null default false,
  accepts_orders boolean not null default true,
  delivery_fee_piasters bigint not null default 0 check (delivery_fee_piasters >= 0),
  minimum_order_piasters bigint not null default 0 check (minimum_order_piasters >= 0),
  estimated_min_minutes integer not null default 30 check (estimated_min_minutes between 5 and 240),
  estimated_max_minutes integer not null default 45 check (estimated_max_minutes between 5 and 300),
  opening_time time,
  closing_time time,
  commission_rate_bps integer not null default 500 check (commission_rate_bps between 0 and 3000),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (estimated_max_minutes >= estimated_min_minutes)
);

create table public.restaurant_payment_methods (
  id uuid primary key default gen_random_uuid(),
  restaurant_id uuid not null references public.restaurants(id) on delete cascade,
  provider text not null check (provider in ('vodafone_cash', 'orange_cash', 'e_and_money', 'we_pay')),
  wallet_number text not null check (wallet_number ~ '^01[0125][0-9]{8}$'),
  account_name text not null check (length(trim(account_name)) between 2 and 120),
  is_active boolean not null default true,
  is_primary boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (restaurant_id, provider, wallet_number)
);

create unique index restaurant_one_primary_wallet
  on public.restaurant_payment_methods(restaurant_id)
  where is_primary and is_active;

create table public.menu_categories (
  id uuid primary key default gen_random_uuid(),
  restaurant_id uuid not null references public.restaurants(id) on delete cascade,
  name text not null check (length(trim(name)) between 1 and 80),
  sort_order integer not null default 0,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (restaurant_id, name)
);

create table public.menu_items (
  id uuid primary key default gen_random_uuid(),
  restaurant_id uuid not null references public.restaurants(id) on delete cascade,
  category_id uuid references public.menu_categories(id) on delete set null,
  name text not null check (length(trim(name)) between 1 and 140),
  description text not null default '',
  image_path text,
  price_piasters bigint not null check (price_piasters > 0),
  sale_price_piasters bigint check (sale_price_piasters is null or sale_price_piasters > 0),
  sale_starts_at timestamptz,
  sale_ends_at timestamptz,
  is_discount_approved boolean not null default false,
  is_available boolean not null default true,
  sort_order integer not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (sale_price_piasters is null or sale_price_piasters < price_piasters),
  check (sale_ends_at is null or sale_starts_at is null or sale_ends_at > sale_starts_at)
);

create table public.offers (
  id uuid primary key default gen_random_uuid(),
  restaurant_id uuid not null references public.restaurants(id) on delete cascade,
  title text not null check (length(trim(title)) between 2 and 140),
  description text not null default '',
  image_path text,
  status text not null default 'pending'
    check (status in ('pending', 'approved', 'rejected', 'expired')),
  starts_at timestamptz not null default now(),
  ends_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (ends_at is null or ends_at > starts_at)
);

create sequence public.order_number_seq start with 1001;

create table public.orders (
  id uuid primary key default gen_random_uuid(),
  order_number bigint not null unique default nextval('public.order_number_seq'),
  customer_id uuid not null references public.profiles(id) on delete restrict,
  restaurant_id uuid not null references public.restaurants(id) on delete restrict,
  idempotency_key text not null check (length(idempotency_key) between 8 and 128),
  status text not null default 'pending'
    check (status in ('pending', 'accepted', 'preparing', 'out_for_delivery', 'delivered', 'rejected', 'cancelled', 'expired', 'failed_delivery')),
  payment_method text not null check (payment_method in ('cash', 'wallet')),
  payment_status text not null
    check (payment_status in ('cash_on_delivery', 'awaiting_payment', 'payment_submitted', 'paid', 'payment_rejected', 'refund_pending', 'refunded', 'refund_disputed', 'collected', 'not_collected')),
  customer_name text not null check (length(trim(customer_name)) between 2 and 120),
  customer_phone text not null check (customer_phone ~ '^01[0125][0-9]{8}$'),
  delivery_address text not null check (length(trim(delivery_address)) between 5 and 500),
  landmark text,
  customer_note text,
  restaurant_name_snapshot text not null,
  subtotal_piasters bigint not null check (subtotal_piasters > 0),
  delivery_fee_piasters bigint not null check (delivery_fee_piasters >= 0),
  total_piasters bigint not null check (total_piasters > 0),
  commission_rate_bps integer not null check (commission_rate_bps between 0 and 3000),
  commission_piasters bigint not null check (commission_piasters >= 0),
  commission_state text not null default 'none'
    check (commission_state in ('none', 'held', 'captured', 'released', 'disputed')),
  reject_reason text,
  cancellation_reason text,
  failed_delivery_reason text,
  failed_delivery_fault text check (failed_delivery_fault is null or failed_delivery_fault in ('restaurant', 'customer', 'unknown')),
  needs_admin_review boolean not null default false,
  payment_deadline_at timestamptz,
  restaurant_response_deadline_at timestamptz,
  accepted_at timestamptz,
  delivered_at timestamptz,
  cancelled_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (customer_id, idempotency_key),
  check (total_piasters = subtotal_piasters + delivery_fee_piasters)
);

create table public.order_items (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null references public.orders(id) on delete cascade,
  menu_item_id uuid references public.menu_items(id) on delete set null,
  item_name_snapshot text not null,
  unit_price_piasters bigint not null check (unit_price_piasters > 0),
  quantity integer not null check (quantity between 1 and 50),
  line_total_piasters bigint not null check (line_total_piasters > 0),
  note text,
  created_at timestamptz not null default now(),
  check (line_total_piasters = unit_price_piasters * quantity)
);

create table public.order_status_logs (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null references public.orders(id) on delete cascade,
  actor_id uuid references public.profiles(id) on delete set null,
  actor_role text not null check (actor_role in ('customer', 'restaurant_owner', 'admin', 'system')),
  from_status text,
  to_status text not null,
  from_payment_status text,
  to_payment_status text,
  reason text,
  metadata jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);

create table public.payments (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null unique references public.orders(id) on delete cascade,
  restaurant_id uuid not null references public.restaurants(id) on delete restrict,
  customer_id uuid not null references public.profiles(id) on delete restrict,
  method text not null check (method in ('cash', 'wallet')),
  status text not null
    check (status in ('cash_on_delivery', 'awaiting_payment', 'payment_submitted', 'paid', 'payment_rejected', 'refund_pending', 'refunded', 'refund_disputed', 'collected', 'not_collected')),
  amount_piasters bigint not null check (amount_piasters > 0),
  provider text check (provider is null or provider in ('vodafone_cash', 'orange_cash', 'e_and_money', 'we_pay')),
  destination_wallet_number text check (destination_wallet_number is null or destination_wallet_number ~ '^01[0125][0-9]{8}$'),
  destination_account_name text,
  sender_wallet_number text check (sender_wallet_number is null or sender_wallet_number ~ '^01[0125][0-9]{8}$'),
  transaction_reference text,
  receipt_path text,
  receipt_sha256 text check (receipt_sha256 is null or receipt_sha256 ~ '^[a-f0-9]{64}$'),
  submitted_at timestamptz,
  verified_at timestamptz,
  verified_by uuid references public.profiles(id) on delete set null,
  rejection_reason text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create unique index payments_unique_transaction_reference
  on public.payments(restaurant_id, transaction_reference)
  where transaction_reference is not null and length(trim(transaction_reference)) > 0;

create unique index payments_unique_receipt_hash
  on public.payments(receipt_sha256)
  where receipt_sha256 is not null;

create table public.refunds (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null references public.orders(id) on delete cascade,
  payment_id uuid not null references public.payments(id) on delete cascade,
  restaurant_id uuid not null references public.restaurants(id) on delete restrict,
  customer_id uuid not null references public.profiles(id) on delete restrict,
  amount_piasters bigint not null check (amount_piasters > 0),
  destination_wallet_number text check (destination_wallet_number is null or destination_wallet_number ~ '^01[0125][0-9]{8}$'),
  status text not null default 'pending'
    check (status in ('pending', 'sent', 'confirmed', 'disputed', 'cancelled')),
  reason text not null,
  refund_reference text,
  sent_at timestamptz,
  confirmed_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create unique index refunds_one_open_per_order
  on public.refunds(order_id)
  where status in ('pending', 'sent', 'disputed');

create table public.restaurant_commission_wallets (
  restaurant_id uuid primary key references public.restaurants(id) on delete cascade,
  available_balance_piasters bigint not null default 0,
  held_balance_piasters bigint not null default 0 check (held_balance_piasters >= 0),
  credit_limit_piasters bigint not null default 5000 check (credit_limit_piasters >= 0),
  low_balance_threshold_piasters bigint not null default 5000 check (low_balance_threshold_piasters >= 0),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.commission_ledger (
  id uuid primary key default gen_random_uuid(),
  restaurant_id uuid not null references public.restaurants(id) on delete restrict,
  order_id uuid references public.orders(id) on delete restrict,
  topup_request_id uuid,
  entry_type text not null
    check (entry_type in ('topup', 'commission_hold', 'commission_capture', 'commission_release', 'manual_adjustment', 'correction')),
  available_delta_piasters bigint not null default 0,
  held_delta_piasters bigint not null default 0,
  available_after_piasters bigint not null,
  held_after_piasters bigint not null check (held_after_piasters >= 0),
  reason text,
  created_by uuid references public.profiles(id) on delete set null,
  created_at timestamptz not null default now(),
  check (available_delta_piasters <> 0 or held_delta_piasters <> 0)
);

create unique index commission_one_hold_per_order
  on public.commission_ledger(order_id) where entry_type = 'commission_hold';
create unique index commission_one_capture_per_order
  on public.commission_ledger(order_id) where entry_type = 'commission_capture';
create unique index commission_one_release_per_order
  on public.commission_ledger(order_id) where entry_type = 'commission_release';

create table public.topup_requests (
  id uuid primary key default gen_random_uuid(),
  restaurant_id uuid not null references public.restaurants(id) on delete cascade,
  requested_by uuid not null references public.profiles(id) on delete restrict,
  amount_piasters bigint not null check (amount_piasters > 0),
  method text not null check (method in ('wallet', 'cash')),
  provider text check (provider is null or provider in ('vodafone_cash', 'orange_cash', 'e_and_money', 'we_pay')),
  sender_wallet_number text check (sender_wallet_number is null or sender_wallet_number ~ '^01[0125][0-9]{8}$'),
  transaction_reference text,
  receipt_path text,
  status text not null default 'pending'
    check (status in ('pending', 'approved', 'rejected')),
  reviewed_by uuid references public.profiles(id) on delete set null,
  reviewed_at timestamptz,
  rejection_reason text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

alter table public.commission_ledger
  add constraint commission_ledger_topup_fk
  foreign key (topup_request_id) references public.topup_requests(id) on delete restrict;

create unique index topup_unique_transaction_reference
  on public.topup_requests(transaction_reference)
  where transaction_reference is not null and length(trim(transaction_reference)) > 0;

create table public.reviews (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null unique references public.orders(id) on delete cascade,
  customer_id uuid not null references public.profiles(id) on delete cascade,
  restaurant_id uuid not null references public.restaurants(id) on delete cascade,
  rating integer not null check (rating between 1 and 5),
  comment text,
  is_hidden boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.complaints (
  id uuid primary key default gen_random_uuid(),
  order_id uuid references public.orders(id) on delete set null,
  customer_id uuid not null references public.profiles(id) on delete cascade,
  restaurant_id uuid references public.restaurants(id) on delete set null,
  subject text not null check (length(trim(subject)) between 2 and 160),
  details text not null check (length(trim(details)) between 2 and 2000),
  status text not null default 'open' check (status in ('open', 'in_review', 'resolved', 'closed')),
  admin_note text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.user_devices (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  fcm_token text not null unique check (length(fcm_token) between 20 and 4096),
  platform text not null check (platform in ('android', 'ios', 'web')),
  app_role text not null check (app_role in ('customer', 'restaurant', 'admin')),
  is_active boolean not null default true,
  last_seen_at timestamptz not null default now(),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.notification_outbox (
  id uuid primary key default gen_random_uuid(),
  recipient_user_id uuid references public.profiles(id) on delete cascade,
  recipient_role text check (recipient_role is null or recipient_role in ('customer', 'restaurant_owner', 'admin')),
  restaurant_id uuid references public.restaurants(id) on delete cascade,
  order_id uuid references public.orders(id) on delete cascade,
  event_type text not null,
  title text not null,
  body text not null,
  data jsonb not null default '{}'::jsonb,
  status text not null default 'pending' check (status in ('pending', 'sent', 'failed', 'skipped')),
  attempts integer not null default 0 check (attempts >= 0),
  last_error text,
  sent_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (recipient_user_id is not null or recipient_role is not null)
);

create table public.audit_logs (
  id uuid primary key default gen_random_uuid(),
  actor_id uuid references public.profiles(id) on delete set null,
  action text not null,
  entity_type text not null,
  entity_id uuid,
  details jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);

create index restaurants_owner_idx on public.restaurants(owner_id);
create index restaurants_public_idx on public.restaurants(status, is_open, accepts_orders);
create index menu_items_restaurant_idx on public.menu_items(restaurant_id, is_available, sort_order);
create index offers_restaurant_idx on public.offers(restaurant_id, status, starts_at, ends_at);
create index orders_customer_created_idx on public.orders(customer_id, created_at desc);
create index orders_restaurant_status_idx on public.orders(restaurant_id, status, created_at desc);
create index orders_pending_deadline_idx on public.orders(status, restaurant_response_deadline_at)
  where status = 'pending';
create index order_items_order_idx on public.order_items(order_id);
create index order_logs_order_idx on public.order_status_logs(order_id, created_at);
create index payments_restaurant_status_idx on public.payments(restaurant_id, status, created_at desc);
create index refunds_restaurant_status_idx on public.refunds(restaurant_id, status, created_at desc);
create index ledger_restaurant_created_idx on public.commission_ledger(restaurant_id, created_at desc);
create index topups_status_created_idx on public.topup_requests(status, created_at desc);
create index reviews_restaurant_idx on public.reviews(restaurant_id, is_hidden, created_at desc);
create index devices_user_active_idx on public.user_devices(user_id, is_active);
create index outbox_pending_idx on public.notification_outbox(status, created_at)
  where status = 'pending';

create or replace function private.touch_updated_at()
returns trigger
language plpgsql
set search_path = public, private
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

do $$
declare
  table_name text;
begin
  foreach table_name in array array[
    'profiles', 'restaurants', 'restaurant_payment_methods', 'menu_categories',
    'menu_items', 'offers', 'orders', 'payments', 'refunds',
    'restaurant_commission_wallets', 'topup_requests', 'reviews',
    'complaints', 'user_devices', 'notification_outbox'
  ]
  loop
    execute format(
      'create trigger touch_%I_updated_at before update on public.%I for each row execute function private.touch_updated_at()',
      table_name, table_name
    );
  end loop;
end;
$$;

create or replace function private.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public, private
as $$
declare
  v_phone text := nullif(trim(coalesce(new.raw_user_meta_data ->> 'phone', '')), '');
begin
  if v_phone is not null and v_phone !~ '^01[0125][0-9]{8}$' then
    v_phone := null;
  end if;

  insert into public.profiles(id, role, full_name, phone)
  values (
    new.id,
    'customer',
    coalesce(nullif(trim(new.raw_user_meta_data ->> 'full_name'), ''), ''),
    v_phone
  )
  on conflict (id) do nothing;
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function private.handle_new_user();

create or replace function private.create_restaurant_wallet()
returns trigger
language plpgsql
security definer
set search_path = public, private
as $$
begin
  insert into public.restaurant_commission_wallets(restaurant_id)
  values (new.id)
  on conflict (restaurant_id) do nothing;
  return new;
end;
$$;

create trigger create_wallet_for_restaurant
  after insert on public.restaurants
  for each row execute function private.create_restaurant_wallet();

-- Storage buckets. Receipts are private; restaurant/menu images are public.
insert into storage.buckets(id, name, public, file_size_limit, allowed_mime_types)
values
  ('restaurant-images', 'restaurant-images', true, 2097152, array['image/jpeg', 'image/png', 'image/webp']),
  ('payment-receipts', 'payment-receipts', false, 5242880, array['image/jpeg', 'image/png', 'image/webp', 'application/pdf'])
on conflict (id) do update
set public = excluded.public,
    file_size_limit = excluded.file_size_limit,
    allowed_mime_types = excluded.allowed_mime_types;
