import type { Metadata } from "next";
import { Suspense } from "react";
import { PublicPageLayout } from "../../components/public-shell";
import { SearchContent } from "./search-content";

export const metadata: Metadata = {
  title: "खोज",
  description: "ShikshaVaani की विषय-श्रेणियों में खोजें।"
};

export default function SearchPage() {
  return (
    <PublicPageLayout>
      <Suspense fallback={<div className="container page-content"><p>खोज लोड हो रही है…</p></div>}>
        <SearchContent />
      </Suspense>
    </PublicPageLayout>
  );
}
