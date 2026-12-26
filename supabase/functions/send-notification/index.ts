// send-notification: pushes a notification to the PARTNER's devices.
//
// Caller: an authenticated app user (publishable key + JWT) after creating a
// letter, mood, memory, doodle, calendar event or bucket item. Secret-key
// callers (internal services) may target an explicit user_id.
//
// Flow: resolve caller → active couple → partner; honor
// notification_preferences; fan out to device_tokens via FCM HTTP v1.
// FCM needs a service-account JSON in the FCM_SERVICE_ACCOUNT env secret.
import "@supabase/functions-js/edge-runtime.d.ts";
import { withSupabase } from "@supabase/server";

const CATEGORIES = [
  "letters",
  "moods",
  "memories",
  "doodles",
  "calendar",
  "bucket_items",
  "shared_canvas",
] as const;
type Category = (typeof CATEGORIES)[number];

const MAX_TITLE = 120;
const MAX_BODY = 500;

interface PushPayload {
  title: string;
  body: string;
  data?: Record<string, string>;
}

function bad(status: number, message: string): Response {
  return Response.json({ error: message }, { status });
}

function isCategory(value: unknown): value is Category {
  return typeof value === "string" &&
    (CATEGORIES as readonly string[]).includes(value);
}

// ── FCM HTTP v1 ──────────────────────────────────────────────────────────────

function base64url(bytes: Uint8Array): string {
  let bin = "";
  for (const b of bytes) bin += String.fromCharCode(b);
  return btoa(bin).replaceAll("+", "-").replaceAll("/", "_").replaceAll("=", "");
}

function pemToDer(pem: string): Uint8Array<ArrayBuffer> {
  const body = pem
    .replace(/-----(BEGIN|END) PRIVATE KEY-----/g, "")
    .replace(/\s+/g, "");
  const bin = atob(body);
  const bytes = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) bytes[i] = bin.charCodeAt(i);
  return bytes;
}

interface ServiceAccount {
  project_id: string;
  client_email: string;
  private_key: string;
}

