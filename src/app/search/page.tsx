import type { Metadata } from "next";
import Link from "next/link";
import { PublicPageLayout } from "../../components/public-shell";
import { findMatchingCategories, portalCategories } from "../../lib/categories";

export const metadata: Metadata = {
  title: "खोज",
  description: "ShikshaVaani की विषय-श्रेणियों में खोजें।"
};

export default async function SearchPage({
  searchParams
}: {
  searchParams: Promise<{ q?: string }>;
}) {
  const { q = "" } = await searchParams;
  const query = q.trim().slice(0, 120);
  const matches = query ? findMatchingCategories(query) : [];

  return (
    <PublicPageLayout>
      <div className="container page-content">
        <div className="page-breadcrumb"><Link href="/">मुखपृष्ठ</Link><span>/</span><strong>खोज</strong></div>
        <div className="page-kicker">ShikshaVaani खोज</div>
        <h1 className="page-title">आपकी जानकारी, सही श्रेणी में</h1>
        <p className="page-description">किसी आदेश, सेवा-विषय, वेतन, परीक्षा या अध्ययन सामग्री से जुड़ा विषय लिखें।</p>
        <form className="page-search" action="/search" method="get">
          <label className="sr-only" htmlFor="site-search">खोज शब्द</label>
          <input id="site-search" name="q" type="search" maxLength={120} defaultValue={query} placeholder="जैसे DA, अवकाश, Education Portal 3.0…" />
          <button type="submit">खोजें</button>
        </form>
        <div className="page-search-note">
          अभी खोज उपलब्ध 8 विषय-श्रेणियों तक सीमित है। प्रकाशित आदेशों और संसाधनों का डेटा-संचालित search/filter अभी जोड़ा जाना बाकी है।
        </div>
        {query ? (
          <section className="page-card search-results" aria-live="polite">
            <div className="page-card-heading">
              <div><h2>“{query}” के लिए विषय मिलान</h2><p>{matches.length ? `${matches.length} संबंधित श्रेणी मिली` : "कोई संबंधित श्रेणी नहीं मिली"}</p></div>
            </div>
            {matches.length ? (
              <div className="page-link-grid">
                {matches.map((category) => (
                  <Link className="page-result-card" href={`/category/${category.slug}`} key={category.slug}>
                    <strong>{category.title}</strong><span>{category.description}</span>
                  </Link>
                ))}
              </div>
            ) : (
              <div className="page-empty">
                <strong>इस शब्द से कोई श्रेणी मेल नहीं खाती</strong>
                <p>खोज शब्द बदलें या नीचे उपलब्ध सभी विषय-श्रेणियाँ देखें।</p>
              </div>
            )}
            <p className="page-search-note">ध्यान दें: ये विषय-श्रेणी सुझाव हैं, किसी सरकारी आदेश या प्रकाशित दस्तावेज़ के search results नहीं।</p>
          </section>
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
              <Link className="page-result-card" href={`/category/${category.slug}`} key={category.slug}>
                <strong>{category.title}</strong><span>{category.description}</span>
              </Link>
            ))}
          </div>
        </section>
      </div>
    </PublicPageLayout>
  );
}
