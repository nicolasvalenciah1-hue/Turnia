-- Explicit review of saved content. This does NOT enable any delivery switch.
alter table propina_private.turnia_marketing_approvals add column reviewed_by uuid references auth.users(id) on delete set null;
create table propina_private.turnia_marketing_review_events (
 id uuid primary key default gen_random_uuid(),
 restaurant_id uuid not null references public.propina_restaurants(id) on delete restrict,
 source text not null check(source in ('campaign','birthday','welcome','happy_hour','weekly')),
 source_id text not null,
 revision integer not null,
 action text not null check(action in ('approved','revoked')),
 actor_id uuid references auth.users(id) on delete set null,
 occurred_at timestamptz not null default now(),
 snapshot jsonb not null
);
create index turnia_marketing_reviews_restaurant on propina_private.turnia_marketing_review_events(restaurant_id,occurred_at);
alter table propina_private.turnia_marketing_review_events enable row level security;
revoke all on propina_private.turnia_marketing_review_events from public,anon,authenticated;

create function propina_private.turnia_marketing_review_get(rid uuid,kind text,sid text)
returns jsonb language plpgsql stable security definer set search_path='' as $fn$
declare doc jsonb; approval jsonb; discount integer;
begin
 if propina_private.turnia_can_manage_menu(rid) is distinct from true then raise exception 'Sin permiso.' using errcode='42501'; end if;
 if kind is null or kind not in ('campaign','birthday','welcome','happy_hour','weekly') or sid is null or length(sid)>100 then raise exception 'Origen inválido.'; end if;
 if kind='campaign' then
  select to_jsonb(c)-'restaurant_id'-'created_by' into doc from propina_private.turnia_marketing_campaigns c where c.restaurant_id=rid and c.id::text=sid;
  discount:=(doc->>'discount')::integer;
 else
  if sid<>kind then raise exception 'Origen inválido.'; end if;
  select to_jsonb(r)-'restaurant_id' into doc from propina_private.turnia_marketing_rules r where r.restaurant_id=rid and r.kind=turnia_marketing_review_get.kind;
  if kind='birthday' then select birthday_discount_percent into discount from propina_private.turnia_marketing_settings where restaurant_id=rid; end if;
 end if;
 if doc is null then raise exception 'Contenido no disponible.'; end if;
 select jsonb_build_object('revision',revision,'approved_at',approved_at,'coupon_discount',coupon_discount,'coupon_valid_days',coupon_valid_days,'coupon_terms',coupon_terms) into approval
 from propina_private.turnia_marketing_approvals where restaurant_id=rid and source=kind and source_id=sid;
 return jsonb_build_object('source',kind,'source_id',sid,'document',doc,'discount',discount,'approval',approval,
  'birthday_lead_days',case when kind='birthday' then (select birthday_lead_days from propina_private.turnia_marketing_settings where restaurant_id=rid) else null end,
  'delivery_configured',coalesce((select enabled and promotions_enabled from propina_private.turnia_marketing_settings where restaurant_id=rid),false));
end;
$fn$;
revoke all on function propina_private.turnia_marketing_review_get(uuid,text,text) from public,anon;
grant execute on function propina_private.turnia_marketing_review_get(uuid,text,text) to authenticated;
create function public.turnia_marketing_review_get(p_restaurant uuid,p_source text,p_id text)
returns jsonb language sql stable security invoker set search_path='' as $fn$ select propina_private.turnia_marketing_review_get(p_restaurant,p_source,p_id) $fn$;
revoke all on function public.turnia_marketing_review_get(uuid,text,text) from public,anon;
grant execute on function public.turnia_marketing_review_get(uuid,text,text) to authenticated;

