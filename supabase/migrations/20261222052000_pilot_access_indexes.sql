-- Apply after plan_review_operations. No data rewrite or change to membership periods.
-- Both public endpoints are for authenticated interactive sessions. Private functions
-- validate the caller and retain their fixed empty search path.
alter function public.propina_membership_context() security invoker;
revoke all on function public.propina_membership_context() from public,anon,service_role;
grant execute on function public.propina_membership_context() to authenticated;

alter function public.turnia_owner_mail_usage() set schema propina_private;
create function public.turnia_owner_mail_usage() returns jsonb
language sql stable security invoker set search_path='' as $$
  select propina_private.turnia_owner_mail_usage()
$$;
revoke all on function public.turnia_owner_mail_usage(),propina_private.turnia_owner_mail_usage()
  from public,anon,authenticated,service_role;
grant execute on function public.turnia_owner_mail_usage(),propina_private.turnia_owner_mail_usage() to authenticated;

-- Cover user and composite foreign keys with one index per grant table.
create index turnia_booking_staff_by_user on propina_private.turnia_booking_staff(user_id,restaurant_id);
create index turnia_coupon_staff_by_user on propina_private.turnia_coupon_staff(user_id,restaurant_id);
create index turnia_booking_events_by_booking on propina_private.turnia_booking_events(restaurant_id,booking_id);
create index turnia_consent_by_contact on propina_private.turnia_marketing_consent_events(restaurant_id,contact_id);
create index turnia_confirmation_by_contact on propina_private.turnia_marketing_confirmation_queue(restaurant_id,contact_id);
notify pgrst,'reload schema';
