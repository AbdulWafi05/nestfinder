// @ts-nocheck  (the editor does not know Deno; Supabase runs this file on Deno, so it is fine)
// Stripe tells us a payment succeeded.
//  * First payment of a booking  -> "payment received": the booking stays PENDING
//    (shown as "Pending Reviewed"), the dates stay held, and the landlord is told to
//    review it. Only the landlord's approval makes it PAID.
//  * Monthly payment (installment) -> that month is marked paid.
// Deploy WITHOUT JWT check:  supabase functions deploy stripe-webhook --no-verify-jwt
// Secrets: STRIPE_SECRET_KEY, STRIPE_WEBHOOK_SECRET=whsec_...
// Stripe Dashboard -> Developers -> Webhooks -> endpoint
//   https://<project>.supabase.co/functions/v1/stripe-webhook
//   events: checkout.session.completed, checkout.session.async_payment_succeeded,
//           checkout.session.async_payment_failed, checkout.session.expired
import Stripe from "npm:stripe@17";
import { createClient } from "npm:@supabase/supabase-js@2";

const stripe = new Stripe(Deno.env.get("STRIPE_SECRET_KEY")!, {
  httpClient: Stripe.createFetchHttpClient(),
});
const admin = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!);

async function notifyLandlord(propertyId: string, title: string, body: string, bookingId: string) {
  const { data: p } = await admin.from("properties").select("landlord_id").eq("id", propertyId).maybeSingle();
  if (p?.landlord_id) {
    await admin.from("notifications").insert({
      user_id: p.landlord_id, category: "payments", title, body, data: { booking_id: bookingId },
    });
  }
}

Deno.serve(async (req) => {
  const sig = req.headers.get("stripe-signature");
  const body = await req.text();
  let event: Stripe.Event;
  try {
    event = await stripe.webhooks.constructEventAsync(
      body, sig!, Deno.env.get("STRIPE_WEBHOOK_SECRET")!,
      undefined, Stripe.createSubtleCryptoProvider(),
    );
  } catch (e) {
    return new Response(`Bad signature: ${(e as Error).message}`, { status: 400 });
  }

  const s = event.data.object as Stripe.Checkout.Session;
  const id = s.metadata?.booking_id;
  const instId = s.metadata?.installment_id;
  if (!id) return new Response("ignored", { status: 200 });
  const intent = typeof s.payment_intent === "string" ? s.payment_intent : null;

  switch (event.type) {
    case "checkout.session.completed":
    case "checkout.session.async_payment_succeeded":
      if (s.payment_status !== "paid") break;
      if (instId) {
        // a later month
        const { data: up } = await admin.from("booking_installments").update({
          paid_at: new Date().toISOString(), stripe_payment_intent: intent,
        }).eq("id", instId).is("paid_at", null).select("month_no,booking_id");
        if (up?.length) {
          const { data: b } = await admin.from("bookings").select("property_id,reference").eq("id", id).maybeSingle();
          if (b) await notifyLandlord(b.property_id, "Monthly rent paid", `Month ${up[0].month_no} of booking ${b.reference} was paid.`, id);
        }
      } else {
        // first payment: hold the dates and wait for the landlord's approval
        const { data: up } = await admin.from("bookings").update({
          payment_received_at: new Date().toISOString(), expires_at: null, stripe_payment_intent: intent,
        }).eq("id", id).eq("status", "pending").is("payment_received_at", null)
          .select("property_id,reference,property_title");
        if (up?.length) {
          await notifyLandlord(up[0].property_id, "Payment received: please review",
            `Booking ${up[0].reference} (${up[0].property_title}) was paid online. Approve or reject it in Requests.`, id);
        }
      }
      break;
    case "checkout.session.async_payment_failed":
    case "checkout.session.expired":
      // only an unpaid FIRST payment is released; a monthly session just lapses
      if (!instId) {
        await admin.from("bookings").update({ status: "cancelled" })
          .eq("id", id).eq("status", "pending").is("payment_received_at", null);
      }
      break;
  }
  return new Response("ok", { status: 200 });
});
