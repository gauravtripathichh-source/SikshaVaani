import type { Metadata } from "next";

export const metadata: Metadata = {
  title: "संपादकीय CMS",
  description: "ShikshaVaani का सुरक्षित संपादकीय प्रबंधन क्षेत्र।",
  robots: { index: false, follow: false },
};

export default function CmsLayout({ children }: Readonly<{ children: React.ReactNode }>) {
  return children;
}
