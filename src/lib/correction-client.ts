export type CorrectionSubmission = {
  targetUrl: string;
  reportType: "incorrect_information" | "broken_link" | "outdated" | "rights_concern" | "other";
  description: string;
  evidenceUrl?: string;
  reporterContact?: string;
  companyWebsite?: string;
};

type CorrectionResponse = {
  ok?: boolean;
  data?: { id?: string; status?: string; message?: string };
  error?: string;
};

export async function submitCorrection(input: CorrectionSubmission): Promise<CorrectionResponse> {
  const supabaseUrl = process.env.NEXT_PUBLIC_SUPABASE_URL;
  const publishableKey = process.env.NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY;
  if (!supabaseUrl || !publishableKey) {
    throw new Error("फीडबैक सेवा अभी कॉन्फ़िगर नहीं है। कृपया बाद में प्रयास करें।");
  }

  const endpoint = new URL("/functions/v1/correction-intake", supabaseUrl).toString();
  const response = await fetch(endpoint, {
    method: "POST",
    headers: {
      "apikey": publishableKey,
      "Content-Type": "application/json",
    },
    body: JSON.stringify(input),
    cache: "no-store",
  });

  let payload: CorrectionResponse;
  try {
    payload = await response.json() as CorrectionResponse;
  } catch {
    throw new Error("सर्वर से सही जवाब नहीं मिला। कृपया बाद में प्रयास करें।");
  }

  if (!response.ok || !payload.ok && !payload.data) {
    throw new Error(payload.error || "रिपोर्ट दर्ज नहीं हो सकी। कृपया बाद में प्रयास करें।");
  }
  return payload;
}
