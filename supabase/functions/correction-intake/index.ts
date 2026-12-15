import { withSupabase } from "npm:@supabase/server@1.10.0";

type Context = {
  supabaseAdmin: {
    rpc: (name: string, args?: Record<string, unknown>) => Promise<{
      data: unknown;
      error: { code?: string; message?: string } | null;
    }>;
  };
};

const allowedOrigins = new Set([
  "https://shikshavaani-preview.gauravtripathi-chh.workers.dev",
  "http://localhost:3000",
]);

function response(body: unknown, status: number, origin: string | null) {
  const headers: Record<string, string> = {
    "Content-Type": "application/json; charset=utf-8",
    "Cache-Control": "no-store",
    "X-Content-Type-Options": "nosniff",
    "Referrer-Policy": "no-referrer",
  };
  if (origin && allowedOrigins.has(origin)) {
    headers["Access-Control-Allow-Origin"] = origin;
    headers["Vary"] = "Origin";
  }
  return new Response(JSON.stringify(body), { status, headers });
}

function cleanString(value: unknown, maxLength: number): string | null {
  if (typeof value !== "string") return null;
  const valueTrimmed = value.trim();
  return valueTrimmed.length > 0 && valueTrimmed.length <= maxLength ? valueTrimmed : null;
}

async function fingerprint(ip: string): Promise<string> {
  const bytes = new TextEncoder().encode(ip);
  const digest = await crypto.subtle.digest("SHA-256", bytes);
  return Array.from(new Uint8Array(digest))
    .map((byte) => byte.toString(16).padStart(2, "0"))
    .join("");
}

const handler = withSupabase(
  { auth: "none" },
  async (request: Request, context: Context) => {
    const origin = request.headers.get("Origin");
    if (origin && !allowedOrigins.has(origin)) {
      return response({ error: "Origin is not allowed." }, 403, null);
    }

    if (request.method === "OPTIONS") {
      return new Response(null, {
        status: 204,
        headers: {
          "Access-Control-Allow-Origin": origin ?? "",
          "Access-Control-Allow-Methods": "POST, OPTIONS",
          "Access-Control-Allow-Headers": "Content-Type, apikey",
          "Access-Control-Max-Age": "600",
          "Vary": "Origin",
        },
      });
    }
    if (request.method !== "POST") return response({ error: "Method not allowed." }, 405, origin);

    const declaredLength = Number(request.headers.get("content-length") ?? "0");
    if (declaredLength > 12_000) return response({ error: "Request is too large." }, 413, origin);
    const raw = await request.text();
    if (raw.length > 12_000) return response({ error: "Request is too large." }, 413, origin);

    let body: Record<string, unknown>;
    try {
      const parsed: unknown = raw ? JSON.parse(raw) : {};
      body = parsed !== null && typeof parsed === "object" && !Array.isArray(parsed)
        ? parsed as Record<string, unknown>
        : {};
    } catch {
      return response({ error: "Please send valid form data." }, 400, origin);
    }

    // Honeypot field: bots are silently acknowledged, but no report is stored.
    if (typeof body.companyWebsite === "string" && body.companyWebsite.trim().length > 0) {
      return response({ ok: true, message: "आपकी रिपोर्ट दर्ज कर ली गई है।" }, 202, origin);
    }

    const targetUrl = cleanString(body.targetUrl, 2000);
    const reportType = cleanString(body.reportType, 40);
    const description = cleanString(body.description, 5000);
    const evidenceUrl = body.evidenceUrl ? cleanString(body.evidenceUrl, 2000) : null;
    const reporterContact = body.reporterContact ? cleanString(body.reporterContact, 200) : null;

    if (!targetUrl || !reportType || !description || description.length < 10) {
      return response({ error: "कृपया पेज का लिंक, रिपोर्ट का प्रकार और कम-से-कम 10 अक्षरों का विवरण दें।" }, 400, origin);
    }
    try {
      const parsedTarget = new URL(targetUrl);
      if (!["http:", "https:"].includes(parsedTarget.protocol)) throw new Error("bad URL");
      if (evidenceUrl) {
        const parsedEvidence = new URL(evidenceUrl);
        if (!["http:", "https:"].includes(parsedEvidence.protocol)) throw new Error("bad evidence URL");
      }
    } catch {
      return response({ error: "कृपया वैध http/https लिंक दर्ज करें।" }, 400, origin);
    }

    const ip = request.headers.get("cf-connecting-ip")
      ?? request.headers.get("x-real-ip")
      ?? request.headers.get("x-forwarded-for")?.split(",")[0]?.trim();
    if (!ip) return response({ error: "अनुरोध सत्यापित नहीं हो सका। कृपया पुनः प्रयास करें।" }, 400, origin);

    const ipFingerprint = await fingerprint(ip);
    const { data, error } = await context.supabaseAdmin.rpc("cms_api_submit_correction", {
      p_ip_fingerprint: ipFingerprint,
      p_target_url: targetUrl,
      p_report_type: reportType,
      p_description: description,
      p_evidence_url: evidenceUrl,
      p_reporter_contact: reporterContact,
    });

    if (error) {
      const status = error.code === "42501" ? 429
        : error.code === "22023" ? 400 : 500;
      return response({
        error: status === 429
          ? "इस नेटवर्क से अभी बहुत-सी रिपोर्ट मिली हैं। कृपया एक घंटे बाद पुनः प्रयास करें।"
          : status === 400 ? error.message
          : "रिपोर्ट दर्ज नहीं हो सकी। कृपया बाद में पुनः प्रयास करें।",
      }, status, origin);
    }

    return response({ ok: true, data }, 201, origin);
  },
);

export default { fetch: (request: Request) => handler(request) };
