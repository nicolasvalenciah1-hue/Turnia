-- Turnia Marketing phase 1: private, disabled-by-default foundation.
-- Requires the digital menu migration. No production emails or public write RPCs.
create table propina_private.turnia_marketing_settings (
 restaurant_id uuid primary key references public.propina_restaurants(id) on delete restrict,
 enabled boolean not null default false,
 privacy_url text,
 consent_version text not null default 'draft-v1',
 birthday_discount_percent integer not null default 10 check(birthday_discount_percent between 1 and 100),
 birthday_lead_days integer not null default 7 check(birthday_lead_days between 0 and 30),
 updated_at timestamptz not null default now(),
 check(not enabled or (privacy_url is not null and privacy_url ~ '^https://' and consent_version <> 'draft-v1'))
);

create table propina_private.turnia_marketing_contacts (
 id uuid primary key default gen_random_uuid(),
 restaurant_id uuid not null references public.propina_restaurants(id) on delete restrict,
 name text not null check(char_length(btrim(name)) between 1 and 100),
 email text not null check(char_length(email) between 3 and 254 and email=lower(btrim(email)) and email ~ '^[^[:space:]@]+@[^[:space:]@]+[.][^[:space:]@]+$'),
 birthday_month smallint,
 birthday_day smallint,
 status text not null default 'pending' check(status in ('pending','subscribed','unsubscribed')),
 consent_version text not null check(char_length(consent_version) between 1 and 100),
 consent_requested_at timestamptz not null default now(),
 confirmed_at timestamptz,
 unsubscribed_at timestamptz,
 created_at timestamptz not null default now(),
 unique(restaurant_id,email),
 unique(restaurant_id,id),
 check((birthday_month is null and birthday_day is null) or
 (birthday_month is not null and birthday_day is not null and birthday_month between 1 and 12 and birthday_day between 1 and
 case birthday_month when 2 then 29 when 4 then 30 when 6 then 30 when 9 then 30 when 11 then 30 else 31 end)),
 check((status='pending' and confirmed_at is null and unsubscribed_at is null) or
 (status='subscribed' and confirmed_at is not null and unsubscribed_at is null) or
 (status='unsubscribed' and unsubscribed_at is not null))
);
create index turnia_marketing_birthdays on propina_private.turnia_marketing_contacts(restaurant_id,birthday_month,birthday_day) where status='subscribed';

create table propina_private.turnia_marketing_tokens (
 token_hash text primary key check(token_hash ~ '^[0-9a-f]{64}$'),
 restaurant_id uuid not null,
 contact_id uuid not null,
 purpose text not null check(purpose in ('confirm','unsubscribe')),
 created_at timestamptz not null default now(),
 expires_at timestamptz not null,
 used_at timestamptz,
 foreign key(restaurant_id,contact_id) references propina_private.turnia_marketing_contacts(restaurant_id,id) on delete cascade,
 check(expires_at>created_at)
);

create table propina_private.turnia_marketing_consent_events (
 id uuid primary key default gen_random_uuid(),
 restaurant_id uuid not null,
 contact_id uuid not null,
 event_type text not null check(event_type in ('requested','confirmed','unsubscribed')),
 consent_version text not null,
 occurred_at timestamptz not null default now(),
 foreign key(restaurant_id,contact_id) references propina_private.turnia_marketing_contacts(restaurant_id,id) on delete cascade
);

-- Deny anonymous/authenticated table access, including reads of customer emails.
-- Service operations must be implemented with explicit tenant validation, not browser credentials.
alter table propina_private.turnia_marketing_settings enable row level security;
alter table propina_private.turnia_marketing_contacts enable row level security;
alter table propina_private.turnia_marketing_tokens enable row level security;
alter table propina_private.turnia_marketing_consent_events enable row level security;
revoke all on propina_private.turnia_marketing_settings,propina_private.turnia_marketing_contacts,propina_private.turnia_marketing_tokens,propina_private.turnia_marketing_consent_events from public,anon,authenticated;

-- No grants to guests, no scheduled jobs, no mailing credentials.
-- A later verified server endpoint must write consent events and contact status atomically.
