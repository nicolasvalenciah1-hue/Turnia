-- Non-billable evaluation only. No restaurant is enrolled on install.
-- A database operator must explicitly allow a synthetic restaurant and its owner.
create table propina_private.turnia_plan_evaluation (
 restaurant_id uuid primary key references public.propina_restaurants(id),
 owner_id uuid not null,
 until_at timestamptz not null
);
alter table propina_private.turnia_plan_evaluation enable row level security;
revoke all on propina_private.turnia_plan_evaluation from public,anon,authenticated,service_role;
alter table propina_private.turnia_membership_requests
 add column proposed_terms jsonb, add column proposed_by uuid, add column applied_at timestamptz;

-- Snapshot both periods and the versioned quota. A stale offer cannot be applied.
create function propina_private.turnia_evaluation_terms(local_id uuid, customer uuid, selection text)
returns jsonb language sql stable set search_path='' as $$
 select jsonb_build_object('term',m.id,'from_plan',e.plan_code,'version',p.version,
   'plan',p.plan_code,'label',p.label,'contacts',p.contact_limit,'promos',p.promo_limit,
   'recurring',p.recurring_rules,'end_at',m.expires_at,'renew',selection='renew','price',0)
 from propina_private.turnia_plan_evaluation g
 join public.propina_restaurants r on r.id=g.restaurant_id and r.owner_id=g.owner_id
 join public.propina_access a on a.restaurant_id=r.id and a.user_id=r.owner_id and a.active and a.role='owner'
 join propina_private.turnia_marketing_entitlements e on e.restaurant_id=r.id and not e.paused
 join propina_private.turnia_marketing_settings s on s.restaurant_id=r.id and s.plan_enforcement
 join propina_private.turnia_marketing_plan_catalog p on p.plan_code=case when selection='renew' then e.plan_code else selection end
   and p.version=1 and p.plan_code in ('essential','growth','pro')
 join lateral (select * from propina_private.memberships x where x.restaurant_id=r.id
    order by x.expires_at desc,x.created_at desc,x.id limit 1) m on true
 where r.id=local_id and r.owner_id=customer and r.active and r.archived_at is null
   and g.until_at>now() and m.payment_status='trial' and m.price_clp=0
   and m.starts_at=e.valid_from and m.expires_at=e.valid_until and m.starts_at<=now()
   and e.plan_version=1 and m.mp_preapproval_id is null
   and not exists(select 1 from propina_private.turnia_worker_teams t where t.restaurant_id=r.id)
   and not exists(select 1 from propina_private.memberships z where z.restaurant_id=r.id
     and (z.price_clp<>0 or z.payment_status<>'trial' or z.mp_preapproval_id is not null))
   and ((selection='renew' and m.expires_at<=now())
     or (selection<>'renew' and m.expires_at>now() and p.plan_code<>e.plan_code))
$$;
revoke all on function propina_private.turnia_evaluation_terms(uuid,uuid,text) from public,anon,authenticated,service_role;

create function propina_private.turnia_membership_workflow(
 p_restaurant uuid,p_action text,p_id uuid,p_value text)
returns jsonb language plpgsql security definer set search_path='' as $$
declare
 original jsonb;
 q propina_private.turnia_membership_requests;
 terms jsonb;
 who uuid:=auth.uid();
 new_end timestamptz;
 old_term propina_private.memberships;
