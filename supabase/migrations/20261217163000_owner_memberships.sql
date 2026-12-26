-- Explicit opt-in only. No changes to existing invitations, contracts or billing.
alter table propina_private.invitations add column trial_offer_90 boolean not null default false,
  add constraint turnia_trial_offer_valid check(not trial_offer_90 or
    (access_role='restaurant_owner' and membership_payment_status='trial' and membership_price_clp=0 and membership_duration_days=90));

create function propina_private.turnia_issue_trial(invitee_email text)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  mail text := lower(btrim(invitee_email));
  invitation jsonb;
begin
  if not coalesce(propina_private.is_turnia_notification_owner(),false) then
    raise exception 'Acceso restringido.' using errcode='42501';
  end if;
  if mail is null or length(mail)>254 or mail !~ '^[^[:space:]@]+@[^[:space:]@]+[.][^[:space:]@]+$' then
    raise exception 'Correo inválido.';
  end if;
  -- Serialize requests for the same normalized destination, including retries.
  perform pg_advisory_xact_lock(hashtextextended('turnia-trial:'||mail,0));
  if exists (
    select 1 from propina_private.invitations i
    where i.email=mail and i.access_role='restaurant_owner' and
      ((i.used_at is not null and i.membership_payment_status='trial') or
       (i.used_at is null and i.revoked_at is null and i.expires_at>now()))
  ) or exists (
    select 1 from auth.users u where lower(u.email)=mail and (
      exists(select 1 from public.propina_restaurants r where r.owner_id=u.id)
      or exists(select 1 from propina_private.platform_admins p where p.user_id=u.id and p.active)
      or exists(select 1 from propina_private.owner_approvals a where a.user_id=u.id and a.active)
      or exists(select 1 from propina_private.turnia_registrations s where s.user_id=u.id)
      or exists(select 1 from propina_private.invitations i where i.used_by=u.id
        and i.access_role='restaurant_owner' and i.membership_payment_status='trial')
    )
  ) then
    raise exception 'Revisa las invitaciones y los accesos existentes. Esta prueba es para nuevos propietarios.';
  end if;
  invitation := propina_private.propina_issue_membership_invitation(mail,90,0);
  update propina_private.invitations set membership_payment_status='trial',trial_offer_90=true
    where id=(invitation->>'id')::uuid and created_by=auth.uid()
      and access_role='restaurant_owner' and membership_duration_days=90 and membership_price_clp=0
      and membership_payment_status='pending' and used_at is null;
  if not found then raise exception 'No se pudo generar la prueba.'; end if;
  insert into propina_private.access_audit(actor,action,target)
    values(auth.uid(),'issue_restaurant_trial_90',(invitation->>'id')::uuid);
  return invitation || jsonb_build_object('payment_status','trial');
end $$;

create function public.turnia_issue_trial(invitee_email text)
returns jsonb language sql security invoker set search_path = '' as $$
  select propina_private.turnia_issue_trial(invitee_email)
$$;
revoke all on function propina_private.turnia_issue_trial(text),public.turnia_issue_trial(text)
  from public,anon,authenticated,service_role;
grant execute on function propina_private.turnia_issue_trial(text),public.turnia_issue_trial(text)
  to authenticated;

-- Show the offer only after all existing invitation/account checks pass.
create function propina_private.turnia_invitation_terms(token text)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare info jsonb;
begin
  info := propina_private.turnia_validate_invitation_account(token);
  return info || jsonb_build_object('trial_90',exists(
    select 1 from propina_private.invitations i
    where i.trial_offer_90 and i.token_hash=encode(extensions.digest(token,'sha256'),'hex')
      and i.access_role='restaurant_owner' and i.membership_payment_status='trial'
      and i.membership_duration_days=90 and i.membership_price_clp=0
  ));
end $$;
create function public.turnia_invitation_terms(token text)
returns jsonb language sql security invoker set search_path = '' as $$
  select propina_private.turnia_invitation_terms(token)
$$;
revoke all on function propina_private.turnia_invitation_terms(text),public.turnia_invitation_terms(text)
  from public,anon,authenticated,service_role;
grant execute on function propina_private.turnia_invitation_terms(text),public.turnia_invitation_terms(text)
  to authenticated;

-- Private dashboard. No contact details, billing identifiers, prices, tip data or ticket content.
create function propina_private.turnia_owner_memberships(rid uuid default null)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  result jsonb;
  stamp timestamptz := statement_timestamp();
