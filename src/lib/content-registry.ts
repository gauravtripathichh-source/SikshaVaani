import snapshot from "../generated/public-content.json";

export type SourceVerificationStatus = "verified" | "pending" | "unverified";
export type EditorialStatus =
  | "draft"
  | "in_review"
  | "changes_requested"
  | "subject_review"
  | "approved"
  | "published"
  | "rejected"
  | "archived";
export type VisibilityStatus = "public" | "hidden" | "restricted";
export type ValidityStatus =
  | "current"
  | "amended"
  | "superseded"
  | "withdrawn"
  | "historical"
  | "unknown";
export type ApplicabilityStatus =
  | "applicable"
  | "not_applicable"
  | "confirmation_pending"
  | "unknown";
export type UrgencyStatus = "normal" | "important" | "immediate";
export type ContentKind = "order" | "circular" | "notice" | "announcement" | "guide";

export type VerifiedSource = {
  authorityName: string;
  sourceName: string;
  sourceUrl: string;
  authorityEvidenceUrl?: string;
  verificationStatus: SourceVerificationStatus;
  lastCheckedAt?: string;
};

export type ContentRevision = {
  versionLabel: string;
  publishedAt: string;
  changeSummary: string;
};

export type PublishedContentRecord = {
  id: string;
  slug: string;
  kind: ContentKind;
  title: string;
  summary: string;
  categorySlug: string;
  tags: readonly string[];
  audience: readonly string[];
  issuer: string;
  documentNumber?: string;
  issueDate?: string;
  effectiveFrom?: string;
  effectiveUntil?: string;
  deadline?: string;
  publishedAt: string;
  lastVerifiedAt: string;
  versionLabel: string;
  versionHistory?: readonly ContentRevision[];
  source: VerifiedSource;
  applicability: {
    status: ApplicabilityStatus;
    explanation: string;
  };
  validity: ValidityStatus;
  urgency: UrgencyStatus;
  hindiExplanation: {
    summary: string;
    keyPoints: readonly string[];
    requiredActions: readonly string[];
    cautions: readonly string[];
  };
  originalDocumentUrl: string;
  relatedContentIds: readonly string[];
  supersededByContentIds?: readonly string[];
  editorialStatus: EditorialStatus;
  visibility: VisibilityStatus;
};

export type ResourceRightsStatus = "allowed" | "restricted" | "unknown" | "not_applicable";

export type PublishedResourceRecord = {
  id: string;
  slug: string;
  title: string;
  description: string;
  categorySlug: "learning-resources";
  classLevel?: string;
  subject?: string;
  resourceType: string;
  language: string;
  authorOrPublisher: string;
  sourceUrl: string;
  sourceVerificationStatus: SourceVerificationStatus;
  rightsStatus: ResourceRightsStatus;
  rightsEvidenceUrl?: string;
  downloadUrl?: string;
  fileFormat?: string;
  fileSizeLabel?: string;
  edition?: string;
  versionLabel: string;
  updatedAt: string;
  tags: readonly string[];
  editorialStatus: EditorialStatus;
  visibility: VisibilityStatus;
};

type PublicSnapshot = {
  content: PublishedContentRecord[];
  resources: PublishedResourceRecord[];
};

const publicSnapshot = snapshot as PublicSnapshot;

/**
 * This file is generated during the production build from the read-only public
 * snapshot RPC. It contains only published, source-verified and rights-cleared
 * records. Drafts, internal review notes and role data never enter this model.
 */
export const publishedContent: readonly PublishedContentRecord[] = publicSnapshot.content;
export const publishedResources: readonly PublishedResourceRecord[] = publicSnapshot.resources;

function normalizeSearch(value: string): string {
  return value
    .toLocaleLowerCase("hi-IN")
    .normalize("NFKC")
    .replace(/[’‘'".,!?;:()\[\]{}]/g, " ")
    .replace(/\s+/g, " ")
    .trim();
}

function isPublicContent(record: PublishedContentRecord): boolean {
  return record.editorialStatus === "published"
    && record.visibility === "public"
    && record.source.verificationStatus === "verified";
}

function isPublicResource(record: PublishedResourceRecord): boolean {
  return record.editorialStatus === "published"
    && record.visibility === "public"
    && record.sourceVerificationStatus === "verified";
}

export function getPublishedContent(): PublishedContentRecord[] {
  return publishedContent.filter(isPublicContent).slice()
    .sort((a, b) => b.publishedAt.localeCompare(a.publishedAt));
}

export function getPublishedContentByCategory(categorySlug: string): PublishedContentRecord[] {
  return getPublishedContent().filter((record) => record.categorySlug === categorySlug);
}

export function getPublishedContentBySlug(slug: string): PublishedContentRecord | undefined {
  return getPublishedContent().find((record) => record.slug === slug);
}

export function getPublishedContentByIds(ids: readonly string[]): PublishedContentRecord[] {
  if (ids.length === 0) return [];
  const idSet = new Set(ids);
  return getPublishedContent().filter((record) => idSet.has(record.id));
}

export function searchPublishedContent(query: string): PublishedContentRecord[] {
  const normalizedQuery = normalizeSearch(query);
  if (!normalizedQuery) return [];
  const terms = normalizedQuery.split(" ").filter((term) => term.length > 1);
  return getPublishedContent().filter((record) => {
    const searchable = normalizeSearch([
      record.title, record.summary, record.issuer, record.documentNumber ?? "",
      record.kind, ...record.tags, ...record.audience, ...record.hindiExplanation.keyPoints
    ].join(" "));
    return searchable.includes(normalizedQuery) || terms.some((term) => searchable.includes(term));
  });
}

export function getPublishedResources(): PublishedResourceRecord[] {
  return publishedResources.filter(isPublicResource).slice()
    .sort((a, b) => b.updatedAt.localeCompare(a.updatedAt));
}

export function getPublishedResourceBySlug(slug: string): PublishedResourceRecord | undefined {
  return getPublishedResources().find((record) => record.slug === slug);
}

export function searchPublishedResources(query: string): PublishedResourceRecord[] {
  const normalizedQuery = normalizeSearch(query);
  if (!normalizedQuery) return [];
  const terms = normalizedQuery.split(" ").filter((term) => term.length > 1);
  return getPublishedResources().filter((record) => {
    const searchable = normalizeSearch([
      record.title, record.description, record.classLevel ?? "", record.subject ?? "",
      record.resourceType, record.language, record.authorOrPublisher, ...record.tags
    ].join(" "));
    return searchable.includes(normalizedQuery) || terms.some((term) => searchable.includes(term));
  });
}

/** Unknown/restricted rights must never result in an exposed download action. */
export function canDownloadResource(record: PublishedResourceRecord): boolean {
  return isPublicResource(record)
    && record.rightsStatus === "allowed"
    && Boolean(record.rightsEvidenceUrl)
    && Boolean(record.downloadUrl);
}
