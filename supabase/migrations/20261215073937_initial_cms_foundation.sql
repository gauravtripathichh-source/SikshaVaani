begin;

create schema cms;
create schema cms_private;
comment on schema cms is 'Private editorial CMS schema. Never add to Supabase Data API exposed schemas.';
comment on schema cms_private is 'Private CMS implementation helpers. Never expose through the Data API.';
revoke all on schema cms from public, anon, authenticated;
revoke all on schema cms_private from public, anon, authenticated;
grant usage on schema cms to service_role;
grant usage on schema cms_private to service_role;

create type cms.content_kind as enum ('order','circular','notice','announcement','guide');
create type cms.content_status as enum ('draft','in_review','changes_requested','approved','published','superseded','archived');
create type cms.applicability_status as enum ('applicable','not_applicable','confirmation_pending','unknown');
create type cms.validity_status as enum ('current','amended','superseded','withdrawn','historical','unknown');
create type cms.source_class as enum ('primary_official','official_discovery','discovery_only');
create type cms.source_trust_level as enum ('high','medium','low','unassessed');
create type cms.source_verification_status as enum ('verified','pending','unverified','failed');
create type cms.document_relationship_kind as enum ('amends','clarifies','supersedes','withdraws','references','corrects');
create type cms.resource_rights_status as enum ('verified_permission','public_domain','permitted_official_publication','restricted','unknown');
create type cms.review_kind as enum ('editorial','subject','publisher');
create type cms.review_status as enum ('pending','approved','changes_requested','rejected','cancelled');
create type cms.correction_status as enum ('pending','triaged','under_review','resolved','rejected');

