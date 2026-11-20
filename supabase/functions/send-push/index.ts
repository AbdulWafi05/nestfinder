// @ts-nocheck  (Deno runtime)
// Sends a phone notification (Firebase Cloud Messaging) for every new row in
// public.notifications, so users are told even when the app is closed.
//
// SETUP (once)
//  1. Firebase console -> Project settings -> Service accounts -> Generate new
//     private key. Open the downloaded .json file.
//  2. Supabase -> Edge Functions -> Secrets: add  FCM_SERVICE_ACCOUNT  and paste
//     the WHOLE content of that .json file as the value.
//  3. Deploy:   supabase functions deploy send-push
//     (or paste this file into the dashboard editor, name: send-push)
//  4. Supabase -> Database -> Webhooks -> Create a new hook:
//       name: send_push, table: notifications, events: Insert,
//       type: Supabase Edge Functions, function: send-push.
//  5. Run supabase/push_notifications.sql (device_tokens table).
import { createClient } from "npm:@supabase/supabase-js@2";

const json = (b: unknown, status = 200) =>
  new Response(JSON.stringify(b), { status, headers: { "Content-Type": "application/json" } });

const b64url = (bytes: Uint8Array) =>
  btoa(String.fromCharCode(...bytes)).replace(/=/g, "").replace(/\+/g, "-").replace(/\//g, "_");
const enc = (o: unknown) => b64url(new TextEncoder().encode(JSON.stringify(o)));

/** Google OAuth access token for the FCM API, from the service account key. */
async function accessToken(sa: any): Promise<string> {
  const now = Math.floor(Date.now() / 1000);
  const unsigned =
    enc({ alg: "RS256", typ: "JWT" }) + "." +
    enc({
      iss: sa.client_email,
      scope: "https://www.googleapis.com/auth/firebase.messaging",
      aud: "https://oauth2.googleapis.com/token",
      iat: now,
      exp: now + 3600,
    });
  const pem = String(sa.private_key).replace(/-----[^-]+-----/g, "").replace(/\s+/g, "");
  const der = Uint8Array.from(atob(pem), (c) => c.charCodeAt(0));
  const key = await crypto.subtle.importKey(
    "pkcs8", der, { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" }, false, ["sign"],
  );
  const sig = new Uint8Array(
    await crypto.subtle.sign("RSASSA-PKCS1-v1_5", key, new TextEncoder().encode(unsigned)),
  );
  const res = await fetch("https://oauth2.googleapis.com/token", {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({
      grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
      assertion: unsigned + "." + b64url(sig),
    }),
  });
  const out = await res.json();
  if (!out.access_token) throw new Error("Google token error: " + JSON.stringify(out));
  return out.access_token;
}

Deno.serve(async (req) => {
  try {
    const body = await req.json();
    // Database Webhook payload: { type: "INSERT", table, record, ... }
    if (body?.type !== "INSERT" || !body?.record?.user_id) return json({ skipped: true });
    const n = body.record;

    const raw = Deno.env.get("FCM_SERVICE_ACCOUNT");
    if (!raw) return json({ error: "Set the FCM_SERVICE_ACCOUNT secret" }, 500);
    const sa = JSON.parse(raw);

    const db = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!);
    const { data: rows } = await db.from("device_tokens").select("token").eq("user_id", n.user_id);
    if (!rows?.length) return json({ sent: 0 });

    // FCM data values must all be strings.
    const data: Record<string, string> = {
      notification_id: String(n.id ?? ""),
      category: String(n.category ?? "system"),
    };
    for (const [k, v] of Object.entries(n.data ?? {})) if (v != null) data[k] = String(v);

    const access = await accessToken(sa);
    const url = `https://fcm.googleapis.com/v1/projects/${sa.project_id}/messages:send`;
    let sent = 0;
    for (const { token } of rows) {
      const res = await fetch(url, {
        method: "POST",
        headers: { Authorization: `Bearer ${access}`, "Content-Type": "application/json" },
        body: JSON.stringify({
          message: {
            token,
            notification: { title: n.title ?? "NestFinder", body: n.body ?? "" },
            data,
            android: { priority: "HIGH" },
          },
        }),
      });
      if (res.ok) {
        sent++;
      } else if (res.status === 404 || res.status === 400) {
        // Token no longer valid (app uninstalled / token rotated): forget it.
        const t = await res.text();
        if (t.includes("UNREGISTERED") || t.includes("NOT_FOUND")) {
          await db.from("device_tokens").delete().eq("token", token);
        }
      }
    }
    return json({ sent });
  } catch (e) {
    return json({ error: String(e) }, 500);
  }
});
