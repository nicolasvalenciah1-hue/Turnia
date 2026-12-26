-- One read-only statement. Run after the release migrations, with complete visibility.
-- Every result must be true. An error or incomplete visibility blocks the pilot.
select
 not exists (select 1 from propina_private.turnia_marketing_settings
             where enabled or promotions_enabled or automatic_coupons_enabled or coupons_enabled or plan_enforcement) as club_off,
 not exists (select 1 from propina_private.turnia_booking_settings
             where public_enabled or requests_enabled or transactional_mail_enabled) as public_booking_off,
 not exists (select 1 from propina_private.turnia_mail_budget) as dispatch_off,
 not exists (select 1 from propina_private.turnia_marketing_confirmation_queue)
 and not exists (select 1 from propina_private.turnia_marketing_outbox where status in ('queued','processing','uncertain'))
 and not exists (select 1 from propina_private.turnia_booking_mail_queue where status in ('queued','processing','uncertain')) as queues_clear,
 not exists (select 1 from propina_private.turnia_plan_evaluation where until_at>now()) as evaluation_off,
 not exists (select 1 from propina_private.turnia_runtime_flags
             where sandbox_checkout_enabled or allow_sandbox_activations or allow_live_activations
                or automatic_activation_enabled) as payments_off,
 not exists (select 1 from propina_private.turnia_runtime_flags
             where sandbox_test_user_id is not null or sandbox_test_buyer_mp_user_id is not null) as sandbox_identity_clear,
 not exists (select 1 from propina_private.turnia_runtime_flags
             where self_registration_enabled) as registration_off,
 not exists (select 1 from propina_private.turnia_checkout_attempts
             where status='pending') as checkout_clear,
 not exists (select 1 from pg_catalog.pg_class c join pg_catalog.pg_namespace n on n.oid=c.relnamespace
             where n.nspname='propina_private' and c.relkind in ('r','p') and pg_catalog.row_security_active(c.oid)) as unrestricted_audit;
