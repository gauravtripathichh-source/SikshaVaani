-- ShikshaVaani CMS schema snapshot

-- Generated from the Supabase database on 2026-12-15.

-- Contains schema, privileges, safe editorial configuration, and source registry only.

-- Does NOT contain Auth users, user role assignments, bootstrap-token records, audit events, drafts, or public content.

-- Apply to a fresh Supabase database; do not apply over an existing database.

create extension if not exists pgcrypto with schema extensions;

create schema if not exists cms;

create schema if not exists cms_private;

create schema if not exists cms_public;

grant usage on schema cms to service_role;

grant usage on schema cms_private to service_role;

grant usage on schema cms_public to anon, authenticated, service_role;

create type cms.applicability_status as enum ('applicable', 'not_applicable', 'confirmation_pending', 'unknown');

create type cms.content_kind as enum ('order', 'circular', 'notice', 'announcement', 'guide');

create type cms.content_status as enum ('draft', 'in_review', 'changes_requested', 'approved', 'published', 'superseded', 'archived');

create type cms.correction_status as enum ('pending', 'triaged', 'under_review', 'resolved', 'rejected');

create type cms.document_relationship_kind as enum ('amends', 'clarifies', 'supersedes', 'withdraws', 'references', 'corrects');

create type cms.resource_rights_status as enum ('verified_permission', 'public_domain', 'permitted_official_publication', 'restricted', 'unknown');

create type cms.review_kind as enum ('editorial', 'subject', 'publisher');

create type cms.review_status as enum ('pending', 'approved', 'changes_requested', 'rejected', 'cancelled');

create type cms.source_class as enum ('primary_official', 'official_discovery', 'discovery_only');

create type cms.source_trust_level as enum ('high', 'medium', 'low', 'unassessed');

create type cms.source_verification_status as enum ('verified', 'pending', 'unverified', 'failed');

create type cms.validity_status as enum ('current', 'amended', 'superseded', 'withdrawn', 'historical', 'unknown');

create table cms.asset_records (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  bucket_name text NOT NULL,
  object_path text NOT NULL,
  original_file_name text NOT NULL,
  mime_type text NOT NULL,
  file_size_bytes bigint NOT NULL,
  checksum_sha256 text,
  scan_status text DEFAULT 'pending'::text NOT NULL,
  visibility text DEFAULT 'private'::text NOT NULL,
  uploaded_by uuid,
  created_at timestamp with time zone DEFAULT now() NOT NULL,
  CONSTRAINT asset_checksum_hex CHECK (checksum_sha256 IS NULL OR checksum_sha256 ~* '^[0-9a-f]{64}$'::text),
  CONSTRAINT asset_path_unique UNIQUE (bucket_name, object_path),
  CONSTRAINT asset_records_pkey PRIMARY KEY (id),
  CONSTRAINT asset_scan_status CHECK (scan_status = ANY (ARRAY['pending'::text, 'clean'::text, 'quarantined'::text, 'failed'::text])),
  CONSTRAINT asset_size_positive CHECK (file_size_bytes > 0),
  CONSTRAINT asset_visibility CHECK (visibility = ANY (ARRAY['private'::text, 'public_approved'::text]))
);

create table cms.audit_events (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  actor_id uuid,
  action_key text NOT NULL,
  entity_type text NOT NULL,
  entity_id uuid,
  before_state jsonb,
  after_state jsonb,
  request_id text,
  created_at timestamp with time zone DEFAULT now() NOT NULL,
  CONSTRAINT audit_after_object CHECK (after_state IS NULL OR jsonb_typeof(after_state) = 'object'::text),
  CONSTRAINT audit_before_object CHECK (before_state IS NULL OR jsonb_typeof(before_state) = 'object'::text),
  CONSTRAINT audit_events_pkey PRIMARY KEY (id)
);

create table cms.authorities (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  name text NOT NULL,
  short_name text,
  jurisdiction text DEFAULT 'Madhya Pradesh'::text NOT NULL,
  canonical_website text,
  evidence_url text,
  notes text,
  active boolean DEFAULT true NOT NULL,
  created_by uuid,
  created_at timestamp with time zone DEFAULT now() NOT NULL,
  updated_at timestamp with time zone DEFAULT now() NOT NULL,
  authority_key text,
  authority_identity_status text DEFAULT 'needs_reverification'::text NOT NULL,
  CONSTRAINT authorities_pkey PRIMARY KEY (id),
  CONSTRAINT authority_identity_status_valid CHECK (authority_identity_status = ANY (ARRAY['verified'::text, 'needs_reverification'::text]))
);

create table cms.categories (
  category_key text NOT NULL,
  title_hi text NOT NULL,
  title_en text,
  description text,
  active boolean DEFAULT true NOT NULL,
  sort_order integer DEFAULT 0 NOT NULL,
  created_at timestamp with time zone DEFAULT now() NOT NULL,
  CONSTRAINT categories_key_slug CHECK (category_key ~ '^[a-z0-9]+(?:-[a-z0-9]+)*$'::text),
  CONSTRAINT categories_pkey PRIMARY KEY (category_key)
);

create table cms.cms_roles (
  role_key text NOT NULL,
  label text NOT NULL,
  description text NOT NULL,
  created_at timestamp with time zone DEFAULT now() NOT NULL,
  CONSTRAINT cms_roles_key_valid CHECK (role_key = ANY (ARRAY['contributor'::text, 'editor'::text, 'subject_reviewer'::text, 'publisher'::text, 'administrator'::text])),
  CONSTRAINT cms_roles_pkey PRIMARY KEY (role_key)
);

create table cms.content_items (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  slug text NOT NULL,
  content_kind cms.content_kind NOT NULL,
  primary_category_key text,
  status cms.content_status DEFAULT 'draft'::cms.content_status NOT NULL,
  visibility text DEFAULT 'hidden'::text NOT NULL,
  current_version_id uuid,
  current_published_version_id uuid,
  created_by uuid,
  updated_by uuid,
  created_at timestamp with time zone DEFAULT now() NOT NULL,
  updated_at timestamp with time zone DEFAULT now() NOT NULL,
  archived_at timestamp with time zone,
  CONSTRAINT content_items_pkey PRIMARY KEY (id),
  CONSTRAINT content_items_slug_key UNIQUE (slug),
  CONSTRAINT content_slug_valid CHECK (slug ~ '^[a-z0-9]+(?:-[a-z0-9]+)*$'::text),
  CONSTRAINT content_visibility_valid CHECK (visibility = ANY (ARRAY['public'::text, 'hidden'::text, 'restricted'::text])),
  CONSTRAINT published_requires_visibility CHECK (status <> 'published'::cms.content_status OR visibility = 'public'::text)
);

create table cms.content_version_documents (
  content_version_id uuid NOT NULL,
  document_id uuid NOT NULL,
  primary_document boolean DEFAULT false NOT NULL,
  created_at timestamp with time zone DEFAULT now() NOT NULL,
  CONSTRAINT content_version_documents_pkey PRIMARY KEY (content_version_id, document_id)
);

create table cms.content_version_sources (
  content_version_id uuid NOT NULL,
  source_id uuid NOT NULL,
  evidence_note text,
  primary_source boolean DEFAULT false NOT NULL,
  created_at timestamp with time zone DEFAULT now() NOT NULL,
  CONSTRAINT content_version_sources_pkey PRIMARY KEY (content_version_id, source_id)
);

create table cms.content_versions (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  content_id uuid NOT NULL,
  version_number integer NOT NULL,
  status cms.content_status DEFAULT 'draft'::cms.content_status NOT NULL,
  title text NOT NULL,
  summary text DEFAULT ''::text NOT NULL,
  body jsonb DEFAULT '{}'::jsonb NOT NULL,
  tags text[] DEFAULT '{}'::text[] NOT NULL,
  audience text[] DEFAULT '{}'::text[] NOT NULL,
  issuer_name text,
  document_number text,
  issue_date date,
  effective_from date,
  effective_until date,
  deadline date,
  published_at timestamp with time zone,
  last_verified_at timestamp with time zone,
  applicability_status cms.applicability_status DEFAULT 'unknown'::cms.applicability_status NOT NULL,
  applicability_summary text DEFAULT ''::text NOT NULL,
  applicability_conditions jsonb DEFAULT '[]'::jsonb NOT NULL,
  validity_status cms.validity_status DEFAULT 'unknown'::cms.validity_status NOT NULL,
  urgency text DEFAULT 'normal'::text NOT NULL,
  change_reason text NOT NULL,
  change_summary text,
  created_by uuid,
  created_at timestamp with time zone DEFAULT now() NOT NULL,
  hindi_explanation jsonb DEFAULT '{"summary": "", "cautions": [], "keyPoints": [], "requiredActions": []}'::jsonb NOT NULL,
  CONSTRAINT applicability_conditions_array CHECK (jsonb_typeof(applicability_conditions) = 'array'::text),
  CONSTRAINT content_body_object CHECK (jsonb_typeof(body) = 'object'::text),
  CONSTRAINT content_urgency_valid CHECK (urgency = ANY (ARRAY['normal'::text, 'important'::text, 'immediate'::text])),
  CONSTRAINT content_version_unique UNIQUE (content_id, version_number),
  CONSTRAINT content_versions_pkey PRIMARY KEY (id),
  CONSTRAINT effective_date_order CHECK (effective_from IS NULL OR effective_until IS NULL OR effective_until >= effective_from),
  CONSTRAINT hindi_explanation_arrays CHECK (jsonb_typeof(COALESCE(hindi_explanation -> 'keyPoints'::text, '[]'::jsonb)) = 'array'::text AND jsonb_typeof(COALESCE(hindi_explanation -> 'requiredActions'::text, '[]'::jsonb)) = 'array'::text AND jsonb_typeof(COALESCE(hindi_explanation -> 'cautions'::text, '[]'::jsonb)) = 'array'::text),
  CONSTRAINT hindi_explanation_object CHECK (jsonb_typeof(hindi_explanation) = 'object'::text)
);

create table cms.correction_reports (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  content_item_id uuid,
  content_version_id uuid,
  target_url text,
  report_type text NOT NULL,
  description text NOT NULL,
  evidence_url text,
  reporter_contact text,
  status cms.correction_status DEFAULT 'pending'::cms.correction_status NOT NULL,
  assigned_to uuid,
  resolution_note text,
  resolved_by uuid,
  resolved_at timestamp with time zone,
  created_at timestamp with time zone DEFAULT now() NOT NULL,
  CONSTRAINT correction_evidence_url_http CHECK (evidence_url IS NULL OR evidence_url ~* '^https?://'::text),
  CONSTRAINT correction_reports_pkey PRIMARY KEY (id),
  CONSTRAINT correction_target_required CHECK (content_item_id IS NOT NULL OR target_url IS NOT NULL),
  CONSTRAINT correction_target_url_http CHECK (target_url IS NULL OR target_url ~* '^https?://'::text)
);

create table cms.document_relationships (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  from_document_id uuid NOT NULL,
  to_document_id uuid NOT NULL,
  relationship cms.document_relationship_kind NOT NULL,
  note text,
  created_by uuid,
  created_at timestamp with time zone DEFAULT now() NOT NULL,
  CONSTRAINT document_relationship_not_self CHECK (from_document_id <> to_document_id),
  CONSTRAINT document_relationships_from_document_id_to_document_id_rela_key UNIQUE (from_document_id, to_document_id, relationship),
  CONSTRAINT document_relationships_pkey PRIMARY KEY (id)
);

create table cms.documents (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  authority_id uuid,
  source_id uuid,
  document_number text,
  normalized_document_number text,
  title text NOT NULL,
  issuer_name text NOT NULL,
  issue_date date,
  effective_date date,
  deadline date,
  original_url text NOT NULL,
  original_language text,
  checksum_sha256 text,
  verification_status cms.source_verification_status DEFAULT 'pending'::cms.source_verification_status NOT NULL,
  verification_evidence_url text,
  verified_by uuid,
  verified_at timestamp with time zone,
  notes text,
  created_by uuid,
  created_at timestamp with time zone DEFAULT now() NOT NULL,
  updated_at timestamp with time zone DEFAULT now() NOT NULL,
  CONSTRAINT document_checksum_hex CHECK (checksum_sha256 IS NULL OR checksum_sha256 ~* '^[0-9a-f]{64}$'::text),
  CONSTRAINT document_original_url_http CHECK (original_url ~* '^https?://'::text),
  CONSTRAINT document_verification_pair CHECK (verification_status = 'verified'::cms.source_verification_status AND verified_at IS NOT NULL OR verification_status <> 'verified'::cms.source_verification_status),
  CONSTRAINT documents_pkey PRIMARY KEY (id)
);

create table cms.permissions (
  permission_key text NOT NULL,
  description text NOT NULL,
  CONSTRAINT permissions_pkey PRIMARY KEY (permission_key)
);

create table cms.registered_sources (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  authority_id uuid,
  name text NOT NULL,
  source_url text NOT NULL,
  canonical_host text NOT NULL,
  source_class cms.source_class DEFAULT 'discovery_only'::cms.source_class NOT NULL,
  trust_level cms.source_trust_level DEFAULT 'unassessed'::cms.source_trust_level NOT NULL,
  verification_status cms.source_verification_status DEFAULT 'pending'::cms.source_verification_status NOT NULL,
  authority_evidence_url text,
  allowed_use text DEFAULT 'link_only'::text NOT NULL,
  last_checked_at timestamp with time zone,
  last_checked_by uuid,
  monitoring_enabled boolean DEFAULT false NOT NULL,
  monitoring_approved_at timestamp with time zone,
  monitoring_approved_by uuid,
  notes text,
  active boolean DEFAULT true NOT NULL,
  created_by uuid,
  created_at timestamp with time zone DEFAULT now() NOT NULL,
  updated_at timestamp with time zone DEFAULT now() NOT NULL,
  source_key text,
  authority_identity_status text DEFAULT 'needs_reverification'::text NOT NULL,
  endpoint_kind text DEFAULT 'department_landing'::text NOT NULL,
  endpoint_status text DEFAULT 'live_access_not_confirmed'::text NOT NULL,
  category_coverage text[] DEFAULT '{}'::text[] NOT NULL,
  monitoring_mode text DEFAULT 'manual_only'::text NOT NULL,
  monitoring_prerequisites jsonb DEFAULT '{"rateLimitDefined": false, "liveListingVerified": false, "termsAndRobotsReviewed": false, "automatedAccessPermitted": false}'::jsonb NOT NULL,
  last_reviewed_on date,
  review_note text,
  CONSTRAINT monitoring_requires_approval CHECK (monitoring_enabled = false OR monitoring_approved_at IS NOT NULL AND monitoring_approved_by IS NOT NULL),
  CONSTRAINT registered_sources_pkey PRIMARY KEY (id),
  CONSTRAINT source_authority_identity_status_valid CHECK (authority_identity_status = ANY (ARRAY['verified'::text, 'needs_reverification'::text])),
  CONSTRAINT source_endpoint_kind_valid CHECK (endpoint_kind = ANY (ARRAY['public_listing'::text, 'department_landing'::text, 'login_portal'::text, 'archive_listing'::text, 'public_notice_page'::text])),
  CONSTRAINT source_endpoint_status_valid CHECK (endpoint_status = ANY (ARRAY['usable_public_listing'::text, 'login_gated'::text, 'stale_listing'::text, 'freshness_conflict'::text, 'live_access_not_confirmed'::text])),
  CONSTRAINT source_evidence_http CHECK (authority_evidence_url IS NULL OR authority_evidence_url ~* '^https?://'::text),
  CONSTRAINT source_monitoring_mode_valid CHECK (monitoring_mode = ANY (ARRAY['candidate'::text, 'manual_only'::text, 'paused'::text])),
  CONSTRAINT source_monitoring_only_all_gates CHECK (monitoring_enabled = false OR (monitoring_prerequisites ->> 'liveListingVerified'::text) = 'true'::text AND (monitoring_prerequisites ->> 'automatedAccessPermitted'::text) = 'true'::text AND (monitoring_prerequisites ->> 'termsAndRobotsReviewed'::text) = 'true'::text AND (monitoring_prerequisites ->> 'rateLimitDefined'::text) = 'true'::text),
  CONSTRAINT source_monitoring_prerequisites_object CHECK (jsonb_typeof(monitoring_prerequisites) = 'object'::text),
  CONSTRAINT source_url_http CHECK (source_url ~* '^https?://'::text)
);

create table cms.resource_review_tasks (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  resource_version_id uuid NOT NULL,
  review_kind cms.review_kind NOT NULL,
  status cms.review_status DEFAULT 'pending'::cms.review_status NOT NULL,
  assigned_to uuid,
  created_by uuid,
  resolved_by uuid,
  resolution_note text,
  created_at timestamp with time zone DEFAULT now() NOT NULL,
  resolved_at timestamp with time zone,
  CONSTRAINT resource_review_tasks_check CHECK (status = 'pending'::cms.review_status AND resolved_at IS NULL OR status <> 'pending'::cms.review_status),
  CONSTRAINT resource_review_tasks_pkey PRIMARY KEY (id)
);

create table cms.resource_versions (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  resource_id uuid NOT NULL,
  version_number integer NOT NULL,
  title text NOT NULL,
  description text DEFAULT ''::text NOT NULL,
  category_key text,
  class_level text,
  subject text,
  resource_type text NOT NULL,
  language text NOT NULL,
  author_or_publisher text NOT NULL,
  source_url text NOT NULL,
  source_verification_status cms.source_verification_status DEFAULT 'pending'::cms.source_verification_status NOT NULL,
  rights_status cms.resource_rights_status DEFAULT 'unknown'::cms.resource_rights_status NOT NULL,
  rights_evidence_url text,
  can_download boolean DEFAULT false NOT NULL,
  download_url text,
  file_asset_id uuid,
  file_format text,
  file_size_bytes bigint,
  edition text,
  change_reason text NOT NULL,
  created_by uuid,
  created_at timestamp with time zone DEFAULT now() NOT NULL,
  source_id uuid,
  CONSTRAINT resource_download_requires_rights CHECK (can_download = false OR (rights_status = ANY (ARRAY['verified_permission'::cms.resource_rights_status, 'public_domain'::cms.resource_rights_status, 'permitted_official_publication'::cms.resource_rights_status])) AND rights_evidence_url IS NOT NULL AND download_url IS NOT NULL),
  CONSTRAINT resource_download_url_http CHECK (download_url IS NULL OR download_url ~* '^https?://'::text),
  CONSTRAINT resource_file_size_nonnegative CHECK (file_size_bytes IS NULL OR file_size_bytes >= 0),
  CONSTRAINT resource_rights_evidence_http CHECK (rights_evidence_url IS NULL OR rights_evidence_url ~* '^https?://'::text),
  CONSTRAINT resource_source_url_http CHECK (source_url ~* '^https?://'::text),
  CONSTRAINT resource_versions_pkey PRIMARY KEY (id),
  CONSTRAINT resource_versions_resource_id_version_number_key UNIQUE (resource_id, version_number)
);

create table cms.resource_workflow_events (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  resource_id uuid NOT NULL,
  resource_version_id uuid,
  event_key text NOT NULL,
  from_status cms.content_status,
  to_status cms.content_status,
  actor_id uuid,
  note text,
  metadata jsonb DEFAULT '{}'::jsonb NOT NULL,
  created_at timestamp with time zone DEFAULT now() NOT NULL,
  CONSTRAINT resource_workflow_events_metadata_check CHECK (jsonb_typeof(metadata) = 'object'::text),
  CONSTRAINT resource_workflow_events_pkey PRIMARY KEY (id)
);

create table cms.resources (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  slug text NOT NULL,
  status cms.content_status DEFAULT 'draft'::cms.content_status NOT NULL,
  current_version_id uuid,
  current_published_version_id uuid,
  created_by uuid,
  updated_by uuid,
  created_at timestamp with time zone DEFAULT now() NOT NULL,
  updated_at timestamp with time zone DEFAULT now() NOT NULL,
  CONSTRAINT resource_slug_valid CHECK (slug ~ '^[a-z0-9]+(?:-[a-z0-9]+)*$'::text),
  CONSTRAINT resources_pkey PRIMARY KEY (id),
  CONSTRAINT resources_slug_key UNIQUE (slug)
);

create table cms.review_tasks (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  content_version_id uuid NOT NULL,
  review_kind cms.review_kind NOT NULL,
  status cms.review_status DEFAULT 'pending'::cms.review_status NOT NULL,
  assigned_to uuid,
  created_by uuid,
  resolved_by uuid,
  resolution_note text,
  created_at timestamp with time zone DEFAULT now() NOT NULL,
  resolved_at timestamp with time zone,
  CONSTRAINT review_resolution_pair CHECK (status = 'pending'::cms.review_status AND resolved_at IS NULL OR status <> 'pending'::cms.review_status),
  CONSTRAINT review_tasks_pkey PRIMARY KEY (id)
);

create table cms.rights_evidence (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  resource_version_id uuid NOT NULL,
  rights_status cms.resource_rights_status NOT NULL,
  evidence_url text,
  notes text,
  verified_by uuid,
  verified_at timestamp with time zone DEFAULT now() NOT NULL,
  CONSTRAINT rights_evidence_http CHECK (evidence_url IS NULL OR evidence_url ~* '^https?://'::text),
  CONSTRAINT rights_evidence_pkey PRIMARY KEY (id)
);

create table cms.role_permissions (
  role_key text NOT NULL,
  permission_key text NOT NULL,
  CONSTRAINT role_permissions_pkey PRIMARY KEY (role_key, permission_key)
);

create table cms.source_verifications (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  source_id uuid NOT NULL,
  verification_status cms.source_verification_status NOT NULL,
  evidence_url text,
  notes text,
  verified_by uuid,
  verified_at timestamp with time zone DEFAULT now() NOT NULL,
  CONSTRAINT source_verification_evidence_http CHECK (evidence_url IS NULL OR evidence_url ~* '^https?://'::text),
  CONSTRAINT source_verifications_pkey PRIMARY KEY (id)
);

create table cms.user_profiles (
  user_id uuid NOT NULL,
  display_name text,
  active boolean DEFAULT true NOT NULL,
  created_at timestamp with time zone DEFAULT now() NOT NULL,
  updated_at timestamp with time zone DEFAULT now() NOT NULL,
  CONSTRAINT user_profiles_pkey PRIMARY KEY (user_id)
);

create table cms.user_role_assignments (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  user_id uuid NOT NULL,
  role_key text NOT NULL,
  assigned_by uuid,
  assigned_at timestamp with time zone DEFAULT now() NOT NULL,
  revoked_by uuid,
  revoked_at timestamp with time zone,
  note text,
  CONSTRAINT role_revocation_pair CHECK (revoked_at IS NULL AND revoked_by IS NULL OR revoked_at IS NOT NULL),
  CONSTRAINT user_role_assignments_pkey PRIMARY KEY (id)
);

create table cms.workflow_events (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  content_item_id uuid NOT NULL,
  content_version_id uuid,
  event_key text NOT NULL,
  from_status cms.content_status,
  to_status cms.content_status,
  actor_id uuid,
  note text,
  metadata jsonb DEFAULT '{}'::jsonb NOT NULL,
  created_at timestamp with time zone DEFAULT now() NOT NULL,
  CONSTRAINT workflow_events_pkey PRIMARY KEY (id),
  CONSTRAINT workflow_metadata_object CHECK (jsonb_typeof(metadata) = 'object'::text)
);

create table cms_private.bootstrap_tokens (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  token_digest bytea NOT NULL,
  expires_at timestamp with time zone NOT NULL,
  claimed_at timestamp with time zone,
  claimed_by uuid,
  created_at timestamp with time zone DEFAULT now() NOT NULL,
  CONSTRAINT bootstrap_claim_pair CHECK (claimed_at IS NULL AND claimed_by IS NULL OR claimed_at IS NOT NULL),
  CONSTRAINT bootstrap_tokens_pkey PRIMARY KEY (id),
  CONSTRAINT bootstrap_tokens_token_digest_key UNIQUE (token_digest)
);

create table cms_public.snapshot_store (
  id smallint NOT NULL,
  payload jsonb NOT NULL,
  refreshed_at timestamp with time zone DEFAULT now() NOT NULL,
  CONSTRAINT snapshot_store_id_check CHECK (id = 1),
  CONSTRAINT snapshot_store_pkey PRIMARY KEY (id)
);

alter table cms.asset_records add constraint asset_records_uploaded_by_fkey FOREIGN KEY (uploaded_by) REFERENCES auth.users(id) ON DELETE SET NULL;

alter table cms.audit_events add constraint audit_events_actor_id_fkey FOREIGN KEY (actor_id) REFERENCES auth.users(id) ON DELETE SET NULL;

alter table cms.authorities add constraint authorities_created_by_fkey FOREIGN KEY (created_by) REFERENCES auth.users(id) ON DELETE SET NULL;

alter table cms.content_items add constraint content_current_version_fk FOREIGN KEY (current_version_id) REFERENCES cms.content_versions(id) ON DELETE SET NULL;

alter table cms.content_items add constraint content_items_created_by_fkey FOREIGN KEY (created_by) REFERENCES auth.users(id) ON DELETE SET NULL;

alter table cms.content_items add constraint content_items_primary_category_key_fkey FOREIGN KEY (primary_category_key) REFERENCES cms.categories(category_key) ON DELETE RESTRICT;

alter table cms.content_items add constraint content_items_updated_by_fkey FOREIGN KEY (updated_by) REFERENCES auth.users(id) ON DELETE SET NULL;

alter table cms.content_items add constraint content_published_version_fk FOREIGN KEY (current_published_version_id) REFERENCES cms.content_versions(id) ON DELETE SET NULL;

alter table cms.content_version_documents add constraint content_version_documents_content_version_id_fkey FOREIGN KEY (content_version_id) REFERENCES cms.content_versions(id) ON DELETE RESTRICT;

alter table cms.content_version_documents add constraint content_version_documents_document_id_fkey FOREIGN KEY (document_id) REFERENCES cms.documents(id) ON DELETE RESTRICT;

alter table cms.content_version_sources add constraint content_version_sources_content_version_id_fkey FOREIGN KEY (content_version_id) REFERENCES cms.content_versions(id) ON DELETE RESTRICT;

alter table cms.content_version_sources add constraint content_version_sources_source_id_fkey FOREIGN KEY (source_id) REFERENCES cms.registered_sources(id) ON DELETE RESTRICT;

alter table cms.content_versions add constraint content_versions_content_id_fkey FOREIGN KEY (content_id) REFERENCES cms.content_items(id) ON DELETE RESTRICT;

alter table cms.content_versions add constraint content_versions_created_by_fkey FOREIGN KEY (created_by) REFERENCES auth.users(id) ON DELETE SET NULL;

alter table cms.correction_reports add constraint correction_reports_assigned_to_fkey FOREIGN KEY (assigned_to) REFERENCES auth.users(id) ON DELETE SET NULL;

alter table cms.correction_reports add constraint correction_reports_content_item_id_fkey FOREIGN KEY (content_item_id) REFERENCES cms.content_items(id) ON DELETE RESTRICT;

alter table cms.correction_reports add constraint correction_reports_content_version_id_fkey FOREIGN KEY (content_version_id) REFERENCES cms.content_versions(id) ON DELETE RESTRICT;

alter table cms.correction_reports add constraint correction_reports_resolved_by_fkey FOREIGN KEY (resolved_by) REFERENCES auth.users(id) ON DELETE SET NULL;

alter table cms.document_relationships add constraint document_relationships_created_by_fkey FOREIGN KEY (created_by) REFERENCES auth.users(id) ON DELETE SET NULL;

alter table cms.document_relationships add constraint document_relationships_from_document_id_fkey FOREIGN KEY (from_document_id) REFERENCES cms.documents(id) ON DELETE RESTRICT;

alter table cms.document_relationships add constraint document_relationships_to_document_id_fkey FOREIGN KEY (to_document_id) REFERENCES cms.documents(id) ON DELETE RESTRICT;

alter table cms.documents add constraint documents_authority_id_fkey FOREIGN KEY (authority_id) REFERENCES cms.authorities(id) ON DELETE RESTRICT;

alter table cms.documents add constraint documents_created_by_fkey FOREIGN KEY (created_by) REFERENCES auth.users(id) ON DELETE SET NULL;

alter table cms.documents add constraint documents_source_id_fkey FOREIGN KEY (source_id) REFERENCES cms.registered_sources(id) ON DELETE RESTRICT;

