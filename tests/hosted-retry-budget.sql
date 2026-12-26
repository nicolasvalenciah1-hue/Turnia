-- Transient test only for the isolated fixtures created on 22 December.
-- The runner must verify the project ID before executing. The subtransaction
-- deliberately rolls back even on success. No dispatcher or provider runs.
do $test$
declare
  rid uuid; actor uuid; administrator uuid; room uuid; code uuid; target uuid:=gen_random_uuid();
  local_start timestamp:=(current_date+3)+time '15:00';
  usage jsonb;
begin
  select r.id,r.owner_id into strict rid,actor from public.propina_restaurants r
    join auth.users u on u.id=r.owner_id
    join propina_private.turnia_plan_evaluation g on g.restaurant_id=r.id and g.owner_id=u.id
    where r.name='QA local b' and u.email='turnia.qa22.owner_b@example.test' and g.until_at>now();
  select u.id into strict administrator from auth.users u join propina_private.turnia_notification_owner t on t.user_id=u.id
    where u.email='turnia.qa22.platform@example.test';
  if exists(select 1 from propina_private.turnia_mail_budget)
     or exists(select 1 from propina_private.turnia_mail_slots)
     or exists(select 1 from auth.users where email not like 'turnia.qa22.%@example.test' or email is null)
     or (select count(*) from auth.users)<>4 then raise exception 'Unexpected fixture'; end if;
  begin
    perform set_config('request.jwt.claim.sub',actor::text,true);
    room:=public.turnia_booking_room_save(rid,null,'Sala web QA',true);
    perform public.turnia_booking_table_save(rid,null,room,'M1',4,true);
    perform public.turnia_booking_hours_save(rid,true,(select jsonb_agg('[[720,1320]]'::jsonb) from generate_series(1,7)));
    update propina_private.turnia_booking_settings set requests_enabled=true,transactional_mail_enabled=true,
      privacy_url='https://example.test/privacy',captcha_site_key='synthetic-test-site-key'
      where restaurant_id=rid returning request_code into strict code;
    for i in 1..2 loop
      if public.turnia_booking_guest_request(code,target,'Visita','guest@example.test',2,local_start,public.turnia_booking_guest_config(code)->'notice') is not true then
        raise exception 'Identical request was lost'; end if;
    end loop;
    if public.turnia_booking_guest_request(code,target,'Visita','guest@example.test',2,local_start+interval '1 hour',public.turnia_booking_guest_config(code)->'notice') is not false then
      raise exception 'Changed time was accepted'; end if;
    if (select count(*) from propina_private.turnia_booking_requests q
        join propina_private.turnia_booking_mail_queue m on m.request_id=q.id and m.restaurant_id=q.restaurant_id
        where q.restaurant_id=rid and q.request_id=target and m.kind='verify' and q.status='pending')<>1 then
      raise exception 'Unexpected queue cardinality'; end if;
    if (public.turnia_booking_mail_claim(rid)->>'reason') is distinct from 'not_configured' then raise exception 'Unconfigured claim'; end if;
    insert into propina_private.turnia_mail_budget(per_minute,per_day,per_31_days,promo_per_day,booking_reserve_day)
      values(1,10,20,5,10);
    if (public.turnia_confirmation_claim()->>'reason') is distinct from 'budget' then raise exception 'Reservation quota'; end if;
    update propina_private.turnia_mail_budget set booking_reserve_day=0 where single_row;
    if public.turnia_booking_mail_claim(rid)->>'attempt_id' is null then raise exception 'Missing claim'; end if;
    if (public.turnia_confirmation_claim()->>'reason') is distinct from 'budget' then raise exception 'Shared quota'; end if;
    perform set_config('request.jwt.claim.sub',administrator::text,true);
    usage:=public.turnia_owner_mail_usage();
    if (usage @> '{"configured":true,"day":1,"bookings":1,"promo":0}'::jsonb) is not true then raise exception 'Bad counts'; end if;
    raise exception using errcode='Z0022',message='roll back QA';
  exception when sqlstate 'Z0022' then null;
  end;
  if exists(select 1 from propina_private.turnia_booking_requests where request_id=target)
     or exists(select 1 from propina_private.turnia_mail_budget)
     or exists(select 1 from propina_private.turnia_mail_slots) then raise exception 'Incomplete rollback'; end if;
end $test$;
select 'PASS guest request retry, changed time denied, one queued verification, shared quota and rollback' as result;
