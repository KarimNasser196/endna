-- Endna Row Level Security and grants.
-- Financial/order writes are intentionally RPC-only; clients cannot update
-- orders, payments, refunds, wallets, or ledger rows directly.

create or replace function private.current_profile_role()
returns text
language sql
stable
security definer
set search_path = public, private
as $$
  select role from public.profiles where id = auth.uid() and is_active;
$$;

create or replace function private.is_admin()
returns boolean
language sql
stable
security definer
set search_path = public, private
as $$
  select coalesce(private.current_profile_role() = 'admin', false);
$$;

create or replace function private.owns_restaurant(p_restaurant_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public, private
as $$
  select exists (
    select 1
    from public.restaurants r
    join public.profiles p on p.id = r.owner_id
    where r.id = p_restaurant_id
      and r.owner_id = auth.uid()
      and p.is_active
      and p.role in ('restaurant_owner', 'admin')
  );
$$;

revoke all on schema private from public;
-- RLS policies call these three read-only helpers, so anon/authenticated need
-- execute permission. All other private functions remain service-role only.
grant usage on schema private to anon, authenticated, service_role;
revoke all on function private.current_profile_role() from public;
revoke all on function private.is_admin() from public;
revoke all on function private.owns_restaurant(uuid) from public;
grant execute on function private.current_profile_role() to anon, authenticated, service_role;
grant execute on function private.is_admin() to anon, authenticated, service_role;
grant execute on function private.owns_restaurant(uuid) to anon, authenticated, service_role;

alter table public.profiles enable row level security;
alter table public.restaurants enable row level security;
alter table public.restaurant_payment_methods enable row level security;
alter table public.menu_categories enable row level security;
alter table public.menu_items enable row level security;
alter table public.offers enable row level security;
alter table public.orders enable row level security;
alter table public.order_items enable row level security;
alter table public.order_status_logs enable row level security;
alter table public.payments enable row level security;
alter table public.refunds enable row level security;
alter table public.restaurant_commission_wallets enable row level security;
alter table public.commission_ledger enable row level security;
alter table public.topup_requests enable row level security;
alter table public.reviews enable row level security;
alter table public.complaints enable row level security;
alter table public.user_devices enable row level security;
alter table public.notification_outbox enable row level security;
alter table public.audit_logs enable row level security;

revoke all on all tables in schema public from anon, authenticated;
revoke all on sequence public.order_number_seq from anon, authenticated;

-- Profiles: users can read/update only safe fields on their own profile.
grant select on public.profiles to authenticated;
grant update(full_name, phone) on public.profiles to authenticated;
create policy profiles_select_own_or_admin on public.profiles
  for select to authenticated
  using (id = auth.uid() or private.is_admin());
create policy profiles_update_own_safe_fields on public.profiles
  for update to authenticated
  using (id = auth.uid() and is_active)
  with check (id = auth.uid() and is_active);

-- Public catalog.
grant select on public.restaurants, public.restaurant_payment_methods,
  public.menu_categories, public.menu_items, public.offers, public.reviews
  to anon, authenticated;

create policy restaurants_public_read on public.restaurants
  for select to anon, authenticated
  using (
    status = 'approved'
    or owner_id = auth.uid()
    or private.is_admin()
  );

grant insert, delete on public.restaurants to authenticated;
grant update(is_open) on public.restaurants to authenticated;
create policy restaurants_insert_owner_pending_or_admin on public.restaurants
  for insert to authenticated
  with check (
    private.is_admin()
    or (
      owner_id = auth.uid()
      and private.current_profile_role() = 'restaurant_owner'
      and status = 'pending'
      and is_open = false
    )
  );
create policy restaurants_update_open_owner_or_admin on public.restaurants
  for update to authenticated
  using (private.owns_restaurant(id) or private.is_admin())
  with check (private.owns_restaurant(id) or private.is_admin());
create policy restaurants_delete_admin on public.restaurants
  for delete to authenticated
  using (private.is_admin());

create policy payment_methods_public_read on public.restaurant_payment_methods
  for select to anon, authenticated
  using (
    (
      is_active and exists (
        select 1 from public.restaurants r
        where r.id = restaurant_id and r.status = 'approved'
      )
    )
    or private.owns_restaurant(restaurant_id)
    or private.is_admin()
  );
grant insert, update, delete on public.restaurant_payment_methods to authenticated;
create policy payment_methods_write_owner_or_admin on public.restaurant_payment_methods
  for all to authenticated
  using (private.owns_restaurant(restaurant_id) or private.is_admin())
  with check (private.owns_restaurant(restaurant_id) or private.is_admin());

create policy menu_categories_public_read on public.menu_categories
  for select to anon, authenticated
  using (
    (
      is_active and exists (
        select 1 from public.restaurants r
        where r.id = restaurant_id and r.status = 'approved'
      )
    )
    or private.owns_restaurant(restaurant_id)
    or private.is_admin()
  );
grant insert, update, delete on public.menu_categories to authenticated;
create policy menu_categories_write_owner_or_admin on public.menu_categories
  for all to authenticated
  using (private.owns_restaurant(restaurant_id) or private.is_admin())
  with check (private.owns_restaurant(restaurant_id) or private.is_admin());

create policy menu_items_public_read on public.menu_items
  for select to anon, authenticated
  using (
    exists (
      select 1 from public.restaurants r
      where r.id = restaurant_id and r.status = 'approved'
    )
    or private.owns_restaurant(restaurant_id)
    or private.is_admin()
  );
grant insert(
  restaurant_id, category_id, name, description, image_path,
  price_piasters, sale_price_piasters, sale_starts_at, sale_ends_at,
  is_available, sort_order
) on public.menu_items to authenticated;
grant update(
  category_id, name, description, image_path, price_piasters,
  sale_price_piasters, sale_starts_at, sale_ends_at, is_available, sort_order
) on public.menu_items to authenticated;
grant delete on public.menu_items to authenticated;
create policy menu_items_insert_owner_or_admin on public.menu_items
  for insert to authenticated
  with check (private.owns_restaurant(restaurant_id) or private.is_admin());
create policy menu_items_update_owner_or_admin on public.menu_items
  for update to authenticated
  using (private.owns_restaurant(restaurant_id) or private.is_admin())
  with check (private.owns_restaurant(restaurant_id) or private.is_admin());
create policy menu_items_delete_owner_or_admin on public.menu_items
  for delete to authenticated
  using (private.owns_restaurant(restaurant_id) or private.is_admin());

create policy offers_public_read on public.offers
  for select to anon, authenticated
  using (
    (
      status = 'approved'
      and starts_at <= now()
      and (ends_at is null or ends_at > now())
      and exists (
        select 1 from public.restaurants r
        where r.id = restaurant_id and r.status = 'approved'
      )
    )
    or private.owns_restaurant(restaurant_id)
    or private.is_admin()
  );
grant insert(restaurant_id, title, description, image_path, starts_at, ends_at)
  on public.offers to authenticated;
grant update(title, description, image_path, starts_at, ends_at)
  on public.offers to authenticated;
grant delete on public.offers to authenticated;
create policy offers_insert_owner_pending_or_admin on public.offers
  for insert to authenticated
  with check (
    private.is_admin()
    or (private.owns_restaurant(restaurant_id) and status = 'pending')
  );
create policy offers_update_owner_or_admin on public.offers
  for update to authenticated
  using (
    private.is_admin()
    or (private.owns_restaurant(restaurant_id) and status in ('pending', 'rejected'))
  )
  with check (
    private.is_admin()
    or (private.owns_restaurant(restaurant_id) and status in ('pending', 'rejected'))
  );
create policy offers_delete_owner_or_admin on public.offers
  for delete to authenticated
  using (private.owns_restaurant(restaurant_id) or private.is_admin());

-- Orders and financial records are read-only to clients. RPCs perform writes.
grant select on public.orders, public.order_items, public.order_status_logs,
  public.payments, public.refunds, public.restaurant_commission_wallets,
  public.commission_ledger, public.topup_requests
  to authenticated;

create policy orders_select_participant_or_admin on public.orders
  for select to authenticated
  using (
    customer_id = auth.uid()
    or private.owns_restaurant(restaurant_id)
    or private.is_admin()
  );

create policy order_items_select_participant_or_admin on public.order_items
  for select to authenticated
  using (exists (
    select 1 from public.orders o
    where o.id = order_id
      and (
        o.customer_id = auth.uid()
        or private.owns_restaurant(o.restaurant_id)
        or private.is_admin()
      )
  ));

create policy order_logs_select_participant_or_admin on public.order_status_logs
  for select to authenticated
  using (exists (
    select 1 from public.orders o
    where o.id = order_id
      and (
        o.customer_id = auth.uid()
        or private.owns_restaurant(o.restaurant_id)
        or private.is_admin()
      )
  ));

create policy payments_select_participant_or_admin on public.payments
  for select to authenticated
  using (
    customer_id = auth.uid()
    or private.owns_restaurant(restaurant_id)
    or private.is_admin()
  );

create policy refunds_select_participant_or_admin on public.refunds
  for select to authenticated
  using (
    customer_id = auth.uid()
    or private.owns_restaurant(restaurant_id)
    or private.is_admin()
  );

create policy commission_wallets_select_owner_or_admin
  on public.restaurant_commission_wallets
  for select to authenticated
  using (private.owns_restaurant(restaurant_id) or private.is_admin());

create policy commission_ledger_select_owner_or_admin on public.commission_ledger
  for select to authenticated
  using (private.owns_restaurant(restaurant_id) or private.is_admin());

create policy topups_select_owner_or_admin on public.topup_requests
  for select to authenticated
  using (private.owns_restaurant(restaurant_id) or private.is_admin());

-- Reviews and complaints.
create policy reviews_public_read on public.reviews
  for select to anon, authenticated
  using (not is_hidden or customer_id = auth.uid() or private.is_admin());
grant update(rating, comment, is_hidden) on public.reviews to authenticated;
create policy reviews_update_own_or_admin on public.reviews
  for update to authenticated
  using (customer_id = auth.uid() or private.is_admin())
  with check (customer_id = auth.uid() or private.is_admin());

grant select, insert on public.complaints to authenticated;
grant update(status, admin_note) on public.complaints to authenticated;
create policy complaints_select_own_or_admin on public.complaints
  for select to authenticated
  using (customer_id = auth.uid() or private.is_admin());
create policy complaints_insert_own on public.complaints
  for insert to authenticated
  with check (
    customer_id = auth.uid()
    and private.current_profile_role() = 'customer'
    and status = 'open'
    and admin_note is null
  );
create policy complaints_update_admin on public.complaints
  for update to authenticated
  using (private.is_admin())
  with check (private.is_admin());

-- Devices belong to the signed-in user.
grant select, insert, update, delete on public.user_devices to authenticated;
create policy devices_own on public.user_devices
  for all to authenticated
  using (user_id = auth.uid())
  with check (user_id = auth.uid());

-- Operational queues are admin-readable only; Edge Functions use service role.
grant select on public.notification_outbox, public.audit_logs to authenticated;
create policy outbox_select_admin on public.notification_outbox
  for select to authenticated using (private.is_admin());
create policy audit_select_admin on public.audit_logs
  for select to authenticated using (private.is_admin());

create or replace view public.restaurant_ratings
with (security_invoker = true)
as
select
  r.id as restaurant_id,
  coalesce(round(avg(rv.rating)::numeric, 2), 0)::numeric as average_rating,
  count(rv.id)::integer as rating_count
from public.restaurants r
left join public.reviews rv
  on rv.restaurant_id = r.id and not rv.is_hidden
group by r.id;

grant select on public.restaurant_ratings to anon, authenticated;

-- Storage policies.
-- restaurant-images paths: {restaurant_id}/{filename}
-- payment-receipts paths: {customer_id}/{order_id}/{filename}
-- topup receipt paths: topups/{restaurant_id}/{filename}
create policy restaurant_images_public_read on storage.objects
  for select to anon, authenticated
  using (bucket_id = 'restaurant-images');

create policy restaurant_images_write_owner_or_admin on storage.objects
  for insert to authenticated
  with check (
    bucket_id = 'restaurant-images'
    and (
      private.is_admin()
      or private.owns_restaurant(((storage.foldername(name))[1])::uuid)
    )
  );

create policy restaurant_images_update_owner_or_admin on storage.objects
  for update to authenticated
  using (
    bucket_id = 'restaurant-images'
    and (
      private.is_admin()
      or private.owns_restaurant(((storage.foldername(name))[1])::uuid)
    )
  )
  with check (
    bucket_id = 'restaurant-images'
    and (
      private.is_admin()
      or private.owns_restaurant(((storage.foldername(name))[1])::uuid)
    )
  );

create policy restaurant_images_delete_owner_or_admin on storage.objects
  for delete to authenticated
  using (
    bucket_id = 'restaurant-images'
    and (
      private.is_admin()
      or private.owns_restaurant(((storage.foldername(name))[1])::uuid)
    )
  );

create policy payment_receipts_insert_customer_or_restaurant on storage.objects
  for insert to authenticated
  with check (
    bucket_id = 'payment-receipts'
    and (
      (storage.foldername(name))[1] = auth.uid()::text
      or (
        (storage.foldername(name))[1] = 'topups'
        and private.owns_restaurant(((storage.foldername(name))[2])::uuid)
      )
      or private.is_admin()
    )
  );

create policy payment_receipts_read_participant_or_admin on storage.objects
  for select to authenticated
  using (
    bucket_id = 'payment-receipts'
    and (
      (storage.foldername(name))[1] = auth.uid()::text
      or private.is_admin()
      or exists (
        select 1
        from public.payments p
        where p.receipt_path = storage.objects.name
          and private.owns_restaurant(p.restaurant_id)
      )
      or (
        (storage.foldername(name))[1] = 'topups'
        and private.owns_restaurant(((storage.foldername(name))[2])::uuid)
      )
    )
  );

create policy payment_receipts_delete_admin on storage.objects
  for delete to authenticated
  using (bucket_id = 'payment-receipts' and private.is_admin());

create or replace function private.reset_discount_approval()
returns trigger
language plpgsql
security definer
set search_path = public, private
as $$
begin
  if not private.is_admin()
     and (
       new.sale_price_piasters is distinct from old.sale_price_piasters
       or new.sale_starts_at is distinct from old.sale_starts_at
       or new.sale_ends_at is distinct from old.sale_ends_at
     ) then
    new.is_discount_approved := false;
  end if;
  return new;
end;
$$;

create trigger reset_menu_discount_approval
  before update on public.menu_items
  for each row execute function private.reset_discount_approval();

-- Realtime for order/payment/catalog/balance screens. RLS still applies.
do $$
declare
  table_name text;
begin
  foreach table_name in array array[
    'restaurants', 'menu_items', 'offers', 'orders', 'payments',
    'refunds', 'restaurant_commission_wallets', 'topup_requests'
  ]
  loop
    if not exists (
      select 1 from pg_publication_tables
      where pubname = 'supabase_realtime'
        and schemaname = 'public'
        and tablename = table_name
    ) then
      execute format('alter publication supabase_realtime add table public.%I', table_name);
    end if;
  end loop;
end;
$$;