begin
 if p_action not in ('offer','accept') or p_action is null then
   original:=propina_private.turnia_membership_requests(p_restaurant,p_action,p_id,p_value);
   if p_action<>'list' then return original; end if;
   return (select coalesce(jsonb_agg(i.item||jsonb_build_object(
      'offer',case when row.status='review' then row.proposed_terms end,
      'applied',row.applied_at is not null,
      'eligible',case when p_restaurant is null and row.status in ('pending','review') and row.proposed_terms is null
        then propina_private.turnia_evaluation_terms(row.restaurant_id,row.requester,row.choice) end
    ) order by i.n),'[]'::jsonb)
    from jsonb_array_elements(original) with ordinality i(item,n)
    join propina_private.turnia_membership_requests row on row.id=(i.item->>'id')::uuid);
 end if;
 if who is null or p_id is null or p_value is not null or
    (p_action='offer' and (p_restaurant is not null or not coalesce(propina_private.is_turnia_notification_owner(),false))) or
    (p_action='accept' and p_restaurant is null) then
    raise exception 'Sin permiso.' using errcode='42501';
 end if;
 select * into q from propina_private.turnia_membership_requests where id=p_id and
   ((p_action='offer' and requester<>who) or (p_action='accept' and restaurant_id=p_restaurant and requester=who));
 if not found then raise exception 'Sin permiso.' using errcode='42501'; end if;
 perform 1 from public.propina_restaurants where id=q.restaurant_id and owner_id=q.requester and active and archived_at is null for update;
 if not found then raise exception 'Sin permiso.' using errcode='42501'; end if;
 perform 1 from public.propina_access where restaurant_id=q.restaurant_id and user_id=q.requester and role='owner' and active for share;
 if not found then raise exception 'Sin permiso.' using errcode='42501'; end if;
 select * into strict q from propina_private.turnia_membership_requests where id=p_id for update;
 if q.applied_at is not null and p_action='accept' then return jsonb_build_object('id',q.id,'status','answered','applied',true); end if;
 if q.status not in ('pending','review') then raise exception 'Consulta cerrada.'; end if;
 perform 1 from propina_private.turnia_plan_evaluation where restaurant_id=q.restaurant_id for share;
 perform 1 from propina_private.turnia_marketing_settings where restaurant_id=q.restaurant_id for share;
 perform 1 from propina_private.turnia_marketing_entitlements where restaurant_id=q.restaurant_id for update;
 perform 1 from propina_private.turnia_marketing_plan_catalog where version=1 for share;
 perform 1 from propina_private.memberships where restaurant_id=q.restaurant_id for update;
 terms:=propina_private.turnia_evaluation_terms(q.restaurant_id,q.requester,q.choice);
 if terms is null then raise exception 'Evaluación no habilitada o vencida.'; end if;
 if p_action='offer' then
   if q.proposed_terms is not null then raise exception 'Propuesta ya registrada.'; end if;
   update propina_private.turnia_membership_requests set status='review',proposed_terms=terms,proposed_by=who,updated_at=now() where id=q.id;
 else
   if q.status<>'review' or q.proposed_terms is distinct from terms or q.proposed_by=who or not exists(
      select 1 from propina_private.turnia_notification_owner n join propina_private.platform_admins a using(user_id)
      where n.user_id=q.proposed_by and a.active for share of n,a) then
      raise exception 'Propuesta inválida o modificada.' using errcode='42501';
   end if;
   select * into strict old_term from propina_private.memberships where id=(terms->>'term')::uuid;
   new_end:=old_term.expires_at;
   if q.choice='renew' then
     new_end:=now()+interval '30 days';
     insert into propina_private.memberships(restaurant_id,plan_code,duration_days,starts_at,expires_at,
      price_clp,payment_status,created_by,responsible_email,renewed_from)
     values(q.restaurant_id,'monthly',30,now(),new_end,0,'trial',who,old_term.responsible_email,old_term.id);
   end if;
   update propina_private.turnia_marketing_entitlements set plan_code=terms->>'plan',
     valid_from=case when q.choice='renew' then now() else valid_from end,valid_until=new_end
     where restaurant_id=q.restaurant_id;
   update propina_private.turnia_membership_requests set status='answered',applied_at=now(),updated_at=now(),
     response='Evaluación de '||(terms->>'label')||' activada sin costo hasta el '||
       to_char(new_end at time zone 'America/Santiago','DD/MM/YYYY HH24:MI')||' (Santiago). Sin renovación automática.'
     where id=q.id;
 end if;
 insert into propina_private.access_audit(actor,action,target,details) values(who,'plan_'||p_action,q.id,
    jsonb_build_object('restaurant',q.restaurant_id,'previous',terms->>'from_plan','next',terms->>'plan','renewal',q.choice='renew','end',new_end));
 return jsonb_build_object('id',q.id,'status',case when p_action='offer' then 'review' else 'answered' end,'applied',p_action='accept');
end $$;
revoke all on function propina_private.turnia_membership_workflow(uuid,text,uuid,text) from public,anon,authenticated,service_role;
grant execute on function propina_private.turnia_membership_workflow(uuid,text,uuid,text) to authenticated;
create or replace function public.turnia_membership_requests(p_restaurant uuid,p_action text,p_id uuid default null,p_value text default null)
returns jsonb language sql security invoker set search_path='' as $$
 select propina_private.turnia_membership_workflow(p_restaurant,p_action,p_id,p_value)
$$;

