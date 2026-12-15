import { withSupabase } from "npm:@supabase/server@1.10.0";

type HandlerContext = {
  supabaseAdmin: {
    rpc: (name: string, args?: Record<string, unknown>) => Promise<{
      data: unknown;
      error: { code?: string; message?: string } | null;
    }>;
  };
  jwtClaims?: { sub?: string };
  userClaims?: { id?: string };
};

const json = (body: unknown, status = 200) =>
  Response.json(body, {
    status,
    headers: { "Cache-Control": "no-store" },
  });

function asString(value: unknown, max = 4000): string | null {
  if (typeof value !== "string") return null;
  const trimmed = value.trim();
  return trimmed.length > 0 && trimmed.length <= max ? trimmed : null;
}

function asNullableString(value: unknown, max = 4000): string | null {
  if (value === null || value === undefined || value === "") return null;
  return asString(value, max);
}

function asStringArray(value: unknown, maxItems = 30): string[] {
  if (!Array.isArray(value)) return [];
  return value
    .filter((item): item is string => typeof item === "string")
    .map((item) => item.trim())
    .filter((item) => item.length > 0 && item.length <= 120)
    .slice(0, maxItems);
}

function asObject(value: unknown): Record<string, unknown> {
  return value !== null && typeof value === "object" && !Array.isArray(value)
    ? value as Record<string, unknown>
    : {};
}

function errorStatus(code?: string): number {
  if (code === "42501") return 403;
  if (code === "P0002") return 404;
  if (code === "22023" || code === "23505" || code === "23503" || code === "22P02") return 400;
  return 500;
}

