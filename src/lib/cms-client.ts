export const SUPABASE_URL = process.env.NEXT_PUBLIC_SUPABASE_URL ?? "";
export const SUPABASE_PUBLISHABLE_KEY = process.env.NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY ?? "";

export type CmsAuthUser = {
  id: string;
  email?: string;
  user_metadata?: Record<string, unknown>;
};

export type CmsSession = {
  access_token: string;
  refresh_token: string;
  expires_at: number;
  user: CmsAuthUser;
};

const SESSION_KEY = "shikshavaani.cms.session.v1";
const API_BASE = SUPABASE_URL.endsWith('/') ? SUPABASE_URL.slice(0, -1) : SUPABASE_URL;

export class CmsApiError extends Error {
  status: number;
  code?: string;
  constructor(message: string, status: number, code?: string) {
    super(message);
    this.name = "CmsApiError";
    this.status = status;
    this.code = code;
  }
}

function assertConfigured(): void {
  if (!SUPABASE_URL || !SUPABASE_PUBLISHABLE_KEY) {
    throw new CmsApiError(
      "CMS configuration is missing. Set NEXT_PUBLIC_SUPABASE_URL and NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY.",
      503,
    );
  }
}

function saveSession(session: Record<string, unknown>): CmsSession {
  const expiresIn = Number(session.expires_in ?? 3600);
  const value: CmsSession = {
    access_token: String(session.access_token ?? ""),
    refresh_token: String(session.refresh_token ?? ""),
    expires_at: Date.now() + expiresIn * 1000,
    user: session.user as CmsAuthUser,
  };
  if (!value.access_token || !value.refresh_token || !value.user?.id) {
    throw new CmsApiError("The authentication provider returned an incomplete session.", 502);
  }
  sessionStorage.setItem(SESSION_KEY, JSON.stringify(value));
  return value;
}

export function getStoredSession(): CmsSession | null {
  if (typeof window === "undefined") return null;
  const raw = sessionStorage.getItem(SESSION_KEY);
  if (!raw) return null;
  try {
    const session = JSON.parse(raw) as CmsSession;
    if (!session.access_token || !session.refresh_token || !session.user?.id) {
      sessionStorage.removeItem(SESSION_KEY);
      return null;
    }
    return session;
  } catch {
    sessionStorage.removeItem(SESSION_KEY);
    return null;
  }
}

export function clearSession(): void {
  if (typeof window !== "undefined") sessionStorage.removeItem(SESSION_KEY);
}

async function authRequest(path: string, body: Record<string, unknown>): Promise<Record<string, unknown>> {
  assertConfigured();
  const response = await fetch(`${API_BASE}/auth/v1/${path}`, {
    method: "POST",
    headers: {
      apikey: SUPABASE_PUBLISHABLE_KEY,
      "Content-Type": "application/json",
    },
    body: JSON.stringify(body),
    cache: "no-store",
  });
  const payload = await response.json().catch(() => ({})) as Record<string, unknown>;
  if (!response.ok) {
    throw new CmsApiError(
      String(payload.msg ?? payload.message ?? payload.error_description ?? payload.error ?? "Authentication failed."),
      response.status,
      String(payload.code ?? ""),
    );
  }
  return payload;
}

export async function signIn(email: string, password: string): Promise<CmsSession> {
  const payload = await authRequest("token?grant_type=password", { email, password });
  return saveSession(payload);
}

export async function signUp(email: string, password: string, displayName: string): Promise<CmsSession | null> {
  const payload = await authRequest("signup", {
    email,
    password,
    data: { display_name: displayName },
    options: {
      emailRedirectTo: typeof window !== "undefined" ? `${window.location.origin}/cms/` : undefined,
    },
  });
  if (payload.access_token && payload.refresh_token) return saveSession(payload);
  return null;
}

export function acceptEmailVerificationRedirect(): CmsSession | null {
  if (typeof window === "undefined" || !window.location.hash) return null;
  const params = new URLSearchParams(window.location.hash.slice(1));
  const accessToken = params.get("access_token");
  const refreshToken = params.get("refresh_token");
  if (!accessToken || !refreshToken) return null;

  const userId = params.get("user_id");
  // The Auth endpoint can return a hash session without the user object.
  // The authenticated Edge Function supplies the authoritative identity later.
  const session: CmsSession = {
    access_token: accessToken,
    refresh_token: refreshToken,
    expires_at: Date.now() + Number(params.get("expires_in") ?? 3600) * 1000,
    user: { id: userId ?? "pending-user" },
  };
  sessionStorage.setItem(SESSION_KEY, JSON.stringify(session));
  window.history.replaceState({}, document.title, window.location.pathname + window.location.search);
  return session;
}

async function refreshSession(session: CmsSession): Promise<CmsSession> {
  const payload = await authRequest("token?grant_type=refresh_token", {
    refresh_token: session.refresh_token,
  });
  return saveSession(payload);
}

async function validSession(): Promise<CmsSession> {
  let session = getStoredSession();
  if (!session) throw new CmsApiError("Please sign in to continue.", 401);
  if (session.expires_at - Date.now() < 60_000) {
    session = await refreshSession(session);
  }
  return session;
}

export async function cmsApi<T = unknown>(
  path: string,
  options: { method?: "GET" | "POST"; body?: Record<string, unknown> } = {},
): Promise<T> {
  assertConfigured();
  const method = options.method ?? "GET";
  let session = await validSession();

  const call = async (accessToken: string) => fetch(
    `${API_BASE}/functions/v1/cms-api/${path.split("/").filter(Boolean).join("/")}`,
    {
      method,
      headers: {
        apikey: SUPABASE_PUBLISHABLE_KEY,
        Authorization: `Bearer ${accessToken}`,
        ...(options.body ? { "Content-Type": "application/json" } : {}),
      },
      ...(options.body ? { body: JSON.stringify(options.body) } : {}),
      cache: "no-store",
    },
  );

  let response = await call(session.access_token);
  if (response.status === 401) {
    try {
      session = await refreshSession(session);
      response = await call(session.access_token);
    } catch {
      clearSession();
      throw new CmsApiError("Your session expired. Please sign in again.", 401);
    }
  }

  const payload = await response.json().catch(() => ({})) as Record<string, unknown>;
  if (!response.ok) {
    throw new CmsApiError(
      String(payload.error ?? "The CMS request could not be completed."),
      response.status,
      String(payload.code ?? ""),
    );
  }
  return payload.data as T;
}

export async function signOut(): Promise<void> {
  const session = getStoredSession();
  if (session && SUPABASE_URL && SUPABASE_PUBLISHABLE_KEY) {
    await fetch(`${API_BASE}/auth/v1/logout?scope=global`, {
      method: "POST",
      headers: {
        apikey: SUPABASE_PUBLISHABLE_KEY,
        Authorization: `Bearer ${session.access_token}`,
      },
    }).catch(() => undefined);
  }
  clearSession();
}
