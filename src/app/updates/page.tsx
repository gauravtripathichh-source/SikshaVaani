import type { Metadata } from "next";
import Link from "next/link";
import { PublicPageLayout } from "../../components/public-shell";
import { getPublishedContent } from "../../lib/content-registry";

export const metadata: Metadata = {
  title: "ताज़ा अपडेट",
  description: "आधिकारिक विभागीय अपडेट और attributed reported coverage की अलग-अलग सूची।"
};

export default function UpdatesPage() {
  const records = getPublishedContent();

  return (
    <PublicPageLayout>
      <div className="container page-content">
        <div className="page-breadcrumb"><Link href="/">मुखपृष्ठ</Link><span>/</span><strong>ताज़ा अपडेट</strong></div>
        <div className="page-kicker">सूचना केंद्र</div>
        <h1 className="page-title">ताज़ा अपडेट</h1>
        <p className="page-description">आधिकारिक विभागीय सूचना और मीडिया में प्रकाशित रिपोर्ट को अलग-अलग पहचान के साथ रखा जाएगा।</p>
        <section className="page-card">
          <div className="page-card-heading">
            <div><h2>आधिकारिक अपडेट</h2><p>केवल प्रकाशित, स्रोत-जाँचे गए रिकॉर्ड।</p></div>
            <span className="page-status">मूल स्रोत आवश्यक</span>
          </div>
          {records.length ? (
            <div className="page-link-grid">
              {records.map((record) => (
                <article className="page-result-card" key={record.id}>
                  <Link className="detail-card-title" href={`/content/${record.slug}/`}>{record.title}</Link>
                  <span>{record.issuer}{record.documentNumber ? ` • ${record.documentNumber}` : ""}</span>
                  <span>{record.summary}</span>
                  <span>जारी: {record.issueDate ?? "उपलब्ध नहीं"} • लागू स्थिति: {record.applicability.status.replaceAll("_", " ")}</span>
                  <Link className="text-link" href={`/content/${record.slug}/`}>पूरी व्याख्या पढ़ें →</Link>
                  <div className="page-inline-links">
                    <a className="text-link" href={record.originalDocumentUrl} target="_blank" rel="noopener noreferrer">मूल दस्तावेज़ देखें</a>
                    <Link className="text-link" href={`/category/${record.categorySlug}/`}>श्रेणी देखें</Link>
                  </div>
                </article>
              ))}
            </div>
          ) : (
            <div className="page-empty">
              <strong>अभी कोई सत्यापित अपडेट प्रकाशित नहीं है</strong>
              <p>यहाँ केवल पहचान योग्य आधिकारिक स्रोत, मूल आदेश/दस्तावेज़ और संपादकीय समीक्षा पूरी होने के बाद सामग्री आएगी।</p>
            </div>
          )}
        </section>
        <section className="page-card page-card-spaced">
          <div className="page-card-heading"><h2>रिपोर्ट्स और सूत्रों के अनुसार</h2><span className="page-status page-status-reported">रिपोर्टेड — पुष्टि अलग</span></div>
          <div className="page-empty"><strong>अभी कोई attributed report सूचीबद्ध नहीं है</strong><p>रिपोर्टेड सामग्री को विभागीय आदेश नहीं बताया जाएगा। प्रत्येक प्रविष्टि के साथ प्रकाशक, मूल रिपोर्ट की तारीख और आधिकारिक पुष्टि की अलग स्थिति होगी।</p></div>
          <div className="page-inline-links"><Link href="/reports">रिपोर्ट्स और स्रोत का अलग पृष्ठ देखें</Link></div>
        </section>
        <div className="page-inline-links"><Link href="/category/department-orders">विभागीय आदेश</Link><Link href="/search">विषय खोजें</Link></div>
      </div>
    </PublicPageLayout>
  );
}