create table cms.cms_roles (
  role_key text primary key check (role_key in ('contributor','editor','subject_reviewer','publisher','administrator')),
  label text not null, description text not null, created_at timestamptz not null default now()
);
create table cms.permissions (permission_key text primary key, description text not null);
create table cms.role_permissions (
  role_key text not null references cms.cms_roles(role_key) on delete cascade,
  permission_key text not null references cms.permissions(permission_key) on delete cascade,
  primary key (role_key, permission_key)
);
create table cms.user_profiles (
  user_id uuid primary key references auth.users(id) on delete restrict,
  display_name text, active boolean not null default true,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create table cms.user_role_assignments (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete restrict,
  role_key text not null references cms.cms_roles(role_key) on delete restrict,
  assigned_by uuid references auth.users(id) on delete set null,
  assigned_at timestamptz not null default now(),
  revoked_by uuid references auth.users(id) on delete set null, revoked_at timestamptz, note text,
  constraint role_revocation_pair check ((revoked_at is null and revoked_by is null) or revoked_at is not null)
);
create unique index user_role_assignments_one_active_role on cms.user_role_assignments(user_id,role_key) where revoked_at is null;
create index user_role_assignments_active_user_idx on cms.user_role_assignments(user_id) where revoked_at is null;

create table cms.authorities (
  id uuid primary key default gen_random_uuid(), name text not null, short_name text,
  jurisdiction text not null default 'Madhya Pradesh', canonical_website text, evidence_url text, notes text,
  active boolean not null default true, created_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create table cms.registered_sources (
  id uuid primary key default gen_random_uuid(),
  authority_id uuid references cms.authorities(id) on delete restrict,
  name text not null, source_url text not null, canonical_host text not null,
  source_class cms.source_class not null default 'discovery_only',
  trust_level cms.source_trust_level not null default 'unassessed',
  verification_status cms.source_verification_status not null default 'pending',
  authority_evidence_url text, allowed_use text not null default 'link_only',
  last_checked_at timestamptz, last_checked_by uuid references auth.users(id) on delete set null,
  monitoring_enabled boolean not null default false, monitoring_approved_at timestamptz,
  monitoring_approved_by uuid references auth.users(id) on delete set null, notes text,
  active boolean not null default true, created_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
  check (monitoring_enabled = false or (monitoring_approved_at is not null and monitoring_approved_by is not null)),
  check (source_url ~* '^https?://'),
  check (authority_evidence_url is null or authority_evidence_url ~* '^https?://')
);
create index registered_sources_authority_idx on cms.registered_sources(authority_id);
create index registered_sources_status_idx on cms.registered_sources(verification_status,active);
create table cms.source_verifications (
  id uuid primary key default gen_random_uuid(), source_id uuid not null references cms.registered_sources(id) on delete restrict,
  verification_status cms.source_verification_status not null, evidence_url text, notes text,
  verified_by uuid references auth.users(id) on delete set null, verified_at timestamptz not null default now(),
  check (evidence_url is null or evidence_url ~* '^https?://')
);
create index source_verifications_source_time_idx on cms.source_verifications(source_id,verified_at desc);

create table cms.documents (
  id uuid primary key default gen_random_uuid(),
  authority_id uuid references cms.authorities(id) on delete restrict,
  source_id uuid references cms.registered_sources(id) on delete restrict,
  document_number text, normalized_document_number text, title text not null, issuer_name text not null,
  issue_date date, effective_date date, deadline date, original_url text not null, original_language text,
  checksum_sha256 text, verification_status cms.source_verification_status not null default 'pending',
  verification_evidence_url text, verified_by uuid references auth.users(id) on delete set null,
  verified_at timestamptz, notes text, created_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
  check (original_url ~* '^https?://'),
  check (checksum_sha256 is null or checksum_sha256 ~* '^[0-9a-f]{64}$'),
  check ((verification_status = 'verified' and verified_at is not null) or verification_status <> 'verified')
);
create index documents_number_idx on cms.documents(normalized_document_number);
create index documents_authority_date_idx on cms.documents(authority_id,issue_date desc);
create index documents_source_idx on cms.documents(source_id);
create table cms.document_relationships (
  id uuid primary key default gen_random_uuid(),
  from_document_id uuid not null references cms.documents(id) on delete restrict,
  to_document_id uuid not null references cms.documents(id) on delete restrict,
  relationship cms.document_relationship_kind not null, note text,
  created_by uuid references auth.users(id) on delete set null, created_at timestamptz not null default now(),
  check (from_document_id <> to_document_id), unique (from_document_id,to_document_id,relationship)
);
create index document_relationships_target_idx on cms.document_relationships(to_document_id,relationship);

create table cms.categories (
  category_key text primary key, title_hi text not null, title_en text, description text,
  active boolean not null default true, sort_order integer not null default 0,
  created_at timestamptz not null default now(),
  check (category_key ~ '^[a-z0-9]+(?:-[a-z0-9]+)*$')
);
create table cms.content_items (
  id uuid primary key default gen_random_uuid(), slug text not null unique,
  content_kind cms.content_kind not null, primary_category_key text references cms.categories(category_key) on delete restrict,
  status cms.content_status not null default 'draft', visibility text not null default 'hidden',
  current_version_id uuid, current_published_version_id uuid,
  created_by uuid references auth.users(id) on delete set null, updated_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(), archived_at timestamptz,
  check (slug ~ '^[a-z0-9]+(?:-[a-z0-9]+)*$'),
  check (visibility in ('public','hidden','restricted')),
  check (status <> 'published' or visibility = 'public')
);
create table cms.content_versions (
  id uuid primary key default gen_random_uuid(), content_id uuid not null references cms.content_items(id) on delete restrict,
  version_number integer not null, status cms.content_status not null default 'draft',
  title text not null, summary text not null default '', body jsonb not null default '{}'::jsonb,
  tags text[] not null default '{}', audience text[] not null default '{}',
  issuer_name text, document_number text, issue_date date, effective_from date, effective_until date, deadline date,
  published_at timestamptz, last_verified_at timestamptz,
  applicability_status cms.applicability_status not null default 'unknown',
  applicability_summary text not null default '', applicability_conditions jsonb not null default '[]'::jsonb,
  validity_status cms.validity_status not null default 'unknown',
  urgency text not null default 'normal', change_reason text not null, change_summary text,
  created_by uuid references auth.users(id) on delete set null, created_at timestamptz not null default now(),
  unique (content_id,version_number),
  check (jsonb_typeof(body) = 'object'),
  check (jsonb_typeof(applicability_conditions) = 'array'),
  check (urgency in ('normal','important','immediate')),
  check (effective_from is null or effective_until is null or effective_until >= effective_from)
);
alter table cms.content_items add constraint content_current_version_fk
  foreign key (current_version_id) references cms.content_versions(id) on delete set null;
alter table cms.content_items add constraint content_published_version_fk
  foreign key (current_published_version_id) references cms.content_versions(id) on delete set null;
create index content_items_status_idx on cms.content_items(status,updated_at desc);
create index content_items_category_idx on cms.content_items(primary_category_key,status);
create index content_versions_content_idx on cms.content_versions(content_id,version_number desc);
create index content_versions_status_idx on cms.content_versions(status,created_at desc);

create table cms.content_version_sources (
  content_version_id uuid not null references cms.content_versions(id) on delete restrict,
  source_id uuid not null references cms.registered_sources(id) on delete restrict,
  evidence_note text, primary_source boolean not null default false, created_at timestamptz not null default now(),
  primary key (content_version_id,source_id)
);
create unique index content_version_single_primary_source on cms.content_version_sources(content_version_id) where primary_source;
create table cms.content_version_documents (
  content_version_id uuid not null references cms.content_versions(id) on delete restrict,
  document_id uuid not null references cms.documents(id) on delete restrict,
  primary_document boolean not null default false, created_at timestamptz not null default now(),
  primary key (content_version_id,document_id)
);
create unique index content_version_single_primary_document on cms.content_version_documents(content_version_id) where primary_document;

create table cms.review_tasks (
  id uuid primary key default gen_random_uuid(),
  content_version_id uuid not null references cms.content_versions(id) on delete restrict,
  review_kind cms.review_kind not null, status cms.review_status not null default 'pending',
  assigned_to uuid references auth.users(id) on delete set null,
  created_by uuid references auth.users(id) on delete set null,
  resolved_by uuid references auth.users(id) on delete set null, resolution_note text,
  created_at timestamptz not null default now(), resolved_at timestamptz,
  check ((status = 'pending' and resolved_at is null) or status <> 'pending')
);
create index review_tasks_queue_idx on cms.review_tasks(review_kind,status,created_at desc);
create index review_tasks_assignee_idx on cms.review_tasks(assigned_to,status);
create table cms.workflow_events (
  id uuid primary key default gen_random_uuid(),
  content_item_id uuid not null references cms.content_items(id) on delete restrict,
  content_version_id uuid references cms.content_versions(id) on delete restrict,
  event_key text not null, from_status cms.content_status, to_status cms.content_status,
  actor_id uuid references auth.users(id) on delete set null, note text,
  metadata jsonb not null default '{}'::jsonb, created_at timestamptz not null default now(),
  check (jsonb_typeof(metadata) = 'object')
);
create index workflow_events_content_time_idx on cms.workflow_events(content_item_id,created_at desc);

create table cms.resources (
  id uuid primary key default gen_random_uuid(), slug text not null unique,
  status cms.content_status not null default 'draft',
  current_version_id uuid, current_published_version_id uuid,
  created_by uuid references auth.users(id) on delete set null, updated_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
  check (slug ~ '^[a-z0-9]+(?:-[a-z0-9]+)*$')
);
create table cms.resource_versions (
  id uuid primary key default gen_random_uuid(), resource_id uuid not null references cms.resources(id) on delete restrict,
  version_number integer not null, title text not null, description text not null default '',
  category_key text, class_level text, subject text, resource_type text not null, language text not null,
  author_or_publisher text not null, source_url text not null,
  source_verification_status cms.source_verification_status not null default 'pending',
  rights_status cms.resource_rights_status not null default 'unknown',
  rights_evidence_url text, can_download boolean not null default false, download_url text, file_asset_id uuid,
  file_format text, file_size_bytes bigint, edition text, change_reason text not null,
  created_by uuid references auth.users(id) on delete set null, created_at timestamptz not null default now(),
  unique (resource_id,version_number),
  check (source_url ~* '^https?://'),
  check (rights_evidence_url is null or rights_evidence_url ~* '^https?://'),
  check (download_url is null or download_url ~* '^https?://'),
  check (can_download = false or (rights_status in ('verified_permission','public_domain','permitted_official_publication') and rights_evidence_url is not null and download_url is not null)),
  check (file_size_bytes is null or file_size_bytes >= 0)
);
alter table cms.resources add constraint resources_current_version_fk
  foreign key (current_version_id) references cms.resource_versions(id) on delete set null;
alter table cms.resources add constraint resources_published_version_fk
  foreign key (current_published_version_id) references cms.resource_versions(id) on delete set null;
create index resource_versions_resource_idx on cms.resource_versions(resource_id,version_number desc);
create index resource_versions_rights_idx on cms.resource_versions(rights_status,can_download);

create table cms.asset_records (
  id uuid primary key default gen_random_uuid(), bucket_name text not null, object_path text not null,
  original_file_name text not null, mime_type text not null, file_size_bytes bigint not null,
  checksum_sha256 text, scan_status text not null default 'pending', visibility text not null default 'private',
  uploaded_by uuid references auth.users(id) on delete set null, created_at timestamptz not null default now(),
  unique (bucket_name,object_path), check (file_size_bytes > 0),
  check (scan_status in ('pending','clean','quarantined','failed')),
  check (visibility in ('private','public_approved')),
  check (checksum_sha256 is null or checksum_sha256 ~* '^[0-9a-f]{64}$')
);
alter table cms.resource_versions add constraint resource_file_asset_fk
  foreign key (file_asset_id) references cms.asset_records(id) on delete set null;
create table cms.rights_evidence (
  id uuid primary key default gen_random_uuid(),
  resource_version_id uuid not null references cms.resource_versions(id) on delete restrict,
  rights_status cms.resource_rights_status not null, evidence_url text, notes text,
  verified_by uuid references auth.users(id) on delete set null, verified_at timestamptz not null default now(),
  check (evidence_url is null or evidence_url ~* '^https?://')
);
create index rights_evidence_resource_time_idx on cms.rights_evidence(resource_version_id,verified_at desc);

create table cms.correction_reports (
  id uuid primary key default gen_random_uuid(),
  content_item_id uuid references cms.content_items(id) on delete restrict,
  content_version_id uuid references cms.content_versions(id) on delete restrict,
  target_url text, report_type text not null, description text not null, evidence_url text,
  reporter_contact text, status cms.correction_status not null default 'pending',
  assigned_to uuid references auth.users(id) on delete set null, resolution_note text,
  resolved_by uuid references auth.users(id) on delete set null, resolved_at timestamptz,
  created_at timestamptz not null default now(),
  check (content_item_id is not null or target_url is not null),
  check (target_url is null or target_url ~* '^https?://'),
  check (evidence_url is null or evidence_url ~* '^https?://')
);
create index correction_reports_queue_idx on cms.correction_reports(status,created_at desc);
create table cms.audit_events (
  id uuid primary key default gen_random_uuid(),
  actor_id uuid references auth.users(id) on delete set null, action_key text not null,
  entity_type text not null, entity_id uuid, before_state jsonb, after_state jsonb, request_id text,
  created_at timestamptz not null default now(),
  check (before_state is null or jsonb_typeof(before_state) = 'object'),
  check (after_state is null or jsonb_typeof(after_state) = 'object')
);
create index audit_events_entity_idx on cms.audit_events(entity_type,entity_id,created_at desc);
create index audit_events_actor_time_idx on cms.audit_events(actor_id,created_at desc);

create or replace function cms_private.set_updated_at()
returns trigger language plpgsql security invoker set search_path = ''
as $function$
begin
  new.updated_at = pg_catalog.now();
  return new;
end;
$function$;
revoke all on function cms_private.set_updated_at() from public,anon,authenticated;
create trigger user_profiles_set_updated_at before update on cms.user_profiles for each row execute function cms_private.set_updated_at();
create trigger authorities_set_updated_at before update on cms.authorities for each row execute function cms_private.set_updated_at();
create trigger registered_sources_set_updated_at before update on cms.registered_sources for each row execute function cms_private.set_updated_at();
create trigger documents_set_updated_at before update on cms.documents for each row execute function cms_private.set_updated_at();
create trigger content_items_set_updated_at before update on cms.content_items for each row execute function cms_private.set_updated_at();
create trigger resources_set_updated_at before update on cms.resources for each row execute function cms_private.set_updated_at();

insert into cms.cms_roles(role_key,label,description) values
('contributor','Contributor','Creates drafts and supplies source/document evidence; cannot approve or publish.'),
('editor','Editor','Reviews language, completeness, structure and source linkage; cannot publish.'),
('subject_reviewer','Subject Reviewer','Reviews subject accuracy, applicability and interpretation; cannot publish.'),
('publisher','Publisher','Publishes only after required independent editorial and subject approvals.'),
('administrator','Administrator','Manages accounts and configuration; has no automatic review or publish authority.');

insert into cms.permissions(permission_key,description) values
('cms.read','Read internal CMS records.'),
('content.create','Create a new content item and draft version.'),
('content.edit_own','Edit own content drafts.'),
('content.edit_any','Edit any eligible content draft.'),
('content.submit','Submit a draft into the editorial workflow.'),
('source.read','Read registered sources and verification history.'),
('source.manage','Create and maintain registered sources and verification records.'),
('document.read','Read official document metadata and relationships.'),
('document.manage','Create and maintain document metadata and relationships.'),
('resource.read','Read resource metadata and rights evidence.'),
('resource.manage','Create and maintain resource records and rights evidence.'),
('review.editorial','Perform editorial review and request changes or approve.'),
('review.subject','Perform subject and applicability review and request changes or approve.'),
('content.publish','Publish content after all independent required approvals.'),
('correction.triage','Triage and resolve public correction reports.'),
('users.manage','Manage CMS user access and role assignments.'),
('audit.read','Read immutable CMS audit history.');

insert into cms.role_permissions(role_key,permission_key)
select 'contributor',permission_key from cms.permissions
where permission_key in ('cms.read','content.create','content.edit_own','content.submit','source.read','document.read','document.manage','resource.read');
insert into cms.role_permissions(role_key,permission_key)
select 'editor',permission_key from cms.permissions
where permission_key in ('cms.read','content.edit_any','source.read','source.manage','document.read','document.manage','resource.read','resource.manage','review.editorial','correction.triage');
insert into cms.role_permissions(role_key,permission_key)
select 'subject_reviewer',permission_key from cms.permissions
where permission_key in ('cms.read','source.read','document.read','resource.read','review.subject');
insert into cms.role_permissions(role_key,permission_key)
select 'publisher',permission_key from cms.permissions
where permission_key in ('cms.read','content.publish','source.read','document.read','resource.read','audit.read');
insert into cms.role_permissions(role_key,permission_key)
select 'administrator',permission_key from cms.permissions
where permission_key in ('cms.read','users.manage','source.read','source.manage','document.read','document.manage','resource.read','resource.manage','correction.triage','audit.read');

revoke all privileges on all tables in schema cms from public,anon,authenticated;
revoke all privileges on all sequences in schema cms from public,anon,authenticated;
grant all privileges on all tables in schema cms to service_role;
grant all privileges on all sequences in schema cms to service_role;
alter default privileges in schema cms revoke all on tables from public,anon,authenticated;
alter default privileges in schema cms grant all on tables to service_role;
alter default privileges in schema cms revoke all on sequences from public,anon,authenticated;
alter default privileges in schema cms grant all on sequences to service_role;

do $rls$
declare t record;
begin
  for t in select tablename from pg_catalog.pg_tables where schemaname='cms'
  loop
    execute pg_catalog.format('alter table cms.%I enable row level security',t.tablename);
    execute pg_catalog.format('alter table cms.%I force row level security',t.tablename);
  end loop;
end;
$rls$;
commit;
