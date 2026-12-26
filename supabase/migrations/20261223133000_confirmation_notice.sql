-- A click must still refer to the exact notice attached to this request.
-- Receipt timestamps and consent_requested_at both use transaction time.
-- Unsubscribing must work even with registration paused or a new policy.
CREATE OR REPLACE FUNCTION turnia_marketing_public.consume_token(hash text, action text)
 RETURNS boolean
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare tok record; person record; current_notice jsonb; receipt jsonb;
begin
 if hash is null or hash !~ '^[0-9a-f]{64}$' or action is null or action not in ('confirm','unsubscribe') then return false; end if;
 -- Lock the contact before token to serialize confirmations and opt-outs.
 select t.contact_id,t.restaurant_id into tok from propina_private.turnia_marketing_tokens t where t.token_hash=hash and t.purpose=action and t.expires_at>now();
 if not found then return false; end if;
 select * into person from propina_private.turnia_marketing_contacts c where c.id=tok.contact_id and c.restaurant_id=tok.restaurant_id for update;
 if not found then return false; end if;
 select * into tok from propina_private.turnia_marketing_tokens t where t.token_hash=hash and t.purpose=action and t.expires_at>now() for update;
 if not found then return false; end if;
 if action='unsubscribe' then
  if person.status='unsubscribed' then return true; end if;
  update propina_private.turnia_marketing_contacts set status='unsubscribed',unsubscribed_at=now() where id=person.id;
  insert into propina_private.turnia_marketing_consent_events(restaurant_id,contact_id,event_type,consent_version)
  values(person.restaurant_id,person.id,'unsubscribed',person.consent_version);
 else
  if person.status='subscribed' and tok.used_at is not null then return true; end if;
  if person.status<>'pending' or person.mail_suppressed_at is not null or tok.used_at is not null or not exists(
   select 1 from propina_private.turnia_marketing_settings s join public.propina_restaurants r on r.id=s.restaurant_id
   join propina_private.turnia_menus m on m.restaurant_id=s.restaurant_id
   where s.restaurant_id=person.restaurant_id and s.enabled and r.active and r.archived_at is null and m.published is not null
   and not exists(select 1 from propina_private.turnia_worker_teams t where t.restaurant_id=r.id)
  ) then return false; end if;
  -- Hold the settings and menu stable through the status update. A temporarily
  -- closed club can reopen without invalidating the original opt-out link.
  perform 1 from propina_private.turnia_marketing_settings s
   join propina_private.turnia_menus m using(restaurant_id)
   where s.restaurant_id=person.restaurant_id for share of s,m;
  select turnia_marketing_public.form_config(m.public_code)->'notice' into current_notice
    from propina_private.turnia_menus m where m.restaurant_id=person.restaurant_id;
  if current_notice is null then return false; end if;
  select (jsonb_agg(e.notice_snapshot)->0) into receipt
    from propina_private.turnia_marketing_consent_events e
    where e.restaurant_id=person.restaurant_id and e.contact_id=person.id and e.event_type='requested'
      and e.occurred_at=person.consent_requested_at and e.consent_version=person.consent_version
    having count(*)=1;
  if receipt is distinct from current_notice then
   -- Retire this confirmation only. A fresh request still observes retry limits.
   update propina_private.turnia_marketing_tokens set used_at=now() where token_hash=hash;
   return false;
  end if;
  update propina_private.turnia_marketing_contacts set status='subscribed',confirmed_at=now() where id=person.id;
  insert into propina_private.turnia_marketing_consent_events(restaurant_id,contact_id,event_type,consent_version,notice_snapshot)
  values(person.restaurant_id,person.id,'confirmed',person.consent_version,receipt);
 end if;
 update propina_private.turnia_marketing_tokens set used_at=now() where token_hash=hash;
 return true;
end;
$function$;
