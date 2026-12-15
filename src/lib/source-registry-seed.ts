/**
 * Initial, manually researched source-registry seed for the ShikshaVaani
 * Content & Resource Portal.
 *
 * This is configuration/research input only. It does not start polling, fetch
 * external content, publish records, or replace the future authenticated CMS.
 * Every discovered item still requires item-level source verification and
 * human editorial review before it can become public.
 */

export type SourceCategorySlug =
  | "department-orders"
  | "important-notices"
  | "digital-systems"
  | "teacher-service-rules"
  | "salary-finance-tax"
  | "academic-exams"
  | "learning-resources";

export type SourceClass =
  | "primary"
  | "official_discovery"
  | "discovery_only";

export type AuthorityIdentityStatus =
  | "verified"
  | "needs_reverification";

export type EndpointKind =
  | "public_listing"
  | "department_landing"
  | "login_portal"
  | "archive_listing"
  | "public_notice_page";

export type EndpointStatus =
  | "usable_public_listing"
  | "login_gated"
  | "stale_listing"
  | "freshness_conflict"
  | "live_access_not_confirmed";

export type MonitoringMode = "candidate" | "manual_only" | "paused";

export type SourceRegistrySeedEntry = {
  id: string;
  authorityName: string;
  endpointName: string;
  canonicalUrl: string;
  /** Evidence that the endpoint belongs to the named authority. */
  authorityEvidenceUrl: string;
  authorityIdentityStatus: AuthorityIdentityStatus;
  sourceClass: SourceClass;
  endpointKind: EndpointKind;
  endpointStatus: EndpointStatus;
  categoryCoverage: readonly SourceCategorySlug[];
  monitoring: {
    mode: MonitoringMode;
    /** All four gates must be true before automated monitoring is enabled. */
    prerequisites: {
      liveListingVerified: boolean;
      automatedAccessPermitted: boolean;
      termsAndRobotsReviewed: boolean;
      rateLimitDefined: boolean;
    };
  };
  lastReviewedOn: string;
  reviewNote: string;
};

const noAutomationApproval = {
  liveListingVerified: false,
  automatedAccessPermitted: false,
  termsAndRobotsReviewed: false,
  rateLimitDefined: false
} as const;

/**
 * Seed status reflects endpoint-level research as of 2026-12-15.
 * "verified" applies to authority identity only, never to an individual order,
 * circular, reported claim, applicability, or its continued validity.
 */
