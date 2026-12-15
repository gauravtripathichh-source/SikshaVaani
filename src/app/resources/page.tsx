import type { Metadata } from "next";
import Link from "next/link";
import { PublicPageLayout } from "../../components/public-shell";
import { canDownloadResource, getPublishedResources } from "../../lib/content-registry";

export const metadata: Metadata = {
  title: "संसाधन पुस्तकालय",
  description: "शिक्षकों के लिए चुनी हुई अध्ययन और शिक्षण सामग्री।"
};

function rightsLabel(status: string): string {
  switch (status) {
    case "allowed": return "उपयोग अनुमति दर्ज";
    case "restricted": return "उपयोग प्रतिबंधित";
    case "not_applicable": return "अधिकार लागू नहीं";
    default: return "अधिकार पुष्टि लंबित";
  }
}

export default function ResourcesPage() {
  const resources = getPublishedResources();

  return (
    <PublicPageLayout>
      <div className="container page-content">
        <div className="page-breadcrumb"><Link href="/">मुखपृष्ठ</Link><span>/</span><strong>संसाधन पुस्तकालय</strong></div>
        <div className="page-kicker">पढ़ने और पढ़ाने के लिए</div>
        <h1 className="page-title">संसाधन पुस्तकालय</h1>
        <p className="page-description">नोट्स, कार्यपत्रक, प्रश्नपत्र और शिक्षण सामग्री को विषय, स्तर और सामग्री के प्रकार के अनुसार व्यवस्थित किया जाएगा।</p>
        <section className="page-card">
          {resources.length ? (
            <>
              <div className="page-card-heading"><h2>प्रकाशित संसाधन</h2><span className="page-status">स्रोत जाँचा गया</span></div>
              <div className="page-link-grid">
                {resources.map((resource) => (
                  <article className="page-result-card" key={resource.id}>
                    <strong>{resource.title}</strong>
                    <span>{[resource.classLevel, resource.subject, resource.resourceType, resource.language].filter(Boolean).join(" • ")}</span>
                    <span>{resource.description}</span>
                    <span>लेखक / प्रकाशक: {resource.authorOrPublisher} • संस्करण: {resource.versionLabel}</span>
                    <span>उपयोग अधिकार: {rightsLabel(resource.rightsStatus)}</span>
                    <div className="page-inline-links">
                      <a className="text-link" href={canDownloadResource(resource) ? resource.downloadUrl : resource.sourceUrl} target="_blank" rel="noopener noreferrer">
                        {canDownloadResource(resource) ? "संसाधन खोलें / डाउनलोड करें" : "मूल स्रोत देखें"}
                      </a>
                    </div>
                  </article>
                ))}
              </div>
            </>
          ) : (
            <div className="page-empty"><strong>संसाधन संग्रह तैयार किया जा रहा है</strong><p>कोई भी सामग्री तभी उपलब्ध कराई जाएगी जब उसका मूल स्रोत, उपयोग-अधिकार/लाइसेंस और संस्करण स्पष्ट हो।</p></div>
          )}
        </section>
        <div className="page-inline-links"><Link href="/category/learning-resources">नोट्स एवं अधिगम संसाधन</Link><Link href="/search">विषय खोजें</Link></div>
      </div>
    </PublicPageLayout>
  );
}
