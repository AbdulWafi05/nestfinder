// @ts-nocheck  (Deno runtime)
// ALL emails of the app live in this one function (one deploy):
//   event "received"          -> "we got your request" (banned / deactivated user)
//   event "listing_submitted" -> "your listing is waiting for review" (landlord)
//   event "listing_review"    -> listing approved / rejected (admin)
//   (no event, report_id)    -> unban / reactivation approved / rejected (admin)
// Deploy:  supabase functions deploy report-email   (or paste this file in the dashboard editor)
// Secrets: BREVO_API_KEY, MAIL_FROM_EMAIL (a sender verified in Brevo), optional MAIL_FROM_NAME
import { createClient } from "npm:@supabase/supabase-js@2";

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};
const json = (b: unknown, status = 200) =>
  new Response(JSON.stringify(b), { status, headers: { ...cors, "Content-Type": "application/json" } });
const esc = (s: unknown) =>
  String(s ?? "").replace(/[&<>"]/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;" }[c]!));

/** Returns the signed-in admin's service client, or a Response to return as-is. */
async function requireAdmin(req: Request) {
  const userClient = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_ANON_KEY")!, {
    global: { headers: { Authorization: req.headers.get("Authorization") ?? "" } },
  });
  const { data: { user } } = await userClient.auth.getUser();
  if (!user) return { error: json({ error: "Please sign in first" }, 401) };
  const admin = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!);
  const { data: me } = await admin.from("profiles").select("role").eq("id", user.id).maybeSingle();
  if (me?.role !== "admin") return { error: json({ error: "Admins only" }, 403) };
  return { admin };
}

/** Sends one email through Brevo. Returns null on success, or a Response describing the failure. */
async function sendEmail(to: string, subject: string, html: string): Promise<Response | null> {
  const key = Deno.env.get("BREVO_API_KEY");
  const fromEmail = Deno.env.get("MAIL_FROM_EMAIL");
  if (!key || !fromEmail)
    return json({ error: "Email is not configured: set the BREVO_API_KEY and MAIL_FROM_EMAIL secrets." }, 500);
  if (!to) return json({ error: "There is no email address to send to." }, 422);
  const res = await fetch("https://api.brevo.com/v3/smtp/email", {
    method: "POST",
    headers: { "api-key": key, "Content-Type": "application/json", accept: "application/json" },
    body: JSON.stringify({
      sender: { name: Deno.env.get("MAIL_FROM_NAME") ?? "NestFinder", email: fromEmail },
      to: [{ email: to }],
      subject,
      htmlContent: html,
    }),
  });
  if (res.ok) return null;
  const text = await res.text();
  const hint = /sender/i.test(text)
    ? " (Tip: in Brevo go to Senders, domains & dedicated IPs and verify the MAIL_FROM_EMAIL address.)"
    : "";
  return json({ error: `Email service said: ${text}${hint}` }, 502);
}

