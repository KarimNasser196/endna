-- Endna transactional RPCs.
-- All money/order mutations go through these functions so prices, state
-- transitions, commission holds, captures, releases, and refunds stay atomic.

create or replace function private.require_profile(p_roles text[] default null)
returns public.profiles
language plpgsql
stable
security definer
set search_path = public, private
as $$
declare
  v_profile public.profiles;
begin
  if auth.uid() is null then
    raise exception 'AUTH_REQUIRED' using errcode = '28000';
  end if;

  select * into v_profile
  from public.profiles
  where id = auth.uid() and is_active;

  if not found then
    raise exception 'PROFILE_INACTIVE_OR_MISSING' using errcode = '28000';
  end if;

  if p_roles is not null and not (v_profile.role = any(p_roles)) then
    raise exception 'FORBIDDEN_ROLE' using errcode = '42501';
  end if;

  return v_profile;
end;
$$;

create or replace function private.log_order_event(
  p_order public.orders,
  p_actor_id uuid,
  p_actor_role text,
  p_from_status text,
  p_from_payment_status text,
  p_reason text default null,
  p_metadata jsonb default '{}'::jsonb
)
returns void
language plpgsql
security definer
set search_path = public, private
as $$
begin
  insert into public.order_status_logs(
    order_id, actor_id, actor_role, from_status, to_status,
    from_payment_status, to_payment_status, reason, metadata
  ) values (
    p_order.id, p_actor_id, p_actor_role, p_from_status, p_order.status,
    p_from_payment_status, p_order.payment_status, p_reason,
    coalesce(p_metadata, '{}'::jsonb)
  );
end;
$$;

create or replace function private.notify_order_participants(
  p_order public.orders,
  p_event_type text,
  p_title text,
  p_body text,
  p_notify_customer boolean default true,
  p_notify_restaurant boolean default true,
  p_notify_admin boolean default false
)
returns void
language plpgsql
security definer
set search_path = public, private
as $$
declare
  v_owner_id uuid;
  v_data jsonb := jsonb_build_object(
    'order_id', p_order.id,
    'order_number', p_order.order_number,
    'restaurant_id', p_order.restaurant_id,
    'event_type', p_event_type
  );
begin
  if p_notify_customer then
    insert into public.notification_outbox(
      recipient_user_id, restaurant_id, order_id, event_type, title, body, data
    ) values (
      p_order.customer_id, p_order.restaurant_id, p_order.id,
      p_event_type, p_title, p_body, v_data
    );
  end if;

  if p_notify_restaurant then
    select owner_id into v_owner_id
    from public.restaurants where id = p_order.restaurant_id;

    insert into public.notification_outbox(
      recipient_user_id, restaurant_id, order_id, event_type, title, body, data
    ) values (
      v_owner_id, p_order.restaurant_id, p_order.id,
      p_event_type, p_title, p_body, v_data
    );
  end if;

  if p_notify_admin then
    insert into public.notification_outbox(
      recipient_role, restaurant_id, order_id, event_type, title, body, data
    ) values (
      'admin', p_order.restaurant_id, p_order.id,
      p_event_type, p_title, p_body, v_data
    );
  end if;
end;
$$;

create or replace function private.hold_commission(p_order public.orders)
returns public.orders
language plpgsql
security definer
set search_path = public, private
as $$
declare
  v_wallet public.restaurant_commission_wallets;
  v_order public.orders := p_order;
begin
  if v_order.commission_state = 'held' then
    return v_order;
  end if;
  if v_order.commission_state <> 'none' then
    raise exception 'COMMISSION_STATE_INVALID' using errcode = '23514';
  end if;

  select * into v_wallet
  from public.restaurant_commission_wallets
  where restaurant_id = v_order.restaurant_id
  for update;

  if not found then
    raise exception 'COMMISSION_WALLET_MISSING' using errcode = '23503';
  end if;

  if v_wallet.available_balance_piasters - v_order.commission_piasters
       < -v_wallet.credit_limit_piasters then
    raise exception 'INSUFFICIENT_COMMISSION_BALANCE' using errcode = '23514';
  end if;

  if v_order.commission_piasters > 0 then
    update public.restaurant_commission_wallets
    set available_balance_piasters = available_balance_piasters - v_order.commission_piasters,
        held_balance_piasters = held_balance_piasters + v_order.commission_piasters
    where restaurant_id = v_order.restaurant_id
    returning * into v_wallet;

    insert into public.commission_ledger(
      restaurant_id, order_id, entry_type,
      available_delta_piasters, held_delta_piasters,
      available_after_piasters, held_after_piasters, reason, created_by
    ) values (
      v_order.restaurant_id, v_order.id, 'commission_hold',
      -v_order.commission_piasters, v_order.commission_piasters,
      v_wallet.available_balance_piasters, v_wallet.held_balance_piasters,
      'Commission held on order acceptance', auth.uid()
    );
  end if;

  update public.orders
  set commission_state = 'held'
  where id = v_order.id
  returning * into v_order;

  return v_order;
end;
$$;

create or replace function private.capture_commission(p_order public.orders)
returns public.orders
language plpgsql
security definer
set search_path = public, private
as $$
declare
  v_wallet public.restaurant_commission_wallets;
  v_order public.orders := p_order;
begin
  if v_order.commission_state = 'captured' then
    return v_order;
  end if;
  if v_order.commission_state not in ('held', 'disputed') then
    raise exception 'COMMISSION_NOT_HELD' using errcode = '23514';
  end if;

  select * into v_wallet
  from public.restaurant_commission_wallets
  where restaurant_id = v_order.restaurant_id
  for update;

  if v_order.commission_piasters > 0 then
    if v_wallet.held_balance_piasters < v_order.commission_piasters then
      raise exception 'HELD_BALANCE_TOO_LOW' using errcode = '23514';
    end if;

    update public.restaurant_commission_wallets
    set held_balance_piasters = held_balance_piasters - v_order.commission_piasters
    where restaurant_id = v_order.restaurant_id
    returning * into v_wallet;

    insert into public.commission_ledger(
      restaurant_id, order_id, entry_type,
      available_delta_piasters, held_delta_piasters,
      available_after_piasters, held_after_piasters, reason, created_by
    ) values (
      v_order.restaurant_id, v_order.id, 'commission_capture',
      0, -v_order.commission_piasters,
      v_wallet.available_balance_piasters, v_wallet.held_balance_piasters,
      'Commission captured on delivery/resolution', auth.uid()
    );
  end if;

  update public.orders
  set commission_state = 'captured', needs_admin_review = false
  where id = v_order.id
  returning * into v_order;

  return v_order;
