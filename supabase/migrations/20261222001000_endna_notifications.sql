-- Reliable notification outbox processing and automatic invocation.

create extension if not exists pg_net;
create extension if not exists pg_cron;

alter table public.notification_outbox
  add column if not exists next_attempt_at timestamptz not null default now(),
  add column if not exists locked_at timestamptz;

alter table public.notification_outbox
  drop constraint if exists notification_outbox_status_check;

alter table public.notification_outbox
  add constraint notification_outbox_status_check
  check (status in ('pending', 'processing', 'sent', 'failed', 'skipped'));

create index if not exists outbox_due_idx
  on public.notification_outbox(next_attempt_at, created_at)
  where status = 'pending';

create or replace function public.claim_notification_outbox(
  p_limit integer default 50
)
returns setof public.notification_outbox
language plpgsql
security definer
set search_path = public, private
as $$
begin
  -- Recover rows abandoned by a crashed/timed-out function invocation.
  update public.notification_outbox
  set status = 'pending',
      locked_at = null,
      next_attempt_at = now()
  where status = 'processing'
    and locked_at < now() - interval '5 minutes';

  return query
  update public.notification_outbox as outbox
  set status = 'processing',
      attempts = outbox.attempts + 1,
      locked_at = now()
  where outbox.id in (
    select candidate.id
    from public.notification_outbox as candidate
    where candidate.status = 'pending'
      and candidate.next_attempt_at <= now()
    order by candidate.created_at
    limit greatest(1, least(coalesce(p_limit, 50), 200))
    for update skip locked
  )
  returning outbox.*;
end;
$$;

create or replace function public.complete_notification_outbox(
  p_id uuid,
  p_status text,
  p_error text default null
)
returns public.notification_outbox
language plpgsql
security definer
set search_path = public, private
as $$
declare
  v_row public.notification_outbox;
begin
  if p_status not in ('sent', 'skipped', 'failed', 'pending') then
    raise exception 'INVALID_NOTIFICATION_STATUS';
  end if;

  update public.notification_outbox
  set status = case
        when p_status = 'failed' and attempts >= 5 then 'failed'
        when p_status = 'failed' then 'pending'
        else p_status
      end,
      last_error = p_error,
      sent_at = case when p_status = 'sent' then now() else sent_at end,
      locked_at = null,
      next_attempt_at = case
        when p_status = 'failed' and attempts < 5
          then now() + make_interval(secs => least(300, 15 * attempts * attempts))
        else next_attempt_at
      end
  where id = p_id
  returning * into v_row;

  if not found then
    raise exception 'NOTIFICATION_NOT_FOUND';
  end if;

  return v_row;
end;
$$;

revoke all on function public.claim_notification_outbox(integer)
  from public, anon, authenticated;
revoke all on function public.complete_notification_outbox(uuid, text, text)
  from public, anon, authenticated;
grant execute on function public.claim_notification_outbox(integer)
  to service_role;
grant execute on function public.complete_notification_outbox(uuid, text, text)
  to service_role;

create or replace function private.invoke_notification_sender()
returns void
language plpgsql
security definer
set search_path = public, private, vault, net
as $$
declare
  v_secret text;
  v_url text;
begin
  select decrypted_secret into v_secret
  from vault.decrypted_secrets
  where name = 'endna_notification_cron_secret'
  limit 1;

  select decrypted_secret into v_url
  from vault.decrypted_secrets
  where name = 'endna_notification_function_url'
  limit 1;

  if v_secret is null or v_url is null then
    return;
  end if;

  perform net.http_post(
    url := v_url,
    headers := jsonb_build_object(
      'Content-Type', 'application/json',
      'x-endna-cron-secret', v_secret
    ),
    body := jsonb_build_object('source', 'database'),
    timeout_milliseconds := 15000
  );
end;
$$;

revoke all on function private.invoke_notification_sender()
  from public, anon, authenticated;
grant execute on function private.invoke_notification_sender()
  to service_role;

create or replace function private.notification_outbox_inserted()
returns trigger
language plpgsql
security definer
set search_path = public, private
as $$
begin
  perform private.invoke_notification_sender();
  return new;
end;
$$;

drop trigger if exists notification_outbox_send_trigger
  on public.notification_outbox;
create trigger notification_outbox_send_trigger
after insert on public.notification_outbox
for each row execute function private.notification_outbox_inserted();

-- Retry/fallback processing and pending-order expiry every minute.
do $$
begin
  if exists (select 1 from cron.job where jobname = 'endna-notifications') then
    perform cron.unschedule('endna-notifications');
  end if;
  if exists (select 1 from cron.job where jobname = 'endna-expire-orders') then
    perform cron.unschedule('endna-expire-orders');
  end if;
end;
$$;

select cron.schedule(
  'endna-notifications',
  '* * * * *',
  $$select private.invoke_notification_sender();$$
);

select cron.schedule(
  'endna-expire-orders',
  '* * * * *',
  $$select public.expire_pending_orders();$$
);
