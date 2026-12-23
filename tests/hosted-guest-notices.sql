-- Only for the synthetic mobile pilot. Never run on production.
-- Uses a rolled-back subtransaction. No HTTP requests or dispatch.
do $test$
declare rid uuid; actor uuid; menu uuid; code uuid; req uuid:=gen_random_uuid();
 prev jsonb; latest jsonb; picked timestamp; day date:=(now() at time zone 'America/Santiago')::date+5;
begin
 if (select count(*) from auth.users)<>3 or exists(select from propina_private.turnia_mail_budget)
 or exists(select from propina_private.turnia_marketing_contacts) or exists(select from propina_private.turnia_booking_requests)
 then raise exception 'Unexpected fixture';end if;
 select r.id,r.owner_id,m.public_code into strict rid,actor,menu from public.propina_restaurants r
 join propina_private.turnia_menus m on r.id=m.restaurant_id where m.published is not null;
 begin
 perform set_config('request.jwt.claim.sub',actor::text,true);
 perform public.turnia_booking_hours_save(rid,true,(select jsonb_agg('[[720,1320]]'::jsonb) from generate_series(1,7)));
 update propina_private.turnia_booking_settings set requests_enabled=true,transactional_mail_enabled=true,
 privacy_url='https://example.test/privacy',captcha_site_key='synthetic-test-site-key' where restaurant_id=rid returning request_code into strict code;
 prev:=public.turnia_booking_guest_config(code)->'notice';
 picked:=(public.turnia_booking_guest_slots(code,day,2)->'slots'->>0)::timestamp;
 if picked is null or prev is null then raise exception 'Missing slots or notice'; end if;
 update propina_private.turnia_booking_settings set privacy_version='QA-2' where restaurant_id=rid;
 begin
  perform public.turnia_booking_guest_request(code,req,'QA','notice@example.test',2,picked,prev);
  raise exception 'booking accepted old notice';
 exception when sqlstate 'PT412' then null;end;
 latest:=public.turnia_booking_guest_config(code)->'notice';
 for i in 1..2 loop
 if public.turnia_booking_guest_request(code,req,'QA','notice@example.test',2,picked,latest) is not true then raise exception 'booking rejected';end if;
 end loop;
 if (select count(*) from propina_private.turnia_booking_requests where request_id=req and notice_snapshot=latest)<>1 then raise exception 'booking receipt';end if;
 update propina_private.turnia_marketing_settings set enabled=true,consent_version='QA23',privacy_url='https://example.test/a',captcha_site_key='synthetic-test-site-key' where restaurant_id=rid;
 prev:=public.turnia_marketing_config(menu)->'notice';
 if prev is null then raise exception 'missing marketing form';end if;
 update propina_private.turnia_marketing_settings set privacy_url='https://example.test/b' where restaurant_id=rid;
 begin
 perform public.turnia_marketing_request(menu,'QA','notice@example.test',null,null,true,'QA23',prev);
 raise exception 'marketing accepted old notice';
 exception when sqlstate 'PT412' then null;end;
 latest:=public.turnia_marketing_config(menu)->'notice';
 for i in 1..2 loop
 if public.turnia_marketing_request(menu,'QA','notice@example.test',null,null,true,'QA23',latest) is not true then raise exception 'signup rejected'; end if;
 end loop;
 if (select count(*) from propina_private.turnia_marketing_consent_events where notice_snapshot=latest)<>1 then raise exception 'marketing receipt'; end if;
 if (select count(*) from propina_private.turnia_marketing_confirmation_queue)<>1 or (select count(*) from propina_private.turnia_booking_mail_queue)<>1 then raise exception 'duplicate';end if;
 raise sqlstate 'Z9991' using message='undo';
 exception when sqlstate 'Z9991' then null;end;
 if exists(select from propina_private.turnia_marketing_contacts) or exists(select from propina_private.turnia_booking_requests) or exists(select from propina_private.turnia_booking_mail_queue) or exists(select from propina_private.turnia_marketing_confirmation_queue) then raise exception 'dirty';end if;
end;$test$;
select 'PASS' result;
