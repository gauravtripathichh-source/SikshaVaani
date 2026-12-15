"use client";

import Link from "next/link";
import { useCallback, useEffect, useMemo, useState } from "react";
import type { FormEvent } from "react";
import {
  acceptEmailVerificationRedirect,
  CmsApiError,
  cmsApi,
  CmsSession,
  getStoredSession,
  signIn,
  signOut,
  signUp,
} from "../../lib/cms-client";

type CmsProfile = {
  user_id: string;
  display_name?: string;
  roles: string[];
  permissions: string[];
};

type Source = {
  id: string;
  source_key?: string;
  name: string;
  source_url: string;
  canonical_host: string;
  source_class: string;
  verification_status: string;
  authority_identity_status: string;
  endpoint_kind: string;
  endpoint_status: string;
  monitoring_mode: string;
  monitoring_enabled: boolean;
  authority_name?: string;
};

type Authority = { id: string; name: string; authority_key: string; authority_identity_status: string; canonical_website?: string };
type DocumentRecord = {
  id: string; title: string; issuer_name: string; document_number?: string;
  original_url: string; issue_date?: string; verification_status: string;
  source_name?: string; source_verification_status?: string;
};
type ResourceRecord = {
  id: string; slug: string; status: string; current_version_id: string;
  title?: string; description?: string; source_id?: string; source_url?: string;
  source_name?: string; resource_type?: string; class_level?: string; subject?: string;
  language?: string; author_or_publisher?: string; rights_status?: string;
  rights_evidence_url?: string; can_download?: boolean; download_url?: string;
  file_format?: string; registered_source_status?: string;
};
type ResourceReviewTask = {
  task_id: string; resource_id: string; resource_version_id: string;
  review_kind: string; slug: string; title: string; description: string;
  resource_type: string; subject?: string; source_name?: string; rights_status: string;
  can_download: boolean;
};
type ContentRecord = {
  id: string; slug: string; title?: string; summary?: string; content_kind: string;
  status: string; primary_category_key?: string; issuer_name?: string; issue_date?: string; updated_at: string;
  current_version_id: string; created_by?: string; body?: Record<string, unknown>;
  document_number?: string; effective_from?: string; deadline?: string;
  last_verified_at?: string; applicability_status?: string; applicability_summary?: string;
  validity_status?: string; urgency?: string;
  hindi_explanation?: { summary?: string; keyPoints?: string[]; requiredActions?: string[]; cautions?: string[] };
  source_ids?: string[]; document_ids?: string[];
};
type ReviewTask = {
  task_id: string; content_id: string; content_version_id: string; review_kind: string;
  slug: string; title: string; summary: string; issuer_name?: string; issue_date?: string;
  applicability_status: string; applicability_summary: string;
};
type CmsUser = {
  user_id: string; display_name?: string; active: boolean;
  role_assignments: { assignment_id: string; role_key: string; assigned_at: string }[];
};
type DashboardData = {
  content: Record<string, number>;
  pending_reviews: Record<string, number>;
  sources: { total: number; verified: number; pending: number; monitoring_enabled: number };
  open_corrections: number;
};

const roleLabels: Record<string, string> = {
  contributor: "सामग्री योगदानकर्ता",
  editor: "संपादक",
  subject_reviewer: "विषय विशेषज्ञ समीक्षक",
  publisher: "प्रकाशक",
  administrator: "प्रशासक",
};
const statusLabels: Record<string, string> = {
  draft: "ड्राफ्ट",
  in_review: "समीक्षा में",
  changes_requested: "सुधार अपेक्षित",
  approved: "स्वीकृत",
  published: "प्रकाशित",
  superseded: "नए आदेश से प्रतिस्थापित",
  archived: "अभिलेख में",
  pending: "लंबित",
  verified: "सत्यापित",
  unverified: "असत्यापित",
  failed: "सत्यापन विफल",
  current: "वर्तमान",
  stale_listing: "पुरानी सूची",
  freshness_conflict: "ताज़गी में विरोध",
  live_access_not_confirmed: "लाइव जाँच शेष",
  login_gated: "लॉगिन आवश्यक",
  usable_public_listing: "उपयोग योग्य सार्वजनिक सूची",
};
const categories = [
  ["department-orders", "विभागीय आदेश एवं परिपत्र"],
  ["important-notices", "महत्त्वपूर्ण सूचनाएँ"],
  ["digital-systems", "डिजिटल पोर्टल अपडेट"],
  ["teacher-service-rules", "शिक्षक सेवा नियम"],
  ["salary-finance-tax", "वेतन, वित्त एवं आयकर"],
  ["academic-exams", "शैक्षणिक एवं परीक्षा सूचनाएँ"],
  ["learning-resources", "अध्ययन एवं शिक्षण संसाधन"],
] as const;

function messageOf(error: unknown): string {
  return error instanceof Error ? error.message : "कार्य पूरा नहीं हो सका। कृपया पुनः प्रयास करें।";
}
function can(profile: CmsProfile | null, permission: string): boolean {
  return Boolean(profile?.permissions.includes(permission));
}
function statusLabel(status?: string): string {
  return statusLabels[status ?? ""] ?? status ?? "—";
}

