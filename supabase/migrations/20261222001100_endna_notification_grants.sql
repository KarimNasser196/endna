-- Edge Function uses the service role to resolve recipients/devices and to
-- deactivate invalid FCM tokens. RLS remains enabled for client roles.
grant select on public.profiles to service_role;
grant select, update on public.user_devices to service_role;
grant select, update on public.notification_outbox to service_role;