alter table cms.documents add constraint documents_verified_by_fkey FOREIGN KEY (verified_by) REFERENCES auth.users(id) ON DELETE SET NULL;

alter table cms.registered_sources add constraint registered_sources_authority_id_fkey FOREIGN KEY (authority_id) REFERENCES cms.authorities(id) ON DELETE RESTRICT;

alter table cms.registered_sources add constraint registered_sources_created_by_fkey FOREIGN KEY (created_by) REFERENCES auth.users(id) ON DELETE SET NULL;

alter table cms.registered_sources add constraint registered_sources_last_checked_by_fkey FOREIGN KEY (last_checked_by) REFERENCES auth.users(id) ON DELETE SET NULL;

alter table cms.registered_sources add constraint registered_sources_monitoring_approved_by_fkey FOREIGN KEY (monitoring_approved_by) REFERENCES auth.users(id) ON DELETE SET NULL;

alter table cms.resource_review_tasks add constraint resource_review_tasks_assigned_to_fkey FOREIGN KEY (assigned_to) REFERENCES auth.users(id) ON DELETE SET NULL;

alter table cms.resource_review_tasks add constraint resource_review_tasks_created_by_fkey FOREIGN KEY (created_by) REFERENCES auth.users(id) ON DELETE SET NULL;

alter table cms.resource_review_tasks add constraint resource_review_tasks_resolved_by_fkey FOREIGN KEY (resolved_by) REFERENCES auth.users(id) ON DELETE SET NULL;

alter table cms.resource_review_tasks add constraint resource_review_tasks_resource_version_id_fkey FOREIGN KEY (resource_version_id) REFERENCES cms.resource_versions(id) ON DELETE RESTRICT;

alter table cms.resource_versions add constraint resource_file_asset_fk FOREIGN KEY (file_asset_id) REFERENCES cms.asset_records(id) ON DELETE SET NULL;

alter table cms.resource_versions add constraint resource_versions_created_by_fkey FOREIGN KEY (created_by) REFERENCES auth.users(id) ON DELETE SET NULL;

alter table cms.resource_versions add constraint resource_versions_resource_id_fkey FOREIGN KEY (resource_id) REFERENCES cms.resources(id) ON DELETE RESTRICT;

alter table cms.resource_versions add constraint resource_versions_source_id_fkey FOREIGN KEY (source_id) REFERENCES cms.registered_sources(id) ON DELETE RESTRICT;

alter table cms.resource_workflow_events add constraint resource_workflow_events_actor_id_fkey FOREIGN KEY (actor_id) REFERENCES auth.users(id) ON DELETE SET NULL;

alter table cms.resource_workflow_events add constraint resource_workflow_events_resource_id_fkey FOREIGN KEY (resource_id) REFERENCES cms.resources(id) ON DELETE RESTRICT;

alter table cms.resource_workflow_events add constraint resource_workflow_events_resource_version_id_fkey FOREIGN KEY (resource_version_id) REFERENCES cms.resource_versions(id) ON DELETE RESTRICT;

alter table cms.resources add constraint resources_created_by_fkey FOREIGN KEY (created_by) REFERENCES auth.users(id) ON DELETE SET NULL;

alter table cms.resources add constraint resources_current_version_fk FOREIGN KEY (current_version_id) REFERENCES cms.resource_versions(id) ON DELETE SET NULL;

alter table cms.resources add constraint resources_published_version_fk FOREIGN KEY (current_published_version_id) REFERENCES cms.resource_versions(id) ON DELETE SET NULL;

alter table cms.resources add constraint resources_updated_by_fkey FOREIGN KEY (updated_by) REFERENCES auth.users(id) ON DELETE SET NULL;

alter table cms.review_tasks add constraint review_tasks_assigned_to_fkey FOREIGN KEY (assigned_to) REFERENCES auth.users(id) ON DELETE SET NULL;

alter table cms.review_tasks add constraint review_tasks_content_version_id_fkey FOREIGN KEY (content_version_id) REFERENCES cms.content_versions(id) ON DELETE RESTRICT;

alter table cms.review_tasks add constraint review_tasks_created_by_fkey FOREIGN KEY (created_by) REFERENCES auth.users(id) ON DELETE SET NULL;

alter table cms.review_tasks add constraint review_tasks_resolved_by_fkey FOREIGN KEY (resolved_by) REFERENCES auth.users(id) ON DELETE SET NULL;

alter table cms.rights_evidence add constraint rights_evidence_resource_version_id_fkey FOREIGN KEY (resource_version_id) REFERENCES cms.resource_versions(id) ON DELETE RESTRICT;

alter table cms.rights_evidence add constraint rights_evidence_verified_by_fkey FOREIGN KEY (verified_by) REFERENCES auth.users(id) ON DELETE SET NULL;

alter table cms.role_permissions add constraint role_permissions_permission_key_fkey FOREIGN KEY (permission_key) REFERENCES cms.permissions(permission_key) ON DELETE CASCADE;

alter table cms.role_permissions add constraint role_permissions_role_key_fkey FOREIGN KEY (role_key) REFERENCES cms.cms_roles(role_key) ON DELETE CASCADE;

alter table cms.source_verifications add constraint source_verifications_source_id_fkey FOREIGN KEY (source_id) REFERENCES cms.registered_sources(id) ON DELETE RESTRICT;

alter table cms.source_verifications add constraint source_verifications_verified_by_fkey FOREIGN KEY (verified_by) REFERENCES auth.users(id) ON DELETE SET NULL;

alter table cms.user_profiles add constraint user_profiles_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE RESTRICT;

alter table cms.user_role_assignments add constraint user_role_assignments_assigned_by_fkey FOREIGN KEY (assigned_by) REFERENCES auth.users(id) ON DELETE SET NULL;

alter table cms.user_role_assignments add constraint user_role_assignments_revoked_by_fkey FOREIGN KEY (revoked_by) REFERENCES auth.users(id) ON DELETE SET NULL;

alter table cms.user_role_assignments add constraint user_role_assignments_role_key_fkey FOREIGN KEY (role_key) REFERENCES cms.cms_roles(role_key) ON DELETE RESTRICT;

alter table cms.user_role_assignments add constraint user_role_assignments_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE RESTRICT;

alter table cms.workflow_events add constraint workflow_events_actor_id_fkey FOREIGN KEY (actor_id) REFERENCES auth.users(id) ON DELETE SET NULL;

alter table cms.workflow_events add constraint workflow_events_content_item_id_fkey FOREIGN KEY (content_item_id) REFERENCES cms.content_items(id) ON DELETE RESTRICT;

alter table cms.workflow_events add constraint workflow_events_content_version_id_fkey FOREIGN KEY (content_version_id) REFERENCES cms.content_versions(id) ON DELETE RESTRICT;

CREATE INDEX ix_asset_records_uploaded_by_fk ON cms.asset_records USING btree (uploaded_by);

CREATE INDEX audit_events_actor_time_idx ON cms.audit_events USING btree (actor_id, created_at DESC);

CREATE INDEX audit_events_entity_idx ON cms.audit_events USING btree (entity_type, entity_id, created_at DESC);

CREATE UNIQUE INDEX authorities_authority_key_uidx ON cms.authorities USING btree (authority_key) WHERE (authority_key IS NOT NULL);

CREATE INDEX ix_authorities_created_by_fk ON cms.authorities USING btree (created_by);

CREATE INDEX content_items_category_idx ON cms.content_items USING btree (primary_category_key, status);

CREATE INDEX content_items_status_idx ON cms.content_items USING btree (status, updated_at DESC);

CREATE INDEX ix_content_items_created_by_fk ON cms.content_items USING btree (created_by);

CREATE INDEX ix_content_items_current_published_version_id_fk ON cms.content_items USING btree (current_published_version_id);

CREATE INDEX ix_content_items_current_version_id_fk ON cms.content_items USING btree (current_version_id);

CREATE INDEX ix_content_items_updated_by_fk ON cms.content_items USING btree (updated_by);

CREATE UNIQUE INDEX content_version_single_primary_document ON cms.content_version_documents USING btree (content_version_id) WHERE primary_document;

CREATE INDEX ix_content_version_documents_document_id_fk ON cms.content_version_documents USING btree (document_id);

CREATE UNIQUE INDEX content_version_single_primary_source ON cms.content_version_sources USING btree (content_version_id) WHERE primary_source;

CREATE INDEX ix_content_version_sources_source_id_fk ON cms.content_version_sources USING btree (source_id);

CREATE INDEX content_versions_content_idx ON cms.content_versions USING btree (content_id, version_number DESC);

CREATE INDEX content_versions_status_idx ON cms.content_versions USING btree (status, created_at DESC);

CREATE INDEX ix_content_versions_created_by_fk ON cms.content_versions USING btree (created_by);

CREATE INDEX correction_reports_queue_idx ON cms.correction_reports USING btree (status, created_at DESC);

CREATE INDEX ix_correction_reports_assigned_to_fk ON cms.correction_reports USING btree (assigned_to);

CREATE INDEX ix_correction_reports_content_item_id_fk ON cms.correction_reports USING btree (content_item_id);

CREATE INDEX ix_correction_reports_content_version_id_fk ON cms.correction_reports USING btree (content_version_id);

CREATE INDEX ix_correction_reports_resolved_by_fk ON cms.correction_reports USING btree (resolved_by);

CREATE INDEX document_relationships_target_idx ON cms.document_relationships USING btree (to_document_id, relationship);

CREATE INDEX ix_document_relationships_created_by_fk ON cms.document_relationships USING btree (created_by);

CREATE INDEX documents_authority_date_idx ON cms.documents USING btree (authority_id, issue_date DESC);

CREATE INDEX documents_number_idx ON cms.documents USING btree (normalized_document_number);

CREATE INDEX documents_source_idx ON cms.documents USING btree (source_id);

CREATE INDEX ix_documents_created_by_fk ON cms.documents USING btree (created_by);

CREATE INDEX ix_documents_verified_by_fk ON cms.documents USING btree (verified_by);

CREATE INDEX ix_registered_sources_created_by_fk ON cms.registered_sources USING btree (created_by);

CREATE INDEX ix_registered_sources_last_checked_by_fk ON cms.registered_sources USING btree (last_checked_by);

CREATE INDEX ix_registered_sources_monitoring_approved_by_fk ON cms.registered_sources USING btree (monitoring_approved_by);

CREATE INDEX registered_sources_authority_idx ON cms.registered_sources USING btree (authority_id);

CREATE UNIQUE INDEX registered_sources_source_key_uidx ON cms.registered_sources USING btree (source_key) WHERE (source_key IS NOT NULL);

CREATE INDEX registered_sources_status_idx ON cms.registered_sources USING btree (verification_status, active);

CREATE INDEX resource_review_tasks_queue_idx ON cms.resource_review_tasks USING btree (review_kind, status, created_at DESC);

CREATE INDEX resource_review_tasks_version_idx ON cms.resource_review_tasks USING btree (resource_version_id, status);

CREATE INDEX ix_resource_versions_created_by_fk ON cms.resource_versions USING btree (created_by);

CREATE INDEX ix_resource_versions_file_asset_id_fk ON cms.resource_versions USING btree (file_asset_id);

CREATE INDEX resource_versions_resource_idx ON cms.resource_versions USING btree (resource_id, version_number DESC);

CREATE INDEX resource_versions_rights_idx ON cms.resource_versions USING btree (rights_status, can_download);

CREATE INDEX resource_versions_source_idx ON cms.resource_versions USING btree (source_id);

CREATE INDEX resource_workflow_events_resource_time_idx ON cms.resource_workflow_events USING btree (resource_id, created_at DESC);

CREATE INDEX ix_resources_created_by_fk ON cms.resources USING btree (created_by);

CREATE INDEX ix_resources_current_published_version_id_fk ON cms.resources USING btree (current_published_version_id);

CREATE INDEX ix_resources_current_version_id_fk ON cms.resources USING btree (current_version_id);

CREATE INDEX ix_resources_updated_by_fk ON cms.resources USING btree (updated_by);

CREATE INDEX ix_review_tasks_content_version_id_fk ON cms.review_tasks USING btree (content_version_id);

CREATE INDEX ix_review_tasks_created_by_fk ON cms.review_tasks USING btree (created_by);

CREATE INDEX ix_review_tasks_resolved_by_fk ON cms.review_tasks USING btree (resolved_by);

CREATE INDEX review_tasks_assignee_idx ON cms.review_tasks USING btree (assigned_to, status);

CREATE INDEX review_tasks_queue_idx ON cms.review_tasks USING btree (review_kind, status, created_at DESC);

CREATE INDEX ix_rights_evidence_verified_by_fk ON cms.rights_evidence USING btree (verified_by);

CREATE INDEX rights_evidence_resource_time_idx ON cms.rights_evidence USING btree (resource_version_id, verified_at DESC);

CREATE INDEX ix_role_permissions_permission_key_fk ON cms.role_permissions USING btree (permission_key);

CREATE INDEX ix_source_verifications_verified_by_fk ON cms.source_verifications USING btree (verified_by);

CREATE INDEX source_verifications_source_time_idx ON cms.source_verifications USING btree (source_id, verified_at DESC);

CREATE INDEX ix_user_role_assignments_assigned_by_fk ON cms.user_role_assignments USING btree (assigned_by);

CREATE INDEX ix_user_role_assignments_revoked_by_fk ON cms.user_role_assignments USING btree (revoked_by);

CREATE INDEX ix_user_role_assignments_role_key_fk ON cms.user_role_assignments USING btree (role_key);

CREATE INDEX user_role_assignments_active_user_idx ON cms.user_role_assignments USING btree (user_id) WHERE (revoked_at IS NULL);

CREATE UNIQUE INDEX user_role_assignments_one_active_role ON cms.user_role_assignments USING btree (user_id, role_key) WHERE (revoked_at IS NULL);

CREATE INDEX ix_workflow_events_actor_id_fk ON cms.workflow_events USING btree (actor_id);

CREATE INDEX ix_workflow_events_content_version_id_fk ON cms.workflow_events USING btree (content_version_id);

CREATE INDEX workflow_events_content_time_idx ON cms.workflow_events USING btree (content_item_id, created_at DESC);

CREATE OR REPLACE FUNCTION cms_private.build_public_snapshot()
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
 select jsonb_build_object(
  'content',coalesce((
   select jsonb_agg(jsonb_build_object(
    'id',ci.id,'slug',ci.slug,'kind',ci.content_kind,'title',cv.title,'summary',cv.summary,
    'categorySlug',ci.primary_category_key,'tags',to_jsonb(cv.tags),'audience',to_jsonb(cv.audience),
    'issuer',cv.issuer_name,'documentNumber',cv.document_number,'issueDate',cv.issue_date,
    'effectiveFrom',cv.effective_from,'effectiveUntil',cv.effective_until,'deadline',cv.deadline,
    'publishedAt',cv.published_at,'lastVerifiedAt',cv.last_verified_at,'versionLabel','v'||cv.version_number::text,
    'source',jsonb_build_object('authorityName',a.name,'sourceName',rs.name,'sourceUrl',rs.source_url,
     'authorityEvidenceUrl',rs.authority_evidence_url,'verificationStatus','verified','lastCheckedAt',rs.last_checked_at),
    'applicability',jsonb_build_object('status',cv.applicability_status,'explanation',cv.applicability_summary),
    'validity',cv.validity_status,'urgency',cv.urgency,
    'hindiExplanation',jsonb_build_object('summary',cv.hindi_explanation->>'summary',
     'keyPoints',coalesce(cv.hindi_explanation->'keyPoints','[]'::jsonb),
     'requiredActions',coalesce(cv.hindi_explanation->'requiredActions','[]'::jsonb),
     'cautions',coalesce(cv.hindi_explanation->'cautions','[]'::jsonb)),
    'originalDocumentUrl',d.original_url,'relatedContentIds','[]'::jsonb,'supersededByContentIds','[]'::jsonb,
    'editorialStatus','published','visibility','public'
   ) order by cv.published_at desc)
   from cms.content_items ci join cms.content_versions cv on cv.id=ci.current_published_version_id
   join cms.content_version_sources cvs on cvs.content_version_id=cv.id and cvs.primary_source=true
   join cms.registered_sources rs on rs.id=cvs.source_id join cms.authorities a on a.id=rs.authority_id
   left join cms.content_version_documents cvd on cvd.content_version_id=cv.id and cvd.primary_document=true
   left join cms.documents d on d.id=cvd.document_id
   where ci.status='published' and ci.visibility='public' and cv.status='published'
    and rs.active and rs.verification_status='verified' and rs.source_class='primary_official'
    and rs.authority_identity_status='verified' and rs.endpoint_status='usable_public_listing'
  ),'[]'::jsonb),
  'resources',coalesce((
   select jsonb_agg(jsonb_build_object(
    'id',r.id,'slug',r.slug,'title',rv.title,'description',rv.description,
    'categorySlug','learning-resources','classLevel',rv.class_level,'subject',rv.subject,
    'resourceType',rv.resource_type,'language',rv.language,'authorOrPublisher',rv.author_or_publisher,
    'sourceUrl',rv.source_url,'sourceVerificationStatus','verified',
    'rightsStatus',case
      when rv.rights_status in ('verified_permission','public_domain','permitted_official_publication')
       and rv.rights_evidence_url is not null then 'allowed'
      when rv.rights_status='restricted' then 'restricted'
      else 'unknown' end,
    'rightsEvidenceUrl',case when rv.rights_status in ('verified_permission','public_domain','permitted_official_publication')
      and rv.rights_evidence_url is not null then rv.rights_evidence_url else null end,
    'downloadUrl',case when rv.can_download and rv.rights_status in ('verified_permission','public_domain','permitted_official_publication')
      and rv.rights_evidence_url is not null and rv.download_url is not null then rv.download_url else null end,
    'fileFormat',rv.file_format,
    'fileSizeLabel',case when rv.file_size_bytes is not null then pg_catalog.to_char(rv.file_size_bytes/1024.0,'FM999999990.0')||' KB' else null end,
    'edition',rv.edition,'versionLabel','v'||rv.version_number::text,'updatedAt',rv.created_at,
    'tags','[]'::jsonb,'editorialStatus','published','visibility','public'
   ) order by rv.created_at desc)
   from cms.resources r join cms.resource_versions rv on rv.id=r.current_published_version_id
   join cms.registered_sources rs on rs.id=rv.source_id
   where r.status='published' and rv.source_verification_status='verified'
    and rs.active and rs.verification_status='verified' and rs.authority_identity_status='verified'
    and rs.source_class<>'discovery_only'
  ),'[]'::jsonb)
 );
$function$
;