const wrap = (inner: string) =>
  `<div style="font-family:system-ui,Arial,sans-serif;max-width:520px;margin:auto;line-height:1.5">` +
  `<h3 style="color:#0F766E;margin:0 0 12px">NestFinder</h3>${inner}` +
  `<p style="color:#888;font-size:12px;margin-top:24px">This is an automatic message from NestFinder.</p></div>`;

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  try {
    const payload = await req.json();

    // ---- "We received your request" (sent right after the form is submitted).
    // The person is banned / deactivated, so they cannot sign in. The address
    // comes from the saved report (never from the request), each report gets
    // this email once, and one address gets at most one every 15 minutes.
    if (payload.event === "received") {
      const email = String(payload.email ?? "").trim();
      if (!email) return json({ error: "Email required" }, 422);
      const db = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!);
      const since = new Date(Date.now() - 15 * 60 * 1000).toISOString();
      const { data: rows } = await db.from("account_reports").select("*")
        .filter("email", "ilike", email.replace(/[%_\\]/g, (m) => "\\" + m))
        .eq("status", "pending").gte("created_at", since)
        .order("created_at", { ascending: false }).limit(5);
      if (!rows?.length || rows.some((r) => r.ack_sent_at)) return json({ ok: true, skipped: true });
      const target = rows[0];
      const { data: claimed } = await db.from("account_reports")
        .update({ ack_sent_at: new Date().toISOString() })
        .eq("id", target.id).is("ack_sent_at", null).select("id");
      if (!claimed?.length) return json({ ok: true, skipped: true });

      const what = target.kind === "unban" ? "unban" : "reactivation";
      const inner = `<p>We received your ${esc(what)} request. An admin will review it soon.</p>` +
        `<p>We will email you again as soon as there is a decision. You do not need to send it twice.</p>` +
        `<p style="color:#666;font-size:12px">Your message: ${esc(target.message)}</p>`;
      const failed = await sendEmail(target.email, `We received your ${what} request`, wrap(inner));
      if (failed) {
        await db.from("account_reports").update({ ack_sent_at: null }).eq("id", target.id);
        return failed;
      }
      return json({ ok: true });
    }

    // ---- Listing emails (kept in this one function so only one function has to be deployed).
    // "Your listing is waiting for review": landlord, right after posting.
    // Only for the caller's own newest unreviewed listing, and only once.
    if (payload.event === "listing_submitted") {
      const userClient = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_ANON_KEY")!, {
        global: { headers: { Authorization: req.headers.get("Authorization") ?? "" } },
      });
      const { data: { user } } = await userClient.auth.getUser();
      if (!user) return json({ error: "Please sign in first" }, 401);
      const db = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!);
      const { data: rows } = await db.from("properties").select("id,title,rejection_reason")
        .eq("landlord_id", user.id).eq("is_approved", false).is("submitted_email_at", null)
        .order("created_at", { ascending: false }).limit(1);
      const p = rows?.[0];
      if (!p || p.rejection_reason != null) return json({ ok: true, skipped: true });
      const { data: claimed } = await db.from("properties")
        .update({ submitted_email_at: new Date().toISOString() })
        .eq("id", p.id).is("submitted_email_at", null).select("id");
      if (!claimed?.length) return json({ ok: true, skipped: true });

      const inner = `<p>Thanks! Your listing <b>${esc(p.title)}</b> was submitted and is waiting for review.</p>` +
        `<p>An admin will check it soon. We will email you again when it is approved or rejected.</p>`;
      const failed = await sendEmail(user.email ?? "", `Your listing "${p.title}" is waiting for review`, wrap(inner));
      if (failed) {
        await db.from("properties").update({ submitted_email_at: null }).eq("id", p.id);
        return failed;
      }
      return json({ ok: true });
    }

    // Approved / rejected: admins only.
    if (payload.event === "listing_review") {
      const auth = await requireAdmin(req);
      if (auth.error) return auth.error;
      const admin = auth.admin;
      const { data: p } = await admin.from("properties").select("*").eq("id", payload.property_id).maybeSingle();
      if (!p) return json({ error: "Listing not found" }, 404);
      const approved = p.is_approved === true;
      const rejected = !approved && p.rejection_reason != null;
      if (!approved && !rejected) return json({ error: "Listing has not been reviewed yet" }, 409);

      let to = "";
      if (p.landlord_id) {
        const { data } = await admin.auth.admin.getUserById(p.landlord_id);
        to = data?.user?.email ?? "";
      }
      if (!to) to = p.contact_email ?? "";
      if (!to) return json({ error: "This listing has no landlord email" }, 422);

      const subject = approved
        ? `Your listing "${p.title}" is now live`
        : `Your listing "${p.title}" was not approved`;
      const inner = approved
        ? `<p>Good news! Your listing <b>${esc(p.title)}</b> was approved and is now visible to all customers.</p>`
        : `<p>After review, your listing <b>${esc(p.title)}</b> could not be approved.</p>` +
          `<p><b>Reason from the admin:</b> ${esc(p.rejection_reason)}</p>` +
          `<p>You can edit the listing in the app and it will be reviewed again.</p>`;
      const failed = await sendEmail(to, subject, wrap(inner));
      if (failed) return failed;
      return json({ ok: true });
    }

    // ---- Decision email: admins only.
    const auth = await requireAdmin(req);
    if (auth.error) return auth.error;
    const admin = auth.admin;

    const { report_id } = payload;
    const { data: r } = await admin.from("account_reports").select("*").eq("id", report_id).maybeSingle();
    if (!r) return json({ error: "Report not found" }, 404);
    if (r.status === "pending") return json({ error: "Report not reviewed yet" }, 409);

    const ok = r.status === "approved";
    const what = r.kind === "unban" ? "unban" : "reactivation";
    const subject = ok ? `Your ${what} request was approved` : `Your ${what} request was not approved`;
    const body = ok
      ? (r.kind === "unban"
        ? "Your account has been unbanned. You can sign in to NestFinder again."
        : "Your account has been reactivated. You can sign in to NestFinder again.")
      : "After review, we could not approve this request.";
    const inner = `<p>${esc(body)}</p>` +
      (r.admin_note ? `<p><b>Note from the admin:</b> ${esc(r.admin_note)}</p>` : "") +
      `<p style="color:#666;font-size:12px">Your report: ${esc(r.message)}</p>`;

    const failed = await sendEmail(r.email, subject, wrap(inner));
    if (failed) return failed;
    return json({ ok: true });
  } catch (e) {
    return json({ error: (e as Error).message }, 500);
  }
});
