create table cms_private.correction_rate_limits (
  ip_fingerprint text primary key,
  window_started_at timestamptz not null,
  submission_count integer not null default 0,
  last_submission_at timestamptz not null,
  constraint correction_ip_fingerprint_sha256 check (ip_fingerprint ~ '^[0-9a-f]{64}$'),
  constraint correction_submission_count_valid check (submission_count between 0 and 5)
);
alter table cms_private.correction_rate_limits enable row level security;
alter table cms_private.correction_rate_limits force row level security;
create policy browser_roles_denied on cms_private.correction_rate_limits
  for all to anon,authenticated using(false) with check(false);
revoke all on table cms_private.correction_rate_limits from public,anon,authenticated;
grant all on table cms_private.correction_rate_limits to service_role;

create or replace function public.cms_api_submit_correction(
 p_ip_fingerprint text,p_target_url text,p_report_type text,p_description text,
 p_evidence_url text default null,p_reporter_contact text default null
)
returns jsonb language plpgsql security invoker set search_path = ''
as $function$
declare v_count integer; v_report cms.correction_reports;
begin
 if p_ip_fingerprint !~ '^[0-9a-f]{64}$'
    or p_target_url !~* '^https?://'
    or nullif(pg_catalog.btrim(p_report_type),'') is null
    or p_report_type not in ('incorrect_information','broken_link','outdated','rights_concern','other')
    or nullif(pg_catalog.btrim(p_description),'') is null
    or pg_catalog.char_length(p_description)>5000
    or (p_evidence_url is not null and p_evidence_url !~* '^https?://')
    or (p_reporter_contact is not null and pg_catalog.char_length(p_reporter_contact)>200) then
  raise exception 'Invalid correction report details' using errcode='22023';
 end if;
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtext(p_ip_fingerprint));
 delete from cms_private.correction_rate_limits
 where last_submission_at < pg_catalog.now()-interval '48 hours';
 insert into cms_private.correction_rate_limits(ip_fingerprint,window_started_at,submission_count,last_submission_at)
 values(p_ip_fingerprint,pg_catalog.now(),1,pg_catalog.now())
 on conflict(ip_fingerprint) do update
 set submission_count=case when pg_catalog.now()-cms_private.correction_rate_limits.window_started_at>=interval '1 hour'
   then 1 else cms_private.correction_rate_limits.submission_count+1 end,
  window_started_at=case when pg_catalog.now()-cms_private.correction_rate_limits.window_started_at>=interval '1 hour'
   then pg_catalog.now() else cms_private.correction_rate_limits.window_started_at end,
  last_submission_at=pg_catalog.now()
 where pg_catalog.now()-cms_private.correction_rate_limits.window_started_at>=interval '1 hour'
  or cms_private.correction_rate_limits.submission_count<5
 returning submission_count into v_count;
 if v_count is null then
  raise exception 'Too many correction submissions. Please try again later.' using errcode='42501';
 end if;
 insert into cms.correction_reports(target_url,report_type,description,evidence_url,reporter_contact,status)
 values(p_target_url,p_report_type,pg_catalog.btrim(p_description),p_evidence_url,
  nullif(pg_catalog.btrim(p_reporter_contact),''),'pending')
 returning * into v_report;
 insert into cms.audit_events(actor_id,action_key,entity_type,entity_id,after_state)
 values(null,'correction.public_submitted','correction_report',v_report.id,
  jsonb_build_object('report_type',v_report.report_type,'target_url',v_report.target_url,'status',v_report.status));
 return jsonb_build_object('id',v_report.id,'status',v_report.status,
  'message','आपकी रिपोर्ट समीक्षा के लिए दर्ज कर ली गई है।');
end;
$function$;
revoke all on function public.cms_api_submit_correction(text,text,text,text,text,text) from public,anon,authenticated;
grant execute on function public.cms_api_submit_correction(text,text,text,text,text,text) to service_role;
