// Kaddug Seriñ Saam Mbay — send-push
//
// Called by a Database Webhook on every INSERT into `notifications` (an
// announcement sent from the admin): forwards it as a push notification to
// every phone subscribed to the FCM topic "annonces", so it arrives even
// when the app is closed.
//
// Setup (Supabase dashboard):
// - Edge Functions → Secrets: FCM_SERVICE_ACCOUNT = the whole JSON of the
//   Firebase service account key (Project settings → Service accounts →
//   Generate new private key). Never commit that file.
// - Keep "Verify JWT" on. Integrations → Database Webhooks: send_push, table
//   notifications, event Insert, with the service key auth header — only
//   that key may trigger a push.
// Deployed (2026-10-17) under the slug "send-push-" (trailing dash, made by
// the dashboard editor), so the webhook is an HTTP Request to
// https://tmylochfvyhcyshewilb.supabase.co/functions/v1/send-push-

const TOPIC = "annonces";
const CHANNEL_ID = "kaaduk_announcements";

interface ServiceAccount {
  project_id: string;
  client_email: string;
  private_key: string;
}

function base64url(data: ArrayBuffer | string): string {
  const bytes = typeof data === "string" ? new TextEncoder().encode(data) : new Uint8Array(data);
  let binary = "";
  for (const b of bytes) binary += String.fromCharCode(b);
  return btoa(binary).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

/// OAuth access token for the FCM v1 API, from the service account (a
/// signed JWT exchanged at Google's token endpoint).
async function accessToken(sa: ServiceAccount): Promise<string> {
  const now = Math.floor(Date.now() / 1000);
  const header = base64url(JSON.stringify({ alg: "RS256", typ: "JWT" }));
  const claims = base64url(JSON.stringify({
    iss: sa.client_email,
    scope: "https://www.googleapis.com/auth/firebase.messaging",
    aud: "https://oauth2.googleapis.com/token",
    iat: now,
    exp: now + 3600,
  }));
  const pem = sa.private_key
    .replace(/-----(BEGIN|END) PRIVATE KEY-----/g, "")
    .replace(/\s+/g, "");
  const der = Uint8Array.from(atob(pem), (c) => c.charCodeAt(0));
  const key = await crypto.subtle.importKey(
    "pkcs8",
    der,
    { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const signature = await crypto.subtle.sign(
    "RSASSA-PKCS1-v1_5",
    key,
    new TextEncoder().encode(`${header}.${claims}`),
  );
  const res = await fetch("https://oauth2.googleapis.com/token", {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({
      grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
      assertion: `${header}.${claims}.${base64url(signature)}`,
    }),
  });
  if (!res.ok) throw new Error(`Google token: ${res.status} ${await res.text()}`);
  return (await res.json()).access_token;
}

/// The gateway already checked the JWT's signature ("Verify JWT"); only the
/// service key (the webhook) may send, not the public anon key.
function isServiceRole(req: Request): boolean {
  const token = req.headers.get("Authorization")?.replace(/^Bearer\s+/i, "") ?? "";
  try {
    const payload = token.split(".")[1].replace(/-/g, "+").replace(/_/g, "/");
    return JSON.parse(atob(payload)).role === "service_role";
  } catch {
    return false;
  }
}

Deno.serve(async (req) => {
  if (!isServiceRole(req)) return new Response("Forbidden", { status: 403 });

  const event = await req.json();
  const row = event?.record;
  if (event?.type !== "INSERT" || !row?.id || !row?.title) {
    return new Response("Ignored", { status: 200 });
  }

  const raw = Deno.env.get("FCM_SERVICE_ACCOUNT");
  if (!raw) return new Response("FCM_SERVICE_ACCOUNT missing", { status: 500 });
  const sa = JSON.parse(raw) as ServiceAccount;

  const link = typeof row.link_url === "string" ? row.link_url.trim() : "";
  const message = {
    topic: TOPIC,
    notification: { title: row.title, body: row.body ?? "" },
    // The app opens link_url on tap; id lets it recognise the same
    // announcement arriving over Realtime too.
    data: { id: String(row.id), link_url: link },
    android: {
      priority: "high",
      // Same tag as the app's own notification for this row: shown once.
      notification: { channel_id: CHANNEL_ID, tag: String(row.id) },
    },
  };

  const res = await fetch(
    `https://fcm.googleapis.com/v1/projects/${sa.project_id}/messages:send`,
    {
      method: "POST",
      headers: {
        Authorization: `Bearer ${await accessToken(sa)}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify({ message }),
    },
  );
  const text = await res.text();
  if (!res.ok) {
    console.error("FCM error", res.status, text);
    return new Response(text, { status: 502 });
  }
  return new Response(text, { status: 200 });
});
