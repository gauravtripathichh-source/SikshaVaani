import type { Metadata } from "next";
import Link from "next/link";
import { notFound } from "next/navigation";
import { PublicPageLayout } from "../../../components/public-shell";
import {
  getPublishedContent,
  getPublishedContentByIds,
  getPublishedContentBySlug
} from "../../../lib/content-registry";

export const dynamicParams = false;

function formatDate(value?: string): string {
  if (!value) return "उपलब्ध नहीं";
  const parsed = new Date(value);
  if (Number.isNaN(parsed.getTime())) return value;
  return new Intl.DateTimeFormat("hi-IN", { dateStyle: "long" }).format(parsed);
}

function kindLabel(kind: string): string {
  const labels: Record<string, string> = {
    order: "विभागीय आदेश",
    circular: "परिपत्र",
    notice: "सूचना",
    announcement: "घोषणा",
    guide: "मार्गदर्शिका"
  };
  return labels[kind] ?? "विभागीय जानकारी";
}

function validityLabel(status: string): string {
  const labels: Record<string, string> = {
    current: "वर्तमान",
    amended: "संशोधित",
    superseded: "प्रतिस्थापित",
    withdrawn: "वापस लिया गया",
    historical: "ऐतिहासिक",
    unknown: "स्थिति की पुष्टि लंबित"
  };
  return labels[status] ?? "स्थिति की पुष्टि लंबित";
}

function applicabilityLabel(status: string): string {
  const labels: Record<string, string> = {
    applicable: "लागू होने की पुष्टि",
    not_applicable: "लागू नहीं",
    confirmation_pending: "पुष्टि लंबित",
    unknown: "स्पष्ट नहीं"
  };
  return labels[status] ?? "पुष्टि लंबित";
}

function urgencyLabel(status: string): string | undefined {
  if (status === "immediate") return "तत्काल ध्यान दें";
  if (status === "important") return "महत्त्वपूर्ण";
  return undefined;
}

const EMPTY_CONTENT_ROUTE = "__no-published-content__";

export function generateStaticParams() {
  const records = getPublishedContent();
  return records.length
    ? records.map(({ slug }) => ({ slug }))
    : [{ slug: EMPTY_CONTENT_ROUTE }];
}

export async function generateMetadata({
  params
}: {
  params: Promise<{ slug: string }>;
}): Promise<Metadata> {
  const { slug } = await params;
  const record = getPublishedContentBySlug(slug);
  if (!record) return { title: "जानकारी उपलब्ध नहीं" };
  return {
    title: record.title,
    description: record.summary
  };
}

