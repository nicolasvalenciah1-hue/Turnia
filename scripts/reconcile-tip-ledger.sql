-- Read only. Use a trusted audit connection with full visibility, never a client session.
-- No names, IDs, dates, amounts or payloads are returned. Legacy days may lack a closure.
with ledger as (
  select restaurant_id,work_date,'DAY'::text as scope,amount_clp from public.propina_days
  union all
  select restaurant_id,work_date,shift_code,amount_clp from public.propina_flex_shifts
), expected as (
  select c.restaurant_id,c.work_date,c.scope,(t->>'id')::uuid as tip_id,
         (a->>'worker_id')::uuid as worker_id,(a->>'amount')::bigint as amount_clp
  from public.turnia_tip_closures c
  cross join lateral jsonb_array_elements(c.payload->'tips') t
  cross join lateral jsonb_array_elements(t->'allocations') a
), allocated as (
  select restaurant_id,work_date,scope,tip_id,worker_id,amount_clp from public.turnia_special_allocations
), pools as (
  select restaurant_id,work_date,scope='DAY' as whole_day,sum(amount_clp) net from ledger group by 1,2,3
), payouts as (
  select restaurant_id,work_date,true as whole_day,sum(calculated_clp) paid from public.propina_day_settlements group by 1,2
  union all
  select restaurant_id,work_date,false,sum(calculated_clp) from public.propina_flex_payouts group by 1,2
)
select
 not exists (select 1 from pg_catalog.pg_class c join pg_catalog.pg_namespace n on n.oid=c.relnamespace
   where n.nspname='public' and c.relname in ('propina_days','propina_flex_shifts','propina_day_settlements',
    'turnia_tip_closures','turnia_special_allocations','propina_workers','propina_areas')
    and pg_catalog.row_security_active(c.oid)) as full_visibility,
 exists(select 1 from ledger) as has_ledger,
 exists(select 1 from public.turnia_tip_closures) as has_closures,
 not exists (
   select 1 from public.turnia_tip_closures c
   left join (select restaurant_id,work_date,scope,sum(amount_clp) net,count(*) entries from ledger group by 1,2,3) l
     using(restaurant_id,work_date,scope)
   left join (select restaurant_id,work_date,scope,sum(amount_clp) special from allocated group by 1,2,3) s
     using(restaurant_id,work_date,scope)
   where l.entries is distinct from 1 or l.net is distinct from c.gross_clp-c.special_clp
      or coalesce(s.special,0)<>c.special_clp or (c.payload->>'gross')::bigint is distinct from c.gross_clp
 ) as closures_match,
 not exists ((select * from expected except all select * from allocated)
       union all (select * from allocated except all select * from expected)) as beneficiaries_match,
 -- AM/PM can share a single pool. Never offset a difference against another day or restaurant.
 not exists (select 1 from pools full join payouts using(restaurant_id,work_date,whole_day)
             where net is null or net<>coalesce(paid,0)) as payouts_match;
