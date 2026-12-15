import type { Metadata } from "next";
import Link from "next/link";
import { notFound } from "next/navigation";
import { PublicPageLayout } from "../../../components/public-shell";
import { getCategoryBySlug, portalCategories } from "../../../lib/categories";
import { getPublishedContentByCategory } from "../../../lib/content-registry";

export const dynamicParams = false;

export function generateStaticParams() {
  return portalCategories.map(({ slug }) => ({ slug }));
}

export async function generateMetadata({
  params
}: {
  params: Promise<{ slug: string }>;
}): Promise<Metadata> {
  const { slug } = await params;
  const category = getCategoryBySlug(slug);
  if (!category) return { title: "श्रेणी नहीं मिली" };
  return {
    title: category.title,
    description: category.description
  };
}

export default async function CategoryPage({
  params
}: {
  params: Promise<{ slug: string }>;
}) {
  const { slug } = await params;
  const category = getCategoryBySlug(slug);
  if (!category) notFound();
  const records = getPublishedContentByCategory(slug);

  return (
    <PublicPageLayout>
      <div className="container page-content">
        <div className="page-breadcrumb"><Link href="/">मुखपृष्ठ</Link><span>/</span><span>श्रेणियाँ</span><span>/</span><strong>{category.shortTitle}</strong></div>
        <div className="page-kicker">शिक्षक सूचना एवं संसाधन</div>
        <h1 className="page-title">{category.title}</h1>
        <p className="page-description">{category.description}</p>
        <section className="page-card" aria-labelledby="category-content-heading">
          <div className="page-card-heading">
            <div>
              <h2 id="category-content-heading">इस श्रेणी की सामग्री</h2>
              <p>केवल प्रकाशित और स्रोत-जाँचे गए रिकॉर्ड यहाँ दिखाई देंगे।</p>
            </div>
            <span className="page-status">{records.length ? `${records.length} प्रकाशित रिकॉर्ड` : "सत्यापित सामग्री लंबित"}</span>
          </div>
          {records.length ? (
            <div className="page-link-grid">
              {records.map((record) => (
                <article className="page-result-card" key={record.id}>
                  <Link className="detail-card-title" href={`/content/${record.slug}/`}>{record.title}</Link>
                  <span>{record.issuer}{record.documentNumber ? ` • ${record.documentNumber}` : ""}</span>
                  <span>{record.summary}</span>
                  <span>जारी: {record.issueDate ?? "उपलब्ध नहीं"} • अंतिम सत्यापन: {record.lastVerifiedAt}</span>
                  <div className="page-inline-links">
                    <a className="text-link" href={record.originalDocumentUrl} target="_blank" rel="noopener noreferrer">मूल दस्तावेज़ देखें</a>
                    <Link className="text-link" href="/updates">सभी अपडेट</Link>
                  </div>
                </article>
              ))}
            </div>
          ) : (
            <div className="page-empty">
              <strong>अभी कोई सत्यापित सामग्री प्रकाशित नहीं है</strong>
              <p>हम अपुष्ट आदेश, अनुमानित तारीखें या उदाहरण के नाम पर नकली सरकारी सूचना नहीं दिखाते। सामग्री उपलब्ध होने पर यहाँ मूल स्रोत, संबंधित तिथियाँ और लागू होने की स्थिति दी जाएगी।</p>
            </div>
          )}
        </section>
        <div className="page-inline-links">
          <Link href="/search">इस विषय को खोजें</Link>
          <Link href="/updates">सभी अपडेट देखें</Link>
          <Link href="/resources">संसाधन पुस्तकालय</Link>
        </div>
        <section className="page-related">
          <h2>अन्य श्रेणियाँ</h2>
          <div className="page-link-grid">
            {portalCategories.filter((item) => item.slug !== category.slug).slice(0, 4).map((item) => (
              <Link className="page-result-card" key={item.slug} href={`/category/${item.slug}`}>
                <strong>{item.shortTitle}</strong>
                <span>{item.description}</span>
              </Link>
            ))}
          </div>
        </section>
      </div>
    </PublicPageLayout>
  );
}
