import Link from "next/link";
import type { ReactNode } from "react";

export function PublicPageLayout({ children }: { children: ReactNode }) {
  return (
    <div className="page-shell">
      <header className="page-header">
        <div className="container page-header-inner">
          <Link className="brand" href="/" aria-label="ShikshaVaani मुख्य पृष्ठ">
            <span className="brand-mark">शि</span>
            <span>
              <span className="brand-name">ShikshaVaani</span>
              <span className="brand-tag">शिक्षकों तक सही सूचना, सरल भाषा में</span>
            </span>
          </Link>
          <nav className="page-nav" aria-label="मुख्य नेविगेशन">
            <Link href="/updates">ताज़ा अपडेट</Link>
            <Link href="/reports">रिपोर्ट्स</Link>
            <Link href="/resources">संसाधन</Link>
            <Link href="/about">हमारे बारे में</Link>
          </nav>
        </div>
      </header>
      <main className="page-main">{children}</main>
      <footer className="footer">
        <div className="container">
          <div className="footer-grid">
            <div>
              <Link className="brand" href="/">
                <span className="brand-mark">शि</span>
                <span className="brand-name" style={{ color: "#fff" }}>ShikshaVaani</span>
              </Link>
              <p>मध्यप्रदेश के शिक्षकों के लिए सूचना, सरल हिंदी व्याख्या और शैक्षणिक संसाधन।</p>
            </div>
            <nav className="footer-links" aria-label="सहायक लिंक">
              <Link href="/about">हमारे बारे में</Link>
              <Link href="/contact">संपर्क</Link>
              <Link href="/corrections">सुधार अनुरोध</Link>
              <Link href="/privacy">गोपनीयता</Link>
              <Link href="/disclaimer">अस्वीकरण</Link>
            </nav>
          </div>
          <div className="footer-bottom">
            © {new Date().getFullYear()} ShikshaVaani. यह पोर्टल सरकारी विभाग की आधिकारिक वेबसाइट नहीं है।
          </div>
        </div>
      </footer>
    </div>
  );
}