-- Operational counts are observations, never uptime, delivered messages or revenue.
create function propina_private.turnia_owner_operations()
returns jsonb language plpgsql security definer set search_path='' as $$
begin
 if not coalesce(propina_private.is_turnia_notification_owner(),false) then
   raise exception 'Sin permiso.' using errcode='42501';
 end if;
 return jsonb_build_object('at',statement_timestamp(),
  'incidents',(select count(*) from public.turnia_support_tickets where category='error' and status<>'resuelto'),
  'plans',(select count(*) from propina_private.turnia_membership_requests where status in ('review','pending')),
  'menus',(select count(*) from propina_private.turnia_menus m join public.propina_restaurants r on r.id=m.restaurant_id
    where m.published is not null and r.active and r.archived_at is null),
  'queues',(select jsonb_agg(to_jsonb(t) order by t.channel) from (
    select 'booking' as channel,count(*) filter(where status='queued') as waiting,
     count(*) filter(where status='failed') as failed,count(*) filter(where status='uncertain') as uncertain
    from propina_private.turnia_booking_mail_queue
    union all select 'club',count(*) filter(where status='queued'),count(*) filter(where status='failed'),
      count(*) filter(where status='uncertain') from propina_private.turnia_marketing_confirmation_queue
    union all select 'promo',count(*) filter(where status='queued'),count(*) filter(where status='failed'),
      count(*) filter(where status='uncertain') from propina_private.turnia_marketing_outbox
    union all select 'support',count(*) filter(where status='pending'),count(*) filter(where status='failed'),
      null::bigint from public.turnia_support_email_outbox
  ) t));
end $$;
create function public.turnia_owner_operations() returns jsonb language sql security invoker set search_path='' as $$
 select propina_private.turnia_owner_operations()
$$;
revoke all on function propina_private.turnia_owner_operations(),public.turnia_owner_operations() from public,anon,authenticated,service_role;
grant execute on function propina_private.turnia_owner_operations(),public.turnia_owner_operations() to authenticated;

-- Prefer an in-force term over a later pending renewal. Limit billing contact visibility.
CREATE OR REPLACE FUNCTION propina_private.membership_context()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  if auth.uid() is null then raise exception 'Sin permiso.' using errcode='42501'; end if;
  perform propina_private.queue_due_membership_reminders();
  return coalesce((
    select jsonb_agg(jsonb_build_object(
      'restaurant_id',r.id,'restaurant_name',r.name,'membership_id',m.id,'plan_code',m.plan_code,
      'duration_days',m.duration_days,'starts_at',m.starts_at,'expires_at',m.expires_at,
      'days_remaining',greatest(0,ceil(extract(epoch from (m.expires_at-now()))/86400.0)::integer),
      'payment_status',m.payment_status,
      'responsible_email',case when r.owner_id=auth.uid() or propina_private.is_turnia_notification_owner() then m.responsible_email end,
      'marketing_plan',(select p.label from propina_private.turnia_marketing_entitlements e
        join propina_private.turnia_marketing_plan_catalog p on p.plan_code=e.plan_code and p.version=e.plan_version
        where e.restaurant_id=r.id and not e.paused and e.valid_from<=now() and e.valid_until>now()),
      'status',case when m.payment_status='cancelled' then 'cancelled'
                    when m.payment_status not in ('trial','paid') then 'payment_pending'
                    when m.starts_at>now() then 'scheduled'
                    when m.expires_at<=now() then 'expired'
                    when m.expires_at<=now()+interval '7 days' then 'expiring' else 'active' end,
      'reminders',(select coalesce(jsonb_agg(jsonb_build_object('id',mr.id,'kind',mr.reminder_kind,'channel',mr.channel,'status',mr.status,'scheduled_for',mr.scheduled_for) order by mr.scheduled_for desc),'[]'::jsonb) from propina_private.membership_reminders mr where mr.membership_id=m.id)
    ) order by r.name)
    from public.propina_restaurants r
    join lateral (select m.* from propina_private.memberships m where m.restaurant_id=r.id order by (m.starts_at<=now() and m.expires_at>now() and m.payment_status in ('trial','paid')) desc,
      (m.starts_at<=now() and m.expires_at>now()) desc,(m.starts_at>now()) desc,
      case when m.starts_at>now() then m.starts_at end,m.expires_at desc,m.created_at desc,m.id limit 1) m on true
    where r.active and propina_private.can_read_restaurant(r.id)
  ),'[]'::jsonb);
end $function$;
revoke all on function propina_private.membership_context() from public,anon;
grant execute on function propina_private.membership_context() to authenticated;
