import { createClient } from "npm:@supabase/supabase-js@2";

const MAX_BODY_BYTES = 1_024;
const ID_PATTERN = /^[A-Za-z0-9_-]{1,128}$/;

class HttpError extends Error {
  readonly status: number;
  readonly code: string;

  constructor(status: number, code: string, message: string) {
    super(message);
    this.name = "HttpError";
    this.status = status;
    this.code = code;
  }
}

function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: {
      "content-type": "application/json; charset=utf-8",
      "cache-control": "no-store",
    },
  });
}

function errorResponse(error: unknown): Response {
  if (error instanceof HttpError) {
    return json({ error: error.code, message: error.message }, error.status);
  }
  console.error(
    "[update-locale] unexpected failure",
    error instanceof Error ? error.name : "unknown",
  );
  return json({
    error: "internal_error",
    message: "Something went wrong. Please try again.",
  }, 500);
}

function serviceClient() {
  const url = Deno.env.get("SUPABASE_URL");
  const key = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!url || !key) {
    throw new HttpError(503, "not_configured", "This service is temporarily unavailable.");
  }
  return createClient(url, key, {
    auth: { persistSession: false, autoRefreshToken: false },
  });
}

function callerId(req: Request): string {
  if (req.headers.get("x-autobase-role") !== "authenticated") {
    throw new HttpError(401, "unauthorized", "Please sign in to continue.");
  }
  const id = req.headers.get("x-autobase-user-id") ?? "";
  if (!ID_PATTERN.test(id)) {
    throw new HttpError(401, "unauthorized", "Please sign in to continue.");
  }
  return id;
}

async function readJson(req: Request): Promise<Record<string, unknown>> {
  const declared = Number(req.headers.get("content-length") ?? "0");
  if (Number.isFinite(declared) && declared > MAX_BODY_BYTES) {
    throw new HttpError(413, "payload_too_large", "The request is too large.");
  }
  const raw = await req.text();
  if (raw.length > MAX_BODY_BYTES) {
    throw new HttpError(413, "payload_too_large", "The request is too large.");
  }
  if (!raw) return {};
  let parsed: unknown;
  try {
    parsed = JSON.parse(raw);
  } catch {
    throw new HttpError(400, "invalid_json", "The request body must be valid JSON.");
  }
  if (!parsed || typeof parsed !== "object" || Array.isArray(parsed)) {
    throw new HttpError(400, "invalid_json", "The request body must be a JSON object.");
  }
  return parsed as Record<string, unknown>;
}

async function handle(req: Request): Promise<Response> {
  if (req.method !== "POST") {
    throw new HttpError(405, "method_not_allowed", "Use POST for this action.");
  }

  const caller = callerId(req);
  const body = await readJson(req);
  const locale = body.locale;
  if (locale !== "ar" && locale !== "en") {
    throw new HttpError(400, "invalid_locale", "Choose Arabic or English.");
  }

  const admin = serviceClient();
  const { data: profileData, error: profileError } = await admin
    .from("profiles")
    .select("user_id, status")
    .eq("user_id", caller)
    .maybeSingle();
  if (profileError) {
    console.error("[update-locale] profile lookup failed", profileError.code);
    throw new HttpError(500, "internal_error", "Something went wrong. Please try again.");
  }
  const profile = profileData as { user_id: string; status: string } | null;
  if (!profile) {
    throw new HttpError(409, "profile_required", "Complete your profile before continuing.");
  }
  if (profile.status !== "active") {
    throw new HttpError(403, "account_inactive", "This account is not active.");
  }

  const { data: updated, error: updateError } = await admin
    .from("profiles")
    .update({ locale, updated_at: new Date().toISOString() })
    .eq("user_id", caller)
    .select("user_id, locale")
    .maybeSingle();
  if (updateError) {
    console.error("[update-locale] update failed", updateError.code);
    throw new HttpError(500, "internal_error", "Something went wrong. Please try again.");
  }
  if (!updated) {
    throw new HttpError(500, "internal_error", "Something went wrong. Please try again.");
  }

  return json({ locale }, 200);
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response(null, { status: 204 });
  try {
    return await handle(req);
  } catch (error) {
    return errorResponse(error);
  }
});
