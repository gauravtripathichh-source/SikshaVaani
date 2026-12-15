create or replace function public.cms_api_decide_review(
 p_actor_id uuid,p_task_id uuid,p_decision text,p_note text default null
)
returns jsonb language plpgsql security invoker set search_path = ''
as $function$
declare
 v_task cms.review_tasks; v_item_id uuid; v_author_id uuid;
 v_approved_kinds integer; v_distinct_reviewers integer; v_next_status cms.content_status;
begin
 if p_decision not in ('approved','changes_requested','rejected') then
  raise exception 'Invalid review decision' using errcode='22023';
 end if;
 select * into v_task from cms.review_tasks where id=p_task_id for update;
 if not found then raise exception 'Review task not found' using errcode='P0002'; end if;
 if v_task.status<>'pending' then raise exception 'This review task is no longer pending' using errcode='22023'; end if;
 if v_task.assigned_to is not null and v_task.assigned_to<>p_actor_id then
  raise exception 'This review task is assigned to another reviewer' using errcode='42501';
 end if;
 select cv.content_id,cv.created_by into v_item_id,v_author_id
 from cms.content_versions cv where cv.id=v_task.content_version_id;
 if v_author_id is not distinct from p_actor_id then
  raise exception 'A content author cannot review their own work' using errcode='42501';
 end if;
 if v_task.review_kind='editorial' then perform cms_private.require_permission(p_actor_id,'review.editorial');
 elsif v_task.review_kind='subject' then perform cms_private.require_permission(p_actor_id,'review.subject');
 else raise exception 'This task type is not a reviewer decision' using errcode='42501'; end if;
 if exists(select 1 from cms.review_tasks other
  where other.content_version_id=v_task.content_version_id and other.status='approved'
   and other.review_kind<>v_task.review_kind and other.resolved_by=p_actor_id) then
  raise exception 'Editorial and subject approval must come from different people' using errcode='42501';
 end if;
 update cms.review_tasks set status=p_decision::cms.review_status,resolved_by=p_actor_id,
  resolution_note=p_note,resolved_at=pg_catalog.now() where id=p_task_id;
 if p_decision='changes_requested' then
  v_next_status:='changes_requested';
  update cms.review_tasks set status='cancelled',resolved_by=p_actor_id,resolved_at=pg_catalog.now(),
   resolution_note='Cancelled because the other review requested changes.'
   where content_version_id=v_task.content_version_id and id<>p_task_id and status='pending';
 elsif p_decision='rejected' then
  v_next_status:='archived';
  update cms.review_tasks set status='cancelled',resolved_by=p_actor_id,resolved_at=pg_catalog.now(),
   resolution_note='Cancelled because the other review rejected this version.'
   where content_version_id=v_task.content_version_id and id<>p_task_id and status='pending';
 else
  select count(distinct review_kind)::integer,count(distinct resolved_by)::integer
   into v_approved_kinds,v_distinct_reviewers
  from cms.review_tasks where content_version_id=v_task.content_version_id
   and review_kind in ('editorial','subject') and status='approved';
  if v_approved_kinds=2 and v_distinct_reviewers=2 then v_next_status:='approved';
  else v_next_status:='in_review'; end if;
 end if;
 update cms.content_versions set status=v_next_status where id=v_task.content_version_id;
 update cms.content_items set status=v_next_status,updated_by=p_actor_id where id=v_item_id;
 insert into cms.workflow_events(content_item_id,content_version_id,event_key,from_status,to_status,actor_id,note)
 values(v_item_id,v_task.content_version_id,'review.'||p_decision,null,v_next_status,p_actor_id,p_note);
 insert into cms.audit_events(actor_id,action_key,entity_type,entity_id,after_state)
 values(p_actor_id,'review.'||p_decision,'review_task',p_task_id,
  jsonb_build_object('review_kind',v_task.review_kind,'content_version_id',v_task.content_version_id));
 return jsonb_build_object('task_id',p_task_id,'status',p_decision,'content_status',v_next_status);
end;
$function$;

revoke all on function public.cms_api_decide_review(uuid,uuid,text,text) from public,anon,authenticated;
grant execute on function public.cms_api_decide_review(uuid,uuid,text,text) to service_role;
