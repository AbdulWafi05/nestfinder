// @ts-nocheck  (Deno runtime)
// Shared helpers for the email functions (report-email, listing-email).
// Uses Resend (https://resend.com).
//
// Secrets:  RESEND_API_KEY=re_...   MAIL_FROM="NestFinder <noreply@your-domain.com>"
//
// IMPORTANT: with the default sender onboarding@resend.dev Resend ONLY delivers
// to the email address of your own Resend account. Every other recipient fails
// (this is the usual reason for "saved, but the email could not be sent").
// Verify a domain in Resend -> Domains and set MAIL_FROM to an address on it.
import { createClient } from "npm:@supabase/supabase-js@2";

export const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};
export const json = (b: unknown, status = 200) =>
  new Response(JSON.stringify(b), { status, headers: { ...cors, "Content-Type": "application/json" } });
export const esc = (s: unknown) =>
  String(s ?? "").replace(/[&<>"]/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;" }[c]!));

/** Returns the signed-in admin's service client, or a Response to return as-is. */
export async function requireAdmin(req: Request) {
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

/** Sends one email. Returns null on success, or a Response describing the failure. */
export async function sendEmail(to: string, subject: string, html: string): Promise<Response | null> {
  const key = Deno.env.get("RESEND_API_KEY");
  if (!key) return json({ error: "Email is not configured: set the RESEND_API_KEY and MAIL_FROM secrets." }, 500);
  if (!to) return json({ error: "There is no email address to send to." }, 422);
  const from = Deno.env.get("MAIL_FROM") ?? "NestFinder <onboarding@resend.dev>";
  const res = await fetch("https://api.resend.com/emails", {
    method: "POST",
    headers: { Authorization: `Bearer ${key}`, "Content-Type": "application/json" },
    body: JSON.stringify({ from, to: [to], subject, html }),
  });
  if (res.ok) return null;
  const text = await res.text();
  const hint = from.includes("resend.dev")
    ? " (Tip: onboarding@resend.dev can only email your own Resend account address. Verify a domain and set MAIL_FROM.)"
    : "";
  return json({ error: `Email service said: ${text}${hint}` }, 502);
}

export const wrap = (inner: string) =>
  `<div style="font-family:system-ui,Arial,sans-serif;max-width:520px;margin:auto;line-height:1.5">` +
  `<h3 style="color:#0F766E;margin:0 0 12px">NestFinder</h3>${inner}` +
  `<p style="color:#888;font-size:12px;margin-top:24px">This is an automatic message from NestFinder.</p></div>`;
