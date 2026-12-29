-- Managers can prepare the same public URL before opening. Guest endpoints remain gated.
CREATE OR REPLACE FUNCTION propina_private.turnia_booking_request_list(rid uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
 if propina_private.turnia_booking_can_operate(rid) is distinct from true then raise exception 'Sin permiso.' using errcode='42501';end if;
 return jsonb_build_object('requests_enabled',coalesce((select requests_enabled from propina_private.turnia_booking_settings where restaurant_id=rid),false),'code',(select request_code from propina_private.turnia_booking_settings where restaurant_id=rid and (requests_enabled or propina_private.turnia_can_manage_menu(rid))),'requests',coalesce((select jsonb_agg(case when propina_private.turnia_can_manage_menu(rid) then to_jsonb(q)-'request_id'-'reviewed_by' else jsonb_build_object('id',q.id,'guest_name',q.guest_name,'email',q.email,'party_size',q.party_size,'local_start',q.local_start,'duration_minutes',q.duration_minutes) end order by received_at) from (select * from propina_private.turnia_booking_requests where restaurant_id=rid and status='pending' and email_verified_at is not null and expires_at>now() order by received_at limit 100) q),'[]'::jsonb));
end;
$function$
;
