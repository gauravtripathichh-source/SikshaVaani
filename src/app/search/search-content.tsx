"use client";

import Link from "next/link";
import { useSearchParams } from "next/navigation";
import { findMatchingCategories, portalCategories } from "../../lib/categories";
import { searchPublishedContent, searchPublishedResources } from "../../lib/content-registry";

function rightsLabel(status: string): string {
  switch (status) {
    case "allowed": return "उपयोग अनुमति दर्ज";
    case "restricted": return "उपयोग प्रतिबंधित";
    case "not_applicable": return "अधिकार लागू नहीं";
    default: return "अधिकार पुष्टि लंबित";
  }
}

export function SearchContent() {
  const searchParams = useSearchParams();
  const query = (searchParams.get("q") ?? "").trim().slice(0, 120);
  const contentMatches = query ? searchPublishedContent(query) : [];
  const resourceMatches = query ? searchPublishedResources(query) : [];
  const categoryMatches = query ? findMatchingCategories(query) : [];

  return (
    <div className="container page-content">
      <div className="page-breadcrumb"><Link href="/">मुखपृष्ठ</Link><span>/</span><strong>खोज</strong></div>
      <div className="page-kicker">ShikshaVaani खोज</div>
      <h1 className="page-title">आपकी जानकारी, सही श्रेणी में</h1>
      <p className="page-description">किसी आदेश, सेवा-विषय, वेतन, परीक्षा या अध्ययन सामग्री से जुड़ा विषय लिखें।</p>
      <form className="page-search" action="/search/" method="get">
        <label className="sr-only" htmlFor="site-search">खोज शब्द</label>
        <input id="site-search" name="q" type="search" maxLength={120} defaultValue={query} placeholder="जैसे DA, अवकाश, Education Portal 3.0…" />
        <button type="submit">खोजें</button>
      </form>
      <div className="page-search-note">
        खोज प्रकाशित, स्रोत-जाँचे गए आदेशों और संसाधनों के शीर्षक, आदेश क्रमांक, जारीकर्ता, सारांश और tags में मिलान करती है। अभी कोई सत्यापित सामग्री प्रकाशित न होने पर नीचे विषय-श्रेणी सुझाव दिखेंगे।
      </div>

      {query ? (
        <>
          <section className="page-card search-results" aria-live="polite">
            <div className="page-card-heading">
              <div><h2>“{query}” के लिए प्रकाशित आदेश और सूचनाएँ</h2><p>{contentMatches.length} प्रकाशित रिकॉर्ड मिले</p></div>
            </div>
            {contentMatches.length ? (
              <div className="page-link-grid">
                {contentMatches.map((record) => (
                  <article className="page-result-card" key={record.id}>
                    <Link className="detail-card-title" href={`/content/${record.slug}/`}>{record.title}</Link>
                    <span>{record.issuer}{record.documentNumber ? ` • ${record.documentNumber}` : ""}</span>
                    <span>{record.summary}</span>
                    <span>जारी: {record.issueDate ?? "उपलब्ध नहीं"} • वैधता: {record.validity}</span>
                    <a className="text-link" href={record.originalDocumentUrl} target="_blank" rel="noopener noreferrer">मूल दस्तावेज़ देखें</a>
                  </article>
                ))}
              </div>
            ) : (
              <div className="page-empty"><strong>इस शब्द से कोई प्रकाशित आदेश या सूचना नहीं मिली</strong><p>सिर्फ प्रकाशित और स्रोत-जाँचे गए रिकॉर्ड खोज में शामिल होते हैं।</p></div>
            )}
          </section>

          <section className="page-card search-results page-card-spaced">
            <div className="page-card-heading">
              <div><h2>“{query}” के लिए शैक्षणिक संसाधन</h2><p>{resourceMatches.length} प्रकाशित संसाधन मिले</p></div>
            </div>
            {resourceMatches.length ? (
              <div className="page-link-grid">
                {resourceMatches.map((resource) => (
                  <article className="page-result-card" key={resource.id}>
                    <Link className="detail-card-title" href={`/resource/${resource.slug}/`}>{resource.title}</Link>
                    <span>{[resource.classLevel, resource.subject, resource.resourceType, resource.language].filter(Boolean).join(" • ")}</span>
                    <span>{resource.description}</span>
                    <span>उपयोग अधिकार: {rightsLabel(resource.rightsStatus)}</span>
                    <a className="text-link" href={resource.rightsStatus === "allowed" && resource.downloadUrl ? resource.downloadUrl : resource.sourceUrl} target="_blank" rel="noopener noreferrer">
                      {resource.rightsStatus === "allowed" && resource.downloadUrl ? "संसाधन खोलें / डाउनलोड करें" : "मूल स्रोत देखें"}
                    </a>
                  </article>
                ))}
              </div>
            ) : (
              <div className="page-empty"><strong>इस शब्द से कोई प्रकाशित संसाधन नहीं मिला</strong><p>अधिकार और स्रोत जाँच पूरी किए बिना कोई सामग्री डाउनलोड के लिए नहीं दिखाई जाएगी।</p></div>
            )}
          </section>

          <section className="page-card search-results page-card-spaced">
            <div className="page-card-heading">
              <div><h2>विषय-श्रेणी सुझाव</h2><p>{categoryMatches.length} संबंधित श्रेणी मिली</p></div>
            </div>
            {categoryMatches.length ? (
              <div className="page-link-grid">
                {categoryMatches.map((category) => (
                  <Link className="page-result-card" href={`/category/${category.slug}/`} key={category.slug}>
                    <strong>{category.title}</strong><span>{category.description}</span>
                  </Link>
                ))}
              </div>
            ) : (
              <div className="page-empty"><strong>कोई संबंधित श्रेणी नहीं मिली</strong><p>खोज शब्द बदलें या नीचे उपलब्ध सभी विषय-श्रेणियाँ देखें।</p></div>
            )}
            <p className="page-search-note">श्रेणी सुझाव विषय का रास्ता बताते हैं; वे किसी सरकारी आदेश या प्रकाशित दस्तावेज़ का परिणाम नहीं हैं।</p>
          </section>
        </>
      ) : (
        <div className="page-card page-empty">
          <strong>खोज शुरू करने के लिए कोई विषय लिखें</strong>
          <p>उदाहरण: नियुक्ति, अवकाश, DA, परीक्षा, Education Portal 3.0 या नोट्स।</p>
        </div>
      )}

      <section className="page-related">
        <h2>सभी विषय-श्रेणियाँ</h2>
        <div className="page-link-grid">
          {portalCategories.map((category) => (
            <Link className="page-result-card" href={`/category/${category.slug}/`} key={category.slug}>
              <strong>{category.title}</strong><span>{category.description}</span>
            </Link>
          ))}
        </div>
      </section>
    </div>
  );
}