export default function CmsPage() {
  const [ready, setReady] = useState(false);
  const [session, setSession] = useState<CmsSession | null>(null);
  const [profile, setProfile] = useState<CmsProfile | null>(null);
  const [pendingAccess, setPendingAccess] = useState(false);
  const [authMode, setAuthMode] = useState<"signin" | "signup">("signin");
  const [email, setEmail] = useState("");
  const [password, setPassword] = useState("");
  const [displayName, setDisplayName] = useState("");
  const [bootstrapCode, setBootstrapCode] = useState("");
  const [busy, setBusy] = useState(false);
  const [notice, setNotice] = useState("");
  const [error, setError] = useState("");
  const [tab, setTab] = useState("dashboard");
  const [selectedContentId, setSelectedContentId] = useState("");
  const [identityAuthorityId, setIdentityAuthorityId] = useState("");
  const [identityEvidence, setIdentityEvidence] = useState("");
  const [identityStatus, setIdentityStatus] = useState("verified");

  const [dashboard, setDashboard] = useState<DashboardData | null>(null);
  const [contentItems, setContentItems] = useState<ContentRecord[]>([]);
  const [sources, setSources] = useState<Source[]>([]);
  const [authorities, setAuthorities] = useState<Authority[]>([]);
  const [documents, setDocuments] = useState<DocumentRecord[]>([]);
  const [resources, setResources] = useState<ResourceRecord[]>([]);
  const [resourceReviews, setResourceReviews] = useState<ResourceReviewTask[]>([]);
  const [reviews, setReviews] = useState<ReviewTask[]>([]);
  const [users, setUsers] = useState<CmsUser[]>([]);

  const [sourceName, setSourceName] = useState("");
  const [sourceUrl, setSourceUrl] = useState("");
  const [sourceClass, setSourceClass] = useState("primary_official");
  const [sourceAuthority, setSourceAuthority] = useState("");
  const [sourceEndpointKind, setSourceEndpointKind] = useState("public_listing");
  const [sourceEndpointStatus, setSourceEndpointStatus] = useState("live_access_not_confirmed");
  const [sourceCategory, setSourceCategory] = useState("department-orders");
  const [verifySourceId, setVerifySourceId] = useState("");
  const [verifyEvidence, setVerifyEvidence] = useState("");
  const [liveListingVerified, setLiveListingVerified] = useState(false);

  const [documentTitle, setDocumentTitle] = useState("");
  const [documentIssuer, setDocumentIssuer] = useState("");
  const [documentUrl, setDocumentUrl] = useState("");
  const [documentSource, setDocumentSource] = useState("");
  const [documentNumber, setDocumentNumber] = useState("");
  const [documentDate, setDocumentDate] = useState("");
  const [verifyDocumentId, setVerifyDocumentId] = useState("");
  const [documentEvidence, setDocumentEvidence] = useState("");

  const [draftTitle, setDraftTitle] = useState("");
  const [draftSlug, setDraftSlug] = useState("");
  const [draftKind, setDraftKind] = useState("order");
  const [draftCategory, setDraftCategory] = useState("department-orders");
  const [draftSummary, setDraftSummary] = useState("");
  const [draftIssuer, setDraftIssuer] = useState("");
  const [draftNumber, setDraftNumber] = useState("");
  const [draftIssueDate, setDraftIssueDate] = useState("");
  const [draftEffectiveDate, setDraftEffectiveDate] = useState("");
  const [draftDeadline, setDraftDeadline] = useState("");
  const [draftVerifiedAt, setDraftVerifiedAt] = useState("");
  const [draftApplicability, setDraftApplicability] = useState("applicable");
  const [draftApplicabilityText, setDraftApplicabilityText] = useState("");
  const [draftValidity, setDraftValidity] = useState("current");
  const [draftUrgency, setDraftUrgency] = useState("normal");
  const [draftHindiSummary, setDraftHindiSummary] = useState("");
  const [draftKeyPoints, setDraftKeyPoints] = useState("");
  const [draftActions, setDraftActions] = useState("");
  const [draftCautions, setDraftCautions] = useState("");
  const [draftSourceId, setDraftSourceId] = useState("");
  const [draftDocumentId, setDraftDocumentId] = useState("");
  const [draftChangeReason, setDraftChangeReason] = useState("");

  const [selectedResourceId, setSelectedResourceId] = useState("");
  const [resourceTitle, setResourceTitle] = useState("");
  const [resourceSlug, setResourceSlug] = useState("");
  const [resourceDescription, setResourceDescription] = useState("");
  const [resourceType, setResourceType] = useState("अध्ययन सामग्री");
  const [resourceClass, setResourceClass] = useState("");
  const [resourceSubject, setResourceSubject] = useState("");
  const [resourceLanguage, setResourceLanguage] = useState("हिंदी");
  const [resourcePublisher, setResourcePublisher] = useState("");
  const [resourceSourceId, setResourceSourceId] = useState("");
  const [resourceSourceUrl, setResourceSourceUrl] = useState("");
  const [resourceRights, setResourceRights] = useState("unknown");
  const [resourceRightsEvidence, setResourceRightsEvidence] = useState("");
  const [resourceCanDownload, setResourceCanDownload] = useState(false);
  const [resourceDownloadUrl, setResourceDownloadUrl] = useState("");
  const [resourceFileFormat, setResourceFileFormat] = useState("");
  const [resourceEdition, setResourceEdition] = useState("");
  const [resourceChangeReason, setResourceChangeReason] = useState("");

  const [targetUserId, setTargetUserId] = useState("");
  const [targetRole, setTargetRole] = useState("contributor");

  const tabs = useMemo(() => {
    const list = [{ key: "dashboard", label: "डैशबोर्ड", allowed: can(profile, "cms.read") }];
    if (can(profile, "cms.read")) list.push({ key: "content", label: "सामग्री", allowed: true });
    if (can(profile, "source.read")) list.push({ key: "sources", label: "स्रोत रजिस्ट्री", allowed: true });
    if (can(profile, "document.read")) list.push({ key: "documents", label: "दस्तावेज़", allowed: true });
    if (can(profile, "resource.read")) list.push({ key: "resources", label: "संसाधन", allowed: true });
    if (can(profile, "review.editorial") || can(profile, "review.subject") || can(profile, "content.publish"))
      list.push({ key: "reviews", label: "समीक्षा", allowed: true });
    if (can(profile, "users.manage")) list.push({ key: "users", label: "उपयोगकर्ता एवं भूमिकाएँ", allowed: true });
    return list.filter((item) => item.allowed);
  }, [profile]);

  const loadWorkspace = useCallback(async (currentProfile: CmsProfile | null) => {
    const results = await Promise.allSettled([
      cmsApi<DashboardData>("dashboard"),
      cmsApi<{ items: ContentRecord[] }>("content"),
      cmsApi<{ items: Source[] }>("sources"),
      cmsApi<{ items: Authority[] }>("authorities"),
      cmsApi<{ items: DocumentRecord[] }>("documents"),
      cmsApi<{ items: ResourceRecord[] }>("resources"),
      cmsApi<{ items: ResourceReviewTask[] }>("resource-reviews"),
      cmsApi<{ items: ReviewTask[] }>("reviews"),
    ]);
    if (results[0].status === "fulfilled") setDashboard(results[0].value);
    if (results[1].status === "fulfilled") setContentItems(results[1].value.items ?? []);
    if (results[2].status === "fulfilled") setSources(results[2].value.items ?? []);
    if (results[3].status === "fulfilled") setAuthorities(results[3].value.items ?? []);
    if (results[4].status === "fulfilled") setDocuments(results[4].value.items ?? []);
    if (results[5].status === "fulfilled") setResources(results[5].value.items ?? []);
    if (results[6].status === "fulfilled") setResourceReviews(results[6].value.items ?? []);
    if (results[7].status === "fulfilled") setReviews(results[7].value.items ?? []);

    if (can(currentProfile, "users.manage")) {
      const userResult = await cmsApi<{ items: CmsUser[] }>("users").catch(() => ({ items: [] }));
      setUsers(userResult.items ?? []);
    }
  }, []);

  const loadIdentity = useCallback(async () => {
    if (!session) return;
    setBusy(true);
    setError("");
    try {
      await cmsApi("onboard", { method: "POST", body: { displayName: session.user.email?.split("@")[0] ?? "" } });
      const me = await cmsApi<CmsProfile>("me");
      setProfile(me);
      setPendingAccess(false);
      await loadWorkspace(me);
    } catch (caught) {
      const status = caught instanceof CmsApiError ? caught.status : 0;
      if (status === 403) {
        setProfile(null);
        setPendingAccess(true);
        setNotice("आपका खाता सुरक्षित रूप से दर्ज है। CMS की भूमिका मिलने या प्रथम प्रशासक कोड का उपयोग होने तक संपादन बंद रहेगा।");
      } else {
        setError(messageOf(caught));
      }
    } finally {
      setBusy(false);
    }
  }, [session, loadWorkspace]);

  useEffect(() => {
    const redirected = acceptEmailVerificationRedirect();
    const stored = redirected ?? getStoredSession();
    setSession(stored);
    setReady(true);
  }, []);

  useEffect(() => {
    if (session) void loadIdentity();
    else {
      setProfile(null);
      setPendingAccess(false);
    }
  }, [session, loadIdentity]);

  useEffect(() => {
    if (tabs.length && !tabs.some((item) => item.key === tab)) setTab(tabs[0].key);
  }, [tabs, tab]);

  async function handleAuth(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    setBusy(true); setError(""); setNotice("");
    try {
      if (authMode === "signin") {
        const next = await signIn(email.trim(), password);
        setSession(next);
        setNotice("साइन-इन सफल। आपके CMS अधिकार जाँचे जा रहे हैं।");
      } else {
        const next = await signUp(email.trim(), password, displayName.trim());
        if (next) {
          setSession(next);
          setNotice("खाता बन गया। CMS भूमिका की जाँच जारी है।");
        } else {
          setNotice("खाता बन गया। अपना ईमेल खोलकर सत्यापन लिंक पूरा करें, फिर इसी पृष्ठ पर साइन-इन करें।");
          setAuthMode("signin");
        }
      }
    } catch (caught) {
      setError(messageOf(caught));
    } finally {
      setBusy(false);
    }
  }

  async function handleBootstrap(event: FormEvent<HTMLFormElement>) {
    event.preventDefault(); setBusy(true); setError(""); setNotice("");
    try {
      await cmsApi("bootstrap-admin", { method: "POST", body: { token: bootstrapCode.trim() } });
      setBootstrapCode("");
      setNotice("पहला प्रशासक खाता सक्रिय हो गया। सुरक्षित CMS डैशबोर्ड खुल रहा है।");
      await loadIdentity();
    } catch (caught) {
      setError(messageOf(caught));
    } finally { setBusy(false); }
  }

  async function handleSignOut() {
    setBusy(true);
    await signOut();
    setSession(null); setProfile(null); setPendingAccess(false);
    setNotice("आप सुरक्षित रूप से साइन-आउट हो गए हैं।");
    setBusy(false);
  }

  function clearDraftForm() {
    setSelectedContentId("");
    setDraftTitle(""); setDraftSlug(""); setDraftSummary(""); setDraftIssuer(""); setDraftNumber("");
    setDraftIssueDate(""); setDraftEffectiveDate(""); setDraftDeadline(""); setDraftVerifiedAt("");
    setDraftApplicability("applicable"); setDraftApplicabilityText(""); setDraftValidity("current");
    setDraftUrgency("normal"); setDraftHindiSummary(""); setDraftKeyPoints(""); setDraftActions("");
    setDraftCautions(""); setDraftChangeReason(""); setDraftSourceId(""); setDraftDocumentId("");
  }

  function editDraft(item: ContentRecord) {
    setSelectedContentId(item.id);
    setDraftTitle(item.title ?? "");
    setDraftSlug(item.slug);
    setDraftKind(item.content_kind);
    setDraftCategory(item.primary_category_key ?? "department-orders");
    setDraftSummary(item.summary ?? "");
    setDraftIssuer(item.issuer_name ?? "");
    setDraftNumber(item.document_number ?? "");
    setDraftIssueDate(item.issue_date ?? "");
    setDraftEffectiveDate(item.effective_from ?? "");
    setDraftDeadline(item.deadline ?? "");
    setDraftVerifiedAt(item.last_verified_at?.slice(0, 10) ?? "");
    setDraftApplicability(item.applicability_status ?? "unknown");
    setDraftApplicabilityText(item.applicability_summary ?? "");
    setDraftValidity(item.validity_status ?? "unknown");
    setDraftUrgency(item.urgency ?? "normal");
    setDraftHindiSummary(item.hindi_explanation?.summary ?? "");
    setDraftKeyPoints((item.hindi_explanation?.keyPoints ?? []).join("\n"));
    setDraftActions((item.hindi_explanation?.requiredActions ?? []).join("\n"));
    setDraftCautions((item.hindi_explanation?.cautions ?? []).join("\n"));
    setDraftSourceId(item.source_ids?.find((id) => sources.some((source) => source.id === id && source.verification_status === "verified" && source.endpoint_status === "usable_public_listing")) ?? "");
    setDraftDocumentId(item.document_ids?.find((id) => documents.some((doc) => doc.id === id && doc.verification_status === "verified")) ?? "");
    setDraftChangeReason("");
    setTab("content");
    window.scrollTo({ top: 0, behavior: "smooth" });
  }

  async function updateAuthorityIdentity(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    if (!identityAuthorityId) return;
    setBusy(true); setError(""); setNotice("");
    try {
      await cmsApi(`authorities/${identityAuthorityId}/identity`, { method: "POST", body: {
        identityStatus, evidenceUrl: identityEvidence,
        notes: "Authority identity checked manually by CMS source manager.",
      }});
      setIdentityAuthorityId(""); setIdentityEvidence("");
      setNotice("प्राधिकरण की पहचान स्थिति अपडेट हो गई।");
      await loadWorkspace(profile);
    } catch (caught) { setError(messageOf(caught)); }
    finally { setBusy(false); }
  }

  async function createSource(event: FormEvent<HTMLFormElement>) {
    event.preventDefault(); setBusy(true); setError(""); setNotice("");
    try {
      const host = new URL(sourceUrl).host;
      await cmsApi("sources", { method: "POST", body: {
        name: sourceName, sourceUrl, canonicalHost: host,
        sourceClass, authorityId: sourceAuthority || null,
        authorityEvidenceUrl: authorities.find((a) => a.id === sourceAuthority)?.canonical_website ?? null,
        endpointKind: sourceEndpointKind, endpointStatus: sourceEndpointStatus,
        categoryCoverage: [sourceCategory], monitoringMode: "manual_only",
        reviewNote: "Initial CMS intake. Human verification required; automated monitoring remains disabled.",
      }});
      setSourceName(""); setSourceUrl(""); setNotice("स्रोत रजिस्ट्री में जोड़ दिया गया। अभी उसकी पुष्टि लंबित है।");
      await loadWorkspace(profile);
    } catch (caught) { setError(messageOf(caught)); }
    finally { setBusy(false); }
  }

  async function verifySource(event: FormEvent<HTMLFormElement>) {
    event.preventDefault(); if (!verifySourceId) return;
    setBusy(true); setError(""); setNotice("");
    try {
      await cmsApi(`sources/${verifySourceId}/verify`, { method: "POST", body: {
        verificationStatus: "verified", evidenceUrl: verifyEvidence,
        liveListingVerified,
        notes: "Manually checked by an authorized CMS source manager.",
      }});
      setVerifySourceId(""); setVerifyEvidence(""); setLiveListingVerified(false);
      setNotice("स्रोत सत्यापन दर्ज हो गया।");
      await loadWorkspace(profile);
    } catch (caught) { setError(messageOf(caught)); }
    finally { setBusy(false); }
  }

  async function createDocument(event: FormEvent<HTMLFormElement>) {
    event.preventDefault(); setBusy(true); setError(""); setNotice("");
    try {
      await cmsApi("documents", { method: "POST", body: {
        title: documentTitle, issuerName: documentIssuer, originalUrl: documentUrl,
        sourceId: documentSource || null, documentNumber: documentNumber || null,
        issueDate: documentDate || null, originalLanguage: "hi",
      }});
      setDocumentTitle(""); setDocumentIssuer(""); setDocumentUrl(""); setDocumentNumber(""); setDocumentDate("");
      setNotice("दस्तावेज़ का रिकॉर्ड बन गया। मूल दस्तावेज़ का सत्यापन अभी बाकी है।");
      await loadWorkspace(profile);
    } catch (caught) { setError(messageOf(caught)); }
    finally { setBusy(false); }
  }

  async function verifyDocument(event: FormEvent<HTMLFormElement>) {
    event.preventDefault(); if (!verifyDocumentId) return;
    setBusy(true); setError(""); setNotice("");
    try {
      await cmsApi(`documents/${verifyDocumentId}/verify`, { method: "POST", body: {
        verificationStatus: "verified", evidenceUrl: documentEvidence,
        notes: "Original document and issue details manually compared against the primary official source.",
      }});
      setVerifyDocumentId(""); setDocumentEvidence("");
      setNotice("दस्तावेज़ सत्यापन दर्ज हो गया।");
      await loadWorkspace(profile);
    } catch (caught) { setError(messageOf(caught)); }
    finally { setBusy(false); }
  }

  function splitLines(value: string): string[] {
    return value.split("\\n").map((item) => item.trim()).filter(Boolean);
  }

  async function createDraft(event: FormEvent<HTMLFormElement>) {
    event.preventDefault(); setBusy(true); setError(""); setNotice("");
    try {
      let contentId = selectedContentId;
      let versionId = contentItems.find((item) => item.id === selectedContentId)?.current_version_id;
      if (!selectedContentId) {
        const created = await cmsApi<{ id: string; version_id: string }>("content", { method: "POST", body: {
          slug: draftSlug.trim(), contentKind: draftKind, categoryKey: draftCategory,
          title: draftTitle.trim(), summary: draftSummary, body: {},
          changeReason: draftChangeReason,
        }});
        contentId = created.id;
        versionId = created.version_id;
      }
      await cmsApi(`content/${contentId}/update`, { method: "POST", body: {
        title: draftTitle.trim(), summary: draftSummary, body: {},
        issuerName: draftIssuer, documentNumber: draftNumber || null,
        issueDate: draftIssueDate || null, effectiveFrom: draftEffectiveDate || null,
        deadline: draftDeadline || null, lastVerifiedAt: draftVerifiedAt || null,
        applicabilityStatus: draftApplicability, applicabilitySummary: draftApplicabilityText,
        validityStatus: draftValidity, urgency: draftUrgency,
        hindiExplanation: {
          summary: draftHindiSummary,
          keyPoints: splitLines(draftKeyPoints),
          requiredActions: splitLines(draftActions),
          cautions: splitLines(draftCautions),
        },
        changeReason: draftChangeReason,
      }});
      if (!versionId) throw new Error("सामग्री संस्करण नहीं मिला। पृष्ठ रीफ़्रेश करें।");
      if (draftSourceId) await cmsApi(`content/${contentId}/sources`, { method: "POST", body: {
        contentVersionId: versionId, sourceId: draftSourceId, primary: true,
      }});
      if (draftDocumentId) await cmsApi(`content/${contentId}/documents`, { method: "POST", body: {
        contentVersionId: versionId, documentId: draftDocumentId, primary: true,
      }});
      setNotice(selectedContentId ? "ड्राफ्ट संशोधित कर सुरक्षित हो गया।" : "ड्राफ्ट सुरक्षित हो गया। यह अभी सार्वजनिक नहीं है; आगे समीक्षा और प्रकाशन आवश्यक है।");
      clearDraftForm();
      await loadWorkspace(profile);
      setTab("content");
    } catch (caught) { setError(messageOf(caught)); }
    finally { setBusy(false); }
  }

  function clearResourceForm() {
    setSelectedResourceId(""); setResourceTitle(""); setResourceSlug(""); setResourceDescription("");
    setResourceClass(""); setResourceSubject(""); setResourcePublisher(""); setResourceSourceId("");
    setResourceSourceUrl(""); setResourceRights("unknown"); setResourceRightsEvidence("");
    setResourceCanDownload(false); setResourceDownloadUrl(""); setResourceFileFormat("");
    setResourceEdition(""); setResourceChangeReason("");
  }

  function editResource(item: ResourceRecord) {
    setSelectedResourceId(item.id);
    setResourceTitle(item.title ?? ""); setResourceSlug(item.slug);
    setResourceDescription(item.description ?? ""); setResourceType(item.resource_type ?? "अध्ययन सामग्री");
    setResourceClass(item.class_level ?? ""); setResourceSubject(item.subject ?? "");
    setResourceLanguage(item.language ?? "हिंदी"); setResourcePublisher(item.author_or_publisher ?? "");
    setResourceSourceId(item.source_id ?? ""); setResourceSourceUrl(item.source_url ?? "");
    setResourceRights(item.rights_status ?? "unknown"); setResourceRightsEvidence(item.rights_evidence_url ?? "");
    setResourceCanDownload(item.can_download === true); setResourceDownloadUrl(item.download_url ?? "");
    setResourceFileFormat(item.file_format ?? ""); setResourceEdition(item.edition ?? "");
    setResourceChangeReason("");
    window.scrollTo({ top: 0, behavior: "smooth" });
  }

  async function createResource(event: FormEvent<HTMLFormElement>) {
    event.preventDefault(); setBusy(true); setError(""); setNotice("");
    try {
      const body = {
        slug: resourceSlug.trim(), title: resourceTitle.trim(), description: resourceDescription,
        sourceId: resourceSourceId, sourceUrl: resourceSourceUrl,
        classLevel: resourceClass || null, subject: resourceSubject || null,
        resourceType, language: resourceLanguage, authorOrPublisher: resourcePublisher,
        rightsStatus: resourceRights, rightsEvidenceUrl: resourceRightsEvidence || null,
        canDownload: resourceCanDownload, downloadUrl: resourceDownloadUrl || null,
        fileFormat: resourceFileFormat || null, edition: resourceEdition || null,
        changeReason: resourceChangeReason,
      };
      if (selectedResourceId) {
        await cmsApi(\`resources/\${selectedResourceId}/update\`, { method: "POST", body });
        setNotice("संसाधन ड्राफ्ट संशोधित कर सुरक्षित हो गया।");
      } else {
        await cmsApi("resources", { method: "POST", body });
        setNotice("संसाधन ड्राफ्ट सुरक्षित हो गया। यह अभी सार्वजनिक नहीं है।");
      }
      clearResourceForm();
      await loadWorkspace(profile);
    } catch (caught) { setError(messageOf(caught)); }
    finally { setBusy(false); }
  }

  async function runResourceAction(id: string, action: "submit" | "publish") {
    setBusy(true); setError(""); setNotice("");
    try {
      await cmsApi(`resources/${id}/${action}`, { method: "POST", body: {} });
      setNotice(action === "submit" ? "संसाधन समीक्षा के लिए भेज दिया गया।" : "संसाधन प्रकाशित हो गया।");
      await loadWorkspace(profile);
    } catch (caught) { setError(messageOf(caught)); }
    finally { setBusy(false); }
  }

  async function decideResourceReview(taskId: string, decision: string) {
    setBusy(true); setError(""); setNotice("");
    try {
      await cmsApi(`resource-reviews/${taskId}/decision`, { method: "POST", body: { decision } });
      setNotice("संसाधन समीक्षा निर्णय दर्ज हो गया।");
      await loadWorkspace(profile);
    } catch (caught) { setError(messageOf(caught)); }
    finally { setBusy(false); }
  }

  async function runContentAction(id: string, action: "submit" | "publish") {
    setBusy(true); setError(""); setNotice("");
    try {
      await cmsApi(`content/${id}/${action}`, { method: "POST", body: {} });
      setNotice(action === "submit" ? "समीक्षा के लिए भेज दिया गया।" : "सामग्री सार्वजनिक कर दी गई।");
      await loadWorkspace(profile);
    } catch (caught) { setError(messageOf(caught)); }
    finally { setBusy(false); }
  }

  async function decideReview(taskId: string, decision: string) {
    setBusy(true); setError(""); setNotice("");
    try {
      await cmsApi(`reviews/${taskId}/decision`, { method: "POST", body: { decision } });
      setNotice("समीक्षा निर्णय दर्ज हो गया।");
      await loadWorkspace(profile);
    } catch (caught) { setError(messageOf(caught)); }
    finally { setBusy(false); }
  }

  async function assignRole(event: FormEvent<HTMLFormElement>) {
    event.preventDefault(); setBusy(true); setError(""); setNotice("");
    try {
      await cmsApi(`users/${targetUserId}/roles`, { method: "POST", body: { roleKey: targetRole } });
      setTargetUserId(""); setNotice("भूमिका सौंप दी गई।");
      await loadWorkspace(profile);
    } catch (caught) { setError(messageOf(caught)); }
    finally { setBusy(false); }
  }

  async function revokeRole(assignmentId: string) {
    setBusy(true); setError(""); setNotice("");
    try {
      await cmsApi(`roles/${assignmentId}/revoke`, { method: "POST", body: { note: "Revoked by CMS administrator." } });
      setNotice("भूमिका वापस ले ली गई।"); await loadWorkspace(profile);
    } catch (caught) { setError(messageOf(caught)); }
    finally { setBusy(false); }
  }

  if (!ready) {
    return <main className="cms-shell"><div className="cms-loading">CMS सुरक्षित रूप से लोड हो रहा है…</div></main>;
  }

  if (!session) {
    return (
      <main className="cms-shell">
        <div className="cms-auth-wrap">
          <Link href="/" className="cms-back-link">← ShikshaVaani मुख्य वेबसाइट</Link>
          <div className="cms-brand"><span className="cms-brand-mark">शि</span><div><strong>ShikshaVaani CMS</strong><span>संपादकीय प्रबंधन क्षेत्र</span></div></div>
          <section className="cms-card cms-auth-card">
            <p className="cms-eyebrow">सुरक्षित प्रवेश</p>
            <h1>{authMode === "signin" ? "अपने CMS खाते में प्रवेश करें" : "CMS खाता बनाएँ"}</h1>
            <p className="cms-muted">यह क्षेत्र केवल अधिकृत संपादकीय टीम के लिए है। खाता बनाने से अपने-आप कोई भूमिका या प्रकाशन अधिकार नहीं मिलता।</p>
            <form onSubmit={handleAuth} className="cms-form">
              {authMode === "signup" && <label>नाम<input value={displayName} onChange={(e) => setDisplayName(e.target.value)} required autoComplete="name" /></label>}
              <label>ईमेल<input type="email" value={email} onChange={(e) => setEmail(e.target.value)} required autoComplete="username" /></label>
              <label>पासवर्ड<input type="password" value={password} onChange={(e) => setPassword(e.target.value)} required minLength={8} autoComplete={authMode === "signin" ? "current-password" : "new-password"} /></label>
              <button className="cms-button cms-button-primary" disabled={busy}>{busy ? "कृपया प्रतीक्षा करें…" : authMode === "signin" ? "साइन-इन करें" : "खाता बनाएँ"}</button>
            </form>
            <button className="cms-text-button" onClick={() => { setAuthMode(authMode === "signin" ? "signup" : "signin"); setError(""); setNotice(""); }}>
              {authMode === "signin" ? "पहली बार हैं? खाता बनाएँ" : "पहले से खाता है? साइन-इन करें"}
            </button>
            <div className="cms-security-note">पासवर्ड Supabase Auth के माध्यम से सत्यापित होता है। वेबसाइट केवल Publishable key और आपकी sign-in session का उपयोग करती है; server secret browser में नहीं भेजा जाता।</div>
          </section>
          {notice && <div className="cms-alert cms-alert-success">{notice}</div>}
          {error && <div className="cms-alert cms-alert-error">{error}</div>}
        </div>
      </main>
    );
  }

  if (pendingAccess || !profile) {
    return (
      <main className="cms-shell">
        <div className="cms-auth-wrap">
          <div className="cms-brand"><span className="cms-brand-mark">शि</span><div><strong>ShikshaVaani CMS</strong><span>खाता सत्यापित</span></div></div>
          <section className="cms-card">
            <p className="cms-eyebrow">भूमिका आवंटन</p>
            <h1>आपका खाता दर्ज हो गया है</h1>
            <p className="cms-muted">सुरक्षा के लिए नए खाते को अपने-आप संपादन या प्रकाशन का अधिकार नहीं मिलता। पहली बार CMS शुरू करने वाले स्वामी को नीचे दिया एकमात्र bootstrap code प्रयोग करना होगा। अन्य सदस्यों को प्रशासक भूमिका सौंपेगा।</p>
            <form onSubmit={handleBootstrap} className="cms-form">
              <label>पहले प्रशासक का एक-बार उपयोग वाला कोड
                <input value={bootstrapCode} onChange={(e) => setBootstrapCode(e.target.value)} minLength={43} maxLength={43} autoComplete="off" placeholder="एक-बार उपयोग वाला कोड" />
              </label>
              <button className="cms-button cms-button-primary" disabled={busy || bootstrapCode.trim().length !== 43}>पहला प्रशासक सक्रिय करें</button>
            </form>
            {notice && <div className="cms-alert cms-alert-success">{notice}</div>}
            {error && <div className="cms-alert cms-alert-error">{error}</div>}
            <div className="cms-security-note">यह कोड केवल पहले प्रशासक के लिए है, एक बार ही चलेगा और 8 जनवरी 2027 के बाद समाप्त हो जाएगा। कोड किसी अन्य व्यक्ति को साझा न करें।</div>
            <button className="cms-text-button" onClick={handleSignOut}>साइन-आउट</button>
          </section>
        </div>
      </main>
    );
  }

  return (
    <main className="cms-shell">
      <header className="cms-topbar">
        <div className="cms-topbar-inner">
          <Link href="/" className="cms-brand"><span className="cms-brand-mark">शि</span><div><strong>ShikshaVaani CMS</strong><span>संपादकीय प्रबंधन</span></div></Link>
          <div className="cms-account"><span>{profile.display_name || session.user.email}</span><small>{profile.roles.map((role) => roleLabels[role] ?? role).join(" · ")}</small><button onClick={handleSignOut} disabled={busy}>साइन-आउट</button></div>
        </div>
      </header>
      <div className="cms-layout">
        <aside className="cms-sidebar">
          <div className="cms-sidebar-label">कार्य क्षेत्र</div>
          {tabs.map((item) => <button key={item.key} className={tab === item.key ? "active" : ""} onClick={() => setTab(item.key)}>{item.label}</button>)}
          <div className="cms-sidebar-footer"><span>सुरक्षित संपादकीय प्रणाली</span><small>सार्वजनिक प्रकाशन केवल स्वीकृति के बाद</small></div>
        </aside>

        <section className="cms-workspace">
          <div className="cms-page-heading">
            <div><p className="cms-eyebrow">ShikshaVaani · कार्यक्षेत्र</p><h1>{tabs.find((item) => item.key === tab)?.label ?? "CMS"}</h1></div>
            <button className="cms-button cms-button-secondary" onClick={() => void loadWorkspace(profile)} disabled={busy}>↻ रीफ़्रेश</button>
          </div>
          {notice && <div className="cms-alert cms-alert-success">{notice}</div>}
          {error && <div className="cms-alert cms-alert-error">{error}</div>}
          {busy && <div className="cms-inline-progress">कार्य चल रहा है…</div>}

          {tab === "dashboard" && (
            <>
              <div className="cms-metric-grid">
                <div className="cms-metric"><span>कुल सामग्री</span><strong>{Object.values(dashboard?.content ?? {}).reduce((a, b) => a + b, 0)}</strong><small>ड्राफ्ट से प्रकाशित तक</small></div>
                <div className="cms-metric"><span>समीक्षा लंबित</span><strong>{reviews.length}</strong><small>स्वतंत्र संपादकीय / विषय समीक्षा</small></div>
                <div className="cms-metric"><span>सत्यापित स्रोत</span><strong>{dashboard?.sources?.verified ?? 0}</strong><small>{dashboard?.sources?.pending ?? 0} स्रोतों की जाँच शेष</small></div>
                <div className="cms-metric"><span>खुले सुधार अनुरोध</span><strong>{dashboard?.open_corrections ?? 0}</strong><small>पाठकों की सूचना</small></div>
              </div>
              <div className="cms-grid-two">
                <section className="cms-card"><h2>सामग्री की स्थिति</h2>{Object.entries(dashboard?.content ?? {}).map(([status, count]) => <div className="cms-count-row" key={status}><span>{statusLabel(status)}</span><strong>{count}</strong></div>)}{!dashboard && <p className="cms-muted">डेटा उपलब्ध नहीं है।</p>}</section>
                <section className="cms-card"><h2>समीक्षा कतार</h2>{Object.entries(dashboard?.pending_reviews ?? {}).map(([kind, count]) => <div className="cms-count-row" key={kind}><span>{kind === "editorial" ? "संपादकीय समीक्षा" : "विषय विशेषज्ञ समीक्षा"}</span><strong>{count}</strong></div>)}{!dashboard && <p className="cms-muted">डेटा उपलब्ध नहीं है।</p>}</section>
              </div>
              <div className="cms-info-banner"><strong>सुरक्षा नियम</strong><span>Admin अपने-आप प्रकाशक नहीं है। किसी सामग्री के प्रकाशन से पहले सत्यापित आधिकारिक स्रोत, मूल दस्तावेज़, हिंदी व्याख्या और दो अलग समीक्षकों की स्वीकृति आवश्यक है।</span></div>
            </>
          )}

          {tab === "content" && (
            <div className="cms-stack">
              {can(profile, "content.create") && (
                <section className="cms-card">
                  <div className="cms-card-heading"><div><h2>{selectedContentId ? "ड्राफ्ट संपादित करें" : "नया सामग्री ड्राफ्ट"}</h2><p>ड्राफ्ट पहले निजी रहेगा। समीक्षा और प्रकाशन अलग चरण हैं।</p></div></div>
                  <form onSubmit={createDraft} className="cms-form cms-form-grid">
                    <label>शीर्षक<input value={draftTitle} onChange={(e) => setDraftTitle(e.target.value)} required /></label>
                    <label>URL slug<input value={draftSlug} onChange={(e) => setDraftSlug(e.target.value.toLowerCase().replace(/[^a-z0-9-]/g, "-"))} required pattern="[a-z0-9]+(?:-[a-z0-9]+)*" /></label>
                    <label>प्रकार<select value={draftKind} onChange={(e) => setDraftKind(e.target.value)}><option value="order">आदेश</option><option value="circular">परिपत्र</option><option value="notice">सूचना</option><option value="announcement">घोषणा</option><option value="guide">मार्गदर्शिका</option></select></label>
                    <label>श्रेणी<select value={draftCategory} onChange={(e) => setDraftCategory(e.target.value)}>{categories.map(([id, label]) => <option key={id} value={id}>{label}</option>)}</select></label>
                    <label className="cms-span-two">संक्षिप्त परिचय<textarea value={draftSummary} onChange={(e) => setDraftSummary(e.target.value)} required rows={2} /></label>
                    <label>जारीकर्ता / विभाग<input value={draftIssuer} onChange={(e) => setDraftIssuer(e.target.value)} required /></label>
                    <label>आदेश क्रमांक<input value={draftNumber} onChange={(e) => setDraftNumber(e.target.value)} /></label>
                    <label>जारी दिनांक<input type="date" value={draftIssueDate} onChange={(e) => setDraftIssueDate(e.target.value)} /></label>
                    <label>प्रभावी दिनांक<input type="date" value={draftEffectiveDate} onChange={(e) => setDraftEffectiveDate(e.target.value)} /></label>
                    <label>अंतिम तिथि<input type="date" value={draftDeadline} onChange={(e) => setDraftDeadline(e.target.value)} /></label>
                    <label>अंतिम सत्यापन दिनांक<input type="date" value={draftVerifiedAt} onChange={(e) => setDraftVerifiedAt(e.target.value)} required /></label>
                    <label>लागू होने की स्थिति<select value={draftApplicability} onChange={(e) => setDraftApplicability(e.target.value)}><option value="applicable">लागू</option><option value="not_applicable">लागू नहीं</option><option value="confirmation_pending">पुष्टि लंबित</option><option value="unknown">अज्ञात</option></select></label>
                    <label>वैधता स्थिति<select value={draftValidity} onChange={(e) => setDraftValidity(e.target.value)}><option value="current">वर्तमान</option><option value="amended">संशोधित</option><option value="superseded">प्रतिस्थापित</option><option value="withdrawn">वापस</option><option value="historical">ऐतिहासिक</option><option value="unknown">अज्ञात</option></select></label>
                    <label>प्राथमिकता<select value={draftUrgency} onChange={(e) => setDraftUrgency(e.target.value)}><option value="normal">सामान्य</option><option value="important">महत्त्वपूर्ण</option><option value="immediate">तत्काल</option></select></label>
                    <label className="cms-span-two">किस पर लागू है? / शर्तें<textarea value={draftApplicabilityText} onChange={(e) => setDraftApplicabilityText(e.target.value)} required rows={2} /></label>
                    <label className="cms-span-two">सरल हिंदी व्याख्या<textarea value={draftHindiSummary} onChange={(e) => setDraftHindiSummary(e.target.value)} required rows={3} /></label>
                    <label>मुख्य बातें (हर पंक्ति अलग)<textarea value={draftKeyPoints} onChange={(e) => setDraftKeyPoints(e.target.value)} required rows={3} /></label>
                    <label>क्या कार्रवाई करें? (हर पंक्ति अलग)<textarea value={draftActions} onChange={(e) => setDraftActions(e.target.value)} rows={3} /></label>
                    <label>सावधानियाँ (हर पंक्ति अलग)<textarea value={draftCautions} onChange={(e) => setDraftCautions(e.target.value)} rows={3} /></label>
                    <label>सत्यापित आधिकारिक स्रोत<select value={draftSourceId} onChange={(e) => setDraftSourceId(e.target.value)}><option value="">बाद में जोड़ें</option>{sources.filter((s) => s.verification_status === "verified" && s.endpoint_status === "usable_public_listing" && s.source_class === "primary_official").map((s) => <option key={s.id} value={s.id}>{s.name}</option>)}</select></label>
                    <label>सत्यापित मूल दस्तावेज़<select value={draftDocumentId} onChange={(e) => setDraftDocumentId(e.target.value)}><option value="">बाद में जोड़ें</option>{documents.filter((d) => d.verification_status === "verified").map((d) => <option key={d.id} value={d.id}>{d.title}</option>)}</select></label>
                    <label className="cms-span-two">इस बदलाव का कारण<input value={draftChangeReason} onChange={(e) => setDraftChangeReason(e.target.value)} required /></label>
                    <div className="cms-span-two cms-form-actions">
                      <button className="cms-button cms-button-primary" disabled={busy}>{selectedContentId ? "परिवर्तन सुरक्षित करें" : "ड्राफ्ट सुरक्षित करें"}</button>
                      {selectedContentId && <button type="button" className="cms-button cms-button-secondary" onClick={clearDraftForm}>संपादन रद्द करें</button>}
                    </div>
                  </form>
                </section>
              )}
              <section className="cms-card">
                <h2>सभी सामग्री</h2>
                {contentItems.length === 0 ? <p className="cms-empty">अभी कोई ड्राफ्ट या प्रकाशित सामग्री नहीं है।</p> : contentItems.map((item) => (
                  <div className="cms-record-row" key={item.id}>
                    <div><strong>{item.title ?? item.slug}</strong><span>{item.issuer_name ?? "जारीकर्ता दर्ज नहीं"} · {item.issue_date ?? "दिनांक नहीं"} · {statusLabel(item.status)}</span><small>{item.slug}</small></div>
                    <div className="cms-record-actions">
                      {(item.status === "draft" || item.status === "changes_requested") &&
                        (can(profile, "content.edit_any") || (can(profile, "content.edit_own") && item.created_by === profile.user_id)) &&
                        <button onClick={() => editDraft(item)} disabled={busy}>संपादित करें</button>}
                      {can(profile, "content.submit") && ["draft", "changes_requested"].includes(item.status) && <button onClick={() => void runContentAction(item.id, "submit")} disabled={busy}>समीक्षा भेजें</button>}
                      {can(profile, "content.publish") && item.status === "approved" && <button className="cms-button-primary" onClick={() => void runContentAction(item.id, "publish")} disabled={busy}>प्रकाशित करें</button>}
                    </div>
                  </div>
                ))}
              </section>
            </div>
          )}

          {tab === "sources" && (
            <div className="cms-stack">
              {can(profile, "source.manage") && <section className="cms-card">
                <h2>नया स्रोत जोड़ें</h2>
                <form onSubmit={createSource} className="cms-form cms-form-grid">
                  <label>स्रोत / पोर्टल का नाम<input value={sourceName} onChange={(e) => setSourceName(e.target.value)} required /></label>
                  <label>URL<input type="url" value={sourceUrl} onChange={(e) => setSourceUrl(e.target.value)} required /></label>
                  <label>संबंधित प्राधिकरण<select value={sourceAuthority} onChange={(e) => setSourceAuthority(e.target.value)}><option value="">चुनें</option>{authorities.map((a) => <option key={a.id} value={a.id}>{a.name}</option>)}</select></label>
                  <label>स्रोत प्रकार<select value={sourceClass} onChange={(e) => setSourceClass(e.target.value)}><option value="primary_official">प्राथमिक आधिकारिक</option><option value="official_discovery">आधिकारिक खोज-स्रोत</option><option value="discovery_only">केवल खोज संकेत</option></select></label>
                  <label>Endpoint प्रकार<select value={sourceEndpointKind} onChange={(e) => setSourceEndpointKind(e.target.value)}><option value="public_listing">सार्वजनिक सूची</option><option value="department_landing">विभागीय होमपेज</option><option value="archive_listing">पुरालेख सूची</option><option value="public_notice_page">सार्वजनिक सूचना पृष्ठ</option><option value="login_portal">लॉगिन पोर्टल</option></select></label>
                  <label>वर्तमान स्थिति<select value={sourceEndpointStatus} onChange={(e) => setSourceEndpointStatus(e.target.value)}><option value="live_access_not_confirmed">लाइव जाँच शेष</option><option value="freshness_conflict">ताज़गी में विरोध</option><option value="stale_listing">पुरानी सूची</option><option value="login_gated">लॉगिन आवश्यक</option></select></label>
                  <label>संबंधित श्रेणी<select value={sourceCategory} onChange={(e) => setSourceCategory(e.target.value)}>{categories.map(([id, label]) => <option key={id} value={id}>{label}</option>)}</select></label>
                  <div className="cms-span-two"><button className="cms-button cms-button-primary" disabled={busy}>स्रोत जोड़ें</button></div>
                </form>
              </section>}
              {can(profile, "source.manage") && <section className="cms-card">
                <h2>प्राधिकरण पहचान सत्यापन</h2>
                <form onSubmit={updateAuthorityIdentity} className="cms-form cms-form-grid">
                  <label>विभाग / प्राधिकरण<select value={identityAuthorityId} onChange={(e) => setIdentityAuthorityId(e.target.value)} required><option value="">चुनें</option>{authorities.map((a) => <option key={a.id} value={a.id}>{a.name} · {statusLabel(a.authority_identity_status)}</option>)}</select></label>
                  <label>पहचान स्थिति<select value={identityStatus} onChange={(e) => setIdentityStatus(e.target.value)}><option value="verified">पहचान सत्यापित</option><option value="needs_reverification">पुनः जाँच आवश्यक</option></select></label>
                  <label className="cms-span-two">आधिकारिक पहचान का प्रमाण URL<input type="url" value={identityEvidence} onChange={(e) => setIdentityEvidence(e.target.value)} required /></label>
                  <div className="cms-span-two"><button className="cms-button cms-button-secondary" disabled={busy}>प्राधिकरण स्थिति सुरक्षित करें</button></div>
                </form>
                <p className="cms-hint">प्राधिकरण पहचान का प्रमाण और किसी विशेष सूची की live verification अलग-अलग जाँच हैं।</p>
              </section>}
              {can(profile, "source.manage") && <section className="cms-card">
                <h2>स्रोत सत्यापन</h2>
                <form onSubmit={verifySource} className="cms-form cms-form-grid">
                  <label>स्रोत<select value={verifySourceId} onChange={(e) => setVerifySourceId(e.target.value)} required><option value="">स्रोत चुनें</option>{sources.filter((s) => s.verification_status !== "verified").map((s) => <option key={s.id} value={s.id}>{s.name} · {statusLabel(s.endpoint_status)}</option>)}</select></label>
                  <label>लाइव स्रोत / प्रमाण URL<input type="url" value={verifyEvidence} onChange={(e) => setVerifyEvidence(e.target.value)} required /></label>
                  <label className="cms-checkbox"><input type="checkbox" checked={liveListingVerified} onChange={(e) => setLiveListingVerified(e.target.checked)} /> मैंने सार्वजनिक सूची को अभी लाइव खोलकर जाँचा है।</label>
                  <div className="cms-span-two"><button className="cms-button cms-button-secondary" disabled={busy}>स्रोत सत्यापित करें</button></div>
                </form>
                <p className="cms-hint">प्राथमिक आधिकारिक स्रोत के लिए authority identity और live public listing दोनों जाँचना अनिवार्य है। केवल विभाग का नाम या Google search result पर्याप्त नहीं है।</p>
              </section>}
              <section className="cms-card">
                <h2>पंजीकृत स्रोत ({sources.length})</h2>
                {sources.map((source) => <div className="cms-record-row" key={source.id}>
                  <div><strong>{source.name}</strong><span>{source.authority_name ?? "प्राधिकरण अज्ञात"} · {source.canonical_host}</span><small>{statusLabel(source.verification_status)} · {statusLabel(source.endpoint_status)} · Monitoring: {source.monitoring_enabled ? "चालू" : "बंद"}</small></div>
                  <a href={source.source_url} target="_blank" rel="noreferrer">स्रोत खोलें ↗</a>
                </div>)}
              </section>
            </div>
          )}

          {tab === "documents" && (
            <div className="cms-stack">
              {can(profile, "document.manage") && <section className="cms-card">
                <h2>मूल दस्तावेज़ दर्ज करें</h2>
                <form onSubmit={createDocument} className="cms-form cms-form-grid">
                  <label>दस्तावेज़ शीर्षक<input value={documentTitle} onChange={(e) => setDocumentTitle(e.target.value)} required /></label>
                  <label>जारीकर्ता<input value={documentIssuer} onChange={(e) => setDocumentIssuer(e.target.value)} required /></label>
                  <label className="cms-span-two">मूल दस्तावेज़ URL<input type="url" value={documentUrl} onChange={(e) => setDocumentUrl(e.target.value)} required /></label>
                  <label>पंजीकृत स्रोत<select value={documentSource} onChange={(e) => setDocumentSource(e.target.value)}><option value="">स्रोत चुनें</option>{sources.filter((s) => s.verification_status === "verified" && s.endpoint_status === "usable_public_listing" && s.source_class === "primary_official").map((s) => <option key={s.id} value={s.id}>{s.name}</option>)}</select></label>
                  <label>आदेश क्रमांक<input value={documentNumber} onChange={(e) => setDocumentNumber(e.target.value)} /></label>
                  <label>जारी दिनांक<input type="date" value={documentDate} onChange={(e) => setDocumentDate(e.target.value)} /></label>
                  <div className="cms-span-two"><button className="cms-button cms-button-primary" disabled={busy}>दस्तावेज़ दर्ज करें</button></div>
                </form>
              </section>}
              {can(profile, "document.manage") && <section className="cms-card">
                <h2>दस्तावेज़ सत्यापन</h2>
                <form onSubmit={verifyDocument} className="cms-form cms-form-grid">
                  <label>दस्तावेज़<select value={verifyDocumentId} onChange={(e) => setVerifyDocumentId(e.target.value)} required><option value="">दस्तावेज़ चुनें</option>{documents.filter((d) => d.verification_status !== "verified").map((d) => <option key={d.id} value={d.id}>{d.title}</option>)}</select></label>
                  <label>सत्यापन प्रमाण URL<input type="url" value={documentEvidence} onChange={(e) => setDocumentEvidence(e.target.value)} required /></label>
                  <div className="cms-span-two"><button className="cms-button cms-button-secondary" disabled={busy}>दस्तावेज़ सत्यापित करें</button></div>
                </form>
              </section>}
              <section className="cms-card">
                <h2>दस्तावेज़ सूची ({documents.length})</h2>
                {documents.map((doc) => <div className="cms-record-row" key={doc.id}>
                  <div><strong>{doc.title}</strong><span>{doc.issuer_name} · {doc.document_number ?? "क्रमांक नहीं"} · {doc.issue_date ?? "दिनांक नहीं"}</span><small>{statusLabel(doc.verification_status)} · स्रोत: {doc.source_name ?? "नहीं जुड़ा"}</small></div>
                  <a href={doc.original_url} target="_blank" rel="noreferrer">मूल दस्तावेज़ ↗</a>
                </div>)}
              </section>
            </div>
          )}

          {tab === "resources" && (
            <div className="cms-stack">
              {can(profile, "resource.manage") && <section className="cms-card">
                <h2>{selectedResourceId ? "संसाधन संपादित करें" : "नया अध्ययन संसाधन"}</h2>
                <form onSubmit={createResource} className="cms-form cms-form-grid">
                  <label>शीर्षक<input value={resourceTitle} onChange={(e) => setResourceTitle(e.target.value)} required /></label>
                  <label>URL slug<input value={resourceSlug} onChange={(e) => setResourceSlug(e.target.value.toLowerCase().replace(/[^a-z0-9-]/g, "-"))} pattern="[a-z0-9]+(?:-[a-z0-9]+)*" required disabled={Boolean(selectedResourceId)} /></label>
                  <label className="cms-span-two">संक्षिप्त विवरण<textarea value={resourceDescription} onChange={(e) => setResourceDescription(e.target.value)} rows={2} /></label>
                  <label>कक्षा / स्तर<input value={resourceClass} onChange={(e) => setResourceClass(e.target.value)} /></label>
                  <label>विषय<input value={resourceSubject} onChange={(e) => setResourceSubject(e.target.value)} /></label>
                  <label>सामग्री का प्रकार<input value={resourceType} onChange={(e) => setResourceType(e.target.value)} required /></label>
                  <label>भाषा<input value={resourceLanguage} onChange={(e) => setResourceLanguage(e.target.value)} required /></label>
                  <label>लेखक / प्रकाशक<input value={resourcePublisher} onChange={(e) => setResourcePublisher(e.target.value)} required /></label>
                  <label>पंजीकृत सत्यापित स्रोत<select value={resourceSourceId} onChange={(e) => setResourceSourceId(e.target.value)} required><option value="">स्रोत चुनें</option>{sources.filter((s) => s.verification_status === "verified" && s.authority_identity_status === "verified" && s.source_class !== "discovery_only").map((s) => <option key={s.id} value={s.id}>{s.name}</option>)}</select></label>
                  <label className="cms-span-two">मूल स्रोत / सामग्री URL<input type="url" value={resourceSourceUrl} onChange={(e) => setResourceSourceUrl(e.target.value)} required /></label>
                  <label>अधिकार स्थिति<select value={resourceRights} onChange={(e) => setResourceRights(e.target.value)}><option value="unknown">पुष्टि लंबित</option><option value="restricted">उपयोग प्रतिबंधित</option><option value="verified_permission">लिखित अनुमति प्राप्त</option><option value="public_domain">Public domain</option><option value="permitted_official_publication">अनुमत आधिकारिक प्रकाशन</option></select></label>
                  <label className="cms-checkbox"><input type="checkbox" checked={resourceCanDownload} onChange={(e) => setResourceCanDownload(e.target.checked)} /> डाउनलोड सुविधा देना है (केवल अनुमति प्रमाण होने पर)</label>
                  <label>अधिकार / लाइसेंस प्रमाण URL<input type="url" value={resourceRightsEvidence} onChange={(e) => setResourceRightsEvidence(e.target.value)} /></label>
                  <label>डाउनलोड / फ़ाइल URL<input type="url" value={resourceDownloadUrl} onChange={(e) => setResourceDownloadUrl(e.target.value)} disabled={!resourceCanDownload} /></label>
                  <label>फ़ाइल प्रारूप<input value={resourceFileFormat} onChange={(e) => setResourceFileFormat(e.target.value)} /></label>
                  <label>संस्करण / प्रकाशन<input value={resourceEdition} onChange={(e) => setResourceEdition(e.target.value)} /></label>
                  <label className="cms-span-two">इस बदलाव का कारण<input value={resourceChangeReason} onChange={(e) => setResourceChangeReason(e.target.value)} required /></label>
                  <div className="cms-span-two cms-form-actions">
                    <button className="cms-button cms-button-primary" disabled={busy}>{selectedResourceId ? "संसाधन परिवर्तन सुरक्षित करें" : "संसाधन ड्राफ्ट सुरक्षित करें"}</button>
                    {selectedResourceId && <button type="button" className="cms-button cms-button-secondary" onClick={clearResourceForm}>संपादन रद्द करें</button>}
                  </div>
                </form>
                <p className="cms-hint">अधिकार स्थिति अज्ञात/प्रतिबंधित होने पर भी स्रोत लिंक रखा जा सकता है, लेकिन डाउनलोड तभी खुलेगा जब अनुमति का प्रमाण और फ़ाइल URL दोनों मौजूद हों।</p>
              </section>}
              <section className="cms-card">
                <h2>संसाधन सूची ({resources.length})</h2>
                {resources.length === 0 ? <p className="cms-empty">अभी कोई संसाधन दर्ज नहीं है।</p> : resources.map((item) => <div className="cms-record-row" key={item.id}>
                  <div><strong>{item.title ?? item.slug}</strong><span>{item.author_or_publisher ?? "प्रकाशक दर्ज नहीं"} · {item.source_name ?? "स्रोत नहीं"} · {statusLabel(item.status)}</span><small>अधिकार: {item.rights_status ?? "unknown"} · Download: {item.can_download ? "अनुमत" : "बंद"}</small></div>
                  <div className="cms-record-actions">
                    {can(profile, "resource.manage") && ["draft", "changes_requested"].includes(item.status) && <button onClick={() => editResource(item)} disabled={busy}>संपादित करें</button>}
                    {can(profile, "resource.manage") && ["draft", "changes_requested"].includes(item.status) && <button onClick={() => void runResourceAction(item.id, "submit")} disabled={busy}>समीक्षा भेजें</button>}
                    {can(profile, "content.publish") && item.status === "approved" && <button className="cms-button-primary" onClick={() => void runResourceAction(item.id, "publish")} disabled={busy}>प्रकाशित करें</button>}
                  </div>
                </div>)}
              </section>
            </div>
          )}

          {tab === "reviews" && (
            <section className="cms-card">
              <h2>लंबित समीक्षा ({reviews.length})</h2>
              {reviews.length === 0 ? <p className="cms-empty">कोई समीक्षा लंबित नहीं है।</p> : reviews.map((task) => <div className="cms-review-card" key={task.task_id}>
                <div><span className="cms-eyebrow">{task.review_kind === "editorial" ? "संपादकीय समीक्षा" : "विषय विशेषज्ञ समीक्षा"}</span><h3>{task.title}</h3><p>{task.summary}</p><small>{task.issuer_name ?? "जारीकर्ता दर्ज नहीं"} · {task.issue_date ?? "दिनांक नहीं"} · लागू: {task.applicability_summary}</small></div>
                <div className="cms-record-actions">
                  <button onClick={() => void decideReview(task.task_id, "approved")} disabled={busy}>स्वीकृत करें</button>
                  <button onClick={() => void decideReview(task.task_id, "changes_requested")} disabled={busy}>सुधार माँगें</button>
                  <button className="cms-danger-button" onClick={() => void decideReview(task.task_id, "rejected")} disabled={busy}>अस्वीकार</button>
                </div>
              </div>)}

              {resourceReviews.length > 0 && <section className="cms-resource-review-list">
                <h2>संसाधन समीक्षा ({resourceReviews.length})</h2>
                {resourceReviews.map((task) => <div className="cms-review-card" key={task.task_id}>
                  <div><span className="cms-eyebrow">{task.review_kind === "editorial" ? "संसाधन संपादकीय समीक्षा" : "संसाधन विषय समीक्षा"}</span><h3>{task.title}</h3><p>{task.description}</p><small>{task.source_name ?? "स्रोत दर्ज नहीं"} · अधिकार: {task.rights_status} · Download: {task.can_download ? "चालू" : "बंद"}</small></div>
                  <div className="cms-record-actions">
                    <button onClick={() => void decideResourceReview(task.task_id, "approved")} disabled={busy}>स्वीकृत करें</button>
                    <button onClick={() => void decideResourceReview(task.task_id, "changes_requested")} disabled={busy}>सुधार माँगें</button>
                    <button className="cms-danger-button" onClick={() => void decideResourceReview(task.task_id, "rejected")} disabled={busy}>अस्वीकार</button>
                  </div>
                </div>)}
              </section>}
              <p className="cms-hint">लेखक स्वयं अपनी सामग्री की समीक्षा नहीं कर सकता। संपादकीय और विषय समीक्षा अलग-अलग व्यक्तियों से होनी चाहिए।</p>
            </section>
          )}

          {tab === "users" && (
            <div className="cms-stack">
              <section className="cms-card">
                <h2>उपयोगकर्ता भूमिका आवंटित करें</h2>
                <form onSubmit={assignRole} className="cms-form cms-form-grid">
                  <label>उपयोगकर्ता ID<select value={targetUserId} onChange={(e) => setTargetUserId(e.target.value)} required><option value="">पंजीकृत उपयोगकर्ता चुनें</option>{users.map((user) => <option key={user.user_id} value={user.user_id}>{user.display_name ?? user.user_id} · {user.user_id.slice(0, 8)}</option>)}</select></label>
                  <label>भूमिका<select value={targetRole} onChange={(e) => setTargetRole(e.target.value)}>{Object.entries(roleLabels).map(([key, label]) => <option key={key} value={key}>{label}</option>)}</select></label>
                  <div className="cms-span-two"><button className="cms-button cms-button-primary" disabled={busy}>भूमिका सौंपें</button></div>
                </form>
                <p className="cms-hint">प्रशासक उपयोगकर्ता प्रबंधन करता है, लेकिन उसे अपने-आप संपादकीय समीक्षा या प्रकाशन अधिकार नहीं मिलते।</p>
              </section>
              <section className="cms-card">
                <h2>पंजीकृत CMS उपयोगकर्ता ({users.length})</h2>
                {users.map((user) => <div className="cms-record-row" key={user.user_id}>
                  <div><strong>{user.display_name ?? "नाम दर्ज नहीं"}</strong><span>{user.user_id}</span><small>{user.role_assignments?.length ? user.role_assignments.map((role) => roleLabels[role.role_key] ?? role.role_key).join(" · ") : "कोई भूमिका नहीं"}</small></div>
                  <div className="cms-record-actions">{user.role_assignments?.map((role) => <button key={role.assignment_id} className="cms-danger-button" onClick={() => void revokeRole(role.assignment_id)} disabled={busy}>{roleLabels[role.role_key] ?? role.role_key} हटाएँ</button>)}</div>
                </div>)}
              </section>
            </div>
          )}
          <footer className="cms-footer">ShikshaVaani CMS · सार्वजनिक वेबसाइट से अलग सुरक्षित संपादकीय क्षेत्र · <Link href="/">मुख्य वेबसाइट</Link></footer>
        </section>
      </div>
    </main>
  );
}