end;
$$;

create or replace function private.release_commission(p_order public.orders)
returns public.orders
language plpgsql
security definer
set search_path = public, private
as $$
declare
  v_wallet public.restaurant_commission_wallets;
  v_order public.orders := p_order;
begin
  if v_order.commission_state in ('none', 'released') then
    if v_order.commission_state = 'none' then
      update public.orders set commission_state = 'released'
      where id = v_order.id returning * into v_order;
    end if;
    return v_order;
  end if;
  if v_order.commission_state not in ('held', 'disputed') then
    raise exception 'COMMISSION_CANNOT_BE_RELEASED' using errcode = '23514';
  end if;

  select * into v_wallet
  from public.restaurant_commission_wallets
  where restaurant_id = v_order.restaurant_id
  for update;

  if v_order.commission_piasters > 0 then
    if v_wallet.held_balance_piasters < v_order.commission_piasters then
      raise exception 'HELD_BALANCE_TOO_LOW' using errcode = '23514';
    end if;

    update public.restaurant_commission_wallets
    set available_balance_piasters = available_balance_piasters + v_order.commission_piasters,
        held_balance_piasters = held_balance_piasters - v_order.commission_piasters
    where restaurant_id = v_order.restaurant_id
    returning * into v_wallet;

    insert into public.commission_ledger(
      restaurant_id, order_id, entry_type,
      available_delta_piasters, held_delta_piasters,
      available_after_piasters, held_after_piasters, reason, created_by
    ) values (
      v_order.restaurant_id, v_order.id, 'commission_release',
      v_order.commission_piasters, -v_order.commission_piasters,
      v_wallet.available_balance_piasters, v_wallet.held_balance_piasters,
      'Commission hold released', auth.uid()
    );
  end if;

  update public.orders
  set commission_state = 'released', needs_admin_review = false
  where id = v_order.id
  returning * into v_order;

  return v_order;
end;
$$;

create or replace function private.ensure_refund(
  p_order public.orders,
  p_reason text
)
returns public.refunds
language plpgsql
security definer
set search_path = public, private
as $$
declare
  v_payment public.payments;
  v_refund public.refunds;
begin
  select * into v_payment
  from public.payments where order_id = p_order.id for update;

  if not found or v_payment.method <> 'wallet' then
    return null;
  end if;

  select * into v_refund
  from public.refunds
  where order_id = p_order.id and status in ('pending', 'sent', 'disputed')
  order by created_at desc
  limit 1;

  if found then
    return v_refund;
  end if;

  insert into public.refunds(
    order_id, payment_id, restaurant_id, customer_id,
    amount_piasters, destination_wallet_number, reason
  ) values (
    p_order.id, v_payment.id, p_order.restaurant_id, p_order.customer_id,
    v_payment.amount_piasters, v_payment.sender_wallet_number, p_reason
  ) returning * into v_refund;

  update public.payments set status = 'refund_pending' where id = v_payment.id;
  update public.orders set payment_status = 'refund_pending' where id = p_order.id;

  return v_refund;
end;
$$;

