-- Security and reliability fixes from the 2026-12-24 production review.
-- An unverified wallet transfer must never create a refund obligation.

alter table public.orders drop constraint if exists orders_payment_status_check;
alter table public.orders add constraint orders_payment_status_check
  check (payment_status in (
    'cash_on_delivery', 'awaiting_payment', 'payment_submitted', 'paid',
    'payment_rejected', 'payment_verification_required', 'refund_pending',
    'refunded', 'refund_disputed', 'collected', 'not_collected'
  ));

alter table public.payments drop constraint if exists payments_status_check;
alter table public.payments add constraint payments_status_check
  check (status in (
    'cash_on_delivery', 'awaiting_payment', 'payment_submitted', 'paid',
    'payment_rejected', 'payment_verification_required', 'refund_pending',
    'refunded', 'refund_disputed', 'collected', 'not_collected'
  ));

-- Customers may edit their own rating/comment, never admin visibility.
revoke update(is_hidden) on public.reviews from authenticated;

create or replace function public.admin_set_review_hidden(
  p_review_id uuid,
  p_hidden boolean
)
returns public.reviews
language plpgsql
security definer
set search_path = public, private
as $$
declare
  v_review public.reviews;
begin
  perform private.require_profile(array['admin']);
  update public.reviews
  set is_hidden = p_hidden
  where id = p_review_id
  returning * into v_review;
  if not found then
    raise exception 'REVIEW_NOT_FOUND' using errcode = 'P0002';
  end if;
  return v_review;
end;
$$;

create or replace function public.resolve_unverified_wallet_payment(
  p_order_id uuid,
  p_received boolean,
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

  select * into v_order
  from public.orders
  where id = p_order_id
  for update;

  if not found
     or not (private.owns_restaurant(v_order.restaurant_id) or v_profile.role = 'admin') then
    raise exception 'ORDER_NOT_FOUND' using errcode = 'P0002';
  end if;

  if v_order.status not in ('cancelled', 'rejected', 'expired')
     or v_order.payment_method <> 'wallet'
     or not (
       v_order.payment_status = 'payment_verification_required'
       or (
         v_profile.role = 'admin'
         and v_order.needs_admin_review
         and v_order.payment_status = 'payment_rejected'
       )
     ) then
    raise exception 'PAYMENT_VERIFICATION_NOT_REQUIRED' using errcode = '23514';
  end if;

  v_from_status := v_order.status;
  v_from_payment := v_order.payment_status;

  if p_received then
    update public.payments
    set status = 'refund_pending',
        verified_at = now(),
        verified_by = v_profile.id,
        rejection_reason = coalesce(
          nullif(trim(p_reason), ''),
          'Transfer verified after order ended'
        )
    where order_id = p_order_id;

    update public.orders
    set payment_status = 'refund_pending',
        needs_admin_review = true
    where id = p_order_id
    returning * into v_order;

    perform private.ensure_refund(
      v_order,
      coalesce(nullif(trim(p_reason), ''), 'Verified wallet transfer requires refund')
    );
    select * into v_order from public.orders where id = p_order_id;
  else
    update public.payments
    set status = 'payment_rejected',
        verified_at = now(),
        verified_by = v_profile.id,
        rejection_reason = coalesce(
          nullif(trim(p_reason), ''),
          'Transfer was not received'
        )
    where order_id = p_order_id;

    update public.orders
    set payment_status = 'payment_rejected',
        needs_admin_review = v_profile.role <> 'admin'
    where id = p_order_id
    returning * into v_order;
  end if;

  perform private.log_order_event(
    v_order, v_profile.id, v_profile.role,
    v_from_status, v_from_payment, p_reason
  );
  perform private.notify_order_participants(
    v_order, 'payment_verification_resolved', 'تحديث التحقق من التحويل',
    'حالة تحويل طلب رقم ' || v_order.order_number || ' اتحدثت',
    true, false, v_order.needs_admin_review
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
        payment_deadline_at = now() + interval '10 minutes',
        restaurant_response_deadline_at = null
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
        when payment_status = 'paid' then 'refund_pending'
        when payment_status = 'payment_submitted' then 'payment_verification_required'
        else payment_status
      end
  where id = p_order_id
  returning * into v_order;

  if v_from_payment = 'paid' then
    perform private.ensure_refund(v_order, v_order.cancellation_reason);
    select * into v_order from public.orders where id = p_order_id;
  end if;

  perform private.log_order_event(
    v_order, v_profile.id, 'customer', v_from_status, v_from_payment, p_reason
  );
  perform private.notify_order_participants(
    v_order, 'order_cancelled', 'العميل لغى الطلب',
    'طلب رقم ' || v_order.order_number || ' اتلغى',
    false, true, v_order.payment_status in ('refund_pending', 'payment_verification_required')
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
        when payment_status = 'paid' then 'refund_pending'
        when payment_status = 'payment_submitted' then 'payment_verification_required'
        else payment_status
      end
  where id = p_order_id
  returning * into v_order;

  if v_from_payment = 'paid' then
    perform private.ensure_refund(v_order, p_reason);
    select * into v_order from public.orders where id = p_order_id;
  end if;

  perform private.log_order_event(
    v_order, v_profile.id, v_profile.role, v_from_status, v_from_payment, p_reason
  );
  perform private.notify_order_participants(
    v_order, 'order_rejected', 'المطعم رفض الطلب',
    'طلب رقم ' || v_order.order_number || ' اترفض: ' || trim(p_reason),
    true, false, v_order.payment_status in ('refund_pending', 'payment_verification_required')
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
          when payment_status = 'paid' then 'refund_pending'
          when payment_status = 'payment_submitted' then 'payment_verification_required'
          else payment_status
        end,
        needs_admin_review = payment_status in ('paid', 'payment_submitted')
    where id = v_order.id
    returning * into v_order;

    if v_from_payment = 'paid' then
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

  if (
    select count(*) from public.orders
    where customer_id = v_profile.id
      and status in ('pending', 'accepted', 'preparing', 'out_for_delivery')
  ) >= 2 then
    raise exception 'TOO_MANY_ACTIVE_ORDERS' using errcode = '23514';
  end if;

  v_delivery_fee := v_restaurant.delivery_fee_piasters;
  v_minimum_order := v_restaurant.minimum_order_piasters;
  if exists (
    select 1 from public.restaurant_delivery_zones z
    where z.restaurant_id = p_restaurant_id and z.is_active
  ) and nullif(trim(coalesce(p_delivery_area, '')), '') is null then
    raise exception 'DELIVERY_AREA_REQUIRED' using errcode = '23514';
  end if;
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

revoke all on function public.admin_set_review_hidden(uuid, boolean) from public, anon;
revoke all on function public.resolve_unverified_wallet_payment(uuid, boolean, text) from public, anon;
grant execute on function public.admin_set_review_hidden(uuid, boolean) to authenticated, service_role;
grant execute on function public.resolve_unverified_wallet_payment(uuid, boolean, text) to authenticated, service_role;
