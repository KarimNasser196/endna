-- Production addresses, GPS snapshots, delivery zones, and account deletion requests.

create table if not exists public.customer_addresses (
  id uuid primary key default gen_random_uuid(),
  customer_id uuid not null references public.profiles(id) on delete cascade,
  label text not null check (length(trim(label)) between 2 and 60),
  recipient_name text not null check (length(trim(recipient_name)) between 2 and 120),
  phone text not null check (phone ~ '^01[0125][0-9]{8}$'),
  area_name text not null default 'إنشاص الرمل' check (length(trim(area_name)) between 2 and 120),
  address text not null check (length(trim(address)) between 5 and 500),
  landmark text,
  delivery_note text,
  latitude double precision check (latitude is null or latitude between -90 and 90),
  longitude double precision check (longitude is null or longitude between -180 and 180),
  is_default boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check ((latitude is null) = (longitude is null))
);
create unique index if not exists customer_addresses_one_default
  on public.customer_addresses(customer_id) where is_default;
create index if not exists customer_addresses_customer_idx
  on public.customer_addresses(customer_id, is_default desc, updated_at desc);

create table if not exists public.restaurant_delivery_zones (
  id uuid primary key default gen_random_uuid(),
  restaurant_id uuid not null references public.restaurants(id) on delete cascade,
  area_name text not null check (length(trim(area_name)) between 2 and 120),
  delivery_fee_piasters bigint not null check (delivery_fee_piasters >= 0),
  minimum_order_piasters bigint not null default 0 check (minimum_order_piasters >= 0),
  estimated_minutes_min integer not null default 30 check (estimated_minutes_min between 5 and 240),
  estimated_minutes_max integer not null default 45 check (estimated_minutes_max between 5 and 300),
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (restaurant_id, area_name),
  check (estimated_minutes_max >= estimated_minutes_min)
);

alter table public.restaurants
  add column if not exists latitude double precision,
  add column if not exists longitude double precision;
alter table public.orders
  add column if not exists delivery_area text,
  add column if not exists delivery_latitude double precision,
  add column if not exists delivery_longitude double precision;

insert into public.restaurant_delivery_zones(
  restaurant_id, area_name, delivery_fee_piasters, minimum_order_piasters,
  estimated_minutes_min, estimated_minutes_max
)
select id, 'إنشاص الرمل', delivery_fee_piasters, minimum_order_piasters,
       estimated_min_minutes, estimated_max_minutes
from public.restaurants
on conflict (restaurant_id, area_name) do nothing;

create table if not exists public.account_deletion_requests (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  reason text,
  status text not null default 'pending' check (status in ('pending','completed','rejected')),
  created_at timestamptz not null default now(),
  reviewed_at timestamptz,
  reviewed_by uuid references public.profiles(id) on delete set null
);
create unique index if not exists account_deletion_one_pending
  on public.account_deletion_requests(user_id) where status = 'pending';

alter table public.customer_addresses enable row level security;
alter table public.restaurant_delivery_zones enable row level security;
alter table public.account_deletion_requests enable row level security;

drop policy if exists customer_addresses_own on public.customer_addresses;
create policy customer_addresses_own on public.customer_addresses
  for all to authenticated
  using (customer_id = auth.uid() or private.is_admin())
  with check (customer_id = auth.uid() or private.is_admin());

drop policy if exists delivery_zones_public_read on public.restaurant_delivery_zones;
create policy delivery_zones_public_read on public.restaurant_delivery_zones
  for select to anon, authenticated
  using (is_active or private.is_admin() or private.owns_restaurant(restaurant_id));
drop policy if exists delivery_zones_manage on public.restaurant_delivery_zones;
create policy delivery_zones_manage on public.restaurant_delivery_zones
  for all to authenticated
  using (private.is_admin() or private.owns_restaurant(restaurant_id))
  with check (private.is_admin() or private.owns_restaurant(restaurant_id));

drop policy if exists deletion_requests_own_read on public.account_deletion_requests;
create policy deletion_requests_own_read on public.account_deletion_requests
  for select to authenticated
  using (user_id = auth.uid() or private.is_admin());

grant select, insert, update, delete on public.customer_addresses to authenticated;
grant select on public.restaurant_delivery_zones to anon, authenticated;
grant insert, update, delete on public.restaurant_delivery_zones to authenticated;
grant select on public.account_deletion_requests to authenticated;

create or replace function private.set_default_address()
returns trigger language plpgsql security definer set search_path = public, private as $$
begin
  if new.is_default then
    update public.customer_addresses
    set is_default = false
    where customer_id = new.customer_id and id <> new.id and is_default;
  end if;
  return new;
end;
$$;
drop trigger if exists customer_addresses_default_trigger on public.customer_addresses;
create trigger customer_addresses_default_trigger
before insert or update of is_default on public.customer_addresses
for each row execute function private.set_default_address();