export default async function ContentDetailPage({
  params
}: {
  params: Promise<{ slug: string }>;
}) {
  const { slug } = await params;
  if (slug === EMPTY_CONTENT_ROUTE) notFound();
  const record = getPublishedContentBySlug(slug);
  if (!record) notFound();

  const relatedIds = [
    ...record.relatedContentIds,
    ...(record.supersededByContentIds ?? [])
  ];
  const relatedRecords = getPublishedContentByIds(relatedIds);
  const supersedingIds = new Set(record.supersededByContentIds ?? []);
  const urgency = urgencyLabel(record.urgency);

  return (
    <PublicPageLayout>
      <div className="container page-content detail-content">
        <div className="page-breadcrumb">
          <Link href="/">मुखपृष्ठ</Link><span>/</span>
          <Link href={`/category/${record.categorySlug}/`}>{record.categorySlug}</Link><span>/</span>
          <strong>विवरण</strong>
        </div>

        <div className="page-kicker">{kindLabel(record.kind)}</div>
        <h1 className="page-title">{record.title}</h1>
        <p className="page-description">{record.summary}</p>

        <div className="detail-status-row">
          <span className="page-status page-status-verified">स्रोत सत्यापित</span>
          <span className={`page-status ${record.validity === "current" ? "page-status-current" : "page-status-history"}`}>
            {validityLabel(record.validity)}
          </span>
          {urgency ? <span className="page-status page-status-urgent">{urgency}</span> : null}
        </div>

        <section className="page-card detail-meta-card" aria-labelledby="detail-meta-heading">
          <div className="page-card-heading">
            <div><h2 id="detail-meta-heading">आदेश / सूचना की जानकारी</h2><p>मूल दस्तावेज़ का विवरण और सत्यापन संदर्भ।</p></div>
            <span className="page-status page-status-verified">प्रकाशित संस्करण {record.versionLabel}</span>
          </div>
          <dl className="detail-meta-grid">
            <div><dt>जारीकर्ता</dt><dd>{record.issuer}</dd></div>
            <div><dt>आदेश / दस्तावेज़ क्रमांक</dt><dd>{record.documentNumber ?? "उपलब्ध नहीं"}</dd></div>
            <div><dt>जारी दिनांक</dt><dd>{formatDate(record.issueDate)}</dd></div>
            <div><dt>प्रभावी दिनांक</dt><dd>{record.effectiveFrom ? formatDate(record.effectiveFrom) : "अलग से निर्दिष्ट नहीं"}</dd></div>
            <div><dt>प्रभावी अवधि</dt><dd>{record.effectiveUntil ? formatDate(record.effectiveUntil) : "अलग से निर्दिष्ट नहीं"}</dd></div>
            <div><dt>अंतिम तिथि</dt><dd>{record.deadline ? formatDate(record.deadline) : "निर्दिष्ट नहीं"}</dd></div>
            <div><dt>ShikshaVaani पर प्रकाशित</dt><dd>{formatDate(record.publishedAt)}</dd></div>
            <div><dt>अंतिम सत्यापन</dt><dd>{formatDate(record.lastVerifiedAt)}</dd></div>
          </dl>
        </section>

        <section className="page-card detail-section">
          <h2>किस पर लागू है?</h2>
          <div className="detail-status-row">
            <span className="page-status page-status-applicability">{applicabilityLabel(record.applicability.status)}</span>
          </div>
          <p>{record.applicability.explanation}</p>
          {record.audience.length ? (
            <div className="detail-tag-row">
              {record.audience.map((audience) => <span className="detail-tag" key={audience}>{audience}</span>)}
            </div>
          ) : null}
          <div className="page-callout page-callout-warning">
            <strong>लागू होने की सीमा</strong>
            <p>यह विवरण केवल दर्ज स्रोत और समीक्षा की स्थिति बताता है। जिन पदों, संवर्गों या शर्तों की पुष्टि नहीं है, उन्हें स्वतः लागू न मानें। किसी विवाद या व्यक्तिगत सेवा-मामले में मूल आदेश और सक्षम विभागीय प्राधिकारी से पुष्टि करें।</p>
          </div>
        </section>

        <section className="page-card detail-section detail-explanation">
          <div className="page-card-heading">
            <div><h2>सरल हिंदी में व्याख्या</h2><p>मूल दस्तावेज़ से अलग, ShikshaVaani की संपादकीय व्याख्या।</p></div>
            <span className="page-status">व्याख्या</span>
          </div>
          <p className="detail-summary">{record.hindiExplanation.summary}</p>
          {record.hindiExplanation.keyPoints.length ? (
            <>
              <h3>मुख्य बातें</h3>
              <ul className="page-list">{record.hindiExplanation.keyPoints.map((point, index) => <li key={index}>{point}</li>)}</ul>
            </>
          ) : null}
          {record.hindiExplanation.requiredActions.length ? (
            <>
              <h3>क्या कार्रवाई अपेक्षित है?</h3>
              <ul className="page-list">{record.hindiExplanation.requiredActions.map((action, index) => <li key={index}>{action}</li>)}</ul>
            </>
          ) : null}
          {record.hindiExplanation.cautions.length ? (
            <div className="page-callout page-callout-warning">
              <strong>सावधानियाँ और अपवाद</strong>
              <ul className="page-list">{record.hindiExplanation.cautions.map((caution, index) => <li key={index}>{caution}</li>)}</ul>
            </div>
          ) : null}
        </section>

        <section className="page-card detail-section">
          <h2>मूल सरकारी स्रोत</h2>
          <p><strong>{record.source.authorityName}</strong> · {record.source.sourceName}</p>
          <div className="page-inline-links detail-source-actions">
            <a className="detail-primary-link" href={record.originalDocumentUrl} target="_blank" rel="noopener noreferrer">मूल आदेश / PDF खोलें</a>
            <a className="text-link" href={record.source.sourceUrl} target="_blank" rel="noopener noreferrer">जारीकर्ता का स्रोत पृष्ठ</a>
            {record.source.authorityEvidenceUrl ? <a className="text-link" href={record.source.authorityEvidenceUrl} target="_blank" rel="noopener noreferrer">आधिकारिक संबंध का प्रमाण</a> : null}
          </div>
          <p className="page-muted">स्रोत की जाँच: {record.source.lastCheckedAt ? formatDate(record.source.lastCheckedAt) : formatDate(record.lastVerifiedAt)}। मूल दस्तावेज़ का अर्थ और लागू स्थिति पढ़ने से पहले स्वयं भी जाँचें।</p>
        </section>

        {relatedRecords.length ? (
          <section className="page-card detail-section">
            <h2>संबंधित और प्रतिस्थापन दस्तावेज़</h2>
            <div className="page-link-grid">
              {relatedRecords.map((related) => (
                <Link className="page-result-card" href={`/content/${related.slug}/`} key={related.id}>
                  <strong>{related.title}</strong>
                  <span>{supersedingIds.has(related.id) ? "इस आदेश के स्थान पर बाद में जारी" : "संबंधित जानकारी"} · {related.issuer}</span>
                  <span>{related.summary}</span>
                </Link>
              ))}
            </div>
          </section>
        ) : null}

        {record.versionHistory?.length ? (
          <section className="page-card detail-section">
            <h2>संस्करण और संशोधन इतिहास</h2>
            <ol className="detail-history">
              {record.versionHistory.map((revision, index) => (
                <li key={`${revision.versionLabel}-${revision.publishedAt}-${index}`}>
                  <strong>{revision.versionLabel}</strong>
                  <time dateTime={revision.publishedAt}>{formatDate(revision.publishedAt)}</time>
                  <p>{revision.changeSummary}</p>
                </li>
              ))}
            </ol>
          </section>
        ) : (
          <section className="page-card detail-section">
            <h2>संस्करण जानकारी</h2>
            <p>वर्तमान प्रकाशित संस्करण: {record.versionLabel}। इस रिकॉर्ड के लिए अतिरिक्त सार्वजनिक संशोधन इतिहास उपलब्ध नहीं है।</p>
          </section>
        )}

        <div className="detail-footer-actions">
          <Link className="text-link" href="/corrections">इस जानकारी में गलती रिपोर्ट करें</Link>
          <Link className="text-link" href={`/category/${record.categorySlug}/`}>इस श्रेणी की और जानकारी देखें</Link>
        </div>
      </div>
    </PublicPageLayout>
  );
}
