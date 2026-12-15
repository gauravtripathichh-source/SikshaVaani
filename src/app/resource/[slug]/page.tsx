import type { Metadata } from "next";
import Link from "next/link";
import { notFound } from "next/navigation";
import { PublicPageLayout } from "../../../components/public-shell";
import {
  canDownloadResource,
  getPublishedResourceBySlug,
  getPublishedResources
} from "../../../lib/content-registry";

export const dynamicParams = false;

function formatDate(value?: string): string {
  if (!value) return "उपलब्ध नहीं";
  const parsed = new Date(value);
  if (Number.isNaN(parsed.getTime())) return value;
  return new Intl.DateTimeFormat("hi-IN", { dateStyle: "long" }).format(parsed);
}

function rightsLabel(status: string): string {
  switch (status) {
    case "allowed": return "उपयोग अनुमति दर्ज";
    case "restricted": return "उपयोग प्रतिबंधित";
    case "not_applicable": return "अधिकार लागू नहीं";
    default: return "अधिकार पुष्टि लंबित";
  }
}

const EMPTY_RESOURCE_ROUTE = "__no-published-resource__";

export function generateStaticParams() {
  const resources = getPublishedResources();
  return resources.length
    ? resources.map(({ slug }) => ({ slug }))
    : [{ slug: EMPTY_RESOURCE_ROUTE }];
}

export async function generateMetadata({
  params
}: {
  params: Promise<{ slug: string }>;
}): Promise<Metadata> {
  const { slug } = await params;
  const resource = getPublishedResourceBySlug(slug);
  if (!resource) return { title: "संसाधन उपलब्ध नहीं" };
  return {
    title: resource.title,
    description: resource.description
  };
}

export default async function ResourceDetailPage({
  params
}: {
  params: Promise<{ slug: string }>;
}) {
  const { slug } = await params;
  if (slug === EMPTY_RESOURCE_ROUTE) notFound();
  const resource = getPublishedResourceBySlug(slug);
  if (!resource) notFound();

  const downloadAllowed = canDownloadResource(resource);

  return (
    <PublicPageLayout>
      <div className="container page-content detail-content">
        <div className="page-breadcrumb">
          <Link href="/">मुखपृष्ठ</Link><span>/</span>
          <Link href="/resources">संसाधन पुस्तकालय</Link><span>/</span>
          <strong>विवरण</strong>
        </div>

        <div className="page-kicker">शिक्षण एवं संदर्भ संसाधन</div>
        <h1 className="page-title">{resource.title}</h1>
        <p className="page-description">{resource.description}</p>

        <div className="detail-status-row">
          <span className="page-status page-status-verified">स्रोत सत्यापित</span>
          <span className={`page-status ${resource.rightsStatus === "allowed" ? "page-status-current" : "page-status-history"}`}>
            {rightsLabel(resource.rightsStatus)}
          </span>
        </div>

        <section className="page-card detail-meta-card">
          <h2>संसाधन की जानकारी</h2>
          <dl className="detail-meta-grid">
            <div><dt>कक्षा / स्तर</dt><dd>{resource.classLevel ?? "निर्दिष्ट नहीं"}</dd></div>
            <div><dt>विषय</dt><dd>{resource.subject ?? "निर्दिष्ट नहीं"}</dd></div>
            <div><dt>सामग्री का प्रकार</dt><dd>{resource.resourceType}</dd></div>
            <div><dt>भाषा</dt><dd>{resource.language}</dd></div>
            <div><dt>लेखक / प्रकाशक</dt><dd>{resource.authorOrPublisher}</dd></div>
            <div><dt>संस्करण / संस्करण संख्या</dt><dd>{resource.edition ?? resource.versionLabel}</dd></div>
            <div><dt>फ़ाइल प्रारूप</dt><dd>{resource.fileFormat ?? "स्रोत पर उपलब्ध विवरण देखें"}</dd></div>
            <div><dt>फ़ाइल आकार</dt><dd>{resource.fileSizeLabel ?? "उपलब्ध नहीं"}</dd></div>
            <div><dt>अंतिम अद्यतन</dt><dd>{formatDate(resource.updatedAt)}</dd></div>
          </dl>
        </section>

        <section className="page-card detail-section">
          <h2>स्रोत और उपयोग-अधिकार</h2>
          <p>मूल स्रोत और अनुमति संबंधी विवरण सामग्री का उपयोग करने से पहले अवश्य जाँचें।</p>
          <div className="detail-rights-panel">
            <strong>{rightsLabel(resource.rightsStatus)}</strong>
            {resource.rightsStatus === "allowed" ? (
              <p>इस रिकॉर्ड में उपयोग की अनुमति दर्ज है। अनुमति का दायरा और शर्तें नीचे दिए गए प्रमाण में देखें।</p>
            ) : resource.rightsStatus === "restricted" ? (
              <p>इस सामग्री के उपयोग या पुनर्वितरण पर प्रतिबंध दर्ज है। ShikshaVaani डाउनलोड उपलब्ध नहीं कराएगा; मूल स्रोत की शर्तें देखें।</p>
            ) : resource.rightsStatus === "not_applicable" ? (
              <p>इस रिकॉर्ड में अलग लाइसेंस स्थिति लागू नहीं बताई गई है। मूल स्रोत का संदर्भ सुरक्षित रखा गया है।</p>
            ) : (
              <p>उपयोग-अधिकार की पुष्टि उपलब्ध नहीं है। जब तक अधिकार स्पष्ट न हों, ShikshaVaani इस फ़ाइल का डाउनलोड या पुनर्वितरण उपलब्ध नहीं कराएगा।</p>
            )}
            {resource.rightsEvidenceUrl ? (
              <a className="text-link" href={resource.rightsEvidenceUrl} target="_blank" rel="noopener noreferrer">अनुमति / लाइसेंस का प्रमाण देखें</a>
            ) : null}
          </div>

          <div className="page-inline-links detail-source-actions">
            {downloadAllowed ? (
              <a className="detail-primary-link" href={resource.downloadUrl} target="_blank" rel="noopener noreferrer">संसाधन खोलें / डाउनलोड करें</a>
            ) : (
              <span className="detail-disabled-action" aria-label="डाउनलोड अनुमति उपलब्ध नहीं">डाउनलोड उपलब्ध नहीं</span>
            )}
            <a className="text-link" href={resource.sourceUrl} target="_blank" rel="noopener noreferrer">मूल प्रकाशक / स्रोत पर जाएँ</a>
          </div>
          <p className="page-muted">स्रोत सत्यापन स्थिति: {resource.sourceVerificationStatus === "verified" ? "सत्यापित" : "पुष्टि लंबित"}। यह पृष्ठ तभी सार्वजनिक सूची में आता है जब स्रोत जाँचा गया हो और सामग्री स्वीकृत हो।</p>
        </section>

        <div className="detail-footer-actions">
          <Link className="text-link" href="/resources">संसाधन पुस्तकालय पर वापस जाएँ</Link>
          <Link className="text-link" href="/category/learning-resources/">नोट्स एवं अधिगम संसाधन देखें</Link>
        </div>
      </div>
    </PublicPageLayout>
  );
}