create or replace function public.create_order(
  p_restaurant_id uuid,
  p_items jsonb,
  p_customer_name text,
  p_customer_phone text,
  p_delivery_address text,
  p_landmark text,
  p_customer_note text,
  p_payment_method text,
  p_idempotency_key text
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

  if v_subtotal < v_restaurant.minimum_order_piasters then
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
    landmark, customer_note, restaurant_name_snapshot,
    subtotal_piasters, delivery_fee_piasters, total_piasters,
    commission_rate_bps, commission_piasters, payment_deadline_at,
    restaurant_response_deadline_at
  ) values (
    v_profile.id, p_restaurant_id, p_idempotency_key, 'pending', p_payment_method,
    case when p_payment_method = 'wallet' then 'awaiting_payment' else 'cash_on_delivery' end,
    trim(p_customer_name), p_customer_phone, trim(p_delivery_address),
    nullif(trim(coalesce(p_landmark, '')), ''),
    nullif(trim(coalesce(p_customer_note, '')), ''),
    v_restaurant.name, v_subtotal, v_restaurant.delivery_fee_piasters,
    v_subtotal + v_restaurant.delivery_fee_piasters,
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

create or replace function public.submit_wallet_payment(
  p_order_id uuid,
  p_sender_wallet_number text,
  p_transaction_reference text default null,
  p_receipt_path text default null,
  p_receipt_sha256 text default null
)
returns public.orders
language plpgsql
security definer
set search_path = public, private
as $$
declare
  v_profile public.profiles;
  v_order public.orders;
  v_from_payment text;
begin
  v_profile := private.require_profile(array['customer']);

  if p_sender_wallet_number !~ '^01[0125][0-9]{8}$' then
    raise exception 'INVALID_SENDER_WALLET' using errcode = '22023';
  end if;

  select * into v_order from public.orders where id = p_order_id for update;
  if not found or v_order.customer_id <> v_profile.id then
    raise exception 'ORDER_NOT_FOUND' using errcode = 'P0002';
  end if;
  if v_order.payment_method <> 'wallet' or v_order.status <> 'pending'
     or v_order.payment_status not in ('awaiting_payment', 'payment_rejected') then
    raise exception 'PAYMENT_CANNOT_BE_SUBMITTED' using errcode = '23514';
  end if;
  if v_order.payment_deadline_at is not null and v_order.payment_deadline_at < now() then
    raise exception 'PAYMENT_DEADLINE_EXPIRED' using errcode = '23514';
  end if;

  v_from_payment := v_order.payment_status;

  update public.payments
  set status = 'payment_submitted',
      sender_wallet_number = p_sender_wallet_number,
      transaction_reference = nullif(trim(coalesce(p_transaction_reference, '')), ''),
      receipt_path = nullif(trim(coalesce(p_receipt_path, '')), ''),
      receipt_sha256 = nullif(lower(trim(coalesce(p_receipt_sha256, ''))), ''),
      submitted_at = now(),
      rejection_reason = null
  where order_id = p_order_id;

  update public.orders
  set payment_status = 'payment_submitted',
      restaurant_response_deadline_at = now() + interval '10 minutes'
  where id = p_order_id
  returning * into v_order;

  perform private.log_order_event(
    v_order, v_profile.id, 'customer', v_order.status, v_from_payment,
    'Wallet payment submitted'
  );
  perform private.notify_order_participants(
    v_order, 'payment_submitted', 'تحويل محتاج مراجعة',
    'العميل أكد تحويل طلب رقم ' || v_order.order_number,
    false, true, false
  );

  return v_order;
end;
$$;

create or replace function public.restaurant_review_wallet_payment(
  p_order_id uuid,
  p_decision text,
  p_reason text default null
)
returns public.orders
language plpgsql
security definer
set search_path = public, private
as $$
declare
  v_profile public.profiles;
  v_order public.orders;
  v_from_status text;
  v_from_payment text;
begin
  v_profile := private.require_profile(array['restaurant_owner', 'admin']);

  if p_decision not in ('confirm_and_accept', 'not_received', 'received_but_reject') then
    raise exception 'INVALID_PAYMENT_DECISION' using errcode = '22023';
  end if;

  select * into v_order from public.orders where id = p_order_id for update;
  if not found or not (private.owns_restaurant(v_order.restaurant_id) or v_profile.role = 'admin') then
    raise exception 'ORDER_NOT_FOUND' using errcode = 'P0002';
  end if;
  if v_order.status <> 'pending' or v_order.payment_method <> 'wallet'
     or v_order.payment_status <> 'payment_submitted' then
    raise exception 'PAYMENT_NOT_AWAITING_REVIEW' using errcode = '23514';
  end if;

  v_from_status := v_order.status;
  v_from_payment := v_order.payment_status;

  if p_decision = 'confirm_and_accept' then
    update public.payments
    set status = 'paid', verified_at = now(), verified_by = v_profile.id,
        rejection_reason = null
    where order_id = p_order_id;

    update public.orders
    set status = 'accepted', payment_status = 'paid', accepted_at = now()
    where id = p_order_id
    returning * into v_order;

    v_order := private.hold_commission(v_order);
  elsif p_decision = 'not_received' then
    update public.payments
    set status = 'payment_rejected', verified_at = now(),
        verified_by = v_profile.id,
        rejection_reason = coalesce(nullif(trim(p_reason), ''), 'Transfer not received')
    where order_id = p_order_id;

    update public.orders
    set payment_status = 'payment_rejected',
        payment_deadline_at = greatest(coalesce(payment_deadline_at, now()), now() + interval '10 minutes')
    where id = p_order_id
    returning * into v_order;
  else
    update public.payments
    set status = 'refund_pending', verified_at = now(),
        verified_by = v_profile.id,
        rejection_reason = coalesce(nullif(trim(p_reason), ''), 'Restaurant rejected after payment')
    where order_id = p_order_id;

    update public.orders
    set status = 'rejected', payment_status = 'refund_pending',
        reject_reason = coalesce(nullif(trim(p_reason), ''), 'Restaurant rejected after payment'),
        cancelled_at = now()
    where id = p_order_id
    returning * into v_order;

    perform private.ensure_refund(v_order, v_order.reject_reason);
    select * into v_order from public.orders where id = p_order_id;
  end if;

  perform private.log_order_event(
    v_order, v_profile.id, v_profile.role, v_from_status, v_from_payment, p_reason
  );
  perform private.notify_order_participants(
    v_order, 'payment_reviewed', 'تحديث دفع الطلب',
    'حالة طلب رقم ' || v_order.order_number || ' اتحدثت',
    true, false, p_decision = 'received_but_reject'
  );

  return v_order;
end;
$$;

create or replace function public.restaurant_accept_order(p_order_id uuid)
returns public.orders
language plpgsql
security definer
set search_path = public, private
as $$
declare
  v_profile public.profiles;
  v_order public.orders;
  v_from_status text;
begin
  v_profile := private.require_profile(array['restaurant_owner', 'admin']);

  select * into v_order from public.orders where id = p_order_id for update;
  if not found or not (private.owns_restaurant(v_order.restaurant_id) or v_profile.role = 'admin') then
    raise exception 'ORDER_NOT_FOUND' using errcode = 'P0002';
  end if;
  if v_order.status <> 'pending' then
    raise exception 'ORDER_NOT_PENDING' using errcode = '23514';
  end if;
  if v_order.payment_method = 'wallet' and v_order.payment_status <> 'paid' then
    raise exception 'WALLET_PAYMENT_NOT_CONFIRMED' using errcode = '23514';
  end if;

  v_from_status := v_order.status;
  update public.orders
  set status = 'accepted', accepted_at = now()
  where id = p_order_id
  returning * into v_order;

  v_order := private.hold_commission(v_order);

  perform private.log_order_event(
    v_order, v_profile.id, v_profile.role, v_from_status,
    v_order.payment_status, 'Order accepted'
  );
  perform private.notify_order_participants(
    v_order, 'order_accepted', 'المطعم قبل طلبك',
    'طلب رقم ' || v_order.order_number || ' اتقبل',
    true, false, false
  );

  return v_order;
end;
$$;

create or replace function public.restaurant_update_order_status(
  p_order_id uuid,
  p_new_status text,
  p_reason text default null,
  p_failed_delivery_fault text default null
)
returns public.orders
language plpgsql
security definer
set search_path = public, private
as $$
declare
  v_profile public.profiles;
  v_order public.orders;
  v_from_status text;
  v_from_payment text;
begin
  v_profile := private.require_profile(array['restaurant_owner', 'admin']);

  select * into v_order from public.orders where id = p_order_id for update;
  if not found or not (private.owns_restaurant(v_order.restaurant_id) or v_profile.role = 'admin') then
    raise exception 'ORDER_NOT_FOUND' using errcode = 'P0002';
  end if;

  v_from_status := v_order.status;
  v_from_payment := v_order.payment_status;

  if not (
    (v_order.status = 'accepted' and p_new_status in ('preparing', 'failed_delivery'))
    or (v_order.status = 'preparing' and p_new_status in ('out_for_delivery', 'failed_delivery'))
    or (v_order.status = 'out_for_delivery' and p_new_status in ('delivered', 'failed_delivery'))
  ) then
    raise exception 'INVALID_ORDER_TRANSITION' using errcode = '23514';
  end if;

  if p_new_status = 'delivered' then
    update public.orders
    set status = 'delivered', delivered_at = now(),
        payment_status = case
          when payment_method = 'cash' then 'collected'
          else 'paid'
        end
    where id = p_order_id
    returning * into v_order;

    update public.payments
    set status = v_order.payment_status
    where order_id = p_order_id;

    v_order := private.capture_commission(v_order);
  elsif p_new_status = 'failed_delivery' then
    if p_failed_delivery_fault not in ('restaurant', 'customer', 'unknown') then
      raise exception 'FAILED_DELIVERY_FAULT_REQUIRED' using errcode = '22023';
    end if;

    update public.orders
    set status = 'failed_delivery',
        failed_delivery_reason = coalesce(nullif(trim(p_reason), ''), 'Failed delivery'),
        failed_delivery_fault = p_failed_delivery_fault,
        needs_admin_review = p_failed_delivery_fault <> 'restaurant',
        commission_state = case
          when p_failed_delivery_fault = 'restaurant' then commission_state
          else 'disputed'
        end,
        payment_status = case
          when payment_method = 'cash' then 'not_collected'
          when p_failed_delivery_fault = 'restaurant' then 'refund_pending'
          else payment_status
        end
    where id = p_order_id
    returning * into v_order;

    if v_order.payment_method = 'cash' then
      update public.payments set status = 'not_collected' where order_id = p_order_id;
    end if;

    if p_failed_delivery_fault = 'restaurant' then
      v_order := private.release_commission(v_order);
      if v_order.payment_method = 'wallet' then
        perform private.ensure_refund(v_order, v_order.failed_delivery_reason);
        select * into v_order from public.orders where id = p_order_id;
      end if;
    end if;
  else
    update public.orders set status = p_new_status
    where id = p_order_id
    returning * into v_order;
  end if;

  perform private.log_order_event(
    v_order, v_profile.id, v_profile.role, v_from_status, v_from_payment, p_reason
  );
  perform private.notify_order_participants(
    v_order, 'order_status_changed', 'تحديث حالة الطلب',
    'طلب رقم ' || v_order.order_number || ' بقى: ' || v_order.status,
    true, false, v_order.needs_admin_review
  );

  return v_order;
end;
$$;

create or replace function public.customer_cancel_order(
  p_order_id uuid,
  p_reason text default null
)
returns public.orders
language plpgsql
security definer
set search_path = public, private
as $$
declare
  v_profile public.profiles;
  v_order public.orders;
  v_from_status text;
  v_from_payment text;
begin
  v_profile := private.require_profile(array['customer']);

  select * into v_order from public.orders where id = p_order_id for update;
  if not found or v_order.customer_id <> v_profile.id then
    raise exception 'ORDER_NOT_FOUND' using errcode = 'P0002';
  end if;
  if v_order.status <> 'pending' then
    raise exception 'ORDER_CANNOT_BE_CANCELLED' using errcode = '23514';
  end if;

  v_from_status := v_order.status;
  v_from_payment := v_order.payment_status;

  update public.orders
  set status = 'cancelled', cancelled_at = now(),
      cancellation_reason = coalesce(nullif(trim(p_reason), ''), 'Customer cancelled'),
      payment_status = case
        when payment_status in ('paid', 'payment_submitted') then 'refund_pending'
        else payment_status
      end
  where id = p_order_id
  returning * into v_order;

  if v_from_payment in ('paid', 'payment_submitted') then
    perform private.ensure_refund(v_order, v_order.cancellation_reason);
    select * into v_order from public.orders where id = p_order_id;
  end if;

  perform private.log_order_event(
    v_order, v_profile.id, 'customer', v_from_status, v_from_payment, p_reason
  );
  perform private.notify_order_participants(
    v_order, 'order_cancelled', 'العميل لغى الطلب',
    'طلب رقم ' || v_order.order_number || ' اتلغى',
    false, true, v_order.payment_status = 'refund_pending'
  );

  return v_order;
end;
$$;

create or replace function public.restaurant_reject_order(
  p_order_id uuid,
  p_reason text
)
returns public.orders
language plpgsql
security definer
set search_path = public, private
as $$
declare
  v_profile public.profiles;
  v_order public.orders;
  v_from_status text;
  v_from_payment text;
begin
  v_profile := private.require_profile(array['restaurant_owner', 'admin']);

  if length(trim(coalesce(p_reason, ''))) < 2 then
    raise exception 'REJECT_REASON_REQUIRED' using errcode = '22023';
  end if;

  select * into v_order from public.orders where id = p_order_id for update;
  if not found or not (private.owns_restaurant(v_order.restaurant_id) or v_profile.role = 'admin') then
    raise exception 'ORDER_NOT_FOUND' using errcode = 'P0002';
  end if;
  if v_order.status <> 'pending' then
    raise exception 'ORDER_NOT_PENDING' using errcode = '23514';
  end if;

  v_from_status := v_order.status;
  v_from_payment := v_order.payment_status;

  update public.orders
  set status = 'rejected', reject_reason = trim(p_reason), cancelled_at = now(),
      payment_status = case
        when payment_status in ('paid', 'payment_submitted') then 'refund_pending'
        else payment_status
      end
  where id = p_order_id
  returning * into v_order;

  if v_from_payment in ('paid', 'payment_submitted') then
    perform private.ensure_refund(v_order, p_reason);
    select * into v_order from public.orders where id = p_order_id;
  end if;

  perform private.log_order_event(
    v_order, v_profile.id, v_profile.role, v_from_status, v_from_payment, p_reason
  );
  perform private.notify_order_participants(
    v_order, 'order_rejected', 'المطعم رفض الطلب',
    'طلب رقم ' || v_order.order_number || ' اترفض: ' || trim(p_reason),
    true, false, v_order.payment_status = 'refund_pending'
  );

  return v_order;
end;
$$;

create or replace function public.restaurant_mark_refund_sent(
  p_refund_id uuid,
  p_refund_reference text
)
returns public.refunds
language plpgsql
security definer
set search_path = public, private
as $$
declare
  v_profile public.profiles;
  v_refund public.refunds;
  v_order public.orders;
begin
  v_profile := private.require_profile(array['restaurant_owner', 'admin']);

  if length(trim(coalesce(p_refund_reference, ''))) < 3 then
    raise exception 'REFUND_REFERENCE_REQUIRED' using errcode = '22023';
  end if;

  select * into v_refund from public.refunds where id = p_refund_id for update;
  if not found or not (private.owns_restaurant(v_refund.restaurant_id) or v_profile.role = 'admin') then
    raise exception 'REFUND_NOT_FOUND' using errcode = 'P0002';
  end if;
  if v_refund.status not in ('pending', 'disputed') then
    raise exception 'REFUND_NOT_PENDING' using errcode = '23514';
  end if;

  update public.refunds
  set status = 'sent', refund_reference = trim(p_refund_reference), sent_at = now()
  where id = p_refund_id
  returning * into v_refund;

  select * into v_order from public.orders where id = v_refund.order_id;
  perform private.notify_order_participants(
    v_order, 'refund_sent', 'المطعم بعت الاسترداد',
    'راجع محفظتك وأكد استلام استرداد طلب رقم ' || v_order.order_number,
    true, false, false
  );

  return v_refund;
end;
$$;

create or replace function public.customer_confirm_refund(
  p_refund_id uuid,
  p_received boolean
)
returns public.refunds
language plpgsql
security definer
set search_path = public, private
as $$
declare
  v_profile public.profiles;
  v_refund public.refunds;
  v_order public.orders;
begin
  v_profile := private.require_profile(array['customer']);

  select * into v_refund from public.refunds where id = p_refund_id for update;
  if not found or v_refund.customer_id <> v_profile.id then
    raise exception 'REFUND_NOT_FOUND' using errcode = 'P0002';
  end if;
  if v_refund.status <> 'sent' then
    raise exception 'REFUND_NOT_SENT' using errcode = '23514';
  end if;

  if p_received then
    update public.refunds
    set status = 'confirmed', confirmed_at = now()
    where id = p_refund_id
    returning * into v_refund;

    update public.payments set status = 'refunded' where id = v_refund.payment_id;
    update public.orders set payment_status = 'refunded' where id = v_refund.order_id;
  else
    update public.refunds set status = 'disputed'
    where id = p_refund_id
    returning * into v_refund;

    update public.payments set status = 'refund_disputed' where id = v_refund.payment_id;
    update public.orders
    set payment_status = 'refund_disputed', needs_admin_review = true
    where id = v_refund.order_id;
  end if;

  select * into v_order from public.orders where id = v_refund.order_id;
  perform private.notify_order_participants(
    v_order,
    case when p_received then 'refund_confirmed' else 'refund_disputed' end,
    case when p_received then 'الاسترداد اتأكد' else 'مشكلة في الاسترداد' end,
    'طلب رقم ' || v_order.order_number,
    false, true, not p_received
  );

  return v_refund;
end;
$$;

create or replace function public.request_commission_topup(
  p_restaurant_id uuid,
  p_amount_piasters bigint,
  p_method text,
  p_provider text default null,
  p_sender_wallet_number text default null,
  p_transaction_reference text default null,
  p_receipt_path text default null
)
returns public.topup_requests
language plpgsql
security definer
set search_path = public, private
as $$
declare
  v_profile public.profiles;
  v_topup public.topup_requests;
begin
  v_profile := private.require_profile(array['restaurant_owner', 'admin']);

  if not (private.owns_restaurant(p_restaurant_id) or v_profile.role = 'admin') then
    raise exception 'RESTAURANT_NOT_FOUND' using errcode = 'P0002';
  end if;
  if p_amount_piasters <= 0 or p_method not in ('wallet', 'cash') then
    raise exception 'INVALID_TOPUP' using errcode = '22023';
  end if;
  if p_method = 'wallet' and (
    p_provider is null
    or p_sender_wallet_number !~ '^01[0125][0-9]{8}$'
    or length(trim(coalesce(p_transaction_reference, ''))) < 3
  ) then
    raise exception 'WALLET_TOPUP_DETAILS_REQUIRED' using errcode = '22023';
  end if;

  insert into public.topup_requests(
    restaurant_id, requested_by, amount_piasters, method, provider,
    sender_wallet_number, transaction_reference, receipt_path
  ) values (
    p_restaurant_id, v_profile.id, p_amount_piasters, p_method, p_provider,
    p_sender_wallet_number,
    nullif(trim(coalesce(p_transaction_reference, '')), ''),
    nullif(trim(coalesce(p_receipt_path, '')), '')
  ) returning * into v_topup;

  insert into public.notification_outbox(
    recipient_role, restaurant_id, event_type, title, body, data
  ) values (
    'admin', p_restaurant_id, 'topup_requested', 'طلب شحن رصيد عمولة',
    'في طلب شحن جديد محتاج مراجعة',
    jsonb_build_object('topup_request_id', v_topup.id, 'restaurant_id', p_restaurant_id)
  );

  return v_topup;
end;
$$;

create or replace function public.admin_review_topup(
  p_topup_id uuid,
  p_approve boolean,
  p_rejection_reason text default null
)
returns public.topup_requests
language plpgsql
security definer
set search_path = public, private
as $$
declare
  v_profile public.profiles;
  v_topup public.topup_requests;
  v_wallet public.restaurant_commission_wallets;
  v_owner_id uuid;
begin
  v_profile := private.require_profile(array['admin']);

  select * into v_topup from public.topup_requests where id = p_topup_id for update;
  if not found then
    raise exception 'TOPUP_NOT_FOUND' using errcode = 'P0002';
  end if;
  if v_topup.status <> 'pending' then
    raise exception 'TOPUP_ALREADY_REVIEWED' using errcode = '23514';
  end if;

  if p_approve then
    select * into v_wallet
    from public.restaurant_commission_wallets
    where restaurant_id = v_topup.restaurant_id
    for update;

    update public.restaurant_commission_wallets
    set available_balance_piasters = available_balance_piasters + v_topup.amount_piasters
    where restaurant_id = v_topup.restaurant_id
    returning * into v_wallet;

    insert into public.commission_ledger(
      restaurant_id, topup_request_id, entry_type,
      available_delta_piasters, held_delta_piasters,
      available_after_piasters, held_after_piasters, reason, created_by
    ) values (
      v_topup.restaurant_id, v_topup.id, 'topup',
      v_topup.amount_piasters, 0,
      v_wallet.available_balance_piasters, v_wallet.held_balance_piasters,
      'Approved commission balance top-up', v_profile.id
    );

    update public.topup_requests
    set status = 'approved', reviewed_by = v_profile.id, reviewed_at = now(),
        rejection_reason = null
    where id = p_topup_id
    returning * into v_topup;
  else
    update public.topup_requests
    set status = 'rejected', reviewed_by = v_profile.id, reviewed_at = now(),
        rejection_reason = coalesce(nullif(trim(p_rejection_reason), ''), 'Top-up not verified')
    where id = p_topup_id
    returning * into v_topup;
  end if;

  select owner_id into v_owner_id from public.restaurants where id = v_topup.restaurant_id;
  insert into public.notification_outbox(
    recipient_user_id, restaurant_id, event_type, title, body, data
  ) values (
    v_owner_id, v_topup.restaurant_id, 'topup_reviewed', 'مراجعة شحن الرصيد',
    case when p_approve then 'تم اعتماد شحن رصيد العمولة' else 'تم رفض طلب شحن الرصيد' end,
    jsonb_build_object('topup_request_id', v_topup.id, 'restaurant_id', v_topup.restaurant_id)
  );

  insert into public.audit_logs(actor_id, action, entity_type, entity_id, details)
  values (
    v_profile.id,
    case when p_approve then 'topup_approved' else 'topup_rejected' end,
    'topup_request', v_topup.id,
    jsonb_build_object('amount_piasters', v_topup.amount_piasters)
  );

  return v_topup;
end;
$$;

create or replace function public.admin_adjust_commission_balance(
  p_restaurant_id uuid,
  p_amount_delta_piasters bigint,
  p_reason text
)
returns public.restaurant_commission_wallets
language plpgsql
security definer
set search_path = public, private
as $$
declare
  v_profile public.profiles;
  v_wallet public.restaurant_commission_wallets;
begin
  v_profile := private.require_profile(array['admin']);

  if p_amount_delta_piasters = 0 or length(trim(coalesce(p_reason, ''))) < 3 then
    raise exception 'ADJUSTMENT_AMOUNT_AND_REASON_REQUIRED' using errcode = '22023';
  end if;

  select * into v_wallet
  from public.restaurant_commission_wallets
  where restaurant_id = p_restaurant_id
  for update;
  if not found then
    raise exception 'COMMISSION_WALLET_NOT_FOUND' using errcode = 'P0002';
  end if;

  update public.restaurant_commission_wallets
  set available_balance_piasters = available_balance_piasters + p_amount_delta_piasters
  where restaurant_id = p_restaurant_id
  returning * into v_wallet;

  insert into public.commission_ledger(
    restaurant_id, entry_type, available_delta_piasters, held_delta_piasters,
    available_after_piasters, held_after_piasters, reason, created_by
  ) values (
    p_restaurant_id, 'manual_adjustment', p_amount_delta_piasters, 0,
    v_wallet.available_balance_piasters, v_wallet.held_balance_piasters,
    trim(p_reason), v_profile.id
  );

  insert into public.audit_logs(actor_id, action, entity_type, entity_id, details)
  values (
    v_profile.id, 'commission_balance_adjusted', 'restaurant', p_restaurant_id,
    jsonb_build_object('amount_delta_piasters', p_amount_delta_piasters, 'reason', trim(p_reason))
  );

  return v_wallet;
end;
$$;

create or replace function public.admin_resolve_failed_delivery(
  p_order_id uuid,
  p_capture_commission boolean,
  p_refund_customer boolean,
  p_reason text
)
returns public.orders
language plpgsql
security definer
set search_path = public, private
as $$
declare
  v_profile public.profiles;
  v_order public.orders;
begin
  v_profile := private.require_profile(array['admin']);

  select * into v_order from public.orders where id = p_order_id for update;
  if not found then
    raise exception 'ORDER_NOT_FOUND' using errcode = 'P0002';
  end if;
  if v_order.status <> 'failed_delivery' or v_order.commission_state not in ('held', 'disputed') then
    raise exception 'FAILED_DELIVERY_NOT_DISPUTED' using errcode = '23514';
  end if;

  if p_capture_commission then
    v_order := private.capture_commission(v_order);
  else
    v_order := private.release_commission(v_order);
  end if;

  if p_refund_customer and v_order.payment_method = 'wallet' then
    perform private.ensure_refund(v_order, coalesce(nullif(trim(p_reason), ''), 'Admin refund resolution'));
    select * into v_order from public.orders where id = p_order_id;
  end if;

  update public.orders set needs_admin_review = false
  where id = p_order_id returning * into v_order;

  insert into public.audit_logs(actor_id, action, entity_type, entity_id, details)
  values (
    v_profile.id, 'failed_delivery_resolved', 'order', p_order_id,
    jsonb_build_object(
      'capture_commission', p_capture_commission,
      'refund_customer', p_refund_customer,
      'reason', p_reason
    )
  );

  perform private.notify_order_participants(
    v_order, 'failed_delivery_resolved', 'تم حل مشكلة التوصيل',
    'طلب رقم ' || v_order.order_number, true, true, false
  );

  return v_order;
end;
$$;

create or replace function public.expire_pending_orders()
returns integer
language plpgsql
security definer
set search_path = public, private
as $$
declare
  v_order public.orders;
  v_count integer := 0;
  v_from_status text;
  v_from_payment text;
begin
  if auth.uid() is not null and not private.is_admin() then
    raise exception 'FORBIDDEN_ROLE' using errcode = '42501';
  end if;

  for v_order in
    select * from public.orders
    where status = 'pending'
      and (
        (payment_status in ('awaiting_payment', 'payment_rejected')
          and payment_deadline_at is not null and payment_deadline_at < now())
        or restaurant_response_deadline_at < now()
      )
    for update skip locked
  loop
    v_from_status := v_order.status;
    v_from_payment := v_order.payment_status;

    update public.orders
    set status = case
          when payment_status in ('awaiting_payment', 'payment_rejected')
               and payment_deadline_at < now()
          then 'expired'
          else 'cancelled'
        end,
        cancelled_at = now(),
        cancellation_reason = 'Expired without completion',
        payment_status = case
          when payment_status in ('paid', 'payment_submitted') then 'refund_pending'
          else payment_status
        end,
        needs_admin_review = payment_status in ('paid', 'payment_submitted')
    where id = v_order.id
    returning * into v_order;

    if v_from_payment in ('paid', 'payment_submitted') then
      perform private.ensure_refund(v_order, 'Order expired after payment submission');
      select * into v_order from public.orders where id = v_order.id;
    end if;

    perform private.log_order_event(
      v_order, auth.uid(),
      case when auth.uid() is null then 'system' else 'admin' end,
      v_from_status, v_from_payment, 'Pending order expired'
    );
    perform private.notify_order_participants(
      v_order, 'order_expired', 'الطلب انتهى',
      'طلب رقم ' || v_order.order_number || ' انتهت مهلته',
      true, true, v_order.needs_admin_review
    );
    v_count := v_count + 1;
  end loop;

  return v_count;
end;
$$;

create or replace function public.create_review(
  p_order_id uuid,
  p_rating integer,
  p_comment text default null
)
returns public.reviews
language plpgsql
security definer
set search_path = public, private
as $$
declare
  v_profile public.profiles;
  v_order public.orders;
  v_review public.reviews;
begin
  v_profile := private.require_profile(array['customer']);

  select * into v_order from public.orders where id = p_order_id;
  if not found or v_order.customer_id <> v_profile.id then
    raise exception 'ORDER_NOT_FOUND' using errcode = 'P0002';
  end if;
  if v_order.status <> 'delivered' then
    raise exception 'ORDER_NOT_DELIVERED' using errcode = '23514';
  end if;

  insert into public.reviews(order_id, customer_id, restaurant_id, rating, comment)
  values (
    p_order_id, v_profile.id, v_order.restaurant_id, p_rating,
    nullif(trim(coalesce(p_comment, '')), '')
  ) returning * into v_review;

  return v_review;
end;
$$;

create or replace function public.update_restaurant_settings(
  p_restaurant_id uuid,
  p_name text,
  p_description text,
  p_category text,
  p_phone text,
  p_address text,
  p_delivery_fee_piasters bigint,
  p_minimum_order_piasters bigint,
  p_estimated_min_minutes integer,
  p_estimated_max_minutes integer,
  p_is_open boolean,
  p_accepts_orders boolean
)
returns public.restaurants
language plpgsql
security definer
set search_path = public, private
as $$
declare
  v_profile public.profiles;
  v_restaurant public.restaurants;
begin
  v_profile := private.require_profile(array['restaurant_owner', 'admin']);

  if not (private.owns_restaurant(p_restaurant_id) or v_profile.role = 'admin') then
    raise exception 'RESTAURANT_NOT_FOUND' using errcode = 'P0002';
  end if;

  update public.restaurants
  set name = trim(p_name),
      description = coalesce(p_description, ''),
      category = coalesce(nullif(trim(p_category), ''), 'مطعم'),
      phone = p_phone,
      address = coalesce(p_address, ''),
      delivery_fee_piasters = p_delivery_fee_piasters,
      minimum_order_piasters = p_minimum_order_piasters,
      estimated_min_minutes = p_estimated_min_minutes,
      estimated_max_minutes = p_estimated_max_minutes,
      is_open = p_is_open,
      accepts_orders = p_accepts_orders
  where id = p_restaurant_id
  returning * into v_restaurant;

  return v_restaurant;
end;
$$;

create or replace function public.admin_set_restaurant_controls(
  p_restaurant_id uuid,
  p_status text,
  p_commission_rate_bps integer,
  p_credit_limit_piasters bigint,
  p_low_balance_threshold_piasters bigint
)
returns public.restaurants
language plpgsql
security definer
set search_path = public, private
as $$
declare
  v_profile public.profiles;
  v_restaurant public.restaurants;
begin
  v_profile := private.require_profile(array['admin']);

  update public.restaurants
  set status = p_status,
      commission_rate_bps = p_commission_rate_bps,
      is_open = case when p_status = 'approved' then is_open else false end,
      accepts_orders = case when p_status = 'approved' then accepts_orders else false end
  where id = p_restaurant_id
  returning * into v_restaurant;

  if not found then
    raise exception 'RESTAURANT_NOT_FOUND' using errcode = 'P0002';
  end if;

  update public.restaurant_commission_wallets
  set credit_limit_piasters = p_credit_limit_piasters,
      low_balance_threshold_piasters = p_low_balance_threshold_piasters
  where restaurant_id = p_restaurant_id;

  insert into public.audit_logs(actor_id, action, entity_type, entity_id, details)
  values (
    v_profile.id, 'restaurant_controls_updated', 'restaurant', p_restaurant_id,
    jsonb_build_object(
      'status', p_status,
      'commission_rate_bps', p_commission_rate_bps,
      'credit_limit_piasters', p_credit_limit_piasters
    )
  );

  return v_restaurant;
end;
$$;

create or replace function public.admin_review_offer(
  p_offer_id uuid,
  p_approve boolean
)
returns public.offers
language plpgsql
security definer
set search_path = public, private
as $$
declare
  v_offer public.offers;
begin
  perform private.require_profile(array['admin']);

  update public.offers
  set status = case when p_approve then 'approved' else 'rejected' end
  where id = p_offer_id
  returning * into v_offer;

  if not found then
    raise exception 'OFFER_NOT_FOUND' using errcode = 'P0002';
  end if;
  return v_offer;
end;
$$;

create or replace function public.admin_set_menu_discount_approval(
  p_menu_item_id uuid,
  p_approved boolean
)
returns public.menu_items
language plpgsql
security definer
set search_path = public, private
as $$
declare
  v_item public.menu_items;
begin
  perform private.require_profile(array['admin']);

  update public.menu_items
  set is_discount_approved = p_approved
  where id = p_menu_item_id
  returning * into v_item;

  if not found then
    raise exception 'MENU_ITEM_NOT_FOUND' using errcode = 'P0002';
  end if;
  return v_item;
end;
$$;

revoke all on all functions in schema private from public, anon, authenticated;
grant execute on all functions in schema private to service_role;
-- Restore the three read-only helpers used directly by RLS policies.
grant execute on function private.current_profile_role() to anon, authenticated;
grant execute on function private.is_admin() to anon, authenticated;
grant execute on function private.owns_restaurant(uuid) to anon, authenticated;

revoke all on function public.create_order(uuid, jsonb, text, text, text, text, text, text, text) from public, anon;
revoke all on function public.submit_wallet_payment(uuid, text, text, text, text) from public, anon;
revoke all on function public.restaurant_review_wallet_payment(uuid, text, text) from public, anon;
revoke all on function public.restaurant_accept_order(uuid) from public, anon;
revoke all on function public.restaurant_update_order_status(uuid, text, text, text) from public, anon;
revoke all on function public.customer_cancel_order(uuid, text) from public, anon;
revoke all on function public.restaurant_reject_order(uuid, text) from public, anon;
revoke all on function public.restaurant_mark_refund_sent(uuid, text) from public, anon;
revoke all on function public.customer_confirm_refund(uuid, boolean) from public, anon;
revoke all on function public.request_commission_topup(uuid, bigint, text, text, text, text, text) from public, anon;
revoke all on function public.admin_review_topup(uuid, boolean, text) from public, anon;
revoke all on function public.admin_adjust_commission_balance(uuid, bigint, text) from public, anon;
revoke all on function public.admin_resolve_failed_delivery(uuid, boolean, boolean, text) from public, anon;
revoke all on function public.expire_pending_orders() from public, anon;
revoke all on function public.create_review(uuid, integer, text) from public, anon;
revoke all on function public.update_restaurant_settings(uuid, text, text, text, text, text, bigint, bigint, integer, integer, boolean, boolean) from public, anon;
revoke all on function public.admin_set_restaurant_controls(uuid, text, integer, bigint, bigint) from public, anon;
revoke all on function public.admin_review_offer(uuid, boolean) from public, anon;
revoke all on function public.admin_set_menu_discount_approval(uuid, boolean) from public, anon;

grant execute on function public.create_order(uuid, jsonb, text, text, text, text, text, text, text) to authenticated, service_role;
grant execute on function public.submit_wallet_payment(uuid, text, text, text, text) to authenticated, service_role;
grant execute on function public.restaurant_review_wallet_payment(uuid, text, text) to authenticated, service_role;
grant execute on function public.restaurant_accept_order(uuid) to authenticated, service_role;
grant execute on function public.restaurant_update_order_status(uuid, text, text, text) to authenticated, service_role;
grant execute on function public.customer_cancel_order(uuid, text) to authenticated, service_role;
grant execute on function public.restaurant_reject_order(uuid, text) to authenticated, service_role;
grant execute on function public.restaurant_mark_refund_sent(uuid, text) to authenticated, service_role;
grant execute on function public.customer_confirm_refund(uuid, boolean) to authenticated, service_role;
grant execute on function public.request_commission_topup(uuid, bigint, text, text, text, text, text) to authenticated, service_role;
grant execute on function public.admin_review_topup(uuid, boolean, text) to authenticated, service_role;
grant execute on function public.admin_adjust_commission_balance(uuid, bigint, text) to authenticated, service_role;
grant execute on function public.admin_resolve_failed_delivery(uuid, boolean, boolean, text) to authenticated, service_role;
grant execute on function public.expire_pending_orders() to authenticated, service_role;
grant execute on function public.create_review(uuid, integer, text) to authenticated, service_role;
grant execute on function public.update_restaurant_settings(uuid, text, text, text, text, text, bigint, bigint, integer, integer, boolean, boolean) to authenticated, service_role;
grant execute on function public.admin_set_restaurant_controls(uuid, text, integer, bigint, bigint) to authenticated, service_role;
grant execute on function public.admin_review_offer(uuid, boolean) to authenticated, service_role;
grant execute on function public.admin_set_menu_discount_approval(uuid, boolean) to authenticated, service_role;