export const sourceRegistrySeed: readonly SourceRegistrySeedEntry[] = [
  {
    id: "mpbse-latest-circulars",
    authorityName: "Board of Secondary Education, Madhya Pradesh",
    endpointName: "Latest Circulars & Orders",
    canonicalUrl: "https://mpbse.nic.in/latest-circulars.html",
    authorityEvidenceUrl: "https://mpbse.nic.in/latest-circulars.html",
    authorityIdentityStatus: "verified",
    sourceClass: "primary",
    endpointKind: "public_listing",
    endpointStatus: "freshness_conflict",
    categoryCoverage: ["academic-exams"],
    monitoring: {
      mode: "candidate",
      prerequisites: noAutomationApproval
    },
    lastReviewedOn: "2026-12-15",
    reviewNote:
      "The search index surfaced an item dated 2026-10-28, while the directly opened page snapshot showed a list ending at 2026-05-13. Resolve this freshness discrepancy in a normal live browser before enabling polling or relying on the listing as current."
  },
  {
    id: "rskmp-portal",
    authorityName: "Rajya Shiksha Kendra, Madhya Pradesh",
    endpointName: "RSKMP public portal landing page",
    canonicalUrl: "https://rskmp.in/",
    authorityEvidenceUrl: "https://rskmp.in/",
    authorityIdentityStatus: "verified",
    sourceClass: "official_discovery",
    endpointKind: "login_portal",
    endpointStatus: "login_gated",
    categoryCoverage: ["academic-exams"],
    monitoring: {
      mode: "manual_only",
      prerequisites: noAutomationApproval
    },
    lastReviewedOn: "2026-12-15",
    reviewNote:
      "The landing page is primarily a login screen and exposes a public Class 5th/8th result link. No general public circular listing was visible in the reviewed page. Do not automate login or attempt access to restricted content."
  },
  {
    id: "dpi-mp-landing",
    authorityName: "Directorate of Public Instruction, Madhya Pradesh",
    endpointName: "DPI landing page",
    canonicalUrl: "https://dpimp.in/",
    authorityEvidenceUrl: "https://dpimp.in/",
    authorityIdentityStatus: "verified",
    sourceClass: "official_discovery",
    endpointKind: "department_landing",
    endpointStatus: "live_access_not_confirmed",
    categoryCoverage: [],
    monitoring: {
      mode: "manual_only",
      prerequisites: noAutomationApproval
    },
    lastReviewedOn: "2026-12-15",
    reviewNote:
      "The reviewed landing page identifies Lok Shikshan Sanchalanalaya, Government of Madhya Pradesh, and links to Fees and Manyata portals. It did not expose a general public orders/circulars feed; use only as an official discovery pointer until a specific public endpoint is verified."
  },
  {
    id: "scert-mp-circular-archive",
    authorityName: "State Council of Educational Research and Training, Madhya Pradesh",
    endpointName: "Archived Circulars",
    canonicalUrl: "https://scert.mp.gov.in/circular/archive",
    authorityEvidenceUrl: "https://scert.mp.gov.in/",
    authorityIdentityStatus: "verified",
    sourceClass: "primary",
    endpointKind: "archive_listing",
    endpointStatus: "stale_listing",
    categoryCoverage: ["academic-exams", "learning-resources"],
    monitoring: {
      mode: "paused",
      prerequisites: noAutomationApproval
    },
    lastReviewedOn: "2026-12-15",
    reviewNote:
      "The indexed archive page reports Last Updated: 28-02-2022, and the current landing-page search result showed no circular records. Retain as a historical/reference source, not an active update feed, until current activity is confirmed."
  },
  {
    id: "poms-educationportal3-notices",
    authorityName: "School Education Department, Government of Madhya Pradesh",
    endpointName: "POMS notices and updates",
    canonicalUrl: "https://poms.educationportal3.mp.gov.in/",
    authorityEvidenceUrl: "https://poms.educationportal3.mp.gov.in/",
    authorityIdentityStatus: "needs_reverification",
    sourceClass: "discovery_only",
    endpointKind: "public_notice_page",
    endpointStatus: "live_access_not_confirmed",
    categoryCoverage: [],
    monitoring: {
      mode: "manual_only",
      prerequisites: noAutomationApproval
    },
    lastReviewedOn: "2026-12-15",
    reviewNote:
      "Search indexing surfaced School Education Department notices, including an item dated 2026-07-25, and a department attribution in the result. Direct page access was not confirmed during this review. Verify page ownership, current listing content, and direct links before promoting this endpoint to a primary source."
  },
  {
    id: "doppfi-rules-acts",
    authorityName: "Directorate of Pension, Provident Fund and Insurance, Finance Department, Government of Madhya Pradesh",
    endpointName: "Rules & Acts",
    canonicalUrl: "https://pension.mp.gov.in/rules",
    authorityEvidenceUrl: "https://pension.mp.gov.in/",
    authorityIdentityStatus: "verified",
    sourceClass: "primary",
    endpointKind: "public_listing",
    endpointStatus: "freshness_conflict",
    categoryCoverage: ["salary-finance-tax", "teacher-service-rules"],
    monitoring: {
      mode: "candidate",
      prerequisites: noAutomationApproval
    },
    lastReviewedOn: "2026-12-15",
    reviewNote:
      "The search index showed Last Updated: 15 Dec 2026, while the browser-opened cached snapshot showed 11 Aug 2026. The page is maintained by DoPPFI under the Finance Department, but the freshness mismatch must be resolved before monitoring."
  },
  {
    id: "doppfi-pension-circulars",
    authorityName: "Directorate of Pension, Provident Fund and Insurance, Finance Department, Government of Madhya Pradesh",
    endpointName: "Pension Circulars",
    canonicalUrl: "https://pension.mp.gov.in/pension-circulars",
    authorityEvidenceUrl: "https://pension.mp.gov.in/",
    authorityIdentityStatus: "verified",
    sourceClass: "primary",
    endpointKind: "public_listing",
    endpointStatus: "stale_listing",
    categoryCoverage: ["salary-finance-tax", "teacher-service-rules"],
    monitoring: {
      mode: "manual_only",
      prerequisites: noAutomationApproval
    },
    lastReviewedOn: "2026-12-15",
    reviewNote:
      "The public listing identifies DoPPFI and Pension Circulars, but the opened snapshot reports Last Updated: 11 Aug 2026. Use for manual pension-related verification; do not assume a current feed."
  },
  {
    id: "mp-gad-landing",
    authorityName: "General Administration Department, Government of Madhya Pradesh",
    endpointName: "GAD official website",
    canonicalUrl: "http://www.gad.mp.gov.in/",
    authorityEvidenceUrl: "https://neemuch.nic.in/en/government-websites/",
    authorityIdentityStatus: "verified",
    sourceClass: "official_discovery",
    endpointKind: "department_landing",
    endpointStatus: "live_access_not_confirmed",
    categoryCoverage: ["teacher-service-rules", "important-notices"],
    monitoring: {
      mode: "manual_only",
      prerequisites: noAutomationApproval
    },
    lastReviewedOn: "2026-12-15",
    reviewNote:
      "The official District Neemuch Government of Madhya Pradesh website directory lists the GAD URL. Direct current page access and its circular/listing structure were not confirmed in this review. Treat as an official discovery pointer, not an item-level verified order."
  },
  {
    id: "mp-govt-press-gazette",
    authorityName: "Government Press / Printing and Stationery Department, Government of Madhya Pradesh",
    endpointName: "Government Press and Gazette portal",
    canonicalUrl: "https://govtpress.mp.gov.in/",
    authorityEvidenceUrl: "https://burhanpur.nic.in/en/government-websites/",
    authorityIdentityStatus: "verified",
    sourceClass: "primary",
    endpointKind: "archive_listing",
    endpointStatus: "live_access_not_confirmed",
    categoryCoverage: ["teacher-service-rules", "important-notices", "department-orders"],
    monitoring: {
      mode: "manual_only",
      prerequisites: noAutomationApproval
    },
    lastReviewedOn: "2026-12-15",
    reviewNote:
      "The official District Burhanpur Government website lists MP Printing and Stationery Department at this government domain. A Gazette archive page is also listed by an official MP district directory under an older govtpressmp.nic.in hostname. Current portal routing and direct access were not confirmed; use manual source verification until that is resolved."
  },
  {
    id: "mp-finance-department",
    authorityName: "Finance Department, Government of Madhya Pradesh",
    endpointName: "Finance Department website",
    canonicalUrl: "http://www.finance.mp.gov.in/",
    authorityEvidenceUrl: "https://pension.mp.gov.in/",
    authorityIdentityStatus: "needs_reverification",
    sourceClass: "official_discovery",
    endpointKind: "department_landing",
    endpointStatus: "live_access_not_confirmed",
    categoryCoverage: ["salary-finance-tax", "teacher-service-rules"],
    monitoring: {
      mode: "manual_only",
      prerequisites: noAutomationApproval
    },
    lastReviewedOn: "2026-12-15",
    reviewNote:
      "The Finance Department URL appears in the Important Links section of the official DoPPFI site. The linked destination was not directly inspected in this review; re-verify destination, certificate, current ownership, and public documents before relying on it."
  },
  {
    id: "mp-jansampark-latest-news",
    authorityName: "Department of Public Relations, Government of Madhya Pradesh",
    endpointName: "Jansampark latest news",
    canonicalUrl: "https://jansampark.mp.gov.in/",
    authorityEvidenceUrl: "https://jansampark.mp.gov.in/",
    authorityIdentityStatus: "verified",
    sourceClass: "official_discovery",
    endpointKind: "public_notice_page",
    endpointStatus: "freshness_conflict",
    categoryCoverage: ["important-notices", "academic-exams"],
    monitoring: {
      mode: "manual_only",
      prerequisites: noAutomationApproval
    },
    lastReviewedOn: "2026-12-15",
    reviewNote:
      "The search result identifies the official Public Relations Department and says the site was updated 14 Dec 2026, while its visible latest-news dates appear to be from 2024. Treat as an official press-release discovery channel only; verify each item and the live freshness state before reporting."
  }
];

/**
 * Authority verification is necessary but never sufficient for automatic
 * polling. The endpoint, access permission, terms/robots posture, and rate
 * limit must also be explicitly reviewed and recorded.
 */
export function isReadyForAutomatedMonitoring(
  source: SourceRegistrySeedEntry
): boolean {
  const gates = source.monitoring.prerequisites;

  return source.authorityIdentityStatus === "verified"
    && source.sourceClass === "primary"
    && source.endpointKind === "public_listing"
    && source.endpointStatus === "usable_public_listing"
    && source.monitoring.mode === "candidate"
    && gates.liveListingVerified
    && gates.automatedAccessPermitted
    && gates.termsAndRobotsReviewed
    && gates.rateLimitDefined;
}

export function getAutomatedMonitoringSources(): SourceRegistrySeedEntry[] {
  return sourceRegistrySeed.filter(isReadyForAutomatedMonitoring);
}

export function getManualReviewSources(): SourceRegistrySeedEntry[] {
  return sourceRegistrySeed.filter((source) =>
    source.monitoring.mode === "manual_only"
    || source.monitoring.mode === "candidate"
  );
}
