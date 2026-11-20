// @ts-nocheck  (Deno runtime)
// Asks Stripe directly whether a payment went through, so the app does not depend
// only on the webhook. The signed-in customer can only check THEIR OWN booking, and
// nothing is recorded unless Stripe itself says "paid".
//   { booking_id }                    first payment -> "payment received" (pending review)
//   { booking_id, installment_id }    a monthly payment -> that month is paid
// Deploy: leave "Verify JWT" ON.  Needs the STRIPE_SECRET_KEY secret.
import Stripe from "npm:stripe@17";
import { createClient } from "npm:@supabase/supabase-js@2";

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};
const json = (b: unknown, status = 200) =>
  new Response(JSON.stringify(b), { status, headers: { ...cors, "Content-Type": "application/json" } });

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  try {
    const userClient = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_ANON_KEY")!, {
      global: { headers: { Authorization: req.headers.get("Authorization") ?? "" } },
    });
    const { data: { user } } = await userClient.auth.getUser();
    if (!user) return json({ error: "Please sign in first" }, 401);

    const { booking_id, installment_id } = await req.json();
    const admin = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!);
    const { data: b } = await admin.from("bookings")
      .select("id,status,stripe_session_id,payment_received_at,property_id,reference,property_title")
      .eq("id", booking_id).eq("user_id", user.id).maybeSingle();
    if (!b) return json({ error: "Booking not found" }, 404);

    const stripe = new Stripe(Deno.env.get("STRIPE_SECRET_KEY")!, { httpClient: Stripe.createFetchHttpClient() });
    const notify = async (title: string, body: string) => {
      const { data: p } = await admin.from("properties").select("landlord_id").eq("id", b.property_id).maybeSingle();
      if (p?.landlord_id) {
        await admin.from("notifications").insert({
          user_id: p.landlord_id, category: "payments", title, body, data: { booking_id: b.id },
        });
      }
    };

    // ---- a monthly payment ----
    if (installment_id) {
      const { data: i } = await admin.from("booking_installments")
        .select("id,month_no,paid_at,stripe_session_id").eq("id", installment_id).eq("booking_id", b.id).maybeSingle();
      if (!i) return json({ error: "Payment not found" }, 404);
      if (i.paid_at) return json({ status: "paid" });
      if (!i.stripe_session_id) return json({ status: "pending" });
      const s = await stripe.checkout.sessions.retrieve(i.stripe_session_id);
      if (s.payment_status === "paid") {
        const { data: up } = await admin.from("booking_installments").update({
          paid_at: new Date().toISOString(),
          stripe_payment_intent: typeof s.payment_intent === "string" ? s.payment_intent : null,
        }).eq("id", i.id).is("paid_at", null).select("id");
        if (up?.length) await notify("Monthly rent paid", `Month ${i.month_no} of booking ${b.reference} was paid.`);
        return json({ status: "paid" });
      }
      return json({ status: "pending", stripe: s.status });
    }

    // ---- the first payment ----
    if (b.status !== "pending") return json({ status: b.status });
    if (b.payment_received_at) return json({ status: "received" });
    if (!b.stripe_session_id) return json({ status: "pending" });
    const s = await stripe.checkout.sessions.retrieve(b.stripe_session_id);
    if (s.payment_status === "paid") {
      const { data: up } = await admin.from("bookings").update({
        payment_received_at: new Date().toISOString(), expires_at: null,
        stripe_payment_intent: typeof s.payment_intent === "string" ? s.payment_intent : null,
      }).eq("id", b.id).eq("status", "pending").is("payment_received_at", null).select("id");
      if (up?.length) {
        await notify("Payment received: please review",
          `Booking ${b.reference} (${b.property_title}) was paid online. Approve or reject it in Requests.`);
      }
      return json({ status: "received" });
    }
    return json({ status: "pending", stripe: s.status });
  } catch (e) {
    return json({ error: (e as Error).message }, 500);
  }
});
