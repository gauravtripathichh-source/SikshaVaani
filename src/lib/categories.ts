export type PortalCategory = {
  slug: string;
  title: string;
  shortTitle: string;
  description: string;
  keywords: string[];
};

export const portalCategories: PortalCategory[] = [
  {
    slug: "department-orders",
    title: "विभागीय आदेश एवं परिपत्र",
    shortTitle: "आदेश एवं परिपत्र",
    description: "विभागीय आदेश, परिपत्र, नियुक्ति सूचनाएँ, संशोधन, स्पष्टीकरण और आधिकारिक निर्देश।",
    keywords: ["आदेश", "परिपत्र", "नियुक्ति", "संशोधन", "स्पष्टीकरण", "निर्देश", "dpi", "rsk"]
  },
  {
    slug: "important-notices",
    title: "महत्त्वपूर्ण सूचनाएँ एवं घोषणाएँ",
    shortTitle: "महत्त्वपूर्ण सूचनाएँ",
    description: "समय-सीमा, आवश्यक कार्रवाई, महत्त्वपूर्ण घोषणाएँ और समय-संवेदी विभागीय सूचनाएँ।",
    keywords: ["सूचना", "घोषणा", "अंतिम तिथि", "समय सीमा", "deadline", "notice", "महत्वपूर्ण"]
  },
  {
    slug: "digital-systems",
    title: "शिक्षा पोर्टल एवं डिजिटल सिस्टम",
    shortTitle: "पोर्टल अपडेट",
    description: "Education Portal 3.0 और अन्य आधिकारिक डिजिटल प्रणालियों के बदलाव, निर्देश और उपयोगकर्ता मार्गदर्शन।",
    keywords: ["education portal", "education portal 3.0", "डिजिटल", "पोर्टल", "यू डाइस", "udise", "login", "डेटा"]
  },
  {
    slug: "teacher-service-rules",
    title: "शिक्षक सेवा एवं कर्मचारी नियम",
    shortTitle: "सेवा एवं नियम",
    description: "नियुक्ति, सेवा शर्तें, अवकाश, पदोन्नति, वरिष्ठता, परिवीक्षा, सेवानिवृत्ति और सेवा-पुस्तिका से जुड़ी जानकारी।",
    keywords: ["सेवा", "नियम", "अवकाश", "पदोन्नति", "वरिष्ठता", "नियुक्ति", "service book", "retirement", "leave"]
  },
  {
    slug: "salary-finance-tax",
    title: "वेतन, वित्त एवं कर",
    shortTitle: "वेतन एवं वित्त",
    description: "वेतन, महँगाई भत्ता, एरियर, वेतन निर्धारण, वेतनवृद्धि, GPF/DPF/NPS और आयकर संबंधी सूचना।",
    keywords: ["वेतन", "da", "महंगाई भत्ता", "एरियर", "arrears", "pay fixation", "वेतन निर्धारण", "gpf", "dpf", "nps", "आयकर", "tax"]
  },
  {
    slug: "academic-exams",
    title: "शैक्षणिक एवं परीक्षा सूचनाएँ",
    shortTitle: "शिक्षा एवं परीक्षा",
    description: "शैक्षणिक कैलेंडर, पाठ्यक्रम, परीक्षा, आकलन, प्रशिक्षण, विद्यालय निर्देश और शैक्षणिक कार्यक्रम।",
    keywords: ["शैक्षणिक", "परीक्षा", "कैलेंडर", "पाठ्यक्रम", "आकलन", "प्रशिक्षण", "assessment", "exam", "syllabus"]
  },
  {
    slug: "learning-resources",
    title: "नोट्स एवं अधिगम संसाधन",
    shortTitle: "अध्ययन सामग्री",
    description: "चयनित नोट्स, कार्यपत्रक, अध्ययन सामग्री, शिक्षण संसाधन, प्रश्नपत्र और संदर्भ दस्तावेज़।",
    keywords: ["नोट्स", "अधिगम", "अध्ययन", "सामग्री", "वर्कशीट", "worksheet", "प्रश्नपत्र", "teaching", "resource"]
  },
  {
    slug: "hindi-explainers",
    title: "सरल हिंदी व्याख्या एवं कार्य-मार्गदर्शिका",
    shortTitle: "सरल हिंदी व्याख्या",
    description: "मूल स्रोत पर आधारित व्याख्या—आदेश में क्या कहा गया, किस पर लागू है और क्या कार्रवाई अपेक्षित है।",
    keywords: ["व्याख्या", "समझें", "क्या करें", "मार्गदर्शिका", "step by step", "सरल हिंदी", "action guide", "गाइड"]
  }
];

export function getCategoryBySlug(slug: string): PortalCategory | undefined {
  return portalCategories.find((category) => category.slug === slug);
}

function normalizeSearch(value: string): string {
  return value
    .toLocaleLowerCase("hi-IN")
    .normalize("NFKC")
    .replace(/[’‘'".,!?;:()\[\]{}]/g, " ")
    .replace(/\s+/g, " ")
    .trim();
}

export function findMatchingCategories(query: string): PortalCategory[] {
  const normalizedQuery = normalizeSearch(query);
  if (!normalizedQuery) return [];

  return portalCategories.filter((category) => {
    const searchableText = normalizeSearch([
      category.title,
      category.shortTitle,
      category.description,
      ...category.keywords
    ].join(" "));
    return searchableText.includes(normalizedQuery) ||
      normalizedQuery.split(" ").some((term) => term.length > 1 && searchableText.includes(term));
  });
}