create or replace function public.request_account_deletion(p_reason text default null)
returns public.account_deletion_requests
language plpgsql security definer set search_path = public, private as $$
declare v_profile public.profiles; v_request public.account_deletion_requests;
begin
  v_profile := private.require_profile(array['customer','restaurant_owner','admin']);
  insert into public.account_deletion_requests(user_id, reason)
  values (v_profile.id, nullif(trim(coalesce(p_reason,'')), ''))
  on conflict (user_id) where status = 'pending'
  do update set reason = excluded.reason
  returning * into v_request;
  return v_request;
end;
$$;
revoke all on function public.request_account_deletion(text) from public, anon;
grant execute on function public.request_account_deletion(text) to authenticated, service_role;

create or replace function public.create_order(
  p_restaurant_id uuid,
  p_items jsonb,
  p_customer_name text,
  p_customer_phone text,
  p_delivery_address text,
  p_landmark text,
  p_customer_note text,
  p_payment_method text,
  p_idempotency_key text,
  p_delivery_area text default null,
  p_delivery_latitude double precision default null,
  p_delivery_longitude double precision default null
)
returns public.orders
language plpgsql
security definer
set search_path = public, private
as $$
declare
  v_profile public.profiles;
  v_restaurant public.restaurants;
  v_wallet public.restaurant_commission_wallets;
  v_payment_method public.restaurant_payment_methods;
  v_existing public.orders;
  v_order public.orders;
  v_subtotal bigint;
  v_commission bigint;
  v_item_count integer;
  v_zone public.restaurant_delivery_zones;
  v_delivery_fee bigint;
  v_minimum_order bigint;
