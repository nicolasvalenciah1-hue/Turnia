-- SQL only. No mail is sent. Synthetic queue outcomes are rolled back.
do $test$
declare
  rid uuid; actor uuid; menu uuid; job jsonb; cid uuid; coupon jsonb;
  verify_hash text:=encode(extensions.gen_random_bytes(32),'hex');
  optout_hash text:=encode(extensions.gen_random_bytes(32),'hex');
begin
  select r.id,r.owner_id into strict rid,actor from public.propina_restaurants r
    join auth.users u on u.id=r.owner_id
    where r.name='QA local a' and u.email='turnia.qa22.owner_a@example.test';
  if exists(select 1 from propina_private.turnia_mail_budget)
     or exists(select 1 from propina_private.turnia_marketing_contacts)
     or exists(select 1 from auth.users where email not like 'turnia.qa22.%@example.test' or email is null)
     or (select count(*) from auth.users)<>4 then raise exception 'Unexpected fixture'; end if;
  begin
    perform set_config('request.jwt.claim.sub',actor::text,true);
    update propina_private.turnia_menus set published=draft,published_at=now()
      where restaurant_id=rid and published is null returning public_code into strict menu;
    update propina_private.turnia_marketing_settings set enabled=true,consent_version='qa22',
      coupons_enabled=true,privacy_url='https://example.test/privacy',captcha_site_key='synthetic-test-site-key'
      where restaurant_id=rid;
    if public.turnia_marketing_request(menu,'Visita','guest@example.test',2::smallint,28::smallint,false,'qa22',public.turnia_marketing_config(menu)->'notice') is not false then
      raise exception 'Missing consent'; end if;
    if public.turnia_marketing_request(menu,'Visita','guest@example.test',2::smallint,28::smallint,true,'obsolete',public.turnia_marketing_config(menu)->'notice') is not false then
      raise exception 'Stale consent'; end if;
    if public.turnia_marketing_request(menu,'Visita','guest@example.test',2::smallint,28::smallint,true,'qa22',public.turnia_marketing_config(menu)->'notice') is not true then
      raise exception 'Consent rejected'; end if;
    insert into propina_private.turnia_mail_budget(per_minute,per_day,per_31_days,promo_per_day) values(2,10,20,5);
    job:=public.turnia_confirmation_claim();
    cid:=(job->>'contact_id')::uuid;
    if cid is null or public.turnia_confirmation_prepare(cid,(job->>'attempt_id')::uuid,verify_hash,optout_hash) is not true then
      raise exception 'Missing confirmation'; end if;
    if public.turnia_confirmation_finish(cid,(job->>'attempt_id')::uuid,'accepted','synthetic-provider',null) is not true then
      raise exception 'Mock queue transition rejected'; end if;
    if public.turnia_marketing_consume(verify_hash,'confirm') is not true then raise exception 'Confirmation'; end if;
    coupon:=public.turnia_coupon_issue(rid,cid,'{"title":"QA 22","terms":"Test only","offer_key":"qa22","discount":10,"valid_days":2}'::jsonb);
    if (public.turnia_coupon_redeem(rid,coupon->>'code',10000)->>'status') is distinct from 'redeemed' then raise exception 'Redemption';end if;
    if (public.turnia_coupon_redeem(rid,coupon->>'code',10000)->>'status') is distinct from 'unavailable' then raise exception 'Repeated redemption';end if;
    if (select count(*) from propina_private.turnia_marketing_coupons where contact_id=cid and discount_amount=1000 and redeemed_at is not null)<>1 then raise exception 'Discount';end if;
    update propina_private.turnia_marketing_settings set enabled=false where restaurant_id=rid;
    if public.turnia_marketing_consume(optout_hash,'unsubscribe') is not true then raise exception 'Opt out';end if;
    if (select status from propina_private.turnia_marketing_contacts where id=cid) is distinct from 'unsubscribed' then raise exception 'Still subscribed';end if;
    raise exception using errcode='Z0022',message='roll back QA';
  exception when sqlstate 'Z0022' then null;
  end;
  if exists(select 1 from propina_private.turnia_marketing_contacts)
     or exists(select 1 from propina_private.turnia_mail_budget)
     or exists(select 1 from propina_private.turnia_mail_slots) then raise exception 'Incomplete rollback'; end if;
end $test$;
select 'PASS consent and version, synthetic confirmation, single redemption, 1000 CLP discount, unsubscribe and rollback' as result;
