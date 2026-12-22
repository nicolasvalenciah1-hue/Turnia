-- Read only. Use a trusted audit connection with full visibility, never a client session.
-- No names, IDs, dates, amounts or payloads are returned. Legacy days may lack a closure.
with ledger as (
  select restaurant_id,work_date,'DAY'::text as scope,amount_clp from public.propina_days
  union all
  select restaurant_id,work_date,shift_code,amount_clp from public.propina_flex_shifts
), expected as (
  select c.restaurant_id,c.work_date,c.scope,(t->>'id')::uuid as tip_id,
         (a->>'worker_id')::uuid as worker_id,(a->>'amount')::bigint as amount_clp,t->>'payment' as payment_method
  from public.turnia_tip_closures c
  cross join lateral jsonb_array_elements(c.payload->'tips') t
  cross join lateral jsonb_array_elements(t->'allocations') a
), allocated as (
  select restaurant_id,work_date,scope,tip_id,worker_id,amount_clp,payment_method from public.turnia_special_allocations
), daily as (
  -- Use historical areas, percentages and hours, never today's worker assignments.
  select s.day_id,s.restaurant_id,s.work_date,s.area_id,s.worker_id,s.percentage,
         s.hours,s.calculated_clp,d.amount_clp,s.hours*h.participation as weight
  from public.propina_day_settlements s
  join public.propina_days d on (d.restaurant_id,d.id,d.work_date)=(s.restaurant_id,s.day_id,s.work_date)
  join public.propina_shifts h on (h.restaurant_id,h.day_id,h.worker_id,h.hours)=(s.restaurant_id,s.day_id,s.worker_id,s.hours)
), area_amounts as (
  select day_id,area_id,amount_clp,min(percentage)*amount_clp/100 as exact,
         min(percentage)<>max(percentage) as conflicting
  from daily group by day_id,area_id,amount_clp
), budgets as (
  select day_id,area_id,conflicting,floor(exact)+case when
    row_number() over(partition by day_id order by exact-floor(exact) desc,area_id)
      <= amount_clp-sum(floor(exact)) over(partition by day_id) then 1 else 0 end as budget
  from area_amounts
), shares as (
  select day_id,area_id,d.worker_id,d.calculated_clp,b.conflicting,b.budget,
         b.budget*d.weight/nullif(sum(d.weight) over(partition by day_id,area_id),0) as exact
  from daily d join budgets b using(day_id,area_id)
), rounded as (
  select calculated_clp,conflicting,floor(exact)+case when
    row_number() over(partition by day_id,area_id order by exact-floor(exact) desc,worker_id)
      <= budget-sum(floor(exact)) over(partition by day_id,area_id) then 1 else 0 end as expected_clp
  from shares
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
    'turnia_tip_closures','turnia_special_allocations','propina_workers','propina_areas','propina_shifts')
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
      or jsonb_typeof(c.payload->'tips') is distinct from 'array'
      or exists (select 1 from jsonb_array_elements(c.payload->'tips') t
                 where (t->>'amount')::bigint is distinct from
                       (select sum((a->>'amount')::bigint) from jsonb_array_elements(t->'allocations') a)
                    or coalesce((t->>'amount')::bigint,0)<=0)
 ) as closures_match,
 not exists (select 1 from rounded where conflicting or calculated_clp is distinct from expected_clp)
 and (select count(*) from daily)=(select count(*) from public.propina_day_settlements)
 and not exists (select restaurant_id,day_id,worker_id,hours from public.propina_shifts
                 except all select restaurant_id,day_id,worker_id,hours from daily) as daily_shares_match,
 not exists ((select * from expected except all select * from allocated)
       union all (select * from allocated except all select * from expected)) as beneficiaries_match,
 -- AM/PM can share a single pool. Never offset a difference against another day or restaurant.
 not exists (select 1 from pools full join payouts using(restaurant_id,work_date,whole_day)
             where net is null or net<>coalesce(paid,0)) as payouts_match;