create function propina_private.turnia_marketing_review_set(rid uuid,kind text,sid text,expected integer,approve boolean,coupon jsonb)
returns boolean language plpgsql security definer set search_path='' as $fn$
declare snapshot jsonb; doc jsonb; discount integer; days integer; terms text; existing record; current_revision integer;
begin
 if propina_private.turnia_can_manage_menu(rid) is distinct from true then raise exception 'Sin permiso.' using errcode='42501'; end if;
 if kind is null or kind not in ('campaign','birthday','welcome','happy_hour','weekly') or sid is null or length(sid)>100 or expected is null or expected<1 or approve is null or octet_length(coupon::text)>4096 then raise exception 'Revisión inválida.'; end if;
 -- Hold the actual content row while validating its revision and recording approval.
 if kind='campaign' then
  select revision into current_revision from propina_private.turnia_marketing_campaigns where restaurant_id=rid and id::text=sid for update;
 else
  select r.revision into current_revision from propina_private.turnia_marketing_rules r where r.restaurant_id=rid and r.kind=sid and r.kind=turnia_marketing_review_set.kind for update;
 end if;
 if current_revision is distinct from expected then raise exception 'Contenido desactualizado. Vuelve a revisar.'; end if;
 if propina_private.turnia_can_manage_menu(rid) is distinct from true then raise exception 'Sin permiso.' using errcode='42501'; end if;
 perform 1 from propina_private.turnia_marketing_settings where restaurant_id=rid for share;
 snapshot:=propina_private.turnia_marketing_review_get(rid,kind,sid);doc:=snapshot->'document';discount:=(snapshot->>'discount')::integer;
 select * into existing from propina_private.turnia_marketing_approvals where restaurant_id=rid and source=kind and source_id=sid for update;
 if not approve then
  delete from propina_private.turnia_marketing_approvals where restaurant_id=rid and source=kind and source_id=sid;
  if not found then return true; end if;
 else
  if not propina_private.turnia_plan_promo_allowed(rid,kind,false) then raise exception 'Plan no habilitado.'; end if;
  if kind='campaign' and (doc->>'status'<>'planned' or (doc->>'planned_at')::timestamptz<=now()) then raise exception 'Guarda una fecha futura antes de aprobar.'; end if;
  if kind<>'campaign' and (doc->>'enabled')::boolean is distinct from true then raise exception 'Prepara la regla antes de aprobar.'; end if;
  if discount is not null then
   if coupon is null or jsonb_typeof(coupon)<>'object' or (coupon->>'discount')::integer is distinct from discount then raise exception 'El descuento cambió. Vuelve a revisar.'; end if;
   days:=(coupon->>'valid_days')::integer;terms:=btrim(coupon->>'terms');
   if days is null or days not between 1 and 90 or terms is null or length(terms) not between 1 and 500 then raise exception 'Revisa vigencia y condiciones del cupón.'; end if;
  elsif coupon is not null and coupon<>'null'::jsonb then raise exception 'Este contenido no define un cupón.';
  end if;
  if existing.revision=expected and existing.coupon_discount is not distinct from discount and existing.coupon_valid_days is not distinct from days and existing.coupon_terms is not distinct from terms then return true; end if;
  insert into propina_private.turnia_marketing_approvals(restaurant_id,source,source_id,revision,approved_at,coupon_discount,coupon_valid_days,coupon_terms,reviewed_by)
  values(rid,kind,sid,expected,now(),discount,days,terms,auth.uid())
  on conflict(restaurant_id,source,source_id) do update set revision=excluded.revision,approved_at=excluded.approved_at,
   coupon_discount=excluded.coupon_discount,coupon_valid_days=excluded.coupon_valid_days,coupon_terms=excluded.coupon_terms,reviewed_by=excluded.reviewed_by;
 end if;
 insert into propina_private.turnia_marketing_review_events(restaurant_id,source,source_id,revision,action,actor_id,snapshot)
 values(rid,kind,sid,expected,case when approve then 'approved' else 'revoked' end,auth.uid(),snapshot||jsonb_build_object('coupon',coupon));
 return true;
end;
$fn$;
revoke all on function propina_private.turnia_marketing_review_set(uuid,text,text,integer,boolean,jsonb) from public,anon;
grant execute on function propina_private.turnia_marketing_review_set(uuid,text,text,integer,boolean,jsonb) to authenticated;
create function public.turnia_marketing_review_set(p_restaurant uuid,p_source text,p_id text,p_revision integer,p_approve boolean,p_coupon jsonb)
returns boolean language sql security invoker set search_path='' as $fn$ select propina_private.turnia_marketing_review_set(p_restaurant,p_source,p_id,p_revision,p_approve,p_coupon) $fn$;
revoke all on function public.turnia_marketing_review_set(uuid,text,text,integer,boolean,jsonb) from public,anon;
grant execute on function public.turnia_marketing_review_set(uuid,text,text,integer,boolean,jsonb) to authenticated;

-- Birthday settings affect approved content even when the rule revision is unchanged.
create function propina_private.turnia_marketing_invalidate_birthday_review()
returns trigger language plpgsql security definer set search_path='' as $fn$
declare prior record;
begin
 if new.birthday_discount_percent is not distinct from old.birthday_discount_percent and new.birthday_lead_days is not distinct from old.birthday_lead_days then return new; end if;
 delete from propina_private.turnia_marketing_approvals where restaurant_id=new.restaurant_id and source='birthday' and source_id='birthday' returning * into prior;
 if found then
  insert into propina_private.turnia_marketing_review_events(restaurant_id,source,source_id,revision,action,actor_id,snapshot)
  values(new.restaurant_id,'birthday','birthday',prior.revision,'revoked',auth.uid(),jsonb_build_object('reason','birthday_settings_changed','previous_discount',old.birthday_discount_percent,'discount',new.birthday_discount_percent,'previous_lead_days',old.birthday_lead_days,'lead_days',new.birthday_lead_days));
 end if;
 return new;
end;
$fn$;
revoke all on function propina_private.turnia_marketing_invalidate_birthday_review() from public,anon,authenticated;
create trigger turnia_marketing_birthday_review_changed after update of birthday_discount_percent,birthday_lead_days
 on propina_private.turnia_marketing_settings for each row execute function propina_private.turnia_marketing_invalidate_birthday_review();