begin
  if not coalesce(propina_private.is_turnia_notification_owner(),false) then
    raise exception 'Acceso restringido.' using errcode='42501';
  end if;
  if rid is not null then
    select coalesce(jsonb_agg(jsonb_build_object(
      'starts_at',m.starts_at,'expires_at',m.expires_at,'days',m.duration_days,
      'payment',m.payment_status,'renewal',m.renewed_from is not null
    ) order by m.starts_at desc,m.created_at desc,m.id),'[]'::jsonb) into result
    from propina_private.memberships m where m.restaurant_id=rid
      and not exists(select 1 from propina_private.turnia_worker_teams w where w.restaurant_id=m.restaurant_id);
  else
    with restaurants as (
      select r.id,r.name,r.active,r.archived_at from public.propina_restaurants r
      where not exists(select 1 from propina_private.turnia_worker_teams w where w.restaurant_id=r.id)
    ), states as (
      select r.id,r.name,
        case when r.archived_at is not null then 'archived' when r.active then 'active' else 'suspended' end as access,
        m.payment_status as payment,m.expires_at,
        case when m.id is null then 'missing'
             when m.payment_status='cancelled' then 'cancelled'
             when m.expires_at<=stamp then 'expired'
             when m.payment_status='pending' then 'pending'
             when m.starts_at>stamp then 'scheduled'
             when m.expires_at<=stamp+interval '7 days' then 'expiring'
             else 'current' end as status
      from restaurants r left join lateral (
        select x.* from propina_private.memberships x where x.restaurant_id=r.id
        order by (x.starts_at<=stamp and x.expires_at>stamp and x.payment_status in ('trial','paid')) desc,
          (x.starts_at<=stamp and x.expires_at>stamp) desc,
          (x.starts_at>stamp) desc, case when x.starts_at>stamp then x.starts_at end,
          x.expires_at desc,x.created_at desc,x.id limit 1
      ) m on true
    )
    select jsonb_build_object('as_of',stamp,
      'users',(select count(distinct a.user_id) from public.propina_access a join restaurants r
        on r.id=a.restaurant_id where a.active and r.active and r.archived_at is null),
      'open_tickets',(select count(*) from public.turnia_support_tickets t join restaurants r
        on r.id=t.restaurant_id where t.status in ('pendiente','en_revision')),
      'restaurants',coalesce((select jsonb_agg(to_jsonb(s) order by s.expires_at,s.name,s.id) from states s),'[]'::jsonb)
    ) into result;
  end if;
  insert into propina_private.access_audit(actor,action,target)
    values(auth.uid(),case when rid is null then 'view_memberships' else 'view_membership_history' end,rid);
  return result;
end $$;
create function public.turnia_owner_memberships(rid uuid default null)
returns jsonb language sql security invoker set search_path = '' as $$
  select propina_private.turnia_owner_memberships(rid)
$$;
revoke all on function propina_private.turnia_owner_memberships(uuid),public.turnia_owner_memberships(uuid)
  from public,anon,authenticated,service_role;
grant execute on function propina_private.turnia_owner_memberships(uuid),public.turnia_owner_memberships(uuid)
  to authenticated;

-- Bind only a newly issued 90-day offer to the existing, versioned pilot.
-- The regular creation RPC assigns the approval after creating the membership.
create function propina_private.turnia_attach_trial_plan()
returns trigger language plpgsql security definer set search_path = '' as $$
declare term propina_private.memberships;
begin
  if not exists (
    select 1 from propina_private.invitations i where i.id=new.invitation_id
      and i.trial_offer_90 and i.used_by=new.user_id and i.used_at is not null
  ) then return new; end if;
  select m.* into strict term from propina_private.memberships m
    join public.propina_restaurants r on r.id=m.restaurant_id
    where m.restaurant_id=new.restaurant_id and r.owner_id=new.user_id
      and m.payment_status='trial' and m.price_clp=0 and m.duration_days=90;
  insert into propina_private.turnia_marketing_entitlements
    (restaurant_id,plan_code,plan_version,valid_from,valid_until)
    values(new.restaurant_id,'pilot',1,term.starts_at,term.expires_at);
  insert into propina_private.turnia_marketing_settings(restaurant_id,plan_enforcement,enabled)
    values(new.restaurant_id,true,false);
  insert into propina_private.access_audit(actor,action,target)
    values(new.user_id,'attach_restaurant_trial_90',new.restaurant_id);
  return new;
end $$;
revoke all on function propina_private.turnia_attach_trial_plan() from public,anon,authenticated,service_role;
create trigger turnia_attach_trial_after_creation after update of restaurant_id on propina_private.owner_approvals
  for each row when (old.restaurant_id is null and new.restaurant_id is not null
    and new.membership_payment_status='trial' and new.membership_price_clp=0 and new.membership_duration_days=90)
  execute function propina_private.turnia_attach_trial_plan();
