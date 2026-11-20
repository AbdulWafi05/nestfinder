// @ts-nocheck  (Deno runtime)
// Cancel a booking that was PAID ONLINE and refund it on Stripe.
//  * the landlord can do it for any booking;
//  * the customer can do it only while the landlord has not approved it yet.
// (Unpaid cancel / approve use database functions.)
// Deploy: supabase functions deploy booking-manage
// Secrets: STRIPE_SECRET_KEY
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

    const { booking_id, reason } = await req.json();
    const admin = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!);
    const { data: b } = await admin.from("bookings").select("*").eq("id", booking_id).maybeSingle();
    if (!b) return json({ error: "Booking not found" }, 404);
    const { data: prop } = await admin.from("properties").select("landlord_id").eq("id", b.property_id).maybeSingle();
    const isLandlord = !!prop && prop.landlord_id === user.id;
    const isCustomer = b.user_id === user.id;
    if (!isLandlord && !(isCustomer && b.status === "pending"))
      return json({ error: isCustomer
        ? "This booking was approved. Please message the landlord to cancel it."
        : "Only the landlord can cancel this booking" }, 403);
    if (b.status === "cancelled") return json({ error: "Already cancelled" }, 409);

    // money was taken: approved booking, or card payment waiting for the landlord
    const paidOnline = b.status === "paid" || !!b.payment_received_at;
    let refund = "none";
    if (paidOnline) {
      if (b.stripe_payment_intent) {
        const key = Deno.env.get("STRIPE_SECRET_KEY") ?? "";
        if (!key.startsWith("sk_")) return json({ error: "Stripe is not configured on the server" }, 500);
        const stripe = new Stripe(key, { httpClient: Stripe.createFetchHttpClient() });
        try {
          await stripe.refunds.create({
            payment_intent: b.stripe_payment_intent,
            metadata: { booking_id: b.id },
          }, { idempotencyKey: `refund-${b.id}` });
          refund = "refunded";
        } catch (e) {
          // Do NOT cancel if the money could not be returned: it can be retried.
          return json({ error: `Refund failed: ${(e as Error).message}` }, 502);
        }
      } else {
        // paid offline: the landlord returns the money directly
        refund = "offline";
      }
    }

    await admin.from("bookings").update({
      status: "cancelled", cancelled_by: isLandlord ? "landlord" : "customer", cancel_reason: String(reason ?? "").slice(0, 300),
      refund_status: refund === "refunded" ? "refunded" : "none",
      refunded_at: refund === "refunded" ? new Date().toISOString() : null,
    }).eq("id", b.id);

    const why = reason ? ` Reason: ${reason}` : "";
    if (isLandlord) {
      const msg = refund === "refunded"
        ? `The landlord cancelled booking ${b.reference}. Your payment is being refunded to your original payment method (5-10 working days).`
        : refund === "offline"
        ? `The landlord cancelled booking ${b.reference}. Please arrange the refund of your direct payment with the landlord.`
        : `The landlord cancelled booking ${b.reference}.`;
      await admin.from("notifications").insert({
        user_id: b.user_id, category: refund === "none" ? "bookings" : "payments",
        title: refund === "refunded" ? "Booking cancelled, refund issued" : "Booking cancelled",
        body: msg + why, data: { booking_id: b.id },
      });
    } else if (prop?.landlord_id) {
      await admin.from("notifications").insert({
        user_id: prop.landlord_id, category: "bookings", title: "Booking cancelled by the customer",
        body: `Booking ${b.reference} was cancelled by the customer` +
          (refund === "refunded" ? " and their online payment was refunded." : ".") + why,
        data: { booking_id: b.id },
      });
    }
    return json({ ok: true, refund });
  } catch (e) {
    return json({ error: (e as Error).message }, 500);
  }
});