const securedHandler = withSupabase(
  { auth: "user" },
  async (request: Request, context: HandlerContext) => {
    const actorId = context.userClaims?.id ?? context.jwtClaims?.sub;
    if (!actorId) return json({ error: "Authenticated user identity was not supplied." }, 401);

    const admin = context.supabaseAdmin;
    const url = new URL(request.url);
    const rawSegments = url.pathname.split("/").filter(Boolean);
    const functionIndex = rawSegments.lastIndexOf("cms-api");
    const segments = functionIndex >= 0
      ? rawSegments.slice(functionIndex + 1)
      : rawSegments[0] === "functions" ? rawSegments.slice(3) : rawSegments;
    const method = request.method.toUpperCase();

    async function rpc(name: string, args: Record<string, unknown>) {
      const { data, error } = await admin.rpc(name, args);
      if (error) {
        const status = errorStatus(error.code);
        return json(
          {
            error: status === 500 ? "The CMS operation could not be completed." : error.message,
            code: error.code ?? "CMS_ERROR",
          },
          status,
        );
      }
      return json({ data });
    }

    async function readBody(): Promise<Record<string, unknown> | Response> {
      const declared = Number(request.headers.get("content-length") ?? "0");
      if (declared > 64 * 1024) return json({ error: "Request body is too large." }, 413);
      const raw = await request.text();
      if (raw.length > 64 * 1024) return json({ error: "Request body is too large." }, 413);
      if (!raw) return {};
      try {
        return asObject(JSON.parse(raw));
      } catch {
        return json({ error: "Request body must be valid JSON." }, 400);
      }
    }

    if (method === "GET" && segments.length === 1 && segments[0] === "me") {
      return rpc("cms_api_me", { p_actor_id: actorId });
    }

    if (method === "POST" && segments.length === 1 && segments[0] === "onboard") {
      const body = await readBody();
      if (body instanceof Response) return body;
      const displayName = asNullableString(body.displayName, 120);
      return rpc("cms_api_register_self", {
        p_actor_id: actorId,
        p_display_name: displayName,
      });
    }

    if (method === "POST" && segments.length === 1 && segments[0] === "bootstrap-admin") {
      const body = await readBody();
      if (body instanceof Response) return body;
      const token = asString(body.token, 64);
      if (!token) return json({ error: "The one-time first-admin code is required." }, 400);
      return rpc("cms_api_claim_first_admin", { p_actor_id: actorId, p_token: token });
    }

    if (method === "GET" && segments.length === 1 && segments[0] === "dashboard") {
      return rpc("cms_api_dashboard", { p_actor_id: actorId });
    }

    if (method === "GET" && segments.length === 1 && segments[0] === "reviews") {
      const reviewKind = asNullableString(url.searchParams.get("kind"), 30);
      return rpc("cms_api_list_reviews", { p_actor_id: actorId, p_review_kind: reviewKind });
    }

    if (method === "GET" && segments.length === 1 && segments[0] === "content") {
      const status = asNullableString(url.searchParams.get("status"), 40);
      const limit = Math.min(100, Math.max(1, Number(url.searchParams.get("limit") ?? 50) || 50));
      const offset = Math.max(0, Number(url.searchParams.get("offset") ?? 0) || 0);
      return rpc("cms_api_list_content", {
        p_actor_id: actorId, p_status: status, p_limit: limit, p_offset: offset,
      });
    }

    if (method === "POST" && segments.length === 3 && segments[0] === "content" && segments[2] === "update") {
      const body = await readBody();
      if (body instanceof Response) return body;
      const title = asString(body.title, 500);
      const changeReason = asString(body.changeReason, 1000);
      if (!title || !changeReason) return json({ error: "title and changeReason are required." }, 400);
      return rpc("cms_api_save_draft", {
        p_actor_id: actorId,
        p_content_id: segments[1],
        p_title: title,
        p_summary: asNullableString(body.summary, 4000) ?? "",
        p_body: asObject(body.body),
        p_issuer_name: asNullableString(body.issuerName, 300),
        p_document_number: asNullableString(body.documentNumber, 200),
        p_issue_date: asNullableString(body.issueDate, 20),
        p_effective_from: asNullableString(body.effectiveFrom, 20),
        p_effective_until: asNullableString(body.effectiveUntil, 20),
        p_deadline: asNullableString(body.deadline, 20),
        p_applicability_status: asString(body.applicabilityStatus, 40),
        p_applicability_summary: asNullableString(body.applicabilitySummary, 2000) ?? "",
        p_validity_status: asString(body.validityStatus, 40),
        p_urgency: asString(body.urgency, 30) ?? "normal",
        p_last_verified_at: asNullableString(body.lastVerifiedAt, 40),
        p_hindi_explanation: asObject(body.hindiExplanation),
        p_change_reason: changeReason,
      });
    }

    if (method === "POST" && segments.length === 1 && segments[0] === "content") {
      const body = await readBody();
      if (body instanceof Response) return body;
      const slug = asString(body.slug, 100);
      const kind = asString(body.contentKind, 30);
      const title = asString(body.title, 500);
      const summary = asNullableString(body.summary, 4000) ?? "";
      const changeReason = asString(body.changeReason, 1000);
      const bodyJson = asObject(body.body);
      const categoryKey = asNullableString(body.categoryKey, 80);
      if (!slug || !kind || !title || !changeReason) {
        return json({ error: "slug, contentKind, title and changeReason are required." }, 400);
      }
      return rpc("cms_api_create_draft", {
        p_actor_id: actorId, p_slug: slug, p_content_kind: kind,
        p_category_key: categoryKey, p_title: title, p_summary: summary,
        p_body: bodyJson, p_change_reason: changeReason,
      });
    }

    if (method === "GET" && segments.length === 1 && segments[0] === "sources") {
      const limit = Math.min(100, Math.max(1, Number(url.searchParams.get("limit") ?? 50) || 50));
      const offset = Math.max(0, Number(url.searchParams.get("offset") ?? 0) || 0);
      return rpc("cms_api_list_sources", { p_actor_id: actorId, p_limit: limit, p_offset: offset });
    }

    if (method === "POST" && segments.length === 1 && segments[0] === "sources") {
      const body = await readBody();
      if (body instanceof Response) return body;
      const name = asString(body.name, 300);
      const sourceUrl = asString(body.sourceUrl, 2000);
      const canonicalHost = asString(body.canonicalHost, 255);
      const sourceClass = asString(body.sourceClass, 40);
      const endpointKind = asString(body.endpointKind, 40);
      const endpointStatus = asString(body.endpointStatus, 50);
      const monitoringMode = asString(body.monitoringMode, 30);
      if (!name || !sourceUrl || !canonicalHost || !sourceClass || !endpointKind || !endpointStatus || !monitoringMode) {
        return json({ error: "Required source registry fields are missing." }, 400);
      }
      return rpc("cms_api_create_source_v2", {
        p_actor_id: actorId,
        p_name: name,
        p_source_url: sourceUrl,
        p_canonical_host: canonicalHost,
        p_source_class: sourceClass,
        p_authority_id: asNullableString(body.authorityId, 80),
        p_authority_evidence_url: asNullableString(body.authorityEvidenceUrl, 2000),
        p_endpoint_kind: endpointKind,
        p_endpoint_status: endpointStatus,
        p_category_coverage: asStringArray(body.categoryCoverage),
        p_monitoring_mode: monitoringMode,
        p_review_note: asNullableString(body.reviewNote, 4000),
      });
    }

    if (method === "GET" && segments.length === 1 && segments[0] === "authorities") {
      return rpc("cms_api_list_authorities", { p_actor_id: actorId });
    }

    if (method === "POST" && segments.length === 1 && segments[0] === "authorities") {
      const body = await readBody();
      if (body instanceof Response) return body;
      const authorityKey = asString(body.authorityKey, 100);
      const name = asString(body.name, 300);
      const website = asString(body.canonicalWebsite, 2000);
      const evidence = asString(body.evidenceUrl, 2000);
      if (!authorityKey || !name || !website || !evidence) {
        return json({ error: "Authority key, name, canonical website and evidence URL are required." }, 400);
      }
      return rpc("cms_api_create_authority", {
        p_actor_id: actorId, p_authority_key: authorityKey,
        p_name: name, p_short_name: asNullableString(body.shortName, 100),
        p_canonical_website: website, p_evidence_url: evidence,
      });
    }

    if (method === "POST" && segments.length === 3 && segments[0] === "content" && segments[2] === "submit") {
      return rpc("cms_api_submit_for_review", { p_actor_id: actorId, p_content_id: segments[1] });
    }

    if (method === "GET" && segments.length === 1 && segments[0] === "resources") {
      return rpc("cms_api_list_resources", { p_actor_id: actorId });
    }

    if (method === "GET" && segments.length === 1 && segments[0] === "resource-reviews") {
      const reviewKind = asNullableString(url.searchParams.get("kind"), 30);
      return rpc("cms_api_list_resource_reviews", { p_actor_id: actorId, p_review_kind: reviewKind });
    }

    if (method === "POST" && segments.length === 1 && segments[0] === "resources") {
      const body = await readBody();
      if (body instanceof Response) return body;
      const slug = asString(body.slug, 100);
      const title = asString(body.title, 500);
      const sourceId = asString(body.sourceId, 80);
      const sourceUrl = asString(body.sourceUrl, 2000);
      const resourceType = asString(body.resourceType, 100);
      const language = asString(body.language, 40);
      const publisher = asString(body.authorOrPublisher, 300);
      const changeReason = asString(body.changeReason, 1000);
      if (!slug || !title || !sourceId || !sourceUrl || !resourceType || !language || !publisher || !changeReason) {
        return json({ error: "Required resource details are missing." }, 400);
      }
      return rpc("cms_api_create_resource_draft", {
        p_actor_id: actorId,
        p_slug: slug,
        p_title: title,
        p_description: asNullableString(body.description, 4000) ?? "",
        p_source_id: sourceId,
        p_source_url: sourceUrl,
        p_class_level: asNullableString(body.classLevel, 80),
        p_subject: asNullableString(body.subject, 120),
        p_resource_type: resourceType,
        p_language: language,
        p_author_or_publisher: publisher,
        p_rights_status: asString(body.rightsStatus, 50) ?? "unknown",
        p_rights_evidence_url: asNullableString(body.rightsEvidenceUrl, 2000),
        p_can_download: body.canDownload === true,
        p_download_url: asNullableString(body.downloadUrl, 2000),
        p_file_format: asNullableString(body.fileFormat, 40),
        p_file_size_bytes: typeof body.fileSizeBytes === "number" ? Math.max(0, Math.floor(body.fileSizeBytes)) : null,
        p_edition: asNullableString(body.edition, 100),
        p_change_reason: changeReason,
      });
    }

    if (method === "POST" && segments.length === 3 && segments[0] === "resources" && segments[2] === "update") {
      const body = await readBody();
      if (body instanceof Response) return body;
      const title = asString(body.title, 500);
      const sourceId = asString(body.sourceId, 80);
      const sourceUrl = asString(body.sourceUrl, 2000);
      const resourceType = asString(body.resourceType, 100);
      const language = asString(body.language, 40);
      const publisher = asString(body.authorOrPublisher, 300);
      const changeReason = asString(body.changeReason, 1000);
      if (!title || !sourceId || !sourceUrl || !resourceType || !language || !publisher || !changeReason) {
        return json({ error: "Required resource details are missing." }, 400);
      }
      return rpc("cms_api_save_resource_draft", {
        p_actor_id: actorId,
        p_resource_id: segments[1],
        p_title: title,
        p_description: asNullableString(body.description, 4000) ?? "",
        p_source_id: sourceId,
        p_source_url: sourceUrl,
        p_class_level: asNullableString(body.classLevel, 80),
        p_subject: asNullableString(body.subject, 120),
        p_resource_type: resourceType,
        p_language: language,
        p_author_or_publisher: publisher,
        p_rights_status: asString(body.rightsStatus, 50) ?? "unknown",
        p_rights_evidence_url: asNullableString(body.rightsEvidenceUrl, 2000),
        p_can_download: body.canDownload === true,
        p_download_url: asNullableString(body.downloadUrl, 2000),
        p_file_format: asNullableString(body.fileFormat, 40),
        p_file_size_bytes: typeof body.fileSizeBytes === "number" ? Math.max(0, Math.floor(body.fileSizeBytes)) : null,
        p_edition: asNullableString(body.edition, 100),
        p_change_reason: changeReason,
      });
    }

    if (method === "POST" && segments.length === 3 && segments[0] === "resources" && segments[2] === "submit") {
      return rpc("cms_api_submit_resource_for_review", { p_actor_id: actorId, p_resource_id: segments[1] });
    }

    if (method === "POST" && segments.length === 3 && segments[0] === "resources" && segments[2] === "publish") {
      return rpc("cms_api_publish_resource", { p_actor_id: actorId, p_resource_id: segments[1] });
    }

    if (method === "POST" && segments.length === 3 && segments[0] === "resource-reviews" && segments[2] === "decision") {
      const body = await readBody();
      if (body instanceof Response) return body;
      return rpc("cms_api_decide_resource_review", {
        p_actor_id: actorId,
        p_task_id: segments[1],
        p_decision: asString(body.decision, 40),
        p_note: asNullableString(body.note, 4000),
      });
    }

    if (method === "GET" && segments.length === 1 && segments[0] === "documents") {
      const limit = Math.min(100, Math.max(1, Number(url.searchParams.get("limit") ?? 50) || 50));
      const offset = Math.max(0, Number(url.searchParams.get("offset") ?? 0) || 0);
      return rpc("cms_api_list_documents", { p_actor_id: actorId, p_limit: limit, p_offset: offset });
    }

    if (method === "POST" && segments.length === 1 && segments[0] === "documents") {
      const body = await readBody();
      if (body instanceof Response) return body;
      const title = asString(body.title, 500);
      const issuerName = asString(body.issuerName, 300);
      const originalUrl = asString(body.originalUrl, 2000);
      if (!title || !issuerName || !originalUrl) {
        return json({ error: "Document title, issuer and original URL are required." }, 400);
      }
      return rpc("cms_api_create_document", {
        p_actor_id: actorId, p_title: title, p_issuer_name: issuerName,
        p_original_url: originalUrl,
        p_authority_id: asNullableString(body.authorityId, 80),
        p_source_id: asNullableString(body.sourceId, 80),
        p_document_number: asNullableString(body.documentNumber, 200),
        p_issue_date: asNullableString(body.issueDate, 20),
        p_effective_date: asNullableString(body.effectiveDate, 20),
        p_deadline: asNullableString(body.deadline, 20),
        p_original_language: asNullableString(body.originalLanguage, 20) ?? "hi",
        p_checksum_sha256: asNullableString(body.checksumSha256, 64),
        p_notes: asNullableString(body.notes, 4000),
      });
    }

    if (method === "GET" && segments.length === 1 && segments[0] === "users") {
      const limit = Math.min(200, Math.max(1, Number(url.searchParams.get("limit") ?? 100) || 100));
      const offset = Math.max(0, Number(url.searchParams.get("offset") ?? 0) || 0);
      return rpc("cms_api_list_users", { p_actor_id: actorId, p_limit: limit, p_offset: offset });
    }

    if (method === "POST" && segments.length === 3 && segments[0] === "sources" && segments[2] === "verify") {
      const body = await readBody();
      if (body instanceof Response) return body;
      return rpc("cms_api_verify_source", {
        p_actor_id: actorId, p_source_id: segments[1],
        p_verification_status: asString(body.verificationStatus, 30),
        p_evidence_url: asNullableString(body.evidenceUrl, 2000),
        p_live_listing_verified: body.liveListingVerified === true,
        p_notes: asNullableString(body.notes, 4000),
      });
    }

    if (method === "POST" && segments.length === 3 && segments[0] === "authorities" && segments[2] === "identity") {
      const body = await readBody();
      if (body instanceof Response) return body;
      return rpc("cms_api_update_authority_identity", {
        p_actor_id: actorId, p_authority_id: segments[1],
        p_identity_status: asString(body.identityStatus, 40),
        p_evidence_url: asNullableString(body.evidenceUrl, 2000),
        p_notes: asNullableString(body.notes, 4000),
      });
    }

    if (method === "POST" && segments.length === 3 && segments[0] === "documents" && segments[2] === "verify") {
      const body = await readBody();
      if (body instanceof Response) return body;
      return rpc("cms_api_verify_document", {
        p_actor_id: actorId, p_document_id: segments[1],
        p_verification_status: asString(body.verificationStatus, 30),
        p_evidence_url: asNullableString(body.evidenceUrl, 2000),
        p_notes: asNullableString(body.notes, 4000),
      });
    }

    if (method === "POST" && segments.length === 3 && segments[0] === "content" && segments[2] === "sources") {
      const body = await readBody();
      if (body instanceof Response) return body;
      const versionId = asString(body.contentVersionId, 80);
      const sourceId = asString(body.sourceId, 80);
      if (!versionId || !sourceId) return json({ error: "contentVersionId and sourceId are required." }, 400);
      return rpc("cms_api_attach_source", {
        p_actor_id: actorId, p_content_version_id: versionId, p_source_id: sourceId,
        p_evidence_note: asNullableString(body.evidenceNote, 2000), p_primary: body.primary === true,
      });
    }

    if (method === "POST" && segments.length === 3 && segments[0] === "content" && segments[2] === "documents") {
      const body = await readBody();
      if (body instanceof Response) return body;
      const versionId = asString(body.contentVersionId, 80);
      const documentId = asString(body.documentId, 80);
      if (!versionId || !documentId) return json({ error: "contentVersionId and documentId are required." }, 400);
      return rpc("cms_api_attach_document", {
        p_actor_id: actorId, p_content_version_id: versionId,
        p_document_id: documentId, p_primary: body.primary === true,
      });
    }

    

    if (method === "POST" && segments.length === 3 && segments[0] === "content" && segments[2] === "publish") {
      return rpc("cms_api_publish", {
        p_actor_id: actorId, p_content_id: segments[1],
      });
    }

    if (method === "POST" && segments.length === 3 && segments[0] === "reviews" && segments[2] === "decision") {
      const body = await readBody();
      if (body instanceof Response) return body;
      return rpc("cms_api_decide_review", {
        p_actor_id: actorId, p_task_id: segments[1],
        p_decision: asString(body.decision, 40),
        p_note: asNullableString(body.note, 4000),
      });
    }

    if (method === "POST" && segments.length === 3 && segments[0] === "users" && segments[2] === "roles") {
      const body = await readBody();
      if (body instanceof Response) return body;
      const roleKey = asString(body.roleKey, 40);
      if (!roleKey) return json({ error: "roleKey is required." }, 400);
      return rpc("cms_api_assign_role", {
        p_actor_id: actorId, p_target_user_id: segments[1],
        p_role_key: roleKey, p_note: asNullableString(body.note, 1000),
      });
    }

    if (method === "POST" && segments.length === 3 && segments[0] === "roles" && segments[2] === "revoke") {
      const body = await readBody();
      if (body instanceof Response) return body;
      return rpc("cms_api_revoke_role", {
        p_actor_id: actorId, p_assignment_id: segments[1],
        p_note: asNullableString(body.note, 1000),
      });
    }

    return json({ error: "CMS route not found." }, 404);
  },
);

const allowedOrigins = new Set([
  "http://localhost:3000",
  "https://shikshavaani-preview.gauravtripathi-chh.workers.dev",
]);

function corsHeaders(origin: string | null): Headers {
  const headers = new Headers({
    "Vary": "Origin",
    "Access-Control-Allow-Methods": "GET, POST, OPTIONS",
    "Access-Control-Allow-Headers": "authorization, apikey, content-type, x-client-info",
    "Access-Control-Max-Age": "86400",
  });
  if (origin && allowedOrigins.has(origin)) {
    headers.set("Access-Control-Allow-Origin", origin);
  }
  return headers;
}

export default {
  async fetch(request: Request) {
    const origin = request.headers.get("origin");
    if (origin && !allowedOrigins.has(origin)) {
      return json({ error: "Origin is not allowed." }, 403);
    }
    if (request.method.toUpperCase() === "OPTIONS") {
      return new Response(null, { status: 204, headers: corsHeaders(origin) });
    }
    const response = await securedHandler(request);
    const headers = new Headers(response.headers);
    corsHeaders(origin).forEach((value, key) => headers.set(key, value));
    return new Response(response.body, {
      status: response.status,
      statusText: response.statusText,
      headers,
    });
  },
};