async function accessToken(sa: ServiceAccount): Promise<string> {
  const now = Math.floor(Date.now() / 1000);
  const header = base64url(
    new TextEncoder().encode(JSON.stringify({ alg: "RS256", typ: "JWT" })),
  );
  const claims = base64url(
    new TextEncoder().encode(JSON.stringify({
      iss: sa.client_email,
      scope: "https://www.googleapis.com/auth/firebase.messaging",
      aud: "https://oauth2.googleapis.com/token",
      iat: now,
      exp: now + 3600,
    })),
  );
  const input = `${header}.${claims}`;
  const key = await crypto.subtle.importKey(
    "pkcs8",
    pemToDer(sa.private_key),
    { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const signature = await crypto.subtle.sign(
    "RSASSA-PKCS1-v1_5",
    key,
    new TextEncoder().encode(input) as BufferSource,
  );
  const assertion = `${input}.${base64url(new Uint8Array(signature))}`;

  const res = await fetch("https://oauth2.googleapis.com/token", {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({
      grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
      assertion,
    }),
  });
  if (!res.ok) throw new Error(`oauth ${res.status}: ${await res.text()}`);
  const json = await res.json();
  return json.access_token as string;
}

/// Returns true when FCM accepted the message; UNREGISTERED/NOT_FOUND
/// tokens are reported so the caller can prune them.
async function sendFcm(
  sa: ServiceAccount,
  token: string,
  bearer: string,
  push: PushPayload,
): Promise<{ ok: boolean; gone: boolean; error?: string }> {
  const res = await fetch(
    `https://fcm.googleapis.com/v1/projects/${sa.project_id}/messages:send`,
    {
      method: "POST",
      headers: {
        Authorization: `Bearer ${bearer}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify({
        message: {
          token,
          notification: { title: push.title, body: push.body },
          data: push.data ?? {},
          android: {
            priority: "high",
            notification: { channel_id: "duodle_messages" },
          },
        },
      }),
    },
  );
  if (res.ok) return { ok: true, gone: false };
  const text = await res.text();
  const gone = res.status === 404 ||
    text.includes("UNREGISTERED") || text.includes("NOT_FOUND");
  return { ok: false, gone, error: `fcm ${res.status}: ${text.slice(0, 200)}` };
}

// ── Handler ─────────────────────────────────────────────────────────────────

export default {
  fetch: withSupabase({ auth: ["publishable", "secret"] }, async (req, ctx) => {
    if (req.method !== "POST") return bad(405, "method not allowed");

    let input: {
      user_id?: string;
      category?: string;
      title?: string;
      body?: string;
      data?: Record<string, unknown>;
    };
    try {
      input = await req.json();
    } catch {
      return bad(400, "body must be JSON");
    }

    const category = input.category;
    if (!isCategory(category)) {
      return bad(400, `category must be one of: ${CATEGORIES.join(", ")}`);
    }
    const title = (input.title ?? "").trim().slice(0, MAX_TITLE);
    const bodyText = (input.body ?? "").trim().slice(0, MAX_BODY);
    if (!title || !bodyText) return bad(400, "title and body are required");
    const data: Record<string, string> = {};
    for (const [k, v] of Object.entries(input.data ?? {})) {
      if (typeof v !== "object" && v !== null) data[k] = String(v);
    }

    const admin = ctx.supabaseAdmin;

    // Caller identity: ctx user when exposed, else the bearer JWT.
    let callerId: string | null = ctx.userId ?? ctx.user?.id ?? null;
    if (!callerId) {
      const auth = req.headers.get("Authorization") ?? "";
      if (auth.startsWith("Bearer ")) {
        const { data: userData } = await admin.auth.getUser(auth.slice(7));
        callerId = userData?.user?.id ?? null;
      }
    }
    if (!callerId) return bad(401, "missing caller identity");

    // Recipient: explicit user_id only for secret (server) callers,
    // otherwise the caller's active partner.
    let recipient: string | null = null;
    if (ctx.authMode === "secret" && typeof input.user_id === "string") {
      recipient = input.user_id;
    } else {
      const { data: membership, error } = await admin
        .from("couple_members")
        .select("couple_id")
        .eq("user_id", callerId)
        .is("left_at", null)
        .maybeSingle();
      if (error) return bad(500, `membership: ${error.message}`);
      if (!membership) return bad(409, "caller has no active room");
      const { data: partner, error: pErr } = await admin
        .from("couple_members")
        .select("user_id")
        .eq("couple_id", membership.couple_id)
        .neq("user_id", callerId)
        .is("left_at", null)
        .maybeSingle();
      if (pErr) return bad(500, `partner: ${pErr.message}`);
      recipient = partner?.user_id ?? null;
    }
    if (!recipient) return bad(409, "no partner in the room");
    if (recipient === callerId) return bad(400, "cannot notify yourself");

    // Preference: absent row means enabled (schema default).
    const { data: pref } = await admin
      .from("notification_preferences")
      .select("enabled")
      .eq("user_id", recipient)
      .eq("category", category)
      .maybeSingle();
    if (pref && pref.enabled === false) {
      return Response.json({ sent: 0, skipped: "preference-off" });
    }

    const { data: tokens, error: tErr } = await admin
      .from("device_tokens")
      .select("token")
      .eq("user_id", recipient);
    if (tErr) return bad(500, `tokens: ${tErr.message}`);
    if (!tokens || tokens.length === 0) {
      return Response.json({ sent: 0, skipped: "no-devices" });
    }

    const raw = Deno.env.get("FCM_SERVICE_ACCOUNT");
    if (!raw) return bad(503, "FCM_SERVICE_ACCOUNT is not configured");
    let sa: ServiceAccount;
    try {
      sa = JSON.parse(raw);
    } catch {
      return bad(503, "FCM_SERVICE_ACCOUNT is not valid JSON");
    }
    const bearer = await accessToken(sa);

    const push: PushPayload = { title, body: bodyText, data };
    const stale: string[] = [];
    const failures: string[] = [];
    let sent = 0;
    for (const row of tokens) {
      const result = await sendFcm(sa, row.token, bearer, push);
      if (result.ok) sent++;
      else {
        failures.push(result.error ?? "unknown");
        if (result.gone) stale.push(row.token);
      }
    }
    if (stale.length > 0) {
      // UNREGISTERED tokens can never succeed again: prune them.
      await admin.from("device_tokens").delete().in("token", stale);
    }
    return Response.json({
      sent,
      failed: failures.length,
      pruned: stale.length,
      devices: tokens.length,
    });
  }),
};