CREATE OR REPLACE FUNCTION cms_private.claim_first_admin(p_actor_id uuid, p_token text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare v_token cms_private.bootstrap_tokens; v_assignment cms.user_role_assignments; v_email_confirmed boolean;
begin
 if p_actor_id is null or p_token is null or p_token !~ '^[A-Za-z0-9_-]{43}$' then
  raise exception 'Invalid one-time bootstrap code' using errcode='42501';
 end if;
 select coalesce(u.email_confirmed_at is not null or u.phone_confirmed_at is not null,false)
 into v_email_confirmed from auth.users u where u.id=p_actor_id;
 if not found or not v_email_confirmed then
  raise exception 'A verified email or phone account is required' using errcode='42501';
 end if;
 select * into v_token from cms_private.bootstrap_tokens
 where token_digest=extensions.digest(convert_to(p_token,'UTF8'),'sha256') for update;
 if not found or v_token.claimed_at is not null or v_token.expires_at<=pg_catalog.now() then
  raise exception 'Invalid, expired or already used bootstrap code' using errcode='42501';
 end if;
 if exists(select 1 from cms.user_role_assignments where role_key='administrator' and revoked_at is null) then
  raise exception 'An active CMS administrator already exists' using errcode='42501';
 end if;
 insert into cms.user_profiles(user_id,active) values(p_actor_id,true)
 on conflict(user_id) do update set active=true;
 insert into cms.user_role_assignments(user_id,role_key,assigned_by,note)
 values(p_actor_id,'administrator',p_actor_id,'One-time first-admin bootstrap')
 returning * into v_assignment;
 update cms_private.bootstrap_tokens set claimed_at=pg_catalog.now(),claimed_by=p_actor_id where id=v_token.id;
 insert into cms.audit_events(actor_id,action_key,entity_type,entity_id,after_state)
 values(p_actor_id,'cms.first_admin_bootstrapped','user_role_assignment',v_assignment.id,
  jsonb_build_object('role_key','administrator','bootstrap_token_id',v_token.id));
 return jsonb_build_object('success',true,'user_id',p_actor_id,'role_key','administrator');
end;
$function$
;

CREATE OR REPLACE FUNCTION cms_private.enforce_verified_primary_evidence()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
begin
 if new.status in ('in_review','approved','published') then
  if new.current_version_id is null then
   raise exception 'A current content version is required before review or publication' using errcode='22023';
  end if;
  if not exists (
   select 1 from cms.content_version_sources cvs
   join cms.registered_sources rs on rs.id=cvs.source_id
   where cvs.content_version_id=new.current_version_id and cvs.primary_source=true
     and rs.active=true and rs.verification_status='verified'
     and rs.source_class='primary_official'
     and rs.authority_identity_status='verified'
     and rs.endpoint_status='usable_public_listing'
  ) then
   raise exception 'A verified primary official source is required before review or publication' using errcode='22023';
  end if;
  if new.content_kind in ('order','circular','notice') and not exists (
   select 1 from cms.content_version_documents cvd
   join cms.documents d on d.id=cvd.document_id
   join cms.registered_sources rs on rs.id=d.source_id
   where cvd.content_version_id=new.current_version_id and cvd.primary_document=true
     and d.verification_status='verified' and d.verified_at is not null
     and rs.verification_status='verified' and rs.source_class='primary_official'
     and rs.authority_identity_status='verified' and rs.endpoint_status='usable_public_listing'
  ) then
   raise exception 'A verified primary official document is required before review or publication' using errcode='22023';
  end if;
 end if;
 return new;
end;
$function$
;

CREATE OR REPLACE FUNCTION cms_private.has_permission(p_actor_id uuid, p_permission_key text)
 RETURNS boolean
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
  select exists (
    select 1
    from cms.user_profiles up
    join cms.user_role_assignments ura on ura.user_id = up.user_id
    join cms.role_permissions rp on rp.role_key = ura.role_key
    where up.user_id = p_actor_id
      and up.active = true
      and ura.revoked_at is null
      and rp.permission_key = p_permission_key
  );
$function$
;

CREATE OR REPLACE FUNCTION cms_private.prevent_audit_mutation()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
begin
 raise exception 'CMS audit history is append-only' using errcode='42501';
end;
$function$
;

CREATE OR REPLACE FUNCTION cms_private.refresh_public_snapshot()
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  update cms_public.snapshot_store
  set payload=cms_private.build_public_snapshot(), refreshed_at=pg_catalog.now()
  where id=1;
end;
$function$
;

CREATE OR REPLACE FUNCTION cms_private.refresh_public_snapshot_trigger()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  perform cms_private.refresh_public_snapshot();
  return null;
end;
$function$
;

CREATE OR REPLACE FUNCTION cms_private.require_permission(p_actor_id uuid, p_permission_key text)
 RETURNS void
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
begin
  if p_actor_id is null or not cms_private.has_permission(p_actor_id, p_permission_key) then
    raise exception 'CMS permission denied'
      using errcode = '42501';
  end if;
end;
$function$
;

CREATE OR REPLACE FUNCTION cms_private.set_updated_at()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
begin
  new.updated_at = pg_catalog.now();
  return new;
end;
$function$
;

CREATE OR REPLACE FUNCTION public.cms_api_assign_role(p_actor_id uuid, p_target_user_id uuid, p_role_key text, p_note text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare v_assignment cms.user_role_assignments;
begin
 perform cms_private.require_permission(p_actor_id,'users.manage');
 if not exists(select 1 from cms.user_profiles up where up.user_id=p_target_user_id and up.active=true) then
  raise exception 'Target account must complete CMS registration first' using errcode='22023';
 end if;
 if not exists(select 1 from cms.cms_roles r where r.role_key=p_role_key) then
  raise exception 'Unknown CMS role' using errcode='22023';
 end if;

 select * into v_assignment from cms.user_role_assignments
 where user_id=p_target_user_id and role_key=p_role_key and revoked_at is null
 for update;
 if found then
  update cms.user_role_assignments set note=coalesce(p_note,note)
  where id=v_assignment.id returning * into v_assignment;
 else
  insert into cms.user_role_assignments(user_id,role_key,assigned_by,note)
  values(p_target_user_id,p_role_key,p_actor_id,p_note)
  returning * into v_assignment;
 end if;

 insert into cms.audit_events(actor_id,action_key,entity_type,entity_id,after_state)
 values(p_actor_id,'user.role_assigned','user_role_assignment',v_assignment.id,
  jsonb_build_object('user_id',p_target_user_id,'role_key',p_role_key));
 return jsonb_build_object('id',v_assignment.id,'user_id',p_target_user_id,'role_key',p_role_key);
end;
$function$
;

CREATE OR REPLACE FUNCTION public.cms_api_attach_document(p_actor_id uuid, p_content_version_id uuid, p_document_id uuid, p_primary boolean DEFAULT false)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare v_content_id uuid; v_author uuid;
begin
  if not cms_private.has_permission(p_actor_id, 'content.edit_any')
     and not cms_private.has_permission(p_actor_id, 'content.edit_own') then
    raise exception 'CMS permission denied' using errcode = '42501';
  end if;

  select ci.id, ci.created_by into v_content_id, v_author
  from cms.content_versions cv join cms.content_items ci on ci.id = cv.content_id
  where cv.id=p_content_version_id and cv.status in ('draft','changes_requested')
    and ci.status in ('draft','changes_requested');
  if not found then raise exception 'Editable draft version not found' using errcode = 'P0002'; end if;
  if v_author is distinct from p_actor_id
     and not cms_private.has_permission(p_actor_id, 'content.edit_any') then
    raise exception 'Only the author or an editor may change this draft' using errcode = '42501';
  end if;
  if not exists (
    select 1 from cms.documents d
    join cms.registered_sources rs on rs.id=d.source_id
    where d.id=p_document_id and d.verification_status='verified'
      and d.verified_at is not null and rs.verification_status='verified' and rs.active=true
  ) then
    raise exception 'Only documents verified against a verified active source may be attached' using errcode = '22023';
  end if;

  if p_primary then
    update cms.content_version_documents set primary_document=false where content_version_id=p_content_version_id;
  end if;
  insert into cms.content_version_documents(content_version_id,document_id,primary_document)
  values (p_content_version_id,p_document_id,coalesce(p_primary,false))
  on conflict (content_version_id,document_id) do update
  set primary_document=excluded.primary_document;

  insert into cms.audit_events(actor_id,action_key,entity_type,entity_id,after_state)
  values (p_actor_id,'content.document_attached','content_version',p_content_version_id,
    jsonb_build_object('document_id',p_document_id,'primary_document',coalesce(p_primary,false)));
  return jsonb_build_object('content_version_id',p_content_version_id,'document_id',p_document_id,'primary_document',coalesce(p_primary,false));
end;
$function$
;

CREATE OR REPLACE FUNCTION public.cms_api_attach_source(p_actor_id uuid, p_content_version_id uuid, p_source_id uuid, p_evidence_note text DEFAULT NULL::text, p_primary boolean DEFAULT false)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare v_content_id uuid; v_author uuid;
begin
  if not cms_private.has_permission(p_actor_id, 'content.edit_any')
     and not cms_private.has_permission(p_actor_id, 'content.edit_own') then
    raise exception 'CMS permission denied' using errcode = '42501';
  end if;

  select ci.id, ci.created_by into v_content_id, v_author
  from cms.content_versions cv join cms.content_items ci on ci.id = cv.content_id
  where cv.id = p_content_version_id and cv.status in ('draft','changes_requested')
    and ci.status in ('draft','changes_requested');
  if not found then raise exception 'Editable draft version not found' using errcode = 'P0002'; end if;
  if v_author is distinct from p_actor_id
     and not cms_private.has_permission(p_actor_id, 'content.edit_any') then
    raise exception 'Only the author or an editor may change this draft' using errcode = '42501';
  end if;
  if not exists (
    select 1 from cms.registered_sources rs where rs.id=p_source_id and rs.active=true and rs.verification_status='verified'
  ) then
    raise exception 'Only verified active sources may be attached' using errcode = '22023';
  end if;

  if p_primary then
    update cms.content_version_sources set primary_source=false where content_version_id=p_content_version_id;
  end if;
  insert into cms.content_version_sources(content_version_id,source_id,evidence_note,primary_source)
  values (p_content_version_id,p_source_id,p_evidence_note,coalesce(p_primary,false))
  on conflict (content_version_id,source_id) do update
  set evidence_note=excluded.evidence_note, primary_source=excluded.primary_source;

  insert into cms.audit_events(actor_id,action_key,entity_type,entity_id,after_state)
  values (p_actor_id,'content.source_attached','content_version',p_content_version_id,
    jsonb_build_object('source_id',p_source_id,'primary_source',coalesce(p_primary,false)));
  return jsonb_build_object('content_version_id',p_content_version_id,'source_id',p_source_id,'primary_source',coalesce(p_primary,false));
end;
$function$
;

CREATE OR REPLACE FUNCTION public.cms_api_claim_first_admin(p_actor_id uuid, p_token text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
begin
 return cms_private.claim_first_admin(p_actor_id,p_token);
end;
$function$
;

CREATE OR REPLACE FUNCTION public.cms_api_create_authority(p_actor_id uuid, p_authority_key text, p_name text, p_short_name text, p_canonical_website text, p_evidence_url text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare v_authority cms.authorities;
begin
 perform cms_private.require_permission(p_actor_id,'source.manage');
 if p_authority_key !~ '^[a-z0-9]+(?:-[a-z0-9]+)*$' or nullif(pg_catalog.btrim(p_name),'') is null
    or p_canonical_website !~* '^https?://' or p_evidence_url !~* '^https?://' then
  raise exception 'Invalid authority identity details' using errcode='22023';
 end if;
 insert into cms.authorities(authority_key,name,short_name,canonical_website,evidence_url,authority_identity_status,created_by)
 values(p_authority_key,pg_catalog.btrim(p_name),p_short_name,p_canonical_website,p_evidence_url,'needs_reverification',p_actor_id)
 returning * into v_authority;
 insert into cms.audit_events(actor_id,action_key,entity_type,entity_id,after_state)
 values(p_actor_id,'authority.created','authority',v_authority.id,
  jsonb_build_object('authority_key',v_authority.authority_key,'name',v_authority.name));
 return jsonb_build_object('id',v_authority.id,'authority_key',v_authority.authority_key,'identity_status',v_authority.authority_identity_status);
end;
$function$
;

CREATE OR REPLACE FUNCTION public.cms_api_create_document(p_actor_id uuid, p_title text, p_issuer_name text, p_original_url text, p_authority_id uuid DEFAULT NULL::uuid, p_source_id uuid DEFAULT NULL::uuid, p_document_number text DEFAULT NULL::text, p_issue_date date DEFAULT NULL::date, p_effective_date date DEFAULT NULL::date, p_deadline date DEFAULT NULL::date, p_original_language text DEFAULT 'hi'::text, p_checksum_sha256 text DEFAULT NULL::text, p_notes text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare v_document cms.documents;
begin
  perform cms_private.require_permission(p_actor_id, 'document.manage');
  if nullif(pg_catalog.btrim(p_title), '') is null
     or nullif(pg_catalog.btrim(p_issuer_name), '') is null
     or p_original_url !~* '^https?://' then
    raise exception 'Invalid document details' using errcode = '22023';
  end if;
  if p_source_id is not null and not exists (
    select 1 from cms.registered_sources rs where rs.id = p_source_id and rs.active = true
  ) then
    raise exception 'Registered source is not active or does not exist' using errcode = '22023';
  end if;

  insert into cms.documents(
    authority_id, source_id, document_number, normalized_document_number,
    title, issuer_name, issue_date, effective_date, deadline, original_url,
    original_language, checksum_sha256, notes, created_by
  ) values (
    p_authority_id, p_source_id, p_document_number,
    nullif(pg_catalog.regexp_replace(pg_catalog.lower(coalesce(p_document_number,'')), '[^a-z0-9]+', '', 'g'), ''),
    pg_catalog.btrim(p_title), pg_catalog.btrim(p_issuer_name),
    p_issue_date, p_effective_date, p_deadline, p_original_url,
    p_original_language, p_checksum_sha256, p_notes, p_actor_id
  ) returning * into v_document;

  insert into cms.audit_events(actor_id, action_key, entity_type, entity_id, after_state)
  values (p_actor_id, 'document.created', 'document', v_document.id,
    jsonb_build_object('title', v_document.title, 'document_number', v_document.document_number, 'verification_status', v_document.verification_status));

  return jsonb_build_object('id', v_document.id, 'title', v_document.title, 'verification_status', v_document.verification_status);
end;
$function$
;

CREATE OR REPLACE FUNCTION public.cms_api_create_draft(p_actor_id uuid, p_slug text, p_content_kind text, p_category_key text, p_title text, p_summary text, p_body jsonb, p_change_reason text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare
  v_item cms.content_items;
  v_version cms.content_versions;
begin
  perform cms_private.require_permission(p_actor_id, 'content.create');

  if p_slug !~ '^[a-z0-9]+(?:-[a-z0-9]+)*$'
     or nullif(pg_catalog.btrim(p_title), '') is null
     or nullif(pg_catalog.btrim(p_change_reason), '') is null
     or p_body is null
     or jsonb_typeof(p_body) <> 'object'
     or p_content_kind not in ('order','circular','notice','announcement','guide') then
    raise exception 'Invalid draft details' using errcode = '22023';
  end if;

  insert into cms.content_items(slug, content_kind, primary_category_key, status, visibility, created_by, updated_by)
  values (p_slug, p_content_kind::cms.content_kind, p_category_key, 'draft', 'hidden', p_actor_id, p_actor_id)
  returning * into v_item;

  insert into cms.content_versions(
    content_id, version_number, status, title, summary, body, change_reason, created_by
  ) values (
    v_item.id, 1, 'draft', pg_catalog.btrim(p_title), coalesce(p_summary, ''),
    p_body, pg_catalog.btrim(p_change_reason), p_actor_id
  ) returning * into v_version;

  update cms.content_items
  set current_version_id = v_version.id
  where id = v_item.id;

  insert into cms.workflow_events(content_item_id, content_version_id, event_key, from_status, to_status, actor_id)
  values (v_item.id, v_version.id, 'draft.created', null, 'draft', p_actor_id);
  insert into cms.audit_events(actor_id, action_key, entity_type, entity_id, after_state)
  values (p_actor_id, 'content.draft_created', 'content_item', v_item.id,
    jsonb_build_object('slug', v_item.slug, 'content_kind', v_item.content_kind, 'version_number', v_version.version_number));

  return jsonb_build_object('id', v_item.id, 'slug', v_item.slug, 'version_id', v_version.id, 'status', 'draft');
end;
$function$
;

CREATE OR REPLACE FUNCTION public.cms_api_create_resource_draft(p_actor_id uuid, p_slug text, p_title text, p_description text, p_source_id uuid, p_source_url text, p_class_level text, p_subject text, p_resource_type text, p_language text, p_author_or_publisher text, p_rights_status text, p_rights_evidence_url text, p_can_download boolean, p_download_url text, p_file_format text, p_file_size_bytes bigint, p_edition text, p_change_reason text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare v_resource cms.resources; v_version cms.resource_versions; v_source cms.registered_sources;
begin
 perform cms_private.require_permission(p_actor_id,'resource.manage');
 if p_slug !~ '^[a-z0-9]+(?:-[a-z0-9]+)*$'
    or nullif(pg_catalog.btrim(p_title),'') is null
    or nullif(pg_catalog.btrim(p_resource_type),'') is null
    or nullif(pg_catalog.btrim(p_language),'') is null
    or nullif(pg_catalog.btrim(p_author_or_publisher),'') is null
    or p_source_url !~* '^https?://'
    or nullif(pg_catalog.btrim(p_change_reason),'') is null then
  raise exception 'Invalid resource details' using errcode='22023';
 end if;
 select * into v_source from cms.registered_sources where id=p_source_id and active=true;
 if not found then raise exception 'An active registered source is required' using errcode='22023'; end if;
 if p_rights_status not in ('verified_permission','public_domain','permitted_official_publication','restricted','unknown') then
  raise exception 'Invalid resource rights status' using errcode='22023';
 end if;
 if coalesce(p_can_download,false) and (
    p_rights_status not in ('verified_permission','public_domain','permitted_official_publication')
    or p_rights_evidence_url is null or p_rights_evidence_url !~* '^https?://'
    or p_download_url is null or p_download_url !~* '^https?://'
 ) then
  raise exception 'Download requires explicit rights evidence and an HTTPS download URL' using errcode='22023';
 end if;
 insert into cms.resources(slug,status,created_by,updated_by)
 values(p_slug,'draft',p_actor_id,p_actor_id) returning * into v_resource;
 insert into cms.resource_versions(
  resource_id,version_number,title,description,class_level,subject,resource_type,language,
  author_or_publisher,source_url,source_id,source_verification_status,rights_status,
  rights_evidence_url,can_download,download_url,file_format,file_size_bytes,edition,change_reason,created_by
 ) values (
  v_resource.id,1,pg_catalog.btrim(p_title),coalesce(p_description,''),p_class_level,p_subject,
  pg_catalog.btrim(p_resource_type),pg_catalog.btrim(p_language),pg_catalog.btrim(p_author_or_publisher),
  p_source_url,p_source_id,v_source.verification_status,p_rights_status::cms.resource_rights_status,
  p_rights_evidence_url,coalesce(p_can_download,false),p_download_url,p_file_format,p_file_size_bytes,
  p_edition,pg_catalog.btrim(p_change_reason),p_actor_id
 ) returning * into v_version;
 update cms.resources set current_version_id=v_version.id where id=v_resource.id;
 insert into cms.resource_workflow_events(resource_id,resource_version_id,event_key,to_status,actor_id,note)
 values(v_resource.id,v_version.id,'resource.draft_created','draft',p_actor_id,p_change_reason);
 insert into cms.audit_events(actor_id,action_key,entity_type,entity_id,after_state)
 values(p_actor_id,'resource.draft_created','resource',v_resource.id,
  jsonb_build_object('slug',v_resource.slug,'version_number',v_version.version_number));
 return jsonb_build_object('id',v_resource.id,'slug',v_resource.slug,'version_id',v_version.id,'status','draft');
end;
$function$
;

CREATE OR REPLACE FUNCTION public.cms_api_create_source(p_actor_id uuid, p_name text, p_source_url text, p_canonical_host text, p_source_class text DEFAULT 'discovery_only'::text, p_trust_level text DEFAULT 'unassessed'::text, p_authority_id uuid DEFAULT NULL::uuid, p_authority_evidence_url text DEFAULT NULL::text, p_allowed_use text DEFAULT 'link_only'::text, p_notes text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare
  v_source cms.registered_sources;
begin
  perform cms_private.require_permission(p_actor_id, 'source.manage');

  if nullif(pg_catalog.btrim(p_name), '') is null
     or nullif(pg_catalog.btrim(p_canonical_host), '') is null
     or p_source_url !~* '^https?://'
     or p_source_class not in ('primary_official','official_discovery','discovery_only')
     or p_trust_level not in ('high','medium','low','unassessed') then
    raise exception 'Invalid source details' using errcode = '22023';
  end if;

  insert into cms.registered_sources(
    authority_id, name, source_url, canonical_host, source_class, trust_level,
    verification_status, authority_evidence_url, allowed_use, notes, created_by
  ) values (
    p_authority_id, pg_catalog.btrim(p_name), pg_catalog.btrim(p_source_url),
    pg_catalog.lower(pg_catalog.btrim(p_canonical_host)), p_source_class::cms.source_class,
    p_trust_level::cms.source_trust_level, 'pending',
    p_authority_evidence_url, coalesce(p_allowed_use, 'link_only'), p_notes, p_actor_id
  ) returning * into v_source;

  insert into cms.audit_events(actor_id, action_key, entity_type, entity_id, after_state)
  values (p_actor_id, 'source.created', 'registered_source', v_source.id,
    jsonb_build_object('name', v_source.name, 'source_url', v_source.source_url,
      'source_class', v_source.source_class, 'verification_status', v_source.verification_status));

  return jsonb_build_object('id', v_source.id, 'name', v_source.name, 'verification_status', v_source.verification_status);
end;
$function$
;

CREATE OR REPLACE FUNCTION public.cms_api_create_source_v2(p_actor_id uuid, p_name text, p_source_url text, p_canonical_host text, p_source_class text, p_authority_id uuid, p_authority_evidence_url text, p_endpoint_kind text, p_endpoint_status text, p_category_coverage text[], p_monitoring_mode text, p_review_note text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare v_source cms.registered_sources; v_authority cms.authorities; v_host text;
begin
 perform cms_private.require_permission(p_actor_id,'source.manage');
 v_host:=pg_catalog.lower(pg_catalog.split_part(pg_catalog.split_part(pg_catalog.regexp_replace(p_source_url,'^https?://','','i'), '/', 1),':',1));
 if nullif(pg_catalog.btrim(p_name),'') is null
    or p_source_url !~* '^https?://'
    or p_canonical_host is null or pg_catalog.lower(p_canonical_host)<>v_host
    or p_source_class not in ('primary_official','official_discovery','discovery_only')
    or p_endpoint_kind not in ('public_listing','department_landing','login_portal','archive_listing','public_notice_page')
    or p_endpoint_status not in ('usable_public_listing','login_gated','stale_listing','freshness_conflict','live_access_not_confirmed')
    or p_monitoring_mode not in ('candidate','manual_only','paused') then
  raise exception 'Invalid source registry details' using errcode='22023';
 end if;

 if p_authority_id is not null then
  select * into v_authority from cms.authorities where id=p_authority_id and active=true;
  if not found then raise exception 'Authority not found or inactive' using errcode='22023'; end if;
 elsif p_source_class='primary_official' then
  raise exception 'Primary official sources must be linked to a registered authority' using errcode='22023';
 end if;

 insert into cms.registered_sources(
  authority_id,name,source_url,canonical_host,source_class,trust_level,verification_status,
  authority_evidence_url,allowed_use,monitoring_enabled,authority_identity_status,
  endpoint_kind,endpoint_status,category_coverage,monitoring_mode,monitoring_prerequisites,
  last_reviewed_on,review_note,created_by
 ) values (
  p_authority_id,pg_catalog.btrim(p_name),p_source_url,v_host,p_source_class::cms.source_class,
  'unassessed','pending',p_authority_evidence_url,'link_only',false,
  coalesce(v_authority.authority_identity_status,'needs_reverification'),
  p_endpoint_kind,p_endpoint_status,coalesce(p_category_coverage,'{}'),p_monitoring_mode,
  '{"liveListingVerified":false,"automatedAccessPermitted":false,"termsAndRobotsReviewed":false,"rateLimitDefined":false}'::jsonb,
  pg_catalog.current_date,p_review_note,p_actor_id
 ) returning * into v_source;

 insert into cms.audit_events(actor_id,action_key,entity_type,entity_id,after_state)
 values(p_actor_id,'source.created','registered_source',v_source.id,
  jsonb_build_object('name',v_source.name,'source_url',v_source.source_url,'source_class',v_source.source_class));
 return jsonb_build_object('id',v_source.id,'name',v_source.name,'verification_status',v_source.verification_status);
end;
$function$
;

CREATE OR REPLACE FUNCTION public.cms_api_dashboard(p_actor_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare
  v_content jsonb;
  v_reviews jsonb;
  v_sources jsonb;
  v_corrections integer;
begin
  perform cms_private.require_permission(p_actor_id, 'cms.read');

  select coalesce(jsonb_object_agg(status::text, total), '{}'::jsonb)
  into v_content
  from (
    select ci.status, count(*)::integer as total
    from cms.content_items ci group by ci.status
  ) q;

  select coalesce(jsonb_object_agg(review_kind::text, total), '{}'::jsonb)
  into v_reviews
  from (
    select rt.review_kind, count(*)::integer as total
    from cms.review_tasks rt where rt.status = 'pending'
    group by rt.review_kind
  ) q;

  select jsonb_build_object(
    'total', count(*)::integer,
    'verified', count(*) filter (where rs.verification_status = 'verified')::integer,
    'pending', count(*) filter (where rs.verification_status = 'pending')::integer,
    'monitoring_enabled', count(*) filter (where rs.monitoring_enabled)::integer
  )
  into v_sources
  from cms.registered_sources rs where rs.active = true;

  select count(*)::integer into v_corrections
  from cms.correction_reports cr
  where cr.status in ('pending','triaged','under_review');

  return jsonb_build_object(
    'content', v_content,
    'pending_reviews', v_reviews,
    'sources', v_sources,
    'open_corrections', v_corrections
  );
end;
$function$
;

CREATE OR REPLACE FUNCTION public.cms_api_decide_resource_review(p_actor_id uuid, p_task_id uuid, p_decision text, p_note text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare v_task cms.resource_review_tasks; v_resource_id uuid; v_author_id uuid;
        v_review_count integer; v_distinct_reviewers integer; v_next_status cms.content_status;
begin
 if p_decision not in ('approved','changes_requested','rejected') then
  raise exception 'Invalid review decision' using errcode='22023';
 end if;
 select * into v_task from cms.resource_review_tasks where id=p_task_id for update;
 if not found then raise exception 'Resource review task not found' using errcode='P0002'; end if;
 if v_task.status<>'pending' then raise exception 'This review task is no longer pending' using errcode='22023'; end if;
 if v_task.assigned_to is not null and v_task.assigned_to<>p_actor_id then
  raise exception 'This review task is assigned to another reviewer' using errcode='42501';
 end if;
 select r.id,r.created_by into v_resource_id,v_author_id
 from cms.resource_versions rv join cms.resources r on r.id=rv.resource_id
 where rv.id=v_task.resource_version_id;
 if v_author_id is not distinct from p_actor_id then
  raise exception 'A resource author cannot review their own work' using errcode='42501';
 end if;
 if v_task.review_kind='editorial' then perform cms_private.require_permission(p_actor_id,'review.editorial');
 else perform cms_private.require_permission(p_actor_id,'review.subject'); end if;
 if exists(select 1 from cms.resource_review_tasks other
  where other.resource_version_id=v_task.resource_version_id and other.status='approved'
   and other.review_kind<>v_task.review_kind and other.resolved_by=p_actor_id) then
  raise exception 'Editorial and subject approval must come from different people' using errcode='42501';
 end if;
 update cms.resource_review_tasks set status=p_decision::cms.review_status,resolved_by=p_actor_id,
  resolution_note=p_note,resolved_at=pg_catalog.now() where id=p_task_id;
 if p_decision='changes_requested' then
  v_next_status:='changes_requested';
  update cms.resource_review_tasks set status='cancelled',resolved_at=pg_catalog.now(),resolved_by=p_actor_id
   where resource_version_id=v_task.resource_version_id and id<>p_task_id and status='pending';
 elsif p_decision='rejected' then
  v_next_status:='archived';
  update cms.resource_review_tasks set status='cancelled',resolved_at=pg_catalog.now(),resolved_by=p_actor_id
   where resource_version_id=v_task.resource_version_id and id<>p_task_id and status='pending';
 else
  select count(distinct review_kind)::integer,count(distinct resolved_by)::integer
  into v_review_count,v_distinct_reviewers
  from cms.resource_review_tasks where resource_version_id=v_task.resource_version_id
   and review_kind in ('editorial','subject') and status='approved';
  if v_review_count=2 and v_distinct_reviewers=2 then v_next_status:='approved';
  else v_next_status:='in_review'; end if;
 end if;
 update cms.resources set status=v_next_status where id=v_resource_id;
 insert into cms.resource_workflow_events(resource_id,resource_version_id,event_key,from_status,to_status,actor_id,note)
 values(v_resource_id,v_task.resource_version_id,'resource.review.'||p_decision,null,v_next_status,p_actor_id,p_note);
 insert into cms.audit_events(actor_id,action_key,entity_type,entity_id,after_state)
 values(p_actor_id,'resource.review.'||p_decision,'resource_review_task',p_task_id,
  jsonb_build_object('resource_id',v_resource_id,'review_kind',v_task.review_kind));
 return jsonb_build_object('task_id',p_task_id,'status',p_decision,'resource_status',v_next_status);
end;
$function$
;

CREATE OR REPLACE FUNCTION public.cms_api_decide_review(p_actor_id uuid, p_task_id uuid, p_decision text, p_note text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare
  v_task cms.review_tasks;
  v_item_id uuid;
  v_author_id uuid;
  v_other_reviewers integer;
  v_approved_kinds integer;
  v_distinct_reviewers integer;
  v_next_status cms.content_status;
begin
  if p_decision not in ('approved','changes_requested','rejected') then
    raise exception 'Invalid review decision' using errcode = '22023';
  end if;

  select rt.* into v_task
  from cms.review_tasks rt
  where rt.id = p_task_id
  for update;
  if not found then raise exception 'Review task not found' using errcode = 'P0002'; end if;
  if v_task.status <> 'pending' then
    raise exception 'This review task is no longer pending' using errcode = '22023';
  end if;
  if v_task.assigned_to is not null and v_task.assigned_to <> p_actor_id then
    raise exception 'This review task is assigned to another reviewer' using errcode = '42501';
  end if;

  select cv.content_id, cv.created_by into v_item_id, v_author_id
  from cms.content_versions cv where cv.id = v_task.content_version_id;
  if v_author_id is not distinct from p_actor_id then
    raise exception 'A content author cannot review their own work' using errcode = '42501';
  end if;

  if v_task.review_kind = 'editorial' then
    perform cms_private.require_permission(p_actor_id, 'review.editorial');
  elsif v_task.review_kind = 'subject' then
    perform cms_private.require_permission(p_actor_id, 'review.subject');
  else
    raise exception 'This task type is not a reviewer decision' using errcode = '42501';
  end if;

  select count(*)::integer into v_other_reviewers
  from cms.review_tasks rt
  where rt.content_version_id = v_task.content_version_id
    and rt.status = 'approved'
    and rt.review_kind <> v_task.review_kind
    and rt.resolved_by = p_actor_id;
  if v_other_reviewers > 0 then
    raise exception 'Editorial and subject approval must come from different people' using errcode = '42501';
  end if;

  update cms.review_tasks
  set status = p_decision::cms.review_status,
      resolved_by = p_actor_id,
      resolution_note = p_note,
      resolved_at = pg_catalog.now()
  where id = p_task_id;

  if p_decision = 'changes_requested' then
    v_next_status := 'changes_requested';
  elsif p_decision = 'rejected' then
    v_next_status := 'archived';
  else
    select count(distinct rt.review_kind)::integer,
           count(distinct rt.resolved_by)::integer
      into v_approved_kinds, v_distinct_reviewers
      from cms.review_tasks rt
      where rt.content_version_id = v_task.content_version_id
        and rt.review_kind in ('editorial','subject')
        and rt.status = 'approved';
    if v_approved_kinds = 2 and v_distinct_reviewers = 2 then
      v_next_status := 'approved';
    else
      v_next_status := 'in_review';
    end if;
  end if;

  update cms.content_versions set status = v_next_status
  where id = v_task.content_version_id;
  update cms.content_items set status = v_next_status, updated_by = p_actor_id
  where id = v_item_id;

  insert into cms.workflow_events(content_item_id, content_version_id, event_key, from_status, to_status, actor_id, note)
  values (v_item_id, v_task.content_version_id, 'review.' || p_decision, null, v_next_status, p_actor_id, p_note);
  insert into cms.audit_events(actor_id, action_key, entity_type, entity_id, after_state)
  values (p_actor_id, 'review.' || p_decision, 'review_task', p_task_id,
    jsonb_build_object('review_kind', v_task.review_kind, 'content_version_id', v_task.content_version_id));

  return jsonb_build_object('task_id', p_task_id, 'status', p_decision, 'content_status', v_next_status);
end;
$function$
;

CREATE OR REPLACE FUNCTION public.cms_api_list_authorities(p_actor_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare v_items jsonb;
begin
 perform cms_private.require_permission(p_actor_id,'source.read');
 select coalesce(jsonb_agg(to_jsonb(q) order by q.name),'[]'::jsonb) into v_items
 from (
  select a.id,a.authority_key,a.name,a.short_name,a.jurisdiction,a.canonical_website,
    a.evidence_url,a.authority_identity_status,a.active
  from cms.authorities a where a.active=true
 ) q;
 return jsonb_build_object('items',v_items,'total',jsonb_array_length(v_items));
end;
$function$
;

CREATE OR REPLACE FUNCTION public.cms_api_list_content(p_actor_id uuid, p_status text DEFAULT NULL::text, p_limit integer DEFAULT 50, p_offset integer DEFAULT 0)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare v_items jsonb; v_total integer;
        v_limit integer:=greatest(1,least(coalesce(p_limit,50),100));
        v_offset integer:=greatest(0,least(coalesce(p_offset,0),1000000));
begin
 perform cms_private.require_permission(p_actor_id,'cms.read');
 select count(*)::integer into v_total from cms.content_items ci
 where p_status is null or ci.status::text=p_status;
 select coalesce(jsonb_agg(to_jsonb(q) order by q.updated_at desc),'[]'::jsonb) into v_items
 from (
  select ci.id,ci.slug,ci.content_kind,ci.primary_category_key,ci.status,ci.visibility,
   ci.created_at,ci.updated_at,ci.created_by,ci.current_version_id,ci.current_published_version_id,
   cv.version_number,cv.title,cv.summary,cv.body,cv.tags,cv.audience,cv.issuer_name,
   cv.document_number,cv.issue_date,cv.effective_from,cv.effective_until,cv.deadline,
   cv.last_verified_at,cv.applicability_status,cv.applicability_summary,
   cv.validity_status,cv.urgency,cv.hindi_explanation,
   coalesce((select jsonb_agg(cvs.source_id) from cms.content_version_sources cvs where cvs.content_version_id=cv.id),'[]'::jsonb) as source_ids,
   coalesce((select jsonb_agg(cvd.document_id) from cms.content_version_documents cvd where cvd.content_version_id=cv.id),'[]'::jsonb) as document_ids
  from cms.content_items ci left join cms.content_versions cv on cv.id=ci.current_version_id
  where p_status is null or ci.status::text=p_status
  order by ci.updated_at desc limit v_limit offset v_offset
 ) q;
 return jsonb_build_object('items',v_items,'total',v_total,'limit',v_limit,'offset',v_offset);
end;
$function$
;

CREATE OR REPLACE FUNCTION public.cms_api_list_documents(p_actor_id uuid, p_limit integer DEFAULT 50, p_offset integer DEFAULT 0)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare v_items jsonb; v_total integer; v_limit integer:=greatest(1,least(coalesce(p_limit,50),100));
        v_offset integer:=greatest(0,least(coalesce(p_offset,0),1000000));
begin
 perform cms_private.require_permission(p_actor_id,'document.read');
 select count(*)::integer into v_total from cms.documents;
 select coalesce(jsonb_agg(to_jsonb(q) order by q.created_at desc),'[]'::jsonb) into v_items
 from (
  select d.id,d.title,d.issuer_name,d.document_number,d.issue_date,d.effective_date,d.deadline,
         d.original_url,d.verification_status,d.verified_at,d.created_at,
         rs.name as source_name,rs.verification_status as source_verification_status
  from cms.documents d left join cms.registered_sources rs on rs.id=d.source_id
  order by d.created_at desc limit v_limit offset v_offset
 ) q;
 return jsonb_build_object('items',v_items,'total',v_total,'limit',v_limit,'offset',v_offset);
end;
$function$
;

CREATE OR REPLACE FUNCTION public.cms_api_list_resource_reviews(p_actor_id uuid, p_review_kind text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare v_items jsonb;
begin
 if not cms_private.has_permission(p_actor_id,'review.editorial')
    and not cms_private.has_permission(p_actor_id,'review.subject')
    and not cms_private.has_permission(p_actor_id,'content.publish') then
  raise exception 'CMS permission denied' using errcode='42501';
 end if;
 select coalesce(jsonb_agg(to_jsonb(q) order by q.created_at),'[]'::jsonb) into v_items
 from (
  select rt.id as task_id,rt.resource_version_id,rt.review_kind,rt.status,rt.created_at,
   r.id as resource_id,r.slug,rv.title,rv.description,rv.resource_type,rv.subject,
   rv.author_or_publisher,rv.rights_status,rv.can_download,rv.source_verification_status,rs.name as source_name
  from cms.resource_review_tasks rt
  join cms.resource_versions rv on rv.id=rt.resource_version_id
  join cms.resources r on r.id=rv.resource_id
  left join cms.registered_sources rs on rs.id=rv.source_id
  where rt.status='pending' and (p_review_kind is null or rt.review_kind::text=p_review_kind)
   and ((rt.review_kind='editorial' and cms_private.has_permission(p_actor_id,'review.editorial'))
    or (rt.review_kind='subject' and cms_private.has_permission(p_actor_id,'review.subject'))
    or cms_private.has_permission(p_actor_id,'content.publish'))
 ) q;
 return jsonb_build_object('items',v_items,'total',jsonb_array_length(v_items));
end;
$function$
;

CREATE OR REPLACE FUNCTION public.cms_api_list_resources(p_actor_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare v_items jsonb;
begin
 perform cms_private.require_permission(p_actor_id,'resource.read');
 select coalesce(jsonb_agg(to_jsonb(q) order by q.updated_at desc),'[]'::jsonb) into v_items
 from (
  select r.id,r.slug,r.status,r.created_at,r.updated_at,r.current_version_id,
   rv.version_number,rv.title,rv.description,rv.resource_type,rv.class_level,rv.subject,
   rv.language,rv.author_or_publisher,rv.source_url,rv.source_id,rv.source_verification_status,
   rv.rights_status,rv.rights_evidence_url,rv.can_download,rv.download_url,
   rv.file_format,rv.edition,rs.name as source_name,rs.verification_status as registered_source_status
  from cms.resources r left join cms.resource_versions rv on rv.id=r.current_version_id
  left join cms.registered_sources rs on rs.id=rv.source_id
  order by r.updated_at desc
 ) q;
 return jsonb_build_object('items',v_items,'total',jsonb_array_length(v_items));
end;
$function$
;

CREATE OR REPLACE FUNCTION public.cms_api_list_reviews(p_actor_id uuid, p_review_kind text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare v_items jsonb;
begin
 if not cms_private.has_permission(p_actor_id,'review.editorial')
    and not cms_private.has_permission(p_actor_id,'review.subject')
    and not cms_private.has_permission(p_actor_id,'content.publish') then
  raise exception 'CMS permission denied' using errcode='42501';
 end if;
 select coalesce(jsonb_agg(to_jsonb(q) order by q.created_at),'[]'::jsonb) into v_items
 from (
  select rt.id as task_id,rt.content_version_id,rt.review_kind,rt.status,rt.assigned_to,
    rt.created_at,ci.id as content_id,ci.slug,ci.content_kind,
    cv.title,cv.summary,cv.issuer_name,cv.issue_date,cv.applicability_status,
    cv.applicability_summary,cv.validity_status,cv.hindi_explanation,
    (select count(*)::integer from cms.content_version_sources cvs
      join cms.registered_sources rs on rs.id=cvs.source_id
      where cvs.content_version_id=cv.id and cvs.primary_source and rs.verification_status='verified') as verified_primary_sources,
    (select count(*)::integer from cms.content_version_documents cvd
      join cms.documents d on d.id=cvd.document_id
      where cvd.content_version_id=cv.id and cvd.primary_document and d.verification_status='verified') as verified_primary_documents
  from cms.review_tasks rt
  join cms.content_versions cv on cv.id=rt.content_version_id
  join cms.content_items ci on ci.id=cv.content_id
  where rt.status='pending'
    and (p_review_kind is null or rt.review_kind::text=p_review_kind)
    and (
      (rt.review_kind='editorial' and cms_private.has_permission(p_actor_id,'review.editorial'))
      or (rt.review_kind='subject' and cms_private.has_permission(p_actor_id,'review.subject'))
      or cms_private.has_permission(p_actor_id,'content.publish')
    )
  order by rt.created_at
 ) q;
 return jsonb_build_object('items',v_items,'total',jsonb_array_length(v_items));
end;
$function$
;

CREATE OR REPLACE FUNCTION public.cms_api_list_sources(p_actor_id uuid, p_limit integer DEFAULT 50, p_offset integer DEFAULT 0)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare v_items jsonb; v_total integer; v_limit integer:=greatest(1,least(coalesce(p_limit,50),100));
        v_offset integer:=greatest(0,least(coalesce(p_offset,0),1000000));
begin
 perform cms_private.require_permission(p_actor_id,'source.read');
 select count(*)::integer into v_total from cms.registered_sources rs where rs.active=true;
 select coalesce(jsonb_agg(to_jsonb(q) order by q.name),'[]'::jsonb) into v_items
 from (
  select rs.id,rs.source_key,rs.name,rs.source_url,rs.canonical_host,rs.source_class,
         rs.trust_level,rs.verification_status,rs.authority_evidence_url,rs.allowed_use,
         rs.last_checked_at,rs.monitoring_enabled,rs.authority_identity_status,
         rs.endpoint_kind,rs.endpoint_status,rs.category_coverage,rs.monitoring_mode,
         rs.monitoring_prerequisites,rs.last_reviewed_on,rs.review_note,
         a.id as authority_id,a.authority_key,a.name as authority_name
  from cms.registered_sources rs left join cms.authorities a on a.id=rs.authority_id
  where rs.active=true order by rs.name limit v_limit offset v_offset
 ) q;
 return jsonb_build_object('items',v_items,'total',v_total,'limit',v_limit,'offset',v_offset);
end;
$function$
;

CREATE OR REPLACE FUNCTION public.cms_api_list_users(p_actor_id uuid, p_limit integer DEFAULT 100, p_offset integer DEFAULT 0)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare v_items jsonb; v_total integer;
begin
 perform cms_private.require_permission(p_actor_id,'users.manage');
 select count(*)::integer into v_total from cms.user_profiles up;
 select coalesce(jsonb_agg(to_jsonb(q) order by q.created_at desc),'[]'::jsonb) into v_items
 from (
  select up.user_id,up.display_name,up.active,up.created_at,
    coalesce((
      select jsonb_agg(jsonb_build_object(
        'assignment_id',ura.id,
        'role_key',ura.role_key,
        'assigned_at',ura.assigned_at
      ) order by ura.role_key)
      from cms.user_role_assignments ura
      where ura.user_id=up.user_id and ura.revoked_at is null
    ),'[]'::jsonb) as role_assignments
  from cms.user_profiles up
  order by up.created_at desc
  limit greatest(1,least(coalesce(p_limit,100),200))
  offset greatest(0,least(coalesce(p_offset,0),1000000))
 ) q;
 return jsonb_build_object('items',v_items,'total',v_total);
end;
$function$
;

CREATE OR REPLACE FUNCTION public.cms_api_me(p_actor_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare
  v_roles jsonb;
  v_permissions jsonb;
begin
  if not exists (
    select 1 from cms.user_profiles up where up.user_id = p_actor_id and up.active = true
  ) then
    raise exception 'CMS access is not assigned to this account' using errcode = '42501';
  end if;

  select coalesce(jsonb_agg(distinct ura.role_key order by ura.role_key), '[]'::jsonb)
    into v_roles
    from cms.user_role_assignments ura
    where ura.user_id = p_actor_id and ura.revoked_at is null;

  select coalesce(jsonb_agg(distinct rp.permission_key order by rp.permission_key), '[]'::jsonb)
    into v_permissions
    from cms.user_role_assignments ura
    join cms.role_permissions rp on rp.role_key = ura.role_key
    where ura.user_id = p_actor_id and ura.revoked_at is null;

  if jsonb_array_length(v_roles) = 0 then
    raise exception 'CMS role is not assigned to this account' using errcode = '42501';
  end if;

  return jsonb_build_object(
    'user_id', p_actor_id,
    'display_name', (select up.display_name from cms.user_profiles up where up.user_id = p_actor_id),
    'roles', v_roles,
    'permissions', v_permissions
  );
end;
$function$
;

CREATE OR REPLACE FUNCTION public.cms_api_publish(p_actor_id uuid, p_content_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare
 v_item cms.content_items; v_version cms.content_versions;
 v_editor uuid; v_subject uuid; v_approved_kinds integer; v_distinct_reviewers integer;
 v_sources integer; v_documents integer;
begin
 perform cms_private.require_permission(p_actor_id,'content.publish');
 select * into v_item from cms.content_items where id=p_content_id for update;
 if not found then raise exception 'Content not found' using errcode='P0002'; end if;
 if v_item.status<>'approved' then raise exception 'Only fully approved content can be published' using errcode='22023'; end if;
 select * into v_version from cms.content_versions where id=v_item.current_version_id and content_id=v_item.id for update;
 if not found or v_version.status<>'approved' then raise exception 'Current version is not approved' using errcode='22023'; end if;

 select count(distinct rt.review_kind)::integer,
        count(distinct rt.resolved_by)::integer,
        (array_agg(rt.resolved_by) filter(where rt.review_kind='editorial'))[1],
        (array_agg(rt.resolved_by) filter(where rt.review_kind='subject'))[1]
 into v_approved_kinds,v_distinct_reviewers,v_editor,v_subject
 from cms.review_tasks rt
 where rt.content_version_id=v_version.id
   and rt.review_kind in ('editorial','subject') and rt.status='approved';

 if v_approved_kinds<>2 or v_distinct_reviewers<>2 or v_editor is null or v_subject is null
    or v_editor=v_subject or p_actor_id in (v_editor,v_subject)
    or p_actor_id is not distinct from v_version.created_by then
  raise exception 'Publication requires independent author, editorial, subject and publisher actors' using errcode='42501';
 end if;

 if nullif(pg_catalog.btrim(coalesce(v_version.issuer_name,'')),'') is null
    or v_version.issue_date is null
    or v_version.last_verified_at is null
    or v_version.applicability_status='unknown'
    or nullif(pg_catalog.btrim(v_version.applicability_summary),'') is null
    or v_version.validity_status='unknown'
    or nullif(pg_catalog.btrim(v_version.hindi_explanation->>'summary'),'') is null
    or jsonb_array_length(coalesce(v_version.hindi_explanation->'keyPoints','[]'::jsonb))=0 then
  raise exception 'Issuer, dates, verification, applicability, validity and Hindi explanation are required before publication' using errcode='22023';
 end if;

 select count(*)::integer into v_sources from cms.content_version_sources cvs
 join cms.registered_sources rs on rs.id=cvs.source_id
 where cvs.content_version_id=v_version.id and cvs.primary_source=true and rs.active=true
   and rs.verification_status='verified' and rs.source_class='primary_official'
   and rs.authority_identity_status='verified' and rs.endpoint_status='usable_public_listing';
 if v_sources=0 then raise exception 'A verified primary official source is required for publication' using errcode='22023'; end if;

 if v_item.content_kind in ('order','circular','notice') then
  select count(*)::integer into v_documents from cms.content_version_documents cvd
  join cms.documents d on d.id=cvd.document_id
  join cms.registered_sources rs on rs.id=d.source_id
  where cvd.content_version_id=v_version.id and cvd.primary_document=true
    and d.verification_status='verified' and d.verified_at is not null
    and d.issue_date is not null and rs.verification_status='verified'
    and rs.source_class='primary_official' and rs.authority_identity_status='verified'
    and rs.endpoint_status='usable_public_listing';
  if v_documents=0 then raise exception 'A verified primary official document with issue date is required for publication' using errcode='22023'; end if;
 end if;

 update cms.content_versions set status='published',published_at=pg_catalog.now() where id=v_version.id;
 update cms.content_items set status='published',visibility='public',
  current_published_version_id=v_version.id,updated_by=p_actor_id where id=v_item.id;
 insert into cms.workflow_events(content_item_id,content_version_id,event_key,from_status,to_status,actor_id)
 values(v_item.id,v_version.id,'content.published','approved','published',p_actor_id);
 insert into cms.audit_events(actor_id,action_key,entity_type,entity_id,after_state)
 values(p_actor_id,'content.published','content_item',v_item.id,
  jsonb_build_object('version_id',v_version.id,'published_at',pg_catalog.now()));
 return jsonb_build_object('id',v_item.id,'slug',v_item.slug,'version_id',v_version.id,'status','published');
end;
$function$
;

CREATE OR REPLACE FUNCTION public.cms_api_publish_resource(p_actor_id uuid, p_resource_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare v_resource cms.resources; v_version cms.resource_versions; v_author uuid;
        v_editor uuid; v_subject uuid; v_review_count integer; v_distinct_reviewers integer;
        v_source cms.registered_sources;
begin
 perform cms_private.require_permission(p_actor_id,'content.publish');
 select * into v_resource from cms.resources where id=p_resource_id for update;
 if not found then raise exception 'Resource not found' using errcode='P0002'; end if;
 if v_resource.status<>'approved' then raise exception 'Only fully reviewed resources can be published' using errcode='22023'; end if;
 select * into v_version from cms.resource_versions where id=v_resource.current_version_id and resource_id=v_resource.id for update;
 if not found then raise exception 'Current resource version not found' using errcode='P0002'; end if;
 select created_by into v_author from cms.resources where id=v_resource.id;
 select count(distinct review_kind)::integer,count(distinct resolved_by)::integer,
  (array_agg(resolved_by) filter(where review_kind='editorial'))[1],
  (array_agg(resolved_by) filter(where review_kind='subject'))[1]
 into v_review_count,v_distinct_reviewers,v_editor,v_subject
 from cms.resource_review_tasks where resource_version_id=v_version.id
  and review_kind in ('editorial','subject') and status='approved';
 if v_review_count<>2 or v_distinct_reviewers<>2 or v_editor is null or v_subject is null
    or v_editor=v_subject or p_actor_id in (v_editor,v_subject)
    or p_actor_id is not distinct from v_author then
  raise exception 'Publication requires independent author, editorial, subject and publisher actors' using errcode='42501';
 end if;
 select * into v_source from cms.registered_sources where id=v_version.source_id and active
  and verification_status='verified' and authority_identity_status='verified';
 if not found or v_source.source_class='discovery_only' then
  raise exception 'A verified registered source is required for publication' using errcode='22023';
 end if;
 if v_version.can_download and (
  v_version.rights_status not in ('verified_permission','public_domain','permitted_official_publication')
  or v_version.rights_evidence_url is null or v_version.download_url is null
 ) then
  raise exception 'Download rights evidence is incomplete' using errcode='22023';
 end if;
 update cms.resource_versions set source_verification_status='verified' where id=v_version.id;
 update cms.resources set status='published',current_published_version_id=v_version.id,
  updated_at=pg_catalog.now(),updated_by=p_actor_id where id=v_resource.id;
 insert into cms.resource_workflow_events(resource_id,resource_version_id,event_key,from_status,to_status,actor_id)
 values(v_resource.id,v_version.id,'resource.published','approved','published',p_actor_id);
 insert into cms.audit_events(actor_id,action_key,entity_type,entity_id,after_state)
 values(p_actor_id,'resource.published','resource',v_resource.id,
  jsonb_build_object('version_id',v_version.id,'published_at',pg_catalog.now()));
 return jsonb_build_object('id',v_resource.id,'slug',v_resource.slug,'status','published');
end;
$function$
;

CREATE OR REPLACE FUNCTION public.cms_api_register_self(p_actor_id uuid, p_display_name text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare v_profile cms.user_profiles;
begin
 if p_actor_id is null or not exists (select 1 from auth.users u where u.id=p_actor_id) then
  raise exception 'Authenticated account not found' using errcode='42501';
 end if;

 insert into cms.user_profiles(user_id,display_name,active)
 values(p_actor_id,nullif(pg_catalog.btrim(p_display_name),''),true)
 on conflict (user_id) do update
 set display_name=coalesce(excluded.display_name,cms.user_profiles.display_name)
 where cms.user_profiles.active=true
 returning * into v_profile;

 if not found then raise exception 'CMS account is disabled; an administrator must review it' using errcode='42501'; end if;

 return jsonb_build_object(
  'user_id',v_profile.user_id,
  'display_name',v_profile.display_name,
  'active',v_profile.active,
  'has_roles',exists(select 1 from cms.user_role_assignments ura where ura.user_id=p_actor_id and ura.revoked_at is null),
  'message','Registration recorded. CMS access remains pending until an administrator assigns a role.'
 );
end;
$function$
;

CREATE OR REPLACE FUNCTION public.cms_api_revoke_role(p_actor_id uuid, p_assignment_id uuid, p_note text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare v_assignment cms.user_role_assignments; v_admin_count integer;
begin
 perform cms_private.require_permission(p_actor_id,'users.manage');
 select * into v_assignment from cms.user_role_assignments
 where id=p_assignment_id and revoked_at is null for update;
 if not found then raise exception 'Active role assignment not found' using errcode='P0002'; end if;

 if v_assignment.role_key='administrator' then
  select count(*)::integer into v_admin_count from cms.user_role_assignments
  where role_key='administrator' and revoked_at is null;
  if v_admin_count<=1 then raise exception 'Cannot revoke the last active administrator' using errcode='42501'; end if;
 end if;

 update cms.user_role_assignments set revoked_by=p_actor_id,revoked_at=pg_catalog.now(),
  note=coalesce(p_note,note) where id=p_assignment_id;
 insert into cms.audit_events(actor_id,action_key,entity_type,entity_id,after_state)
 values(p_actor_id,'user.role_revoked','user_role_assignment',p_assignment_id,
  jsonb_build_object('user_id',v_assignment.user_id,'role_key',v_assignment.role_key));
 return jsonb_build_object('id',p_assignment_id,'revoked',true);
end;
$function$
;

CREATE OR REPLACE FUNCTION public.cms_api_submit_for_review(p_actor_id uuid, p_content_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare
  v_item cms.content_items;
  v_version cms.content_versions;
  v_verified_sources integer;
  v_verified_documents integer;
begin
  if not cms_private.has_permission(p_actor_id, 'content.submit')
     and not cms_private.has_permission(p_actor_id, 'content.edit_any') then
    raise exception 'CMS permission denied' using errcode = '42501';
  end if;

  select * into v_item from cms.content_items where id = p_content_id for update;
  if not found then raise exception 'Content not found' using errcode = 'P0002'; end if;

  if v_item.created_by is distinct from p_actor_id
     and not cms_private.has_permission(p_actor_id, 'content.edit_any') then
    raise exception 'Only the creator or an editor may submit this draft' using errcode = '42501';
  end if;

  if v_item.status not in ('draft','changes_requested') then
    raise exception 'Only draft or changes-requested content can be submitted' using errcode = '22023';
  end if;

  select * into v_version from cms.content_versions
  where id = v_item.current_version_id and content_id = v_item.id for update;
  if not found then raise exception 'Current content version not found' using errcode = 'P0002'; end if;

  select count(*)::integer into v_verified_sources
  from cms.content_version_sources cvs
  join cms.registered_sources rs on rs.id = cvs.source_id
  where cvs.content_version_id = v_version.id
    and cvs.primary_source = true
    and rs.active = true
    and rs.verification_status = 'verified';
  if v_verified_sources = 0 then
    raise exception 'A verified primary source must be attached before review' using errcode = '22023';
  end if;

  if v_item.content_kind in ('order','circular','notice') then
    select count(*)::integer into v_verified_documents
    from cms.content_version_documents cvd
    join cms.documents d on d.id = cvd.document_id
    where cvd.content_version_id = v_version.id
      and cvd.primary_document = true
      and d.verification_status = 'verified'
      and d.verified_at is not null;
    if v_verified_documents = 0 then
      raise exception 'A verified primary official document must be attached before review' using errcode = '22023';
    end if;
  end if;

  update cms.review_tasks
  set status = 'cancelled', resolved_at = pg_catalog.now(), resolved_by = p_actor_id
  where content_version_id = v_version.id and status in ('pending','approved','changes_requested');

  insert into cms.review_tasks(content_version_id, review_kind, status, created_by)
  values (v_version.id, 'editorial', 'pending', p_actor_id),
         (v_version.id, 'subject', 'pending', p_actor_id);

  update cms.content_versions set status = 'in_review' where id = v_version.id;
  update cms.content_items set status = 'in_review', updated_by = p_actor_id where id = v_item.id;

  insert into cms.workflow_events(content_item_id, content_version_id, event_key, from_status, to_status, actor_id)
  values (v_item.id, v_version.id, 'content.submitted', v_item.status, 'in_review', p_actor_id);
  insert into cms.audit_events(actor_id, action_key, entity_type, entity_id)
  values (p_actor_id, 'content.submitted_for_review', 'content_item', v_item.id);

  return jsonb_build_object('id', v_item.id, 'status', 'in_review', 'version_id', v_version.id);
end;
$function$
;

CREATE OR REPLACE FUNCTION public.cms_api_submit_resource_for_review(p_actor_id uuid, p_resource_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare v_resource cms.resources; v_version cms.resource_versions; v_source cms.registered_sources;
begin
 perform cms_private.require_permission(p_actor_id,'resource.manage');
 select * into v_resource from cms.resources where id=p_resource_id for update;
 if not found then raise exception 'Resource not found' using errcode='P0002'; end if;
 if v_resource.status not in ('draft','changes_requested') then
  raise exception 'Only drafts or changes-requested resources can be submitted' using errcode='22023';
 end if;
 select * into v_version from cms.resource_versions where id=v_resource.current_version_id and resource_id=v_resource.id for update;
 if not found then raise exception 'Current resource version not found' using errcode='P0002'; end if;
 select * into v_source from cms.registered_sources where id=v_version.source_id and active=true
   and verification_status='verified' and authority_identity_status='verified';
 if not found or v_source.source_class='discovery_only' then
  raise exception 'Resource source must be verified and registered before review' using errcode='22023';
 end if;
 update cms.resource_review_tasks set status='cancelled',resolved_at=pg_catalog.now(),resolved_by=p_actor_id
 where resource_version_id=v_version.id and status in ('pending','approved','changes_requested');
 insert into cms.resource_review_tasks(resource_version_id,review_kind,status,created_by)
 values(v_version.id,'editorial','pending',p_actor_id),(v_version.id,'subject','pending',p_actor_id);
 update cms.resources set status='in_review',updated_by=p_actor_id where id=v_resource.id;
 insert into cms.resource_workflow_events(resource_id,resource_version_id,event_key,from_status,to_status,actor_id)
 values(v_resource.id,v_version.id,'resource.submitted','draft','in_review',p_actor_id);
 insert into cms.audit_events(actor_id,action_key,entity_type,entity_id)
 values(p_actor_id,'resource.submitted_for_review','resource',v_resource.id);
 return jsonb_build_object('id',v_resource.id,'status','in_review','version_id',v_version.id);
end;
$function$
;

CREATE OR REPLACE FUNCTION public.cms_api_update_authority_identity(p_actor_id uuid, p_authority_id uuid, p_identity_status text, p_evidence_url text, p_notes text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare v_authority cms.authorities;
begin
 perform cms_private.require_permission(p_actor_id,'source.manage');
 if p_identity_status not in ('verified','needs_reverification') then
  raise exception 'Invalid authority identity status' using errcode='22023';
 end if;
 if p_identity_status='verified' and (p_evidence_url is null or p_evidence_url !~* '^https?://') then
  raise exception 'Authority identity evidence URL is required' using errcode='22023';
 end if;
 update cms.authorities
 set authority_identity_status=p_identity_status,
     evidence_url=coalesce(p_evidence_url,evidence_url),
     notes=coalesce(p_notes,notes)
 where id=p_authority_id returning * into v_authority;
 if not found then raise exception 'Authority not found' using errcode='P0002'; end if;

 update cms.registered_sources
 set authority_identity_status=p_identity_status,
     authority_evidence_url=coalesce(p_evidence_url,authority_evidence_url)
 where authority_id=p_authority_id;

 insert into cms.audit_events(actor_id,action_key,entity_type,entity_id,after_state)
 values(p_actor_id,'authority.identity_updated','authority',p_authority_id,
  jsonb_build_object('identity_status',p_identity_status,'evidence_url',p_evidence_url));

 return jsonb_build_object('id',v_authority.id,'authority_key',v_authority.authority_key,'identity_status',v_authority.authority_identity_status);
end;
$function$
;

CREATE OR REPLACE FUNCTION public.cms_api_update_draft(p_actor_id uuid, p_content_id uuid, p_title text, p_summary text, p_body jsonb, p_issuer_name text, p_document_number text, p_issue_date date, p_effective_from date, p_effective_until date, p_deadline date, p_applicability_status text, p_applicability_summary text, p_validity_status text, p_urgency text, p_last_verified_at timestamp with time zone, p_hindi_explanation jsonb, p_change_reason text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare v_item cms.content_items; v_version cms.content_versions;
begin
 if not cms_private.has_permission(p_actor_id,'content.edit_any')
    and not cms_private.has_permission(p_actor_id,'content.edit_own') then
  raise exception 'CMS permission denied' using errcode='42501';
 end if;

 select * into v_item from cms.content_items where id=p_content_id for update;
 if not found then raise exception 'Content not found' using errcode='P0002'; end if;
 if v_item.status not in ('draft','changes_requested') then
  raise exception 'Only drafts or changes-requested items can be edited' using errcode='22023';
 end if;
 if v_item.created_by is distinct from p_actor_id
    and not cms_private.has_permission(p_actor_id,'content.edit_any') then
  raise exception 'Only the author or an editor may edit this draft' using errcode='42501';
 end if;
 select * into v_version from cms.content_versions
 where id=v_item.current_version_id and content_id=v_item.id for update;
 if not found then raise exception 'Current draft version not found' using errcode='P0002'; end if;

 if nullif(pg_catalog.btrim(p_title),'') is null
    or nullif(pg_catalog.btrim(p_change_reason),'') is null
    or p_body is null or jsonb_typeof(p_body)<>'object'
    or p_applicability_status not in ('applicable','not_applicable','confirmation_pending','unknown')
    or p_validity_status not in ('current','amended','superseded','withdrawn','historical','unknown')
    or p_urgency not in ('normal','important','immediate')
    or p_hindi_explanation is null or jsonb_typeof(p_hindi_explanation)<>'object'
    or jsonb_typeof(coalesce(p_hindi_explanation->'keyPoints','[]'::jsonb))<>'array'
    or jsonb_typeof(coalesce(p_hindi_explanation->'requiredActions','[]'::jsonb))<>'array'
    or jsonb_typeof(coalesce(p_hindi_explanation->'cautions','[]'::jsonb))<>'array' then
  raise exception 'Invalid editorial content details' using errcode='22023';
 end if;

 update cms.content_versions set
  title=pg_catalog.btrim(p_title),summary=coalesce(p_summary,''),
  body=p_body,issuer_name=nullif(pg_catalog.btrim(coalesce(p_issuer_name,'')),''),
  document_number=p_document_number,issue_date=p_issue_date,effective_from=p_effective_from,
  effective_until=p_effective_until,deadline=p_deadline,
  applicability_status=p_applicability_status::cms.applicability_status,
  applicability_summary=coalesce(p_applicability_summary,''),
  validity_status=p_validity_status::cms.validity_status,
  urgency=p_urgency,hindi_explanation=p_hindi_explanation,
  last_verified_at=p_last_verified_at,
  change_reason=pg_catalog.btrim(p_change_reason),
  status='draft'
 where id=v_version.id returning * into v_version;

 update cms.content_items set status='draft',updated_by=p_actor_id where id=v_item.id;
 insert into cms.workflow_events(content_item_id,content_version_id,event_key,from_status,to_status,actor_id,note)
 values(v_item.id,v_version.id,'draft.updated',v_item.status,'draft',p_actor_id,p_change_reason);
 insert into cms.audit_events(actor_id,action_key,entity_type,entity_id,after_state)
 values(p_actor_id,'content.draft_updated','content_item',v_item.id,
  jsonb_build_object('version_id',v_version.id,'version_number',v_version.version_number));
 return jsonb_build_object('id',v_item.id,'version_id',v_version.id,'status','draft');
end;
$function$
;

CREATE OR REPLACE FUNCTION public.cms_api_update_resource_draft(p_actor_id uuid, p_resource_id uuid, p_title text, p_description text, p_source_id uuid, p_source_url text, p_class_level text, p_subject text, p_resource_type text, p_language text, p_author_or_publisher text, p_rights_status text, p_rights_evidence_url text, p_can_download boolean, p_download_url text, p_file_format text, p_file_size_bytes bigint, p_edition text, p_change_reason text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare v_resource cms.resources; v_version cms.resource_versions; v_source cms.registered_sources;
begin
 perform cms_private.require_permission(p_actor_id,'resource.manage');
 select * into v_resource from cms.resources where id=p_resource_id for update;
 if not found then raise exception 'Resource not found' using errcode='P0002'; end if;
 if v_resource.status not in ('draft','changes_requested') then
  raise exception 'Only drafts or changes-requested resources can be edited' using errcode='22023';
 end if;
 select * into v_version from cms.resource_versions where id=v_resource.current_version_id and resource_id=v_resource.id for update;
 if not found then raise exception 'Current resource version not found' using errcode='P0002'; end if;
 select * into v_source from cms.registered_sources where id=p_source_id and active=true;
 if not found then raise exception 'An active registered source is required' using errcode='22023'; end if;
 if p_source_url !~* '^https?://' or nullif(pg_catalog.btrim(p_title),'') is null
    or nullif(pg_catalog.btrim(p_change_reason),'') is null then
  raise exception 'Invalid resource details' using errcode='22023';
 end if;
 if coalesce(p_can_download,false) and (
    p_rights_status not in ('verified_permission','public_domain','permitted_official_publication')
    or p_rights_evidence_url is null or p_rights_evidence_url !~* '^https?://'
    or p_download_url is null or p_download_url !~* '^https?://'
 ) then
  raise exception 'Download requires explicit rights evidence and an HTTPS download URL' using errcode='22023';
 end if;
 update cms.resource_versions set
  title=pg_catalog.btrim(p_title),description=coalesce(p_description,''),
  source_id=p_source_id,source_url=p_source_url,source_verification_status=v_source.verification_status,
  class_level=p_class_level,subject=p_subject,resource_type=pg_catalog.btrim(p_resource_type),
  language=pg_catalog.btrim(p_language),author_or_publisher=pg_catalog.btrim(p_author_or_publisher),
  rights_status=p_rights_status::cms.resource_rights_status,rights_evidence_url=p_rights_evidence_url,
  can_download=coalesce(p_can_download,false),download_url=p_download_url,file_format=p_file_format,
  file_size_bytes=p_file_size_bytes,edition=p_edition,change_reason=pg_catalog.btrim(p_change_reason)
 where id=v_version.id returning * into v_version;
 update cms.resources set status='draft',updated_by=p_actor_id where id=v_resource.id;
 insert into cms.resource_workflow_events(resource_id,resource_version_id,event_key,from_status,to_status,actor_id,note)
 values(v_resource.id,v_version.id,'resource.draft_updated',v_resource.status,'draft',p_actor_id,p_change_reason);
 insert into cms.audit_events(actor_id,action_key,entity_type,entity_id,after_state)
 values(p_actor_id,'resource.draft_updated','resource',v_resource.id,jsonb_build_object('version_id',v_version.id));
 return jsonb_build_object('id',v_resource.id,'version_id',v_version.id,'status','draft');
end;
$function$
;

CREATE OR REPLACE FUNCTION public.cms_api_verify_document(p_actor_id uuid, p_document_id uuid, p_verification_status text, p_evidence_url text, p_notes text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare v_document cms.documents;
begin
 perform cms_private.require_permission(p_actor_id,'source.manage');
 if p_verification_status not in ('verified','pending','unverified','failed') then
  raise exception 'Invalid document verification status' using errcode='22023';
 end if;
 if p_verification_status='verified' then
  if p_evidence_url is null or p_evidence_url !~* '^https?://' then
   raise exception 'A document verification evidence URL is required' using errcode='22023';
  end if;
  if not exists (
   select 1 from cms.documents d join cms.registered_sources rs on rs.id=d.source_id
   where d.id=p_document_id and rs.verification_status='verified' and rs.endpoint_status='usable_public_listing'
     and rs.source_class='primary_official' and rs.authority_identity_status='verified'
  ) then
   raise exception 'The document must be attached to a verified primary official source' using errcode='22023';
  end if;
 end if;
 update cms.documents
 set verification_status=p_verification_status::cms.source_verification_status,
     verification_evidence_url=p_evidence_url,
     verified_by=case when p_verification_status='verified' then p_actor_id else null end,
     verified_at=case when p_verification_status='verified' then pg_catalog.now() else null end,
     notes=coalesce(p_notes,notes)
 where id=p_document_id returning * into v_document;
 if not found then raise exception 'Document not found' using errcode='P0002'; end if;
 insert into cms.audit_events(actor_id,action_key,entity_type,entity_id,after_state)
 values(p_actor_id,'document.verification_updated','document',v_document.id,
  jsonb_build_object('verification_status',v_document.verification_status,'evidence_url',p_evidence_url));
 return jsonb_build_object('id',v_document.id,'verification_status',v_document.verification_status,'verified_at',v_document.verified_at);
end;
$function$
;

CREATE OR REPLACE FUNCTION public.cms_api_verify_source(p_actor_id uuid, p_source_id uuid, p_verification_status text, p_evidence_url text, p_live_listing_verified boolean DEFAULT false, p_notes text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare v_source cms.registered_sources;
begin
 perform cms_private.require_permission(p_actor_id,'source.manage');
 if p_verification_status not in ('verified','pending','unverified','failed') then
  raise exception 'Invalid source verification status' using errcode='22023';
 end if;
 if p_verification_status='verified' and (p_evidence_url is null or p_evidence_url !~* '^https?://') then
  raise exception 'Current endpoint verification evidence URL is required' using errcode='22023';
 end if;

 select * into v_source from cms.registered_sources where id=p_source_id for update;
 if not found then raise exception 'Source not found' using errcode='P0002'; end if;

 if p_verification_status='verified' and v_source.source_class='primary_official' then
  if v_source.authority_id is null or v_source.authority_identity_status<>'verified'
     or v_source.authority_evidence_url is null then
   raise exception 'Primary source requires independently verified authority identity and evidence' using errcode='22023';
  end if;
  if not p_live_listing_verified or v_source.endpoint_kind not in ('public_listing','archive_listing') then
   raise exception 'A public listing must be checked live before it can be marked as a usable primary source' using errcode='22023';
  end if;
 end if;

 update cms.registered_sources
 set verification_status=p_verification_status::cms.source_verification_status,
     endpoint_status=case
       when p_verification_status='verified' and source_class='primary_official'
        then 'usable_public_listing'
       when p_verification_status<>'verified' and source_class='primary_official'
        then endpoint_status
       else endpoint_status
     end,
     last_checked_at=pg_catalog.now(),last_checked_by=p_actor_id,
     notes=coalesce(p_notes,notes)
 where id=p_source_id returning * into v_source;

 insert into cms.source_verifications(source_id,verification_status,evidence_url,notes,verified_by)
 values(v_source.id,p_verification_status::cms.source_verification_status,p_evidence_url,p_notes,p_actor_id);

 insert into cms.audit_events(actor_id,action_key,entity_type,entity_id,after_state)
 values(p_actor_id,'source.verification_updated','registered_source',v_source.id,
  jsonb_build_object('verification_status',v_source.verification_status,
   'endpoint_status',v_source.endpoint_status,'evidence_url',p_evidence_url,
   'live_listing_verified',coalesce(p_live_listing_verified,false)));

 return jsonb_build_object('id',v_source.id,'verification_status',v_source.verification_status,
  'endpoint_status',v_source.endpoint_status,'last_checked_at',v_source.last_checked_at);
end;
$function$
;

CREATE OR REPLACE FUNCTION public.shikshavaani_public_snapshot()
 RETURNS jsonb
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
  select coalesce(
    (select payload from cms_public.snapshot_store where id=1),
    '{"content":[],"resources":[]}'::jsonb
  );
$function$
;

alter table cms.asset_records enable row level security;
alter table cms.asset_records force row level security;

alter table cms.audit_events enable row level security;
alter table cms.audit_events force row level security;

alter table cms.authorities enable row level security;
alter table cms.authorities force row level security;

alter table cms.categories enable row level security;
alter table cms.categories force row level security;

alter table cms.cms_roles enable row level security;
alter table cms.cms_roles force row level security;

alter table cms.content_items enable row level security;
alter table cms.content_items force row level security;

alter table cms.content_version_documents enable row level security;
alter table cms.content_version_documents force row level security;

alter table cms.content_version_sources enable row level security;
alter table cms.content_version_sources force row level security;

alter table cms.content_versions enable row level security;
alter table cms.content_versions force row level security;

alter table cms.correction_reports enable row level security;
alter table cms.correction_reports force row level security;

alter table cms.document_relationships enable row level security;
alter table cms.document_relationships force row level security;

alter table cms.documents enable row level security;
alter table cms.documents force row level security;

alter table cms.permissions enable row level security;
alter table cms.permissions force row level security;

alter table cms.registered_sources enable row level security;
alter table cms.registered_sources force row level security;

alter table cms.resource_review_tasks enable row level security;
alter table cms.resource_review_tasks force row level security;

alter table cms.resource_versions enable row level security;
alter table cms.resource_versions force row level security;

alter table cms.resource_workflow_events enable row level security;
alter table cms.resource_workflow_events force row level security;

alter table cms.resources enable row level security;
alter table cms.resources force row level security;

alter table cms.review_tasks enable row level security;
alter table cms.review_tasks force row level security;

alter table cms.rights_evidence enable row level security;
alter table cms.rights_evidence force row level security;

alter table cms.role_permissions enable row level security;
alter table cms.role_permissions force row level security;

alter table cms.source_verifications enable row level security;
alter table cms.source_verifications force row level security;

alter table cms.user_profiles enable row level security;
alter table cms.user_profiles force row level security;

alter table cms.user_role_assignments enable row level security;
alter table cms.user_role_assignments force row level security;

alter table cms.workflow_events enable row level security;
alter table cms.workflow_events force row level security;

alter table cms_private.bootstrap_tokens enable row level security;
alter table cms_private.bootstrap_tokens force row level security;

alter table cms_public.snapshot_store enable row level security;
alter table cms_public.snapshot_store force row level security;

create policy browser_roles_denied on cms.asset_records as permissive for all to anon, authenticated using (false) with check (false);

create policy browser_roles_denied on cms.audit_events as permissive for all to anon, authenticated using (false) with check (false);

create policy browser_roles_denied on cms.authorities as permissive for all to anon, authenticated using (false) with check (false);

create policy browser_roles_denied on cms.categories as permissive for all to anon, authenticated using (false) with check (false);

create policy browser_roles_denied on cms.cms_roles as permissive for all to anon, authenticated using (false) with check (false);

create policy browser_roles_denied on cms.content_items as permissive for all to anon, authenticated using (false) with check (false);

create policy browser_roles_denied on cms.content_version_documents as permissive for all to anon, authenticated using (false) with check (false);

create policy browser_roles_denied on cms.content_version_sources as permissive for all to anon, authenticated using (false) with check (false);

create policy browser_roles_denied on cms.content_versions as permissive for all to anon, authenticated using (false) with check (false);

create policy browser_roles_denied on cms.correction_reports as permissive for all to anon, authenticated using (false) with check (false);

create policy browser_roles_denied on cms.document_relationships as permissive for all to anon, authenticated using (false) with check (false);

create policy browser_roles_denied on cms.documents as permissive for all to anon, authenticated using (false) with check (false);

create policy browser_roles_denied on cms.permissions as permissive for all to anon, authenticated using (false) with check (false);

create policy browser_roles_denied on cms.registered_sources as permissive for all to anon, authenticated using (false) with check (false);

create policy browser_roles_denied on cms.resource_review_tasks as permissive for all to anon, authenticated using (false) with check (false);

create policy browser_roles_denied on cms.resource_versions as permissive for all to anon, authenticated using (false) with check (false);

create policy browser_roles_denied on cms.resource_workflow_events as permissive for all to anon, authenticated using (false) with check (false);

create policy browser_roles_denied on cms.resources as permissive for all to anon, authenticated using (false) with check (false);

create policy browser_roles_denied on cms.review_tasks as permissive for all to anon, authenticated using (false) with check (false);

create policy browser_roles_denied on cms.rights_evidence as permissive for all to anon, authenticated using (false) with check (false);

create policy browser_roles_denied on cms.role_permissions as permissive for all to anon, authenticated using (false) with check (false);

create policy browser_roles_denied on cms.source_verifications as permissive for all to anon, authenticated using (false) with check (false);

create policy browser_roles_denied on cms.user_profiles as permissive for all to anon, authenticated using (false) with check (false);

create policy browser_roles_denied on cms.user_role_assignments as permissive for all to anon, authenticated using (false) with check (false);

create policy browser_roles_denied on cms.workflow_events as permissive for all to anon, authenticated using (false) with check (false);

create policy browser_roles_denied on cms_private.bootstrap_tokens as permissive for all to anon, authenticated using (false) with check (false);

create policy public_snapshot_read_only on cms_public.snapshot_store as permissive for select to anon, authenticated using (true);

CREATE TRIGGER audit_events_append_only BEFORE DELETE OR UPDATE ON cms.audit_events FOR EACH ROW EXECUTE FUNCTION cms_private.prevent_audit_mutation();

CREATE TRIGGER authorities_set_updated_at BEFORE UPDATE ON cms.authorities FOR EACH ROW EXECUTE FUNCTION cms_private.set_updated_at();

CREATE TRIGGER content_items_set_updated_at BEFORE UPDATE ON cms.content_items FOR EACH ROW EXECUTE FUNCTION cms_private.set_updated_at();

CREATE TRIGGER content_require_verified_primary_evidence BEFORE INSERT OR UPDATE OF status ON cms.content_items FOR EACH ROW EXECUTE FUNCTION cms_private.enforce_verified_primary_evidence();

CREATE TRIGGER refresh_snapshot_after_content_change AFTER INSERT OR UPDATE OF status, visibility, current_published_version_id ON cms.content_items FOR EACH STATEMENT EXECUTE FUNCTION cms_private.refresh_public_snapshot_trigger();

CREATE TRIGGER documents_set_updated_at BEFORE UPDATE ON cms.documents FOR EACH ROW EXECUTE FUNCTION cms_private.set_updated_at();

CREATE TRIGGER refresh_snapshot_after_document_change AFTER UPDATE OF verification_status, verified_at ON cms.documents FOR EACH STATEMENT EXECUTE FUNCTION cms_private.refresh_public_snapshot_trigger();

CREATE TRIGGER refresh_snapshot_after_source_change AFTER UPDATE OF verification_status, active, endpoint_status, authority_identity_status, last_checked_at ON cms.registered_sources FOR EACH STATEMENT EXECUTE FUNCTION cms_private.refresh_public_snapshot_trigger();

CREATE TRIGGER registered_sources_set_updated_at BEFORE UPDATE ON cms.registered_sources FOR EACH ROW EXECUTE FUNCTION cms_private.set_updated_at();

CREATE TRIGGER refresh_snapshot_after_resource_change AFTER INSERT OR UPDATE OF status, current_published_version_id ON cms.resources FOR EACH STATEMENT EXECUTE FUNCTION cms_private.refresh_public_snapshot_trigger();

CREATE TRIGGER resources_set_updated_at BEFORE UPDATE ON cms.resources FOR EACH ROW EXECUTE FUNCTION cms_private.set_updated_at();

CREATE TRIGGER user_profiles_set_updated_at BEFORE UPDATE ON cms.user_profiles FOR EACH ROW EXECUTE FUNCTION cms_private.set_updated_at();

alter table cms_private.bootstrap_tokens add constraint bootstrap_tokens_claimed_by_fkey FOREIGN KEY (claimed_by) REFERENCES auth.users(id) ON DELETE SET NULL;

revoke all privileges on all tables in schema cms from public, anon, authenticated;

revoke all privileges on all sequences in schema cms from public, anon, authenticated;

grant all privileges on all tables in schema cms to service_role;

grant all privileges on all sequences in schema cms to service_role;

revoke all privileges on all tables in schema cms_private from public, anon, authenticated;

grant all privileges on all tables in schema cms_private to service_role;

revoke all privileges on table cms_public.snapshot_store from public;

grant select on table cms_public.snapshot_store to anon, authenticated;

grant select, insert, update on table cms_public.snapshot_store to service_role;

revoke all on all functions in schema cms_private from public, anon, authenticated;
grant execute on function cms_private.has_permission(uuid,text) to service_role;
grant execute on function cms_private.require_permission(uuid,text) to service_role;
grant execute on function cms_private.claim_first_admin(uuid,text) to service_role;
grant execute on function cms_private.refresh_public_snapshot() to service_role;

revoke all on function public.cms_api_assign_role(p_actor_id uuid, p_target_user_id uuid, p_role_key text, p_note text) from public, anon, authenticated;
grant execute on function public.cms_api_assign_role(p_actor_id uuid, p_target_user_id uuid, p_role_key text, p_note text) to service_role;
revoke all on function public.cms_api_attach_document(p_actor_id uuid, p_content_version_id uuid, p_document_id uuid, p_primary boolean) from public, anon, authenticated;
grant execute on function public.cms_api_attach_document(p_actor_id uuid, p_content_version_id uuid, p_document_id uuid, p_primary boolean) to service_role;
revoke all on function public.cms_api_attach_source(p_actor_id uuid, p_content_version_id uuid, p_source_id uuid, p_evidence_note text, p_primary boolean) from public, anon, authenticated;
grant execute on function public.cms_api_attach_source(p_actor_id uuid, p_content_version_id uuid, p_source_id uuid, p_evidence_note text, p_primary boolean) to service_role;
revoke all on function public.cms_api_claim_first_admin(p_actor_id uuid, p_token text) from public, anon, authenticated;
grant execute on function public.cms_api_claim_first_admin(p_actor_id uuid, p_token text) to service_role;
revoke all on function public.cms_api_create_authority(p_actor_id uuid, p_authority_key text, p_name text, p_short_name text, p_canonical_website text, p_evidence_url text) from public, anon, authenticated;
grant execute on function public.cms_api_create_authority(p_actor_id uuid, p_authority_key text, p_name text, p_short_name text, p_canonical_website text, p_evidence_url text) to service_role;
revoke all on function public.cms_api_create_document(p_actor_id uuid, p_title text, p_issuer_name text, p_original_url text, p_authority_id uuid, p_source_id uuid, p_document_number text, p_issue_date date, p_effective_date date, p_deadline date, p_original_language text, p_checksum_sha256 text, p_notes text) from public, anon, authenticated;
grant execute on function public.cms_api_create_document(p_actor_id uuid, p_title text, p_issuer_name text, p_original_url text, p_authority_id uuid, p_source_id uuid, p_document_number text, p_issue_date date, p_effective_date date, p_deadline date, p_original_language text, p_checksum_sha256 text, p_notes text) to service_role;
revoke all on function public.cms_api_create_draft(p_actor_id uuid, p_slug text, p_content_kind text, p_category_key text, p_title text, p_summary text, p_body jsonb, p_change_reason text) from public, anon, authenticated;
grant execute on function public.cms_api_create_draft(p_actor_id uuid, p_slug text, p_content_kind text, p_category_key text, p_title text, p_summary text, p_body jsonb, p_change_reason text) to service_role;
revoke all on function public.cms_api_create_resource_draft(p_actor_id uuid, p_slug text, p_title text, p_description text, p_source_id uuid, p_source_url text, p_class_level text, p_subject text, p_resource_type text, p_language text, p_author_or_publisher text, p_rights_status text, p_rights_evidence_url text, p_can_download boolean, p_download_url text, p_file_format text, p_file_size_bytes bigint, p_edition text, p_change_reason text) from public, anon, authenticated;
grant execute on function public.cms_api_create_resource_draft(p_actor_id uuid, p_slug text, p_title text, p_description text, p_source_id uuid, p_source_url text, p_class_level text, p_subject text, p_resource_type text, p_language text, p_author_or_publisher text, p_rights_status text, p_rights_evidence_url text, p_can_download boolean, p_download_url text, p_file_format text, p_file_size_bytes bigint, p_edition text, p_change_reason text) to service_role;
revoke all on function public.cms_api_create_source(p_actor_id uuid, p_name text, p_source_url text, p_canonical_host text, p_source_class text, p_trust_level text, p_authority_id uuid, p_authority_evidence_url text, p_allowed_use text, p_notes text) from public, anon, authenticated;
grant execute on function public.cms_api_create_source(p_actor_id uuid, p_name text, p_source_url text, p_canonical_host text, p_source_class text, p_trust_level text, p_authority_id uuid, p_authority_evidence_url text, p_allowed_use text, p_notes text) to service_role;
revoke all on function public.cms_api_create_source_v2(p_actor_id uuid, p_name text, p_source_url text, p_canonical_host text, p_source_class text, p_authority_id uuid, p_authority_evidence_url text, p_endpoint_kind text, p_endpoint_status text, p_category_coverage text[], p_monitoring_mode text, p_review_note text) from public, anon, authenticated;
grant execute on function public.cms_api_create_source_v2(p_actor_id uuid, p_name text, p_source_url text, p_canonical_host text, p_source_class text, p_authority_id uuid, p_authority_evidence_url text, p_endpoint_kind text, p_endpoint_status text, p_category_coverage text[], p_monitoring_mode text, p_review_note text) to service_role;
revoke all on function public.cms_api_dashboard(p_actor_id uuid) from public, anon, authenticated;
grant execute on function public.cms_api_dashboard(p_actor_id uuid) to service_role;
revoke all on function public.cms_api_decide_resource_review(p_actor_id uuid, p_task_id uuid, p_decision text, p_note text) from public, anon, authenticated;
grant execute on function public.cms_api_decide_resource_review(p_actor_id uuid, p_task_id uuid, p_decision text, p_note text) to service_role;
revoke all on function public.cms_api_decide_review(p_actor_id uuid, p_task_id uuid, p_decision text, p_note text) from public, anon, authenticated;
grant execute on function public.cms_api_decide_review(p_actor_id uuid, p_task_id uuid, p_decision text, p_note text) to service_role;
revoke all on function public.cms_api_list_authorities(p_actor_id uuid) from public, anon, authenticated;
grant execute on function public.cms_api_list_authorities(p_actor_id uuid) to service_role;
revoke all on function public.cms_api_list_content(p_actor_id uuid, p_status text, p_limit integer, p_offset integer) from public, anon, authenticated;
grant execute on function public.cms_api_list_content(p_actor_id uuid, p_status text, p_limit integer, p_offset integer) to service_role;
revoke all on function public.cms_api_list_documents(p_actor_id uuid, p_limit integer, p_offset integer) from public, anon, authenticated;
grant execute on function public.cms_api_list_documents(p_actor_id uuid, p_limit integer, p_offset integer) to service_role;
revoke all on function public.cms_api_list_resource_reviews(p_actor_id uuid, p_review_kind text) from public, anon, authenticated;
grant execute on function public.cms_api_list_resource_reviews(p_actor_id uuid, p_review_kind text) to service_role;
revoke all on function public.cms_api_list_resources(p_actor_id uuid) from public, anon, authenticated;
grant execute on function public.cms_api_list_resources(p_actor_id uuid) to service_role;
revoke all on function public.cms_api_list_reviews(p_actor_id uuid, p_review_kind text) from public, anon, authenticated;
grant execute on function public.cms_api_list_reviews(p_actor_id uuid, p_review_kind text) to service_role;
revoke all on function public.cms_api_list_sources(p_actor_id uuid, p_limit integer, p_offset integer) from public, anon, authenticated;
grant execute on function public.cms_api_list_sources(p_actor_id uuid, p_limit integer, p_offset integer) to service_role;
revoke all on function public.cms_api_list_users(p_actor_id uuid, p_limit integer, p_offset integer) from public, anon, authenticated;
grant execute on function public.cms_api_list_users(p_actor_id uuid, p_limit integer, p_offset integer) to service_role;
revoke all on function public.cms_api_me(p_actor_id uuid) from public, anon, authenticated;
grant execute on function public.cms_api_me(p_actor_id uuid) to service_role;
revoke all on function public.cms_api_publish(p_actor_id uuid, p_content_id uuid) from public, anon, authenticated;
grant execute on function public.cms_api_publish(p_actor_id uuid, p_content_id uuid) to service_role;
revoke all on function public.cms_api_publish_resource(p_actor_id uuid, p_resource_id uuid) from public, anon, authenticated;
grant execute on function public.cms_api_publish_resource(p_actor_id uuid, p_resource_id uuid) to service_role;
revoke all on function public.cms_api_register_self(p_actor_id uuid, p_display_name text) from public, anon, authenticated;
grant execute on function public.cms_api_register_self(p_actor_id uuid, p_display_name text) to service_role;
revoke all on function public.cms_api_revoke_role(p_actor_id uuid, p_assignment_id uuid, p_note text) from public, anon, authenticated;
grant execute on function public.cms_api_revoke_role(p_actor_id uuid, p_assignment_id uuid, p_note text) to service_role;
revoke all on function public.cms_api_submit_for_review(p_actor_id uuid, p_content_id uuid) from public, anon, authenticated;
grant execute on function public.cms_api_submit_for_review(p_actor_id uuid, p_content_id uuid) to service_role;
revoke all on function public.cms_api_submit_resource_for_review(p_actor_id uuid, p_resource_id uuid) from public, anon, authenticated;
grant execute on function public.cms_api_submit_resource_for_review(p_actor_id uuid, p_resource_id uuid) to service_role;
revoke all on function public.cms_api_update_authority_identity(p_actor_id uuid, p_authority_id uuid, p_identity_status text, p_evidence_url text, p_notes text) from public, anon, authenticated;
grant execute on function public.cms_api_update_authority_identity(p_actor_id uuid, p_authority_id uuid, p_identity_status text, p_evidence_url text, p_notes text) to service_role;
revoke all on function public.cms_api_update_draft(p_actor_id uuid, p_content_id uuid, p_title text, p_summary text, p_body jsonb, p_issuer_name text, p_document_number text, p_issue_date date, p_effective_from date, p_effective_until date, p_deadline date, p_applicability_status text, p_applicability_summary text, p_validity_status text, p_urgency text, p_last_verified_at timestamp with time zone, p_hindi_explanation jsonb, p_change_reason text) from public, anon, authenticated;
grant execute on function public.cms_api_update_draft(p_actor_id uuid, p_content_id uuid, p_title text, p_summary text, p_body jsonb, p_issuer_name text, p_document_number text, p_issue_date date, p_effective_from date, p_effective_until date, p_deadline date, p_applicability_status text, p_applicability_summary text, p_validity_status text, p_urgency text, p_last_verified_at timestamp with time zone, p_hindi_explanation jsonb, p_change_reason text) to service_role;
revoke all on function public.cms_api_update_resource_draft(p_actor_id uuid, p_resource_id uuid, p_title text, p_description text, p_source_id uuid, p_source_url text, p_class_level text, p_subject text, p_resource_type text, p_language text, p_author_or_publisher text, p_rights_status text, p_rights_evidence_url text, p_can_download boolean, p_download_url text, p_file_format text, p_file_size_bytes bigint, p_edition text, p_change_reason text) from public, anon, authenticated;
grant execute on function public.cms_api_update_resource_draft(p_actor_id uuid, p_resource_id uuid, p_title text, p_description text, p_source_id uuid, p_source_url text, p_class_level text, p_subject text, p_resource_type text, p_language text, p_author_or_publisher text, p_rights_status text, p_rights_evidence_url text, p_can_download boolean, p_download_url text, p_file_format text, p_file_size_bytes bigint, p_edition text, p_change_reason text) to service_role;
revoke all on function public.cms_api_verify_document(p_actor_id uuid, p_document_id uuid, p_verification_status text, p_evidence_url text, p_notes text) from public, anon, authenticated;
grant execute on function public.cms_api_verify_document(p_actor_id uuid, p_document_id uuid, p_verification_status text, p_evidence_url text, p_notes text) to service_role;
revoke all on function public.cms_api_verify_source(p_actor_id uuid, p_source_id uuid, p_verification_status text, p_evidence_url text, p_live_listing_verified boolean, p_notes text) from public, anon, authenticated;
grant execute on function public.cms_api_verify_source(p_actor_id uuid, p_source_id uuid, p_verification_status text, p_evidence_url text, p_live_listing_verified boolean, p_notes text) to service_role;

revoke all on function public.shikshavaani_public_snapshot() from public;

grant execute on function public.shikshavaani_public_snapshot() to anon, authenticated;


grant execute on function public.shikshavaani_public_snapshot() to anon, authenticated;

alter default privileges in schema cms revoke all on tables from public, anon, authenticated;

alter default privileges in schema cms grant all on tables to service_role;

alter default privileges in schema cms_private revoke all on tables from public, anon, authenticated;

alter default privileges in schema cms_private grant all on tables to service_role;

alter default privileges in schema cms_public revoke all on tables from public;

alter default privileges in schema cms_public grant select on tables to anon, authenticated;

alter default privileges in schema cms_public grant all on tables to service_role;

insert into cms.cms_roles select * from jsonb_populate_recordset(null::cms.cms_roles, '[{"label": "Contributor", "role_key": "contributor", "created_at": "2026-12-15T07:39:37.338026+00:00", "description": "Creates drafts and supplies source/document evidence; cannot approve or publish."}, {"label": "Editor", "role_key": "editor", "created_at": "2026-12-15T07:39:37.338026+00:00", "description": "Reviews language, completeness, structure and source linkage; cannot publish."}, {"label": "Subject Reviewer", "role_key": "subject_reviewer", "created_at": "2026-12-15T07:39:37.338026+00:00", "description": "Reviews subject accuracy, applicability and interpretation; cannot publish."}, {"label": "Publisher", "role_key": "publisher", "created_at": "2026-12-15T07:39:37.338026+00:00", "description": "Publishes only after required editorial and subject approvals."}, {"label": "Administrator", "role_key": "administrator", "created_at": "2026-12-15T07:39:37.338026+00:00", "description": "Manages accounts and configuration; has no automatic review or publish authority."}]'::jsonb) on conflict do nothing;

insert into cms.permissions select * from jsonb_populate_recordset(null::cms.permissions, '[{"description": "Read internal CMS records.", "permission_key": "cms.read"}, {"description": "Create a new content item and draft version.", "permission_key": "content.create"}, {"description": "Edit own content drafts.", "permission_key": "content.edit_own"}, {"description": "Edit any eligible content draft.", "permission_key": "content.edit_any"}, {"description": "Submit a draft into the editorial workflow.", "permission_key": "content.submit"}, {"description": "Read registered sources and verification history.", "permission_key": "source.read"}, {"description": "Create and maintain registered sources and verification records.", "permission_key": "source.manage"}, {"description": "Read official document metadata and relationships.", "permission_key": "document.read"}, {"description": "Create and maintain document metadata and relationships.", "permission_key": "document.manage"}, {"description": "Read resource metadata and rights evidence.", "permission_key": "resource.read"}, {"description": "Create and maintain resource records and rights evidence.", "permission_key": "resource.manage"}, {"description": "Perform editorial review and request changes or approve.", "permission_key": "review.editorial"}, {"description": "Perform subject and applicability review and request changes or approve.", "permission_key": "review.subject"}, {"description": "Publish content after all independent required approvals.", "permission_key": "content.publish"}, {"description": "Triage and resolve public correction reports.", "permission_key": "correction.triage"}, {"description": "Manage CMS user access and role assignments.", "permission_key": "users.manage"}, {"description": "Read immutable CMS audit history.", "permission_key": "audit.read"}]'::jsonb) on conflict do nothing;

insert into cms.role_permissions select * from jsonb_populate_recordset(null::cms.role_permissions, '[{"role_key": "contributor", "permission_key": "cms.read"}, {"role_key": "contributor", "permission_key": "content.create"}, {"role_key": "contributor", "permission_key": "content.edit_own"}, {"role_key": "contributor", "permission_key": "content.submit"}, {"role_key": "contributor", "permission_key": "source.read"}, {"role_key": "contributor", "permission_key": "document.read"}, {"role_key": "contributor", "permission_key": "document.manage"}, {"role_key": "contributor", "permission_key": "resource.read"}, {"role_key": "editor", "permission_key": "cms.read"}, {"role_key": "editor", "permission_key": "content.edit_any"}, {"role_key": "editor", "permission_key": "source.read"}, {"role_key": "editor", "permission_key": "source.manage"}, {"role_key": "editor", "permission_key": "document.read"}, {"role_key": "editor", "permission_key": "document.manage"}, {"role_key": "editor", "permission_key": "resource.read"}, {"role_key": "editor", "permission_key": "resource.manage"}, {"role_key": "editor", "permission_key": "review.editorial"}, {"role_key": "editor", "permission_key": "correction.triage"}, {"role_key": "subject_reviewer", "permission_key": "cms.read"}, {"role_key": "subject_reviewer", "permission_key": "source.read"}, {"role_key": "subject_reviewer", "permission_key": "document.read"}, {"role_key": "subject_reviewer", "permission_key": "resource.read"}, {"role_key": "subject_reviewer", "permission_key": "review.subject"}, {"role_key": "publisher", "permission_key": "cms.read"}, {"role_key": "publisher", "permission_key": "source.read"}, {"role_key": "publisher", "permission_key": "document.read"}, {"role_key": "publisher", "permission_key": "resource.read"}, {"role_key": "publisher", "permission_key": "content.publish"}, {"role_key": "publisher", "permission_key": "audit.read"}, {"role_key": "administrator", "permission_key": "cms.read"}, {"role_key": "administrator", "permission_key": "source.read"}, {"role_key": "administrator", "permission_key": "source.manage"}, {"role_key": "administrator", "permission_key": "document.read"}, {"role_key": "administrator", "permission_key": "document.manage"}, {"role_key": "administrator", "permission_key": "resource.read"}, {"role_key": "administrator", "permission_key": "resource.manage"}, {"role_key": "administrator", "permission_key": "correction.triage"}, {"role_key": "administrator", "permission_key": "users.manage"}, {"role_key": "administrator", "permission_key": "audit.read"}]'::jsonb) on conflict do nothing;

insert into cms.categories select * from jsonb_populate_recordset(null::cms.categories, '[{"active": true, "title_en": "Department Orders & Circulars", "title_hi": "विभागीय आदेश एवं परिपत्र", "created_at": "2026-12-15T07:58:51.263455+00:00", "sort_order": 1, "description": "मूल सरकारी आदेश, परिपत्र और उनके सरल हिंदी अर्थ।", "category_key": "department-orders"}, {"active": true, "title_en": "Important Notices", "title_hi": "महत्वपूर्ण सूचनाएँ", "created_at": "2026-12-15T07:58:51.263455+00:00", "sort_order": 2, "description": "विभागीय घोषणाएँ और जरूरी सूचनाएँ।", "category_key": "important-notices"}, {"active": true, "title_en": "Digital Systems", "title_hi": "डिजिटल पोर्टल अपडेट", "created_at": "2026-12-15T07:58:51.263455+00:00", "sort_order": 3, "description": "Education Portal 3.0 और अन्य विभागीय प्रणालियों से जुड़ी सूचनाएँ।", "category_key": "digital-systems"}, {"active": true, "title_en": "Teacher Service Rules", "title_hi": "शिक्षक सेवा नियम", "created_at": "2026-12-15T07:58:51.263455+00:00", "sort_order": 4, "description": "नियुक्ति, अवकाश, पदोन्नति और सेवा शर्तें।", "category_key": "teacher-service-rules"}, {"active": true, "title_en": "Salary, Finance & Tax", "title_hi": "वेतन, वित्त एवं आयकर", "created_at": "2026-12-15T07:58:51.263455+00:00", "sort_order": 5, "description": "वेतन, DA, एरियर, पेंशन और आयकर से जुड़ी जानकारी।", "category_key": "salary-finance-tax"}, {"active": true, "title_en": "Academic & Examination Updates", "title_hi": "शैक्षणिक एवं परीक्षा सूचनाएँ", "created_at": "2026-12-15T07:58:51.263455+00:00", "sort_order": 6, "description": "पाठ्यक्रम, मूल्यांकन, परीक्षा और शैक्षणिक दिशा-निर्देश।", "category_key": "academic-exams"}, {"active": true, "title_en": "Learning Resources", "title_hi": "अध्ययन एवं शिक्षण संसाधन", "created_at": "2026-12-15T07:58:51.263455+00:00", "sort_order": 7, "description": "अध्ययन सामग्री और शिक्षण उपयोगी संसाधन।", "category_key": "learning-resources"}]'::jsonb) on conflict do nothing;

insert into cms.authorities select * from jsonb_populate_recordset(null::cms.authorities, '[{"id": "03dc8e44-6166-41de-a2d7-c54da286b1fe", "name": "Board of Secondary Education, Madhya Pradesh", "notes": null, "active": true, "created_at": "2026-12-15T07:46:46.619645+00:00", "created_by": null, "short_name": "MPBSE", "updated_at": "2026-12-15T07:46:46.619645+00:00", "evidence_url": "https://mpbse.nic.in/latest-circulars.html", "jurisdiction": "Madhya Pradesh", "authority_key": "mpbse", "canonical_website": "https://mpbse.nic.in/", "authority_identity_status": "verified"}, {"id": "bc8460c2-7fcc-410d-a7f3-71a39069841c", "name": "Rajya Shiksha Kendra, Madhya Pradesh", "notes": null, "active": true, "created_at": "2026-12-15T07:46:46.619645+00:00", "created_by": null, "short_name": "RSK", "updated_at": "2026-12-15T07:46:46.619645+00:00", "evidence_url": "https://rskmp.in/", "jurisdiction": "Madhya Pradesh", "authority_key": "rskmp", "canonical_website": "https://rskmp.in/", "authority_identity_status": "verified"}, {"id": "e39c66cd-a0d9-4bb3-a91f-99a02891bb07", "name": "Directorate of Public Instruction, Madhya Pradesh", "notes": null, "active": true, "created_at": "2026-12-15T07:46:46.619645+00:00", "created_by": null, "short_name": "DPI", "updated_at": "2026-12-15T07:46:46.619645+00:00", "evidence_url": "https://dpimp.in/", "jurisdiction": "Madhya Pradesh", "authority_key": "dpi-mp", "canonical_website": "https://dpimp.in/", "authority_identity_status": "verified"}, {"id": "72bf45ed-48a5-4044-84e6-4698d175aee1", "name": "State Council of Educational Research and Training, Madhya Pradesh", "notes": null, "active": true, "created_at": "2026-12-15T07:46:46.619645+00:00", "created_by": null, "short_name": "SCERT", "updated_at": "2026-12-15T07:46:46.619645+00:00", "evidence_url": "https://scert.mp.gov.in/", "jurisdiction": "Madhya Pradesh", "authority_key": "scert-mp", "canonical_website": "https://scert.mp.gov.in/", "authority_identity_status": "verified"}, {"id": "30f8ddc6-454b-4fd2-9589-219d44783edc", "name": "School Education Department, Government of Madhya Pradesh", "notes": null, "active": true, "created_at": "2026-12-15T07:46:46.619645+00:00", "created_by": null, "short_name": "School Education Dept.", "updated_at": "2026-12-15T07:46:46.619645+00:00", "evidence_url": "https://poms.educationportal3.mp.gov.in/", "jurisdiction": "Madhya Pradesh", "authority_key": "school-education-mp", "canonical_website": "https://educationportal3.mp.gov.in/", "authority_identity_status": "needs_reverification"}, {"id": "1c9b496e-cdb1-4b89-ba15-3f8c849c54e4", "name": "Directorate of Pension, Provident Fund and Insurance, Finance Department, Government of Madhya Pradesh", "notes": null, "active": true, "created_at": "2026-12-15T07:46:46.619645+00:00", "created_by": null, "short_name": "DoPPFI", "updated_at": "2026-12-15T07:46:46.619645+00:00", "evidence_url": "https://pension.mp.gov.in/", "jurisdiction": "Madhya Pradesh", "authority_key": "doppfi-mp", "canonical_website": "https://pension.mp.gov.in/", "authority_identity_status": "verified"}, {"id": "ac78fa67-451b-4d24-a6c1-feaccae87d9f", "name": "General Administration Department, Government of Madhya Pradesh", "notes": null, "active": true, "created_at": "2026-12-15T07:46:46.619645+00:00", "created_by": null, "short_name": "GAD", "updated_at": "2026-12-15T07:46:46.619645+00:00", "evidence_url": "https://neemuch.nic.in/en/government-websites/", "jurisdiction": "Madhya Pradesh", "authority_key": "gad-mp", "canonical_website": "http://www.gad.mp.gov.in/", "authority_identity_status": "verified"}, {"id": "d39f48d9-7f4e-4db1-a893-ef4c6f5d7ae7", "name": "Government Press / Printing and Stationery Department, Government of Madhya Pradesh", "notes": null, "active": true, "created_at": "2026-12-15T07:46:46.619645+00:00", "created_by": null, "short_name": "Government Press", "updated_at": "2026-12-15T07:46:46.619645+00:00", "evidence_url": "https://burhanpur.nic.in/en/government-websites/", "jurisdiction": "Madhya Pradesh", "authority_key": "govt-press-mp", "canonical_website": "https://govtpress.mp.gov.in/", "authority_identity_status": "verified"}, {"id": "a73a4fae-3efa-41a2-a4fc-ddd7ee26a206", "name": "Finance Department, Government of Madhya Pradesh", "notes": null, "active": true, "created_at": "2026-12-15T07:46:46.619645+00:00", "created_by": null, "short_name": "Finance Dept.", "updated_at": "2026-12-15T07:46:46.619645+00:00", "evidence_url": "https://pension.mp.gov.in/", "jurisdiction": "Madhya Pradesh", "authority_key": "finance-mp", "canonical_website": "http://www.finance.mp.gov.in/", "authority_identity_status": "needs_reverification"}, {"id": "d430f3f6-eeb8-459b-a4ba-88c38bc9124c", "name": "Department of Public Relations, Government of Madhya Pradesh", "notes": null, "active": true, "created_at": "2026-12-15T07:46:46.619645+00:00", "created_by": null, "short_name": "Jansampark", "updated_at": "2026-12-15T07:46:46.619645+00:00", "evidence_url": "https://jansampark.mp.gov.in/", "jurisdiction": "Madhya Pradesh", "authority_key": "jansampark-mp", "canonical_website": "https://jansampark.mp.gov.in/", "authority_identity_status": "verified"}]'::jsonb) on conflict do nothing;

insert into cms.registered_sources select * from jsonb_populate_recordset(null::cms.registered_sources, '[{"id": "84bfb9ce-1c81-4a5b-a182-33de7c92b82e", "name": "Latest Circulars & Orders", "notes": null, "active": true, "created_at": "2026-12-15T07:46:46.619645+00:00", "created_by": null, "source_key": "mpbse-latest-circulars", "source_url": "https://mpbse.nic.in/latest-circulars.html", "updated_at": "2026-12-15T07:46:46.619645+00:00", "allowed_use": "link_only", "review_note": "The search index surfaced an item dated 2026-10-28, while the directly opened page snapshot showed a list ending at 2026-05-13. Resolve this freshness discrepancy in a normal live browser before enabling polling or relying on the listing as current.", "trust_level": "unassessed", "authority_id": "03dc8e44-6166-41de-a2d7-c54da286b1fe", "source_class": "primary_official", "endpoint_kind": "public_listing", "canonical_host": "mpbse.nic.in", "endpoint_status": "freshness_conflict", "last_checked_at": null, "last_checked_by": null, "monitoring_mode": "candidate", "last_reviewed_on": "2026-12-15", "category_coverage": ["academic-exams"], "monitoring_enabled": false, "verification_status": "pending", "authority_evidence_url": "https://mpbse.nic.in/latest-circulars.html", "monitoring_approved_at": null, "monitoring_approved_by": null, "monitoring_prerequisites": {"rateLimitDefined": false, "liveListingVerified": false, "termsAndRobotsReviewed": false, "automatedAccessPermitted": false}, "authority_identity_status": "verified"}, {"id": "b67e47f8-e2c5-4296-83f5-ae9ca00da8d7", "name": "RSKMP public portal landing page", "notes": null, "active": true, "created_at": "2026-12-15T07:46:46.619645+00:00", "created_by": null, "source_key": "rskmp-portal", "source_url": "https://rskmp.in/", "updated_at": "2026-12-15T07:46:46.619645+00:00", "allowed_use": "link_only", "review_note": "The landing page is primarily a login screen and exposes a public Class 5th/8th result link. No general public circular listing was visible in the reviewed page. Do not automate login or attempt access to restricted content.", "trust_level": "unassessed", "authority_id": "bc8460c2-7fcc-410d-a7f3-71a39069841c", "source_class": "official_discovery", "endpoint_kind": "login_portal", "canonical_host": "rskmp.in", "endpoint_status": "login_gated", "last_checked_at": null, "last_checked_by": null, "monitoring_mode": "manual_only", "last_reviewed_on": "2026-12-15", "category_coverage": ["academic-exams"], "monitoring_enabled": false, "verification_status": "pending", "authority_evidence_url": "https://rskmp.in/", "monitoring_approved_at": null, "monitoring_approved_by": null, "monitoring_prerequisites": {"rateLimitDefined": false, "liveListingVerified": false, "termsAndRobotsReviewed": false, "automatedAccessPermitted": false}, "authority_identity_status": "verified"}, {"id": "84998868-ca83-4649-9181-28e50f4d71bb", "name": "DPI landing page", "notes": null, "active": true, "created_at": "2026-12-15T07:46:46.619645+00:00", "created_by": null, "source_key": "dpi-mp-landing", "source_url": "https://dpimp.in/", "updated_at": "2026-12-15T07:46:46.619645+00:00", "allowed_use": "link_only", "review_note": "The reviewed landing page identifies Lok Shikshan Sanchalanalaya, Government of Madhya Pradesh, and links to Fees and Manyata portals. It did not expose a general public orders/circulars feed; use only as an official discovery pointer until a specific public endpoint is verified.", "trust_level": "unassessed", "authority_id": "e39c66cd-a0d9-4bb3-a91f-99a02891bb07", "source_class": "official_discovery", "endpoint_kind": "department_landing", "canonical_host": "dpimp.in", "endpoint_status": "live_access_not_confirmed", "last_checked_at": null, "last_checked_by": null, "monitoring_mode": "manual_only", "last_reviewed_on": "2026-12-15", "category_coverage": [], "monitoring_enabled": false, "verification_status": "pending", "authority_evidence_url": "https://dpimp.in/", "monitoring_approved_at": null, "monitoring_approved_by": null, "monitoring_prerequisites": {"rateLimitDefined": false, "liveListingVerified": false, "termsAndRobotsReviewed": false, "automatedAccessPermitted": false}, "authority_identity_status": "verified"}, {"id": "547f54b2-bfb1-4b58-89c6-72f36859cc1d", "name": "Archived Circulars", "notes": null, "active": true, "created_at": "2026-12-15T07:46:46.619645+00:00", "created_by": null, "source_key": "scert-mp-circular-archive", "source_url": "https://scert.mp.gov.in/circular/archive", "updated_at": "2026-12-15T07:46:46.619645+00:00", "allowed_use": "link_only", "review_note": "The indexed archive page reports Last Updated: 28-02-2022, and the current landing-page search result showed no circular records. Retain as a historical/reference source, not an active update feed, until current activity is confirmed.", "trust_level": "unassessed", "authority_id": "72bf45ed-48a5-4044-84e6-4698d175aee1", "source_class": "primary_official", "endpoint_kind": "archive_listing", "canonical_host": "scert.mp.gov.in", "endpoint_status": "stale_listing", "last_checked_at": null, "last_checked_by": null, "monitoring_mode": "paused", "last_reviewed_on": "2026-12-15", "category_coverage": ["academic-exams", "learning-resources"], "monitoring_enabled": false, "verification_status": "pending", "authority_evidence_url": "https://scert.mp.gov.in/", "monitoring_approved_at": null, "monitoring_approved_by": null, "monitoring_prerequisites": {"rateLimitDefined": false, "liveListingVerified": false, "termsAndRobotsReviewed": false, "automatedAccessPermitted": false}, "authority_identity_status": "verified"}, {"id": "46fef8fe-e162-46d9-b5e5-129cf209246b", "name": "POMS notices and updates", "notes": null, "active": true, "created_at": "2026-12-15T07:46:46.619645+00:00", "created_by": null, "source_key": "poms-educationportal3-notices", "source_url": "https://poms.educationportal3.mp.gov.in/", "updated_at": "2026-12-15T07:46:46.619645+00:00", "allowed_use": "link_only", "review_note": "Search indexing surfaced School Education Department notices, including an item dated 2026-07-25, and a department attribution in the result. Direct page access was not confirmed during this review. Verify page ownership, current listing content, and direct links before promoting this endpoint to a primary source.", "trust_level": "unassessed", "authority_id": "30f8ddc6-454b-4fd2-9589-219d44783edc", "source_class": "discovery_only", "endpoint_kind": "public_notice_page", "canonical_host": "poms.educationportal3.mp.gov.in", "endpoint_status": "live_access_not_confirmed", "last_checked_at": null, "last_checked_by": null, "monitoring_mode": "manual_only", "last_reviewed_on": "2026-12-15", "category_coverage": [], "monitoring_enabled": false, "verification_status": "unverified", "authority_evidence_url": "https://poms.educationportal3.mp.gov.in/", "monitoring_approved_at": null, "monitoring_approved_by": null, "monitoring_prerequisites": {"rateLimitDefined": false, "liveListingVerified": false, "termsAndRobotsReviewed": false, "automatedAccessPermitted": false}, "authority_identity_status": "needs_reverification"}, {"id": "e414f06d-2fac-415a-94d1-b095a27d078a", "name": "Rules & Acts", "notes": null, "active": true, "created_at": "2026-12-15T07:46:46.619645+00:00", "created_by": null, "source_key": "doppfi-rules-acts", "source_url": "https://pension.mp.gov.in/rules", "updated_at": "2026-12-15T07:46:46.619645+00:00", "allowed_use": "link_only", "review_note": "The search index showed Last Updated: 15 Dec 2026, while the browser-opened cached snapshot showed 11 Aug 2026. The page is maintained by DoPPFI under the Finance Department, but the freshness mismatch must be resolved before monitoring.", "trust_level": "unassessed", "authority_id": "1c9b496e-cdb1-4b89-ba15-3f8c849c54e4", "source_class": "primary_official", "endpoint_kind": "public_listing", "canonical_host": "pension.mp.gov.in", "endpoint_status": "freshness_conflict", "last_checked_at": null, "last_checked_by": null, "monitoring_mode": "candidate", "last_reviewed_on": "2026-12-15", "category_coverage": ["salary-finance-tax", "teacher-service-rules"], "monitoring_enabled": false, "verification_status": "pending", "authority_evidence_url": "https://pension.mp.gov.in/", "monitoring_approved_at": null, "monitoring_approved_by": null, "monitoring_prerequisites": {"rateLimitDefined": false, "liveListingVerified": false, "termsAndRobotsReviewed": false, "automatedAccessPermitted": false}, "authority_identity_status": "verified"}, {"id": "37ca7c59-5352-41d1-a657-c81840b7d266", "name": "Pension Circulars", "notes": null, "active": true, "created_at": "2026-12-15T07:46:46.619645+00:00", "created_by": null, "source_key": "doppfi-pension-circulars", "source_url": "https://pension.mp.gov.in/pension-circulars", "updated_at": "2026-12-15T07:46:46.619645+00:00", "allowed_use": "link_only", "review_note": "The public listing identifies DoPPFI and Pension Circulars, but the opened snapshot reports Last Updated: 11 Aug 2026. Use for manual pension-related verification; do not assume a current feed.", "trust_level": "unassessed", "authority_id": "1c9b496e-cdb1-4b89-ba15-3f8c849c54e4", "source_class": "primary_official", "endpoint_kind": "public_listing", "canonical_host": "pension.mp.gov.in", "endpoint_status": "stale_listing", "last_checked_at": null, "last_checked_by": null, "monitoring_mode": "manual_only", "last_reviewed_on": "2026-12-15", "category_coverage": ["salary-finance-tax", "teacher-service-rules"], "monitoring_enabled": false, "verification_status": "pending", "authority_evidence_url": "https://pension.mp.gov.in/", "monitoring_approved_at": null, "monitoring_approved_by": null, "monitoring_prerequisites": {"rateLimitDefined": false, "liveListingVerified": false, "termsAndRobotsReviewed": false, "automatedAccessPermitted": false}, "authority_identity_status": "verified"}, {"id": "a6a45664-f6e5-4358-ad78-bd1d46c9b30e", "name": "GAD official website", "notes": null, "active": true, "created_at": "2026-12-15T07:46:46.619645+00:00", "created_by": null, "source_key": "mp-gad-landing", "source_url": "http://www.gad.mp.gov.in/", "updated_at": "2026-12-15T07:46:46.619645+00:00", "allowed_use": "link_only", "review_note": "The official District Neemuch Government of Madhya Pradesh website directory lists the GAD URL. Direct current page access and its circular/listing structure were not confirmed in this review. Treat as an official discovery pointer, not an item-level verified order.", "trust_level": "unassessed", "authority_id": "ac78fa67-451b-4d24-a6c1-feaccae87d9f", "source_class": "official_discovery", "endpoint_kind": "department_landing", "canonical_host": "gad.mp.gov.in", "endpoint_status": "live_access_not_confirmed", "last_checked_at": null, "last_checked_by": null, "monitoring_mode": "manual_only", "last_reviewed_on": "2026-12-15", "category_coverage": ["teacher-service-rules", "important-notices"], "monitoring_enabled": false, "verification_status": "pending", "authority_evidence_url": "https://neemuch.nic.in/en/government-websites/", "monitoring_approved_at": null, "monitoring_approved_by": null, "monitoring_prerequisites": {"rateLimitDefined": false, "liveListingVerified": false, "termsAndRobotsReviewed": false, "automatedAccessPermitted": false}, "authority_identity_status": "verified"}, {"id": "e4d52aba-13a5-480c-98d7-d7048a49ef91", "name": "Government Press and Gazette portal", "notes": null, "active": true, "created_at": "2026-12-15T07:46:46.619645+00:00", "created_by": null, "source_key": "mp-govt-press-gazette", "source_url": "https://govtpress.mp.gov.in/", "updated_at": "2026-12-15T07:46:46.619645+00:00", "allowed_use": "link_only", "review_note": "The official District Burhanpur Government website lists MP Printing and Stationery Department at this government domain. A Gazette archive page is also listed by an official MP district directory under an older govtpressmp.nic.in hostname. Current portal routing and direct access were not confirmed; use manual source verification until that is resolved.", "trust_level": "unassessed", "authority_id": "d39f48d9-7f4e-4db1-a893-ef4c6f5d7ae7", "source_class": "primary_official", "endpoint_kind": "archive_listing", "canonical_host": "govtpress.mp.gov.in", "endpoint_status": "live_access_not_confirmed", "last_checked_at": null, "last_checked_by": null, "monitoring_mode": "manual_only", "last_reviewed_on": "2026-12-15", "category_coverage": ["teacher-service-rules", "important-notices", "department-orders"], "monitoring_enabled": false, "verification_status": "pending", "authority_evidence_url": "https://burhanpur.nic.in/en/government-websites/", "monitoring_approved_at": null, "monitoring_approved_by": null, "monitoring_prerequisites": {"rateLimitDefined": false, "liveListingVerified": false, "termsAndRobotsReviewed": false, "automatedAccessPermitted": false}, "authority_identity_status": "verified"}, {"id": "b46a8fd5-f9aa-4437-ad6c-6bf02fe8fa7a", "name": "Finance Department website", "notes": null, "active": true, "created_at": "2026-12-15T07:46:46.619645+00:00", "created_by": null, "source_key": "mp-finance-department", "source_url": "http://www.finance.mp.gov.in/", "updated_at": "2026-12-15T07:46:46.619645+00:00", "allowed_use": "link_only", "review_note": "The Finance Department URL appears in the Important Links section of the official DoPPFI site. The linked destination was not directly inspected in this review; re-verify destination, certificate, current ownership, and public documents before relying on it.", "trust_level": "unassessed", "authority_id": "a73a4fae-3efa-41a2-a4fc-ddd7ee26a206", "source_class": "official_discovery", "endpoint_kind": "department_landing", "canonical_host": "finance.mp.gov.in", "endpoint_status": "live_access_not_confirmed", "last_checked_at": null, "last_checked_by": null, "monitoring_mode": "manual_only", "last_reviewed_on": "2026-12-15", "category_coverage": ["salary-finance-tax", "teacher-service-rules"], "monitoring_enabled": false, "verification_status": "unverified", "authority_evidence_url": "https://pension.mp.gov.in/", "monitoring_approved_at": null, "monitoring_approved_by": null, "monitoring_prerequisites": {"rateLimitDefined": false, "liveListingVerified": false, "termsAndRobotsReviewed": false, "automatedAccessPermitted": false}, "authority_identity_status": "needs_reverification"}, {"id": "2f3e203f-88a1-493a-b157-f34c1515694b", "name": "Jansampark latest news", "notes": null, "active": true, "created_at": "2026-12-15T07:46:46.619645+00:00", "created_by": null, "source_key": "mp-jansampark-latest-news", "source_url": "https://jansampark.mp.gov.in/", "updated_at": "2026-12-15T07:46:46.619645+00:00", "allowed_use": "link_only", "review_note": "The search result identifies the official Public Relations Department and says the site was updated 14 Dec 2026, while its visible latest-news dates appear to be from 2024. Treat as an official press-release discovery channel only; verify each item and the live freshness state before reporting.", "trust_level": "unassessed", "authority_id": "d430f3f6-eeb8-459b-a4ba-88c38bc9124c", "source_class": "official_discovery", "endpoint_kind": "public_notice_page", "canonical_host": "jansampark.mp.gov.in", "endpoint_status": "freshness_conflict", "last_checked_at": null, "last_checked_by": null, "monitoring_mode": "manual_only", "last_reviewed_on": "2026-12-15", "category_coverage": ["important-notices", "academic-exams"], "monitoring_enabled": false, "verification_status": "pending", "authority_evidence_url": "https://jansampark.mp.gov.in/", "monitoring_approved_at": null, "monitoring_approved_by": null, "monitoring_prerequisites": {"rateLimitDefined": false, "liveListingVerified": false, "termsAndRobotsReviewed": false, "automatedAccessPermitted": false}, "authority_identity_status": "verified"}]'::jsonb) on conflict do nothing;

insert into cms_public.snapshot_store(id,payload) values(1,'{"content":[],"resources":[]}'::jsonb) on conflict(id) do nothing;

select cms_private.refresh_public_snapshot();


-- Latest content-review concurrency hardening (2026-12-15)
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


-- Version-aware amendment functions and hardened release checks (2026-12-15)

CREATE OR REPLACE FUNCTION cms_private.build_public_snapshot()
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
 select jsonb_build_object(
  'content',coalesce((
   select jsonb_agg(jsonb_build_object(
    'id',ci.id,'slug',ci.slug,'kind',ci.content_kind,'title',cv.title,'summary',cv.summary,
    'categorySlug',ci.primary_category_key,'tags',to_jsonb(cv.tags),'audience',to_jsonb(cv.audience),
    'issuer',cv.issuer_name,'documentNumber',cv.document_number,'issueDate',cv.issue_date,
    'effectiveFrom',cv.effective_from,'effectiveUntil',cv.effective_until,'deadline',cv.deadline,
    'publishedAt',cv.published_at,'lastVerifiedAt',cv.last_verified_at,'versionLabel','v'||cv.version_number::text,
    'source',jsonb_build_object('authorityName',a.name,'sourceName',rs.name,'sourceUrl',rs.source_url,
     'authorityEvidenceUrl',rs.authority_evidence_url,'verificationStatus','verified','lastCheckedAt',rs.last_checked_at),
    'applicability',jsonb_build_object('status',cv.applicability_status,'explanation',cv.applicability_summary),
    'validity',cv.validity_status,'urgency',cv.urgency,
    'hindiExplanation',jsonb_build_object('summary',cv.hindi_explanation->>'summary',
     'keyPoints',coalesce(cv.hindi_explanation->'keyPoints','[]'::jsonb),
     'requiredActions',coalesce(cv.hindi_explanation->'requiredActions','[]'::jsonb),
     'cautions',coalesce(cv.hindi_explanation->'cautions','[]'::jsonb)),
    'originalDocumentUrl',d.original_url,'relatedContentIds','[]'::jsonb,'supersededByContentIds','[]'::jsonb,
    'editorialStatus','published','visibility','public'
   ) order by cv.published_at desc)
   from cms.content_items ci join cms.content_versions cv on cv.id=ci.current_published_version_id
   join cms.content_version_sources cvs on cvs.content_version_id=cv.id and cvs.primary_source=true
   join cms.registered_sources rs on rs.id=cvs.source_id join cms.authorities a on a.id=rs.authority_id
   left join cms.content_version_documents cvd on cvd.content_version_id=cv.id and cvd.primary_document=true
   left join cms.documents d on d.id=cvd.document_id
   where ci.visibility='public' and cv.status='published'
    and rs.active and rs.verification_status='verified' and rs.source_class='primary_official'
    and rs.authority_identity_status='verified' and rs.endpoint_status='usable_public_listing'
  ),'[]'::jsonb),
  'resources',coalesce((
   select jsonb_agg(jsonb_build_object(
    'id',r.id,'slug',r.slug,'title',rv.title,'description',rv.description,
    'categorySlug','learning-resources','classLevel',rv.class_level,'subject',rv.subject,
    'resourceType',rv.resource_type,'language',rv.language,'authorOrPublisher',rv.author_or_publisher,
    'sourceUrl',rv.source_url,'sourceVerificationStatus','verified',
    'rightsStatus',case
      when rv.rights_status in ('verified_permission','public_domain','permitted_official_publication')
       and rv.rights_evidence_url is not null then 'allowed'
      when rv.rights_status='restricted' then 'restricted'
      else 'unknown' end,
    'rightsEvidenceUrl',case when rv.rights_status in ('verified_permission','public_domain','permitted_official_publication')
      and rv.rights_evidence_url is not null then rv.rights_evidence_url else null end,
    'downloadUrl',case when rv.can_download and rv.rights_status in ('verified_permission','public_domain','permitted_official_publication')
      and rv.rights_evidence_url is not null and rv.download_url is not null then rv.download_url else null end,
    'fileFormat',rv.file_format,
    'fileSizeLabel',case when rv.file_size_bytes is not null then pg_catalog.to_char(rv.file_size_bytes/1024.0,'FM999999990.0')||' KB' else null end,
    'edition',rv.edition,'versionLabel','v'||rv.version_number::text,'updatedAt',rv.created_at,
    'tags','[]'::jsonb,'editorialStatus','published','visibility','public'
   ) order by rv.created_at desc)
   from cms.resources r join cms.resource_versions rv on rv.id=r.current_published_version_id
   join cms.registered_sources rs on rs.id=rv.source_id
   where rv.source_verification_status='verified'
    and rs.active and rs.verification_status='verified' and rs.authority_identity_status='verified'
    and rs.source_class<>'discovery_only'
  ),'[]'::jsonb)
 );
$function$
;

revoke all on function cms_private.build_public_snapshot() from public, anon, authenticated;
grant execute on function cms_private.build_public_snapshot() to service_role;
CREATE OR REPLACE FUNCTION cms_private.enforce_verified_primary_evidence()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare
  v_version cms.content_versions;
begin
 if new.status in ('in_review','approved','published') then
  if new.current_version_id is null then
   raise exception 'A current content version is required before review or publication' using errcode='22023';
  end if;

  select * into v_version
  from cms.content_versions cv
  where cv.id=new.current_version_id and cv.content_id=new.id;

  if not found then
   raise exception 'Current content version is missing or belongs to another content item' using errcode='22023';
  end if;

  if nullif(pg_catalog.btrim(coalesce(v_version.issuer_name,'')),'') is null
     or v_version.last_verified_at is null
     or nullif(pg_catalog.btrim(coalesce(v_version.applicability_summary,'')),'') is null
     or nullif(pg_catalog.btrim(coalesce(v_version.hindi_explanation->>'summary','')),'') is null
     or coalesce(jsonb_array_length(v_version.hindi_explanation->'keyPoints'),0)=0 then
   raise exception 'Issuer, last verification date, applicability explanation, Hindi summary and at least one key point are required' using errcode='22023';
  end if;

  if not exists (
   select 1
   from cms.content_version_sources cvs
   join cms.registered_sources rs on rs.id=cvs.source_id
   where cvs.content_version_id=v_version.id
     and cvs.primary_source=true
     and rs.active=true
     and rs.verification_status='verified'
     and rs.source_class='primary_official'
     and rs.authority_identity_status='verified'
     and rs.endpoint_status='usable_public_listing'
  ) then
   raise exception 'A verified primary official public source is required before review or publication' using errcode='22023';
  end if;

  if new.content_kind in ('order','circular','notice') and not exists (
   select 1
   from cms.content_version_documents cvd
   join cms.documents d on d.id=cvd.document_id
   join cms.registered_sources rs on rs.id=d.source_id
   where cvd.content_version_id=v_version.id
     and cvd.primary_document=true
     and d.verification_status='verified'
     and d.verified_at is not null
     and rs.active=true
     and rs.verification_status='verified'
     and rs.source_class='primary_official'
     and rs.authority_identity_status='verified'
     and rs.endpoint_status='usable_public_listing'
  ) then
   raise exception 'A verified primary official document linked to the verified source is required' using errcode='22023';
  end if;
 end if;
 return new;
end;
$function$
;

revoke all on function cms_private.enforce_verified_primary_evidence() from public, anon, authenticated;
CREATE OR REPLACE FUNCTION public.cms_api_decide_resource_review(p_actor_id uuid, p_task_id uuid, p_decision text, p_note text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare
 v_task cms.resource_review_tasks; v_resource_id uuid; v_author_id uuid;
 v_review_count integer; v_distinct_reviewers integer; v_next_status cms.content_status;
begin
 if p_decision not in ('approved','changes_requested','rejected') then
  raise exception 'Invalid review decision' using errcode='22023';
 end if;
 select * into v_task from cms.resource_review_tasks where id=p_task_id for update;
 if not found then raise exception 'Resource review task not found' using errcode='P0002'; end if;
 if v_task.status<>'pending' then raise exception 'This review task is no longer pending' using errcode='22023'; end if;
 if v_task.assigned_to is not null and v_task.assigned_to<>p_actor_id then
  raise exception 'This review task is assigned to another reviewer' using errcode='42501';
 end if;
 select r.id,rv.created_by into v_resource_id,v_author_id
 from cms.resource_versions rv join cms.resources r on r.id=rv.resource_id
 where rv.id=v_task.resource_version_id;
 if v_author_id is not distinct from p_actor_id then
  raise exception 'A resource author cannot review their own work' using errcode='42501';
 end if;
 if v_task.review_kind='editorial' then perform cms_private.require_permission(p_actor_id,'review.editorial');
 else perform cms_private.require_permission(p_actor_id,'review.subject'); end if;
 if exists(select 1 from cms.resource_review_tasks other
  where other.resource_version_id=v_task.resource_version_id and other.status='approved'
   and other.review_kind<>v_task.review_kind and other.resolved_by=p_actor_id) then
  raise exception 'Editorial and subject approval must come from different people' using errcode='42501';
 end if;

 update cms.resource_review_tasks set status=p_decision::cms.review_status,
  resolved_by=p_actor_id,resolution_note=p_note,resolved_at=pg_catalog.now()
 where id=p_task_id;
 if p_decision='changes_requested' then
  v_next_status:='changes_requested';
  update cms.resource_review_tasks set status='cancelled',resolved_at=pg_catalog.now(),resolved_by=p_actor_id
   where resource_version_id=v_task.resource_version_id and id<>p_task_id and status='pending';
 elsif p_decision='rejected' then
  v_next_status:='archived';
  update cms.resource_review_tasks set status='cancelled',resolved_at=pg_catalog.now(),resolved_by=p_actor_id
   where resource_version_id=v_task.resource_version_id and id<>p_task_id and status='pending';
 else
  select count(distinct review_kind)::integer,count(distinct resolved_by)::integer
   into v_review_count,v_distinct_reviewers
  from cms.resource_review_tasks where resource_version_id=v_task.resource_version_id
   and review_kind in ('editorial','subject') and status='approved';
  if v_review_count=2 and v_distinct_reviewers=2 then v_next_status:='approved';
  else v_next_status:='in_review'; end if;
 end if;
 update cms.resources set status=v_next_status where id=v_resource_id;
 insert into cms.resource_workflow_events(resource_id,resource_version_id,event_key,from_status,to_status,actor_id,note)
 values(v_resource_id,v_task.resource_version_id,'resource.review.'||p_decision,null,v_next_status,p_actor_id,p_note);
 insert into cms.audit_events(actor_id,action_key,entity_type,entity_id,after_state)
 values(p_actor_id,'resource.review.'||p_decision,'resource_review_task',p_task_id,
  jsonb_build_object('resource_id',v_resource_id,'review_kind',v_task.review_kind));
 return jsonb_build_object('task_id',p_task_id,'status',p_decision,'resource_status',v_next_status);
end;
$function$
;

revoke all on function public.cms_api_decide_resource_review(p_actor_id uuid, p_task_id uuid, p_decision text, p_note text) from public, anon, authenticated;
grant execute on function public.cms_api_decide_resource_review(p_actor_id uuid, p_task_id uuid, p_decision text, p_note text) to service_role;
CREATE OR REPLACE FUNCTION public.cms_api_publish_resource(p_actor_id uuid, p_resource_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare
 v_resource cms.resources; v_version cms.resource_versions; v_author uuid;
 v_editor uuid; v_subject uuid; v_review_count integer; v_distinct_reviewers integer;
 v_source cms.registered_sources;
begin
 perform cms_private.require_permission(p_actor_id,'content.publish');
 select * into v_resource from cms.resources where id=p_resource_id for update;
 if not found then raise exception 'Resource not found' using errcode='P0002'; end if;
 if v_resource.status<>'approved' then raise exception 'Only fully reviewed resources can be published' using errcode='22023'; end if;
 select * into v_version from cms.resource_versions
 where id=v_resource.current_version_id and resource_id=v_resource.id for update;
 if not found then raise exception 'Current resource version not found' using errcode='P0002'; end if;
 v_author:=v_version.created_by;
 select count(distinct review_kind)::integer,count(distinct resolved_by)::integer,
  (array_agg(resolved_by) filter(where review_kind='editorial'))[1],
  (array_agg(resolved_by) filter(where review_kind='subject'))[1]
 into v_review_count,v_distinct_reviewers,v_editor,v_subject
 from cms.resource_review_tasks where resource_version_id=v_version.id
  and review_kind in ('editorial','subject') and status='approved';
 if v_review_count<>2 or v_distinct_reviewers<>2 or v_editor is null or v_subject is null
    or v_editor=v_subject or p_actor_id in (v_editor,v_subject)
    or p_actor_id is not distinct from v_author then
  raise exception 'Publication requires independent author, editorial, subject and publisher actors' using errcode='42501';
 end if;
 select * into v_source from cms.registered_sources where id=v_version.source_id and active
  and verification_status='verified' and authority_identity_status='verified';
 if not found or v_source.source_class='discovery_only' then
  raise exception 'A verified registered source is required for publication' using errcode='22023';
 end if;
 if v_version.can_download and (
  v_version.rights_status not in ('verified_permission','public_domain','permitted_official_publication')
  or v_version.rights_evidence_url is null or v_version.download_url is null
 ) then
  raise exception 'Download rights evidence is incomplete' using errcode='22023';
 end if;
 update cms.resource_versions set source_verification_status='verified' where id=v_version.id;
 update cms.resources set status='published',current_published_version_id=v_version.id,
  updated_at=pg_catalog.now(),updated_by=p_actor_id where id=v_resource.id;
 insert into cms.resource_workflow_events(resource_id,resource_version_id,event_key,from_status,to_status,actor_id)
 values(v_resource.id,v_version.id,'resource.published','approved','published',p_actor_id);
 insert into cms.audit_events(actor_id,action_key,entity_type,entity_id,after_state)
 values(p_actor_id,'resource.published','resource',v_resource.id,
  jsonb_build_object('version_id',v_version.id,'published_at',pg_catalog.now()));
 return jsonb_build_object('id',v_resource.id,'slug',v_resource.slug,'status','published');
end;
$function$
;

revoke all on function public.cms_api_publish_resource(p_actor_id uuid, p_resource_id uuid) from public, anon, authenticated;
grant execute on function public.cms_api_publish_resource(p_actor_id uuid, p_resource_id uuid) to service_role;
CREATE OR REPLACE FUNCTION public.cms_api_save_draft(p_actor_id uuid, p_content_id uuid, p_title text, p_summary text, p_body jsonb, p_issuer_name text, p_document_number text, p_issue_date date, p_effective_from date, p_deadline date, p_last_verified_at date, p_applicability_status text, p_applicability_summary text, p_validity_status text, p_urgency text, p_hindi_explanation jsonb, p_change_reason text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare
 v_item cms.content_items;
 v_current cms.content_versions;
 v_version cms.content_versions;
 v_new_version_id uuid;
 v_next_number integer;
 v_new_version boolean := false;
begin
 if not cms_private.has_permission(p_actor_id,'content.edit_any')
    and not cms_private.has_permission(p_actor_id,'content.edit_own') then
  raise exception 'CMS permission denied' using errcode='42501';
 end if;

 if nullif(pg_catalog.btrim(p_title),'') is null
    or nullif(pg_catalog.btrim(p_change_reason),'') is null
    or p_body is null or jsonb_typeof(p_body)<>'object'
    or p_hindi_explanation is null or jsonb_typeof(p_hindi_explanation)<>'object' then
  raise exception 'Invalid content draft fields' using errcode='22023';
 end if;

 select * into v_item from cms.content_items where id=p_content_id for update;
 if not found then raise exception 'Content not found' using errcode='P0002'; end if;
 if v_item.created_by is distinct from p_actor_id
    and not cms_private.has_permission(p_actor_id,'content.edit_any') then
  raise exception 'Only the author or an editor may edit this content' using errcode='42501';
 end if;
 if v_item.status='in_review' or v_item.status in ('superseded','archived') then
  raise exception 'Content cannot be edited while in review or after archival' using errcode='22023';
 end if;

 select * into v_current from cms.content_versions
 where id=v_item.current_version_id and content_id=v_item.id for update;
 if not found then raise exception 'Current content version not found' using errcode='P0002'; end if;

 if v_item.status='draft' and v_current.status='draft' then
  update cms.content_versions set
   title=pg_catalog.btrim(p_title),summary=coalesce(p_summary,''),
   body=p_body,issuer_name=p_issuer_name,document_number=p_document_number,
   issue_date=p_issue_date,effective_from=p_effective_from,deadline=p_deadline,
   last_verified_at=p_last_verified_at,
   applicability_status=p_applicability_status::cms.applicability_status,
   applicability_summary=coalesce(p_applicability_summary,''),
   validity_status=p_validity_status::cms.validity_status,
   urgency=coalesce(p_urgency,'normal'),
   hindi_explanation=p_hindi_explanation,
   change_reason=pg_catalog.btrim(p_change_reason)
  where id=v_current.id returning * into v_version;
  v_new_version_id:=v_version.id;
 else
  select coalesce(max(version_number),0)+1 into v_next_number
  from cms.content_versions where content_id=v_item.id;

  insert into cms.content_versions(
   content_id,version_number,status,title,summary,body,tags,audience,issuer_name,
   document_number,issue_date,effective_from,deadline,last_verified_at,
   applicability_status,applicability_summary,applicability_conditions,
   validity_status,urgency,change_reason,change_summary,hindi_explanation,created_by
  ) values (
   v_item.id,v_next_number,'draft',pg_catalog.btrim(p_title),coalesce(p_summary,''),
   p_body,v_current.tags,v_current.audience,p_issuer_name,p_document_number,
   p_issue_date,p_effective_from,p_deadline,p_last_verified_at,
   p_applicability_status::cms.applicability_status,coalesce(p_applicability_summary,''),
   v_current.applicability_conditions,p_validity_status::cms.validity_status,
   coalesce(p_urgency,'normal'),pg_catalog.btrim(p_change_reason),
   'नया संशोधन संस्करण बनाया गया।',p_hindi_explanation,p_actor_id
  ) returning * into v_version;
  v_new_version_id:=v_version.id;
  v_new_version:=true;

  insert into cms.content_version_sources(content_version_id,source_id,evidence_note,primary_source)
  select v_new_version_id,source_id,evidence_note,primary_source
  from cms.content_version_sources where content_version_id=v_current.id
  on conflict do nothing;

  insert into cms.content_version_documents(content_version_id,document_id,primary_document)
  select v_new_version_id,document_id,primary_document
  from cms.content_version_documents where content_version_id=v_current.id
  on conflict do nothing;
 end if;

 update cms.content_items
 set current_version_id=v_new_version_id,status='draft',updated_by=p_actor_id
 where id=v_item.id;

 insert into cms.workflow_events(content_item_id,content_version_id,event_key,from_status,to_status,actor_id,note,metadata)
 values(v_item.id,v_new_version_id,
  case when v_new_version then 'content.revision_created' else 'content.draft_updated' end,
  v_item.status,'draft',p_actor_id,p_change_reason,
  jsonb_build_object('new_version',v_new_version,'previous_version_id',v_current.id));

 insert into cms.audit_events(actor_id,action_key,entity_type,entity_id,after_state)
 values(p_actor_id,case when v_new_version then 'content.revision_created' else 'content.draft_updated' end,
  'content_item',v_item.id,jsonb_build_object('version_id',v_new_version_id,'version_number',v_version.version_number));

 return jsonb_build_object('id',v_item.id,'version_id',v_new_version_id,
  'version_number',v_version.version_number,'new_version',v_new_version,'status','draft');
end;
$function$
;

revoke all on function public.cms_api_save_draft(p_actor_id uuid, p_content_id uuid, p_title text, p_summary text, p_body jsonb, p_issuer_name text, p_document_number text, p_issue_date date, p_effective_from date, p_deadline date, p_last_verified_at date, p_applicability_status text, p_applicability_summary text, p_validity_status text, p_urgency text, p_hindi_explanation jsonb, p_change_reason text) from public, anon, authenticated;
grant execute on function public.cms_api_save_draft(p_actor_id uuid, p_content_id uuid, p_title text, p_summary text, p_body jsonb, p_issuer_name text, p_document_number text, p_issue_date date, p_effective_from date, p_deadline date, p_last_verified_at date, p_applicability_status text, p_applicability_summary text, p_validity_status text, p_urgency text, p_hindi_explanation jsonb, p_change_reason text) to service_role;
CREATE OR REPLACE FUNCTION public.cms_api_save_resource_draft(p_actor_id uuid, p_resource_id uuid, p_title text, p_description text, p_source_id uuid, p_source_url text, p_class_level text, p_subject text, p_resource_type text, p_language text, p_author_or_publisher text, p_rights_status text, p_rights_evidence_url text, p_can_download boolean, p_download_url text, p_file_format text, p_file_size_bytes bigint, p_edition text, p_change_reason text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare
 v_resource cms.resources;
 v_current cms.resource_versions;
 v_version cms.resource_versions;
 v_source cms.registered_sources;
 v_next_number integer;
 v_new_version boolean := false;
begin
 perform cms_private.require_permission(p_actor_id,'resource.manage');
 select * into v_resource from cms.resources where id=p_resource_id for update;
 if not found then raise exception 'Resource not found' using errcode='P0002'; end if;
 if v_resource.status='in_review' or v_resource.status in ('superseded','archived') then
  raise exception 'Resource cannot be edited while in review or after archival' using errcode='22023';
 end if;
 select * into v_current from cms.resource_versions
 where id=v_resource.current_version_id and resource_id=v_resource.id for update;
 if not found then raise exception 'Current resource version not found' using errcode='P0002'; end if;
 select * into v_source from cms.registered_sources where id=p_source_id and active=true;
 if not found then raise exception 'An active registered source is required' using errcode='22023'; end if;

 if p_source_url !~* '^https?://' or nullif(pg_catalog.btrim(p_title),'') is null
    or nullif(pg_catalog.btrim(p_resource_type),'') is null
    or nullif(pg_catalog.btrim(p_language),'') is null
    or nullif(pg_catalog.btrim(p_author_or_publisher),'') is null
    or nullif(pg_catalog.btrim(p_change_reason),'') is null then
  raise exception 'Invalid resource details' using errcode='22023';
 end if;
 if p_rights_status not in ('verified_permission','public_domain','permitted_official_publication','restricted','unknown') then
  raise exception 'Invalid resource rights status' using errcode='22023';
 end if;
 if coalesce(p_can_download,false) and (
    p_rights_status not in ('verified_permission','public_domain','permitted_official_publication')
    or p_rights_evidence_url is null or p_rights_evidence_url !~* '^https?://'
    or p_download_url is null or p_download_url !~* '^https?://'
 ) then
  raise exception 'Download requires explicit rights evidence and an HTTPS download URL' using errcode='22023';
 end if;

 if v_resource.status='draft'
    and v_resource.current_published_version_id is null
    and not exists(select 1 from cms.resource_review_tasks rt where rt.resource_version_id=v_current.id) then
  update cms.resource_versions set
   title=pg_catalog.btrim(p_title),description=coalesce(p_description,''),
   source_id=p_source_id,source_url=p_source_url,source_verification_status=v_source.verification_status,
   class_level=p_class_level,subject=p_subject,resource_type=pg_catalog.btrim(p_resource_type),
   language=pg_catalog.btrim(p_language),author_or_publisher=pg_catalog.btrim(p_author_or_publisher),
   rights_status=p_rights_status::cms.resource_rights_status,rights_evidence_url=p_rights_evidence_url,
   can_download=coalesce(p_can_download,false),download_url=p_download_url,
   file_format=p_file_format,file_size_bytes=p_file_size_bytes,edition=p_edition,
   change_reason=pg_catalog.btrim(p_change_reason)
  where id=v_current.id returning * into v_version;
 else
  select coalesce(max(version_number),0)+1 into v_next_number
  from cms.resource_versions where resource_id=v_resource.id;
  insert into cms.resource_versions(
   resource_id,version_number,title,description,class_level,subject,resource_type,language,
   author_or_publisher,source_url,source_id,source_verification_status,rights_status,
   rights_evidence_url,can_download,download_url,file_format,file_size_bytes,edition,
   change_reason,created_by
  ) values (
   v_resource.id,v_next_number,pg_catalog.btrim(p_title),coalesce(p_description,''),
   p_class_level,p_subject,pg_catalog.btrim(p_resource_type),pg_catalog.btrim(p_language),
   pg_catalog.btrim(p_author_or_publisher),p_source_url,p_source_id,v_source.verification_status,
   p_rights_status::cms.resource_rights_status,p_rights_evidence_url,
   coalesce(p_can_download,false),p_download_url,p_file_format,p_file_size_bytes,p_edition,
   pg_catalog.btrim(p_change_reason),p_actor_id
  ) returning * into v_version;
  v_new_version:=true;
 end if;

 update cms.resources set current_version_id=v_version.id,status='draft',updated_by=p_actor_id
 where id=v_resource.id;
 insert into cms.resource_workflow_events(resource_id,resource_version_id,event_key,from_status,to_status,actor_id,note,metadata)
 values(v_resource.id,v_version.id,
  case when v_new_version then 'resource.revision_created' else 'resource.draft_updated' end,
  v_resource.status,'draft',p_actor_id,p_change_reason,
  jsonb_build_object('new_version',v_new_version,'previous_version_id',v_current.id));
 insert into cms.audit_events(actor_id,action_key,entity_type,entity_id,after_state)
 values(p_actor_id,case when v_new_version then 'resource.revision_created' else 'resource.draft_updated' end,
  'resource',v_resource.id,jsonb_build_object('version_id',v_version.id,'version_number',v_version.version_number));
 return jsonb_build_object('id',v_resource.id,'version_id',v_version.id,
  'version_number',v_version.version_number,'new_version',v_new_version,'status','draft');
end;
$function$
;

revoke all on function public.cms_api_save_resource_draft(p_actor_id uuid, p_resource_id uuid, p_title text, p_description text, p_source_id uuid, p_source_url text, p_class_level text, p_subject text, p_resource_type text, p_language text, p_author_or_publisher text, p_rights_status text, p_rights_evidence_url text, p_can_download boolean, p_download_url text, p_file_format text, p_file_size_bytes bigint, p_edition text, p_change_reason text) from public, anon, authenticated;
grant execute on function public.cms_api_save_resource_draft(p_actor_id uuid, p_resource_id uuid, p_title text, p_description text, p_source_id uuid, p_source_url text, p_class_level text, p_subject text, p_resource_type text, p_language text, p_author_or_publisher text, p_rights_status text, p_rights_evidence_url text, p_can_download boolean, p_download_url text, p_file_format text, p_file_size_bytes bigint, p_edition text, p_change_reason text) to service_role;


-- Latest version-safe publishing and public-cache definitions (2026-12-15)


CREATE OR REPLACE FUNCTION cms_private.build_public_snapshot()
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
 select jsonb_build_object(
  'content',coalesce((
   select jsonb_agg(jsonb_build_object(
    'id',ci.id,'slug',ci.slug,'kind',ci.content_kind,'title',cv.title,'summary',cv.summary,
    'categorySlug',ci.primary_category_key,'tags',to_jsonb(cv.tags),'audience',to_jsonb(cv.audience),
    'issuer',cv.issuer_name,'documentNumber',cv.document_number,'issueDate',cv.issue_date,
    'effectiveFrom',cv.effective_from,'effectiveUntil',cv.effective_until,'deadline',cv.deadline,
    'publishedAt',cv.published_at,'lastVerifiedAt',cv.last_verified_at,'versionLabel','v'||cv.version_number::text,
    'versionHistory',coalesce((
     select jsonb_agg(jsonb_build_object(
      'versionLabel','v'||hv.version_number::text,
      'publishedAt',hv.published_at,
      'changeSummary',coalesce(hv.change_summary,hv.change_reason)
     ) order by hv.version_number desc)
     from cms.content_versions hv
     where hv.content_id=ci.id and hv.status='published'
    ),'[]'::jsonb),
    'source',jsonb_build_object('authorityName',a.name,'sourceName',rs.name,'sourceUrl',rs.source_url,
     'authorityEvidenceUrl',rs.authority_evidence_url,'verificationStatus','verified','lastCheckedAt',rs.last_checked_at),
    'applicability',jsonb_build_object('status',cv.applicability_status,'explanation',cv.applicability_summary),
    'validity',cv.validity_status,'urgency',cv.urgency,
    'hindiExplanation',jsonb_build_object('summary',cv.hindi_explanation->>'summary',
     'keyPoints',coalesce(cv.hindi_explanation->'keyPoints','[]'::jsonb),
     'requiredActions',coalesce(cv.hindi_explanation->'requiredActions','[]'::jsonb),
     'cautions',coalesce(cv.hindi_explanation->'cautions','[]'::jsonb)),
    'originalDocumentUrl',d.original_url,'relatedContentIds','[]'::jsonb,'supersededByContentIds','[]'::jsonb,
    'editorialStatus','published','visibility','public'
   ) order by cv.published_at desc)
   from cms.content_items ci join cms.content_versions cv on cv.id=ci.current_published_version_id
   join cms.content_version_sources cvs on cvs.content_version_id=cv.id and cvs.primary_source=true
   join cms.registered_sources rs on rs.id=cvs.source_id join cms.authorities a on a.id=rs.authority_id
   left join cms.content_version_documents cvd on cvd.content_version_id=cv.id and cvd.primary_document=true
   left join cms.documents d on d.id=cvd.document_id
   where ci.status<>'archived' and ci.visibility='public' and cv.status='published'
    and rs.active and rs.verification_status='verified' and rs.source_class='primary_official'
    and rs.authority_identity_status='verified' and rs.endpoint_status='usable_public_listing'
  ),'[]'::jsonb),
  'resources',coalesce((
   select jsonb_agg(jsonb_build_object(
    'id',r.id,'slug',r.slug,'title',rv.title,'description',rv.description,
    'categorySlug','learning-resources','classLevel',rv.class_level,'subject',rv.subject,
    'resourceType',rv.resource_type,'language',rv.language,'authorOrPublisher',rv.author_or_publisher,
    'sourceUrl',rv.source_url,'sourceVerificationStatus','verified',
    'rightsStatus',case
      when rv.rights_status in ('verified_permission','public_domain','permitted_official_publication')
       and rv.rights_evidence_url is not null then 'allowed'
      when rv.rights_status='restricted' then 'restricted'
      else 'unknown' end,
    'rightsEvidenceUrl',case when rv.rights_status in ('verified_permission','public_domain','permitted_official_publication')
      and rv.rights_evidence_url is not null then rv.rights_evidence_url else null end,
    'downloadUrl',case when rv.can_download and rv.rights_status in ('verified_permission','public_domain','permitted_official_publication')
      and rv.rights_evidence_url is not null and rv.download_url is not null then rv.download_url else null end,
    'fileFormat',rv.file_format,
    'fileSizeLabel',case when rv.file_size_bytes is not null then pg_catalog.to_char(rv.file_size_bytes/1024.0,'FM999999990.0')||' KB' else null end,
    'edition',rv.edition,'versionLabel','v'||rv.version_number::text,'updatedAt',rv.created_at,
    'tags','[]'::jsonb,'editorialStatus','published','visibility','public'
   ) order by rv.created_at desc)
   from cms.resources r join cms.resource_versions rv on rv.id=r.current_published_version_id
   join cms.registered_sources rs on rs.id=rv.source_id
   where r.status<>'archived' and rv.source_verification_status='verified'
    and rs.active and rs.verification_status='verified' and rs.authority_identity_status='verified'
    and rs.source_class<>'discovery_only'
  ),'[]'::jsonb)
 );
$function$
;

revoke all on function cms_private.build_public_snapshot() from public, anon, authenticated;

CREATE OR REPLACE FUNCTION cms_private.enforce_verified_primary_evidence()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare
  v_version cms.content_versions;
begin
 if new.status in ('in_review','approved','published') then
  if new.current_version_id is null then
   raise exception 'A current content version is required before review or publication' using errcode='22023';
  end if;

  select * into v_version
  from cms.content_versions cv
  where cv.id=new.current_version_id and cv.content_id=new.id;

  if not found then
   raise exception 'Current content version is missing or belongs to another content item' using errcode='22023';
  end if;

  if nullif(pg_catalog.btrim(coalesce(v_version.issuer_name,'')),'') is null
     or v_version.last_verified_at is null
     or nullif(pg_catalog.btrim(coalesce(v_version.applicability_summary,'')),'') is null
     or nullif(pg_catalog.btrim(coalesce(v_version.hindi_explanation->>'summary','')),'') is null
     or coalesce(jsonb_array_length(v_version.hindi_explanation->'keyPoints'),0)=0 then
   raise exception 'Issuer, last verification date, applicability explanation, Hindi summary and at least one key point are required' using errcode='22023';
  end if;

  if not exists (
   select 1
   from cms.content_version_sources cvs
   join cms.registered_sources rs on rs.id=cvs.source_id
   where cvs.content_version_id=v_version.id
     and cvs.primary_source=true
     and rs.active=true
     and rs.verification_status='verified'
     and rs.source_class='primary_official'
     and rs.authority_identity_status='verified'
     and rs.endpoint_status='usable_public_listing'
  ) then
   raise exception 'A verified primary official public source is required before review or publication' using errcode='22023';
  end if;

  if new.content_kind in ('order','circular','notice') and not exists (
   select 1
   from cms.content_version_documents cvd
   join cms.documents d on d.id=cvd.document_id
   join cms.registered_sources rs on rs.id=d.source_id
   where cvd.content_version_id=v_version.id
     and cvd.primary_document=true
     and d.verification_status='verified'
     and d.verified_at is not null
     and rs.active=true
     and rs.verification_status='verified'
     and rs.source_class='primary_official'
     and rs.authority_identity_status='verified'
     and rs.endpoint_status='usable_public_listing'
  ) then
   raise exception 'A verified primary official document linked to the verified source is required' using errcode='22023';
  end if;
 end if;
 return new;
end;
$function$
;

revoke all on function cms_private.enforce_verified_primary_evidence() from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public.cms_api_decide_resource_review(p_actor_id uuid, p_task_id uuid, p_decision text, p_note text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare
 v_task cms.resource_review_tasks; v_resource_id uuid; v_author_id uuid;
 v_review_count integer; v_distinct_reviewers integer; v_next_status cms.content_status;
begin
 if p_decision not in ('approved','changes_requested','rejected') then
  raise exception 'Invalid review decision' using errcode='22023';
 end if;
 select * into v_task from cms.resource_review_tasks where id=p_task_id for update;
 if not found then raise exception 'Resource review task not found' using errcode='P0002'; end if;
 if v_task.status<>'pending' then raise exception 'This review task is no longer pending' using errcode='22023'; end if;
 if v_task.assigned_to is not null and v_task.assigned_to<>p_actor_id then
  raise exception 'This review task is assigned to another reviewer' using errcode='42501';
 end if;
 select r.id,rv.created_by into v_resource_id,v_author_id
 from cms.resource_versions rv join cms.resources r on r.id=rv.resource_id
 where rv.id=v_task.resource_version_id;
 if v_author_id is not distinct from p_actor_id then
  raise exception 'A resource author cannot review their own work' using errcode='42501';
 end if;
 if v_task.review_kind='editorial' then perform cms_private.require_permission(p_actor_id,'review.editorial');
 else perform cms_private.require_permission(p_actor_id,'review.subject'); end if;
 if exists(select 1 from cms.resource_review_tasks other
  where other.resource_version_id=v_task.resource_version_id and other.status='approved'
   and other.review_kind<>v_task.review_kind and other.resolved_by=p_actor_id) then
  raise exception 'Editorial and subject approval must come from different people' using errcode='42501';
 end if;

 update cms.resource_review_tasks set status=p_decision::cms.review_status,
  resolved_by=p_actor_id,resolution_note=p_note,resolved_at=pg_catalog.now()
 where id=p_task_id;
 if p_decision='changes_requested' then
  v_next_status:='changes_requested';
  update cms.resource_review_tasks set status='cancelled',resolved_at=pg_catalog.now(),resolved_by=p_actor_id
   where resource_version_id=v_task.resource_version_id and id<>p_task_id and status='pending';
 elsif p_decision='rejected' then
  v_next_status:='archived';
  update cms.resource_review_tasks set status='cancelled',resolved_at=pg_catalog.now(),resolved_by=p_actor_id
   where resource_version_id=v_task.resource_version_id and id<>p_task_id and status='pending';
 else
  select count(distinct review_kind)::integer,count(distinct resolved_by)::integer
   into v_review_count,v_distinct_reviewers
  from cms.resource_review_tasks where resource_version_id=v_task.resource_version_id
   and review_kind in ('editorial','subject') and status='approved';
  if v_review_count=2 and v_distinct_reviewers=2 then v_next_status:='approved';
  else v_next_status:='in_review'; end if;
 end if;
 update cms.resources set status=v_next_status where id=v_resource_id;
 insert into cms.resource_workflow_events(resource_id,resource_version_id,event_key,from_status,to_status,actor_id,note)
 values(v_resource_id,v_task.resource_version_id,'resource.review.'||p_decision,null,v_next_status,p_actor_id,p_note);
 insert into cms.audit_events(actor_id,action_key,entity_type,entity_id,after_state)
 values(p_actor_id,'resource.review.'||p_decision,'resource_review_task',p_task_id,
  jsonb_build_object('resource_id',v_resource_id,'review_kind',v_task.review_kind));
 return jsonb_build_object('task_id',p_task_id,'status',p_decision,'resource_status',v_next_status);
end;
$function$
;

revoke all on function public.cms_api_decide_resource_review(p_actor_id uuid, p_task_id uuid, p_decision text, p_note text) from public, anon, authenticated;

grant execute on function public.cms_api_decide_resource_review(p_actor_id uuid, p_task_id uuid, p_decision text, p_note text) to service_role;

CREATE OR REPLACE FUNCTION public.cms_api_decide_review(p_actor_id uuid, p_task_id uuid, p_decision text, p_note text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare
 v_task cms.review_tasks;
 v_item_id uuid;
 v_author_id uuid;
 v_approved_kinds integer;
 v_distinct_reviewers integer;
 v_next_status cms.content_status;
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

 if v_task.review_kind='editorial' then
  perform cms_private.require_permission(p_actor_id,'review.editorial');
 elsif v_task.review_kind='subject' then
  perform cms_private.require_permission(p_actor_id,'review.subject');
 else
  raise exception 'This task type is not a reviewer decision' using errcode='42501';
 end if;

 if exists(
  select 1 from cms.review_tasks other
  where other.content_version_id=v_task.content_version_id
   and other.status='approved' and other.review_kind<>v_task.review_kind
   and other.resolved_by=p_actor_id
 ) then
  raise exception 'Editorial and subject approval must come from different people' using errcode='42501';
 end if;

 update cms.review_tasks
 set status=p_decision::cms.review_status,resolved_by=p_actor_id,
     resolution_note=p_note,resolved_at=pg_catalog.now()
 where id=p_task_id;

 if p_decision='changes_requested' then
  v_next_status:='changes_requested';
  update cms.review_tasks
  set status='cancelled',resolved_by=p_actor_id,resolved_at=pg_catalog.now(),
      resolution_note='Cancelled because the other review requested changes.'
  where content_version_id=v_task.content_version_id and id<>p_task_id and status='pending';
 elsif p_decision='rejected' then
  v_next_status:='archived';
  update cms.review_tasks
  set status='cancelled',resolved_by=p_actor_id,resolved_at=pg_catalog.now(),
      resolution_note='Cancelled because the other review rejected this version.'
  where content_version_id=v_task.content_version_id and id<>p_task_id and status='pending';
 else
  select count(distinct review_kind)::integer,count(distinct resolved_by)::integer
   into v_approved_kinds,v_distinct_reviewers
  from cms.review_tasks
  where content_version_id=v_task.content_version_id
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
$function$
;

revoke all on function public.cms_api_decide_review(p_actor_id uuid, p_task_id uuid, p_decision text, p_note text) from public, anon, authenticated;

grant execute on function public.cms_api_decide_review(p_actor_id uuid, p_task_id uuid, p_decision text, p_note text) to service_role;

CREATE OR REPLACE FUNCTION public.cms_api_publish_resource(p_actor_id uuid, p_resource_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare
 v_resource cms.resources; v_version cms.resource_versions; v_author uuid;
 v_editor uuid; v_subject uuid; v_review_count integer; v_distinct_reviewers integer;
 v_source cms.registered_sources;
begin
 perform cms_private.require_permission(p_actor_id,'content.publish');
 select * into v_resource from cms.resources where id=p_resource_id for update;
 if not found then raise exception 'Resource not found' using errcode='P0002'; end if;
 if v_resource.status<>'approved' then raise exception 'Only fully reviewed resources can be published' using errcode='22023'; end if;
 select * into v_version from cms.resource_versions
 where id=v_resource.current_version_id and resource_id=v_resource.id for update;
 if not found then raise exception 'Current resource version not found' using errcode='P0002'; end if;
 v_author:=v_version.created_by;
 select count(distinct review_kind)::integer,count(distinct resolved_by)::integer,
  (array_agg(resolved_by) filter(where review_kind='editorial'))[1],
  (array_agg(resolved_by) filter(where review_kind='subject'))[1]
 into v_review_count,v_distinct_reviewers,v_editor,v_subject
 from cms.resource_review_tasks where resource_version_id=v_version.id
  and review_kind in ('editorial','subject') and status='approved';
 if v_review_count<>2 or v_distinct_reviewers<>2 or v_editor is null or v_subject is null
    or v_editor=v_subject or p_actor_id in (v_editor,v_subject)
    or p_actor_id is not distinct from v_author then
  raise exception 'Publication requires independent author, editorial, subject and publisher actors' using errcode='42501';
 end if;
 select * into v_source from cms.registered_sources where id=v_version.source_id and active
  and verification_status='verified' and authority_identity_status='verified';
 if not found or v_source.source_class='discovery_only' then
  raise exception 'A verified registered source is required for publication' using errcode='22023';
 end if;
 if v_version.can_download and (
  v_version.rights_status not in ('verified_permission','public_domain','permitted_official_publication')
  or v_version.rights_evidence_url is null or v_version.download_url is null
 ) then
  raise exception 'Download rights evidence is incomplete' using errcode='22023';
 end if;
 update cms.resource_versions set source_verification_status='verified' where id=v_version.id;
 update cms.resources set status='published',current_published_version_id=v_version.id,
  updated_at=pg_catalog.now(),updated_by=p_actor_id where id=v_resource.id;
 insert into cms.resource_workflow_events(resource_id,resource_version_id,event_key,from_status,to_status,actor_id)
 values(v_resource.id,v_version.id,'resource.published','approved','published',p_actor_id);
 insert into cms.audit_events(actor_id,action_key,entity_type,entity_id,after_state)
 values(p_actor_id,'resource.published','resource',v_resource.id,
  jsonb_build_object('version_id',v_version.id,'published_at',pg_catalog.now()));
 return jsonb_build_object('id',v_resource.id,'slug',v_resource.slug,'status','published');
end;
$function$
;

revoke all on function public.cms_api_publish_resource(p_actor_id uuid, p_resource_id uuid) from public, anon, authenticated;

grant execute on function public.cms_api_publish_resource(p_actor_id uuid, p_resource_id uuid) to service_role;

CREATE OR REPLACE FUNCTION public.cms_api_save_draft(p_actor_id uuid, p_content_id uuid, p_title text, p_summary text, p_body jsonb, p_issuer_name text, p_document_number text, p_issue_date date, p_effective_from date, p_deadline date, p_last_verified_at date, p_applicability_status text, p_applicability_summary text, p_validity_status text, p_urgency text, p_hindi_explanation jsonb, p_change_reason text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare
 v_item cms.content_items;
 v_current cms.content_versions;
 v_version cms.content_versions;
 v_new_version_id uuid;
 v_next_number integer;
 v_new_version boolean := false;
begin
 if not cms_private.has_permission(p_actor_id,'content.edit_any')
    and not cms_private.has_permission(p_actor_id,'content.edit_own') then
  raise exception 'CMS permission denied' using errcode='42501';
 end if;

 if nullif(pg_catalog.btrim(p_title),'') is null
    or nullif(pg_catalog.btrim(p_change_reason),'') is null
    or p_body is null or jsonb_typeof(p_body)<>'object'
    or p_hindi_explanation is null or jsonb_typeof(p_hindi_explanation)<>'object' then
  raise exception 'Invalid content draft fields' using errcode='22023';
 end if;

 select * into v_item from cms.content_items where id=p_content_id for update;
 if not found then raise exception 'Content not found' using errcode='P0002'; end if;
 if v_item.created_by is distinct from p_actor_id
    and not cms_private.has_permission(p_actor_id,'content.edit_any') then
  raise exception 'Only the author or an editor may edit this content' using errcode='42501';
 end if;
 if v_item.status='in_review' or v_item.status in ('superseded','archived') then
  raise exception 'Content cannot be edited while in review or after archival' using errcode='22023';
 end if;

 select * into v_current from cms.content_versions
 where id=v_item.current_version_id and content_id=v_item.id for update;
 if not found then raise exception 'Current content version not found' using errcode='P0002'; end if;

 if v_item.status='draft' and v_current.status='draft' then
  update cms.content_versions set
   title=pg_catalog.btrim(p_title),summary=coalesce(p_summary,''),
   body=p_body,issuer_name=p_issuer_name,document_number=p_document_number,
   issue_date=p_issue_date,effective_from=p_effective_from,deadline=p_deadline,
   last_verified_at=p_last_verified_at,
   applicability_status=p_applicability_status::cms.applicability_status,
   applicability_summary=coalesce(p_applicability_summary,''),
   validity_status=p_validity_status::cms.validity_status,
   urgency=coalesce(p_urgency,'normal'),
   hindi_explanation=p_hindi_explanation,
   change_reason=pg_catalog.btrim(p_change_reason)
  where id=v_current.id returning * into v_version;
  v_new_version_id:=v_version.id;
 else
  select coalesce(max(version_number),0)+1 into v_next_number
  from cms.content_versions where content_id=v_item.id;

  insert into cms.content_versions(
   content_id,version_number,status,title,summary,body,tags,audience,issuer_name,
   document_number,issue_date,effective_from,deadline,last_verified_at,
   applicability_status,applicability_summary,applicability_conditions,
   validity_status,urgency,change_reason,change_summary,hindi_explanation,created_by
  ) values (
   v_item.id,v_next_number,'draft',pg_catalog.btrim(p_title),coalesce(p_summary,''),
   p_body,v_current.tags,v_current.audience,p_issuer_name,p_document_number,
   p_issue_date,p_effective_from,p_deadline,p_last_verified_at,
   p_applicability_status::cms.applicability_status,coalesce(p_applicability_summary,''),
   v_current.applicability_conditions,p_validity_status::cms.validity_status,
   coalesce(p_urgency,'normal'),pg_catalog.btrim(p_change_reason),
   'नया संशोधन संस्करण बनाया गया।',p_hindi_explanation,p_actor_id
  ) returning * into v_version;
  v_new_version_id:=v_version.id;
  v_new_version:=true;

  insert into cms.content_version_sources(content_version_id,source_id,evidence_note,primary_source)
  select v_new_version_id,source_id,evidence_note,primary_source
  from cms.content_version_sources where content_version_id=v_current.id
  on conflict do nothing;

  insert into cms.content_version_documents(content_version_id,document_id,primary_document)
  select v_new_version_id,document_id,primary_document
  from cms.content_version_documents where content_version_id=v_current.id
  on conflict do nothing;
 end if;

 update cms.content_items
 set current_version_id=v_new_version_id,status='draft',updated_by=p_actor_id
 where id=v_item.id;

 insert into cms.workflow_events(content_item_id,content_version_id,event_key,from_status,to_status,actor_id,note,metadata)
 values(v_item.id,v_new_version_id,
  case when v_new_version then 'content.revision_created' else 'content.draft_updated' end,
  v_item.status,'draft',p_actor_id,p_change_reason,
  jsonb_build_object('new_version',v_new_version,'previous_version_id',v_current.id));

 insert into cms.audit_events(actor_id,action_key,entity_type,entity_id,after_state)
 values(p_actor_id,case when v_new_version then 'content.revision_created' else 'content.draft_updated' end,
  'content_item',v_item.id,jsonb_build_object('version_id',v_new_version_id,'version_number',v_version.version_number));

 return jsonb_build_object('id',v_item.id,'version_id',v_new_version_id,
  'version_number',v_version.version_number,'new_version',v_new_version,'status','draft');
end;
$function$
;

revoke all on function public.cms_api_save_draft(p_actor_id uuid, p_content_id uuid, p_title text, p_summary text, p_body jsonb, p_issuer_name text, p_document_number text, p_issue_date date, p_effective_from date, p_deadline date, p_last_verified_at date, p_applicability_status text, p_applicability_summary text, p_validity_status text, p_urgency text, p_hindi_explanation jsonb, p_change_reason text) from public, anon, authenticated;

grant execute on function public.cms_api_save_draft(p_actor_id uuid, p_content_id uuid, p_title text, p_summary text, p_body jsonb, p_issuer_name text, p_document_number text, p_issue_date date, p_effective_from date, p_deadline date, p_last_verified_at date, p_applicability_status text, p_applicability_summary text, p_validity_status text, p_urgency text, p_hindi_explanation jsonb, p_change_reason text) to service_role;

CREATE OR REPLACE FUNCTION public.cms_api_save_resource_draft(p_actor_id uuid, p_resource_id uuid, p_title text, p_description text, p_source_id uuid, p_source_url text, p_class_level text, p_subject text, p_resource_type text, p_language text, p_author_or_publisher text, p_rights_status text, p_rights_evidence_url text, p_can_download boolean, p_download_url text, p_file_format text, p_file_size_bytes bigint, p_edition text, p_change_reason text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare
 v_resource cms.resources;
 v_current cms.resource_versions;
 v_version cms.resource_versions;
 v_source cms.registered_sources;
 v_next_number integer;
 v_new_version boolean := false;
begin
 perform cms_private.require_permission(p_actor_id,'resource.manage');
 select * into v_resource from cms.resources where id=p_resource_id for update;
 if not found then raise exception 'Resource not found' using errcode='P0002'; end if;
 if v_resource.status='in_review' or v_resource.status in ('superseded','archived') then
  raise exception 'Resource cannot be edited while in review or after archival' using errcode='22023';
 end if;
 select * into v_current from cms.resource_versions
 where id=v_resource.current_version_id and resource_id=v_resource.id for update;
 if not found then raise exception 'Current resource version not found' using errcode='P0002'; end if;
 select * into v_source from cms.registered_sources where id=p_source_id and active=true;
 if not found then raise exception 'An active registered source is required' using errcode='22023'; end if;

 if p_source_url !~* '^https?://' or nullif(pg_catalog.btrim(p_title),'') is null
    or nullif(pg_catalog.btrim(p_resource_type),'') is null
    or nullif(pg_catalog.btrim(p_language),'') is null
    or nullif(pg_catalog.btrim(p_author_or_publisher),'') is null
    or nullif(pg_catalog.btrim(p_change_reason),'') is null then
  raise exception 'Invalid resource details' using errcode='22023';
 end if;
 if p_rights_status not in ('verified_permission','public_domain','permitted_official_publication','restricted','unknown') then
  raise exception 'Invalid resource rights status' using errcode='22023';
 end if;
 if coalesce(p_can_download,false) and (
    p_rights_status not in ('verified_permission','public_domain','permitted_official_publication')
    or p_rights_evidence_url is null or p_rights_evidence_url !~* '^https?://'
    or p_download_url is null or p_download_url !~* '^https?://'
 ) then
  raise exception 'Download requires explicit rights evidence and an HTTPS download URL' using errcode='22023';
 end if;

 if v_resource.status='draft'
    and v_resource.current_published_version_id is null
    and not exists(select 1 from cms.resource_review_tasks rt where rt.resource_version_id=v_current.id) then
  update cms.resource_versions set
   title=pg_catalog.btrim(p_title),description=coalesce(p_description,''),
   source_id=p_source_id,source_url=p_source_url,source_verification_status=v_source.verification_status,
   class_level=p_class_level,subject=p_subject,resource_type=pg_catalog.btrim(p_resource_type),
   language=pg_catalog.btrim(p_language),author_or_publisher=pg_catalog.btrim(p_author_or_publisher),
   rights_status=p_rights_status::cms.resource_rights_status,rights_evidence_url=p_rights_evidence_url,
   can_download=coalesce(p_can_download,false),download_url=p_download_url,
   file_format=p_file_format,file_size_bytes=p_file_size_bytes,edition=p_edition,
   change_reason=pg_catalog.btrim(p_change_reason)
  where id=v_current.id returning * into v_version;
 else
  select coalesce(max(version_number),0)+1 into v_next_number
  from cms.resource_versions where resource_id=v_resource.id;
  insert into cms.resource_versions(
   resource_id,version_number,title,description,class_level,subject,resource_type,language,
   author_or_publisher,source_url,source_id,source_verification_status,rights_status,
   rights_evidence_url,can_download,download_url,file_format,file_size_bytes,edition,
   change_reason,created_by
  ) values (
   v_resource.id,v_next_number,pg_catalog.btrim(p_title),coalesce(p_description,''),
   p_class_level,p_subject,pg_catalog.btrim(p_resource_type),pg_catalog.btrim(p_language),
   pg_catalog.btrim(p_author_or_publisher),p_source_url,p_source_id,v_source.verification_status,
   p_rights_status::cms.resource_rights_status,p_rights_evidence_url,
   coalesce(p_can_download,false),p_download_url,p_file_format,p_file_size_bytes,p_edition,
   pg_catalog.btrim(p_change_reason),p_actor_id
  ) returning * into v_version;
  v_new_version:=true;
 end if;

 update cms.resources set current_version_id=v_version.id,status='draft',updated_by=p_actor_id
 where id=v_resource.id;
 insert into cms.resource_workflow_events(resource_id,resource_version_id,event_key,from_status,to_status,actor_id,note,metadata)
 values(v_resource.id,v_version.id,
  case when v_new_version then 'resource.revision_created' else 'resource.draft_updated' end,
  v_resource.status,'draft',p_actor_id,p_change_reason,
  jsonb_build_object('new_version',v_new_version,'previous_version_id',v_current.id));
 insert into cms.audit_events(actor_id,action_key,entity_type,entity_id,after_state)
 values(p_actor_id,case when v_new_version then 'resource.revision_created' else 'resource.draft_updated' end,
  'resource',v_resource.id,jsonb_build_object('version_id',v_version.id,'version_number',v_version.version_number));
 return jsonb_build_object('id',v_resource.id,'version_id',v_version.id,
  'version_number',v_version.version_number,'new_version',v_new_version,'status','draft');
end;
$function$
;

revoke all on function public.cms_api_save_resource_draft(p_actor_id uuid, p_resource_id uuid, p_title text, p_description text, p_source_id uuid, p_source_url text, p_class_level text, p_subject text, p_resource_type text, p_language text, p_author_or_publisher text, p_rights_status text, p_rights_evidence_url text, p_can_download boolean, p_download_url text, p_file_format text, p_file_size_bytes bigint, p_edition text, p_change_reason text) from public, anon, authenticated;

grant execute on function public.cms_api_save_resource_draft(p_actor_id uuid, p_resource_id uuid, p_title text, p_description text, p_source_id uuid, p_source_url text, p_class_level text, p_subject text, p_resource_type text, p_language text, p_author_or_publisher text, p_rights_status text, p_rights_evidence_url text, p_can_download boolean, p_download_url text, p_file_format text, p_file_size_bytes bigint, p_edition text, p_change_reason text) to service_role;

grant execute on function cms_private.build_public_snapshot() to service_role;