begin
  v_profile := private.require_profile(array['customer']);

  if p_payment_method not in ('cash', 'wallet') then
    raise exception 'INVALID_PAYMENT_METHOD' using errcode = '22023';
  end if;
  if p_customer_phone !~ '^01[0125][0-9]{8}$' then
    raise exception 'INVALID_PHONE' using errcode = '22023';
  end if;
  if jsonb_typeof(p_items) <> 'array' or jsonb_array_length(p_items) = 0 then
    raise exception 'EMPTY_CART' using errcode = '22023';
  end if;

  select * into v_existing
  from public.orders
  where customer_id = v_profile.id
    and idempotency_key = p_idempotency_key;
  if found then
    return v_existing;
  end if;

  select * into v_restaurant
  from public.restaurants
  where id = p_restaurant_id
  for share;

  if not found then
    raise exception 'RESTAURANT_NOT_FOUND' using errcode = 'P0002';
  end if;
  if v_restaurant.status <> 'approved' or not v_restaurant.is_open
     or not v_restaurant.accepts_orders then
    raise exception 'RESTAURANT_NOT_ACCEPTING_ORDERS' using errcode = '23514';
  end if;

  with requested as (
    select
      (item ->> 'menu_item_id')::uuid as menu_item_id,
      sum((item ->> 'quantity')::integer)::integer as quantity,
      nullif(trim(coalesce(item ->> 'note', '')), '') as note
    from jsonb_array_elements(p_items) item
    group by (item ->> 'menu_item_id')::uuid,
             nullif(trim(coalesce(item ->> 'note', '')), '')
  ), priced as (
    select
      r.quantity,
      case
        when mi.is_discount_approved
         and mi.sale_price_piasters is not null
         and (mi.sale_starts_at is null or mi.sale_starts_at <= now())
         and (mi.sale_ends_at is null or mi.sale_ends_at > now())
        then mi.sale_price_piasters
        else mi.price_piasters
      end as unit_price
    from requested r
    join public.menu_items mi
      on mi.id = r.menu_item_id
     and mi.restaurant_id = p_restaurant_id
     and mi.is_available
  )
  select count(*), coalesce(sum(unit_price * quantity), 0)
  into v_item_count, v_subtotal
  from priced;

  if v_item_count <> (
    select count(*)
    from (
      select 1
      from jsonb_array_elements(p_items) item
      group by (item ->> 'menu_item_id')::uuid,
               nullif(trim(coalesce(item ->> 'note', '')), '')
    ) grouped_items
  ) then
    raise exception 'ITEM_UNAVAILABLE_OR_INVALID' using errcode = '23514';
  end if;

  if exists (
    select 1 from jsonb_array_elements(p_items) item
    where (item ->> 'quantity')::integer not between 1 and 50
  ) then
    raise exception 'INVALID_QUANTITY' using errcode = '22023';
  end if;

  v_delivery_fee := v_restaurant.delivery_fee_piasters;
  v_minimum_order := v_restaurant.minimum_order_piasters;
  if nullif(trim(coalesce(p_delivery_area, '')), '') is not null then
    select * into v_zone
    from public.restaurant_delivery_zones z
    where z.restaurant_id = p_restaurant_id
      and z.is_active
      and lower(trim(z.area_name)) = lower(trim(p_delivery_area))
    limit 1;
    if not found then
      raise exception 'OUTSIDE_DELIVERY_AREA' using errcode = '23514';
    end if;
    v_delivery_fee := v_zone.delivery_fee_piasters;
    v_minimum_order := v_zone.minimum_order_piasters;
  end if;
  if (p_delivery_latitude is null) <> (p_delivery_longitude is null)
     or p_delivery_latitude not between -90 and 90
     or p_delivery_longitude not between -180 and 180 then
    raise exception 'INVALID_DELIVERY_LOCATION' using errcode = '22023';
  end if;

  if v_subtotal < v_minimum_order then
    raise exception 'MINIMUM_ORDER_NOT_MET' using errcode = '23514';
  end if;

  v_commission := ((v_subtotal * v_restaurant.commission_rate_bps) + 5000) / 10000;

  select * into v_wallet
  from public.restaurant_commission_wallets
  where restaurant_id = p_restaurant_id
  for share;

  if not found
     or v_wallet.available_balance_piasters - v_commission < -v_wallet.credit_limit_piasters then
    raise exception 'RESTAURANT_COMMISSION_BALANCE_LOW' using errcode = '23514';
  end if;

  if p_payment_method = 'wallet' then
    select * into v_payment_method
    from public.restaurant_payment_methods
    where restaurant_id = p_restaurant_id and is_active
    order by is_primary desc, created_at asc
    limit 1;

    if not found then
      raise exception 'RESTAURANT_WALLET_NOT_CONFIGURED' using errcode = '23514';
    end if;
  end if;

  insert into public.orders(
    customer_id, restaurant_id, idempotency_key, status, payment_method,
    payment_status, customer_name, customer_phone, delivery_address,
    landmark, customer_note, delivery_area, delivery_latitude,
    delivery_longitude, restaurant_name_snapshot,
    subtotal_piasters, delivery_fee_piasters, total_piasters,
    commission_rate_bps, commission_piasters, payment_deadline_at,
    restaurant_response_deadline_at
  ) values (
    v_profile.id, p_restaurant_id, p_idempotency_key, 'pending', p_payment_method,
    case when p_payment_method = 'wallet' then 'awaiting_payment' else 'cash_on_delivery' end,
    trim(p_customer_name), p_customer_phone, trim(p_delivery_address),
    nullif(trim(coalesce(p_landmark, '')), ''),
    nullif(trim(coalesce(p_customer_note, '')), ''),
    nullif(trim(coalesce(p_delivery_area, '')), ''),
    p_delivery_latitude, p_delivery_longitude,
    v_restaurant.name, v_subtotal, v_delivery_fee,
    v_subtotal + v_delivery_fee,
    v_restaurant.commission_rate_bps, v_commission,
    case when p_payment_method = 'wallet' then now() + interval '15 minutes' else null end,
    case when p_payment_method = 'cash' then now() + interval '10 minutes' else null end
  ) returning * into v_order;

  with requested as (
    select
      (item ->> 'menu_item_id')::uuid as menu_item_id,
      sum((item ->> 'quantity')::integer)::integer as quantity,
      nullif(trim(coalesce(item ->> 'note', '')), '') as note
    from jsonb_array_elements(p_items) item
    group by (item ->> 'menu_item_id')::uuid,
             nullif(trim(coalesce(item ->> 'note', '')), '')
  )
  insert into public.order_items(
    order_id, menu_item_id, item_name_snapshot,
    unit_price_piasters, quantity, line_total_piasters, note
  )
  select
    v_order.id,
    mi.id,
    mi.name,
    case
      when mi.is_discount_approved
       and mi.sale_price_piasters is not null
       and (mi.sale_starts_at is null or mi.sale_starts_at <= now())
       and (mi.sale_ends_at is null or mi.sale_ends_at > now())
      then mi.sale_price_piasters
      else mi.price_piasters
    end,
    r.quantity,
    (case
      when mi.is_discount_approved
       and mi.sale_price_piasters is not null
       and (mi.sale_starts_at is null or mi.sale_starts_at <= now())
       and (mi.sale_ends_at is null or mi.sale_ends_at > now())
      then mi.sale_price_piasters
      else mi.price_piasters
    end) * r.quantity,
    r.note
  from requested r
  join public.menu_items mi on mi.id = r.menu_item_id;

  insert into public.payments(
    order_id, restaurant_id, customer_id, method, status, amount_piasters,
    provider, destination_wallet_number, destination_account_name
  ) values (
    v_order.id, p_restaurant_id, v_profile.id, p_payment_method,
    v_order.payment_status, v_order.total_piasters,
    v_payment_method.provider, v_payment_method.wallet_number,
    v_payment_method.account_name
  );

  perform private.log_order_event(
    v_order, v_profile.id, 'customer', null, null, 'Order created'
  );
  perform private.notify_order_participants(
    v_order, 'order_created', 'طلب جديد',
    'وصل طلب جديد رقم ' || v_order.order_number,
    false, true, false
  );

  return v_order;
exception
  when unique_violation then
    select * into v_existing
    from public.orders
    where customer_id = auth.uid()
      and idempotency_key = p_idempotency_key;
    if found then
      return v_existing;
    end if;
    raise;
end;
$$;

drop function if exists public.create_order(uuid, jsonb, text, text, text, text, text, text, text);
revoke all on function public.create_order(uuid, jsonb, text, text, text, text, text, text, text, text, double precision, double precision) from public, anon;
grant execute on function public.create_order(uuid, jsonb, text, text, text, text, text, text, text, text, double precision, double precision) to authenticated, service_role;
