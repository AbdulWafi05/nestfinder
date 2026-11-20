// Supabase Edge Function: payment-methods
// Lets a signed-in user save / list / remove cards with Stripe.
// Card numbers never touch our database or the app: Stripe keeps them.
//
// Deploy:   supabase functions deploy payment-methods
// Secrets:  supabase secrets set STRIPE_SECRET_KEY=sk_test_...
//           (optional) STRIPE_EPHEMERAL_API_VERSION=2024-06-20
//
// Body: { action: "list" | "setup_sheet" | "setup_checkout" | "detach", id?, return_url? }

import Stripe from "npm:stripe@17";
import { createClient } from "npm:@supabase/supabase-js@2";

const stripe = new Stripe(Deno.env.get("STRIPE_SECRET_KEY")!);
const EPHEMERAL_VERSION =
  Deno.env.get("STRIPE_EPHEMERAL_API_VERSION") ?? "2024-06-20";

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
};
const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { ...cors, "Content-Type": "application/json" },
  });

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });

  try {
    // Who is calling? (the app sends the user's session token automatically)
    const supa = createClient(
      Deno.env.get("SUPABASE_URL")!,
      Deno.env.get("SUPABASE_ANON_KEY")!,
      { global: { headers: { Authorization: req.headers.get("Authorization") ?? "" } } },
    );
    const { data: { user } } = await supa.auth.getUser();
    if (!user) return json({ error: "Please sign in first" }, 401);

    // The service-role client is the only one allowed to touch stripe_customers.
    const admin = createClient(
      Deno.env.get("SUPABASE_URL")!,
      Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
    );

    // One Stripe customer per user, created the first time it is needed.
    const customerId = await (async () => {
      const { data } = await admin
        .from("stripe_customers").select("customer_id").eq("user_id", user.id).maybeSingle();
      if (data?.customer_id) return data.customer_id as string;
      const c = await stripe.customers.create({
        email: user.email ?? undefined,
        metadata: { supabase_user_id: user.id },
      });
      await admin.from("stripe_customers").insert({ user_id: user.id, customer_id: c.id });
      return c.id;
    })();

    const body = await req.json().catch(() => ({}));
    const action = String(body.action ?? "");

    if (action === "list") {
      const list = await stripe.paymentMethods.list({ customer: customerId, type: "card" });
      return json({
        cards: list.data.map((pm) => ({
          id: pm.id,
          brand: pm.card?.brand ?? "card",
          last4: pm.card?.last4 ?? "????",
          exp_month: pm.card?.exp_month ?? 0,
          exp_year: pm.card?.exp_year ?? 0,
        })),
      });
    }

    // Phone / tablet: Stripe's PaymentSheet (flutter_stripe).
    if (action === "setup_sheet") {
      const [intent, key] = await Promise.all([
        stripe.setupIntents.create({
          customer: customerId,
          payment_method_types: ["card"],
          usage: "off_session",
        }),
        stripe.ephemeralKeys.create({ customer: customerId }, { apiVersion: EPHEMERAL_VERSION }),
      ]);
      return json({
        customer: customerId,
        ephemeralKey: key.secret,
        setupIntent: intent.client_secret,
      });
    }

    // Web: PaymentSheet is not available, so use a Stripe-hosted page.
    if (action === "setup_checkout") {
      const ret = String(body.return_url ?? "");
      if (!/^https?:\/\//.test(ret)) return json({ error: "return_url is required" }, 400);
      const s = await stripe.checkout.sessions.create({
        mode: "setup",
        customer: customerId,
        payment_method_types: ["card"],
        success_url: ret,
        cancel_url: ret,
      });
      return json({ url: s.url });
    }

    if (action === "detach") {
      const id = String(body.id ?? "");
      const pm = await stripe.paymentMethods.retrieve(id);
      if (pm.customer !== customerId) return json({ error: "Not your card" }, 403);
      await stripe.paymentMethods.detach(id);
      return json({ ok: true });
    }

    return json({ error: "Unknown action" }, 400);
  } catch (e) {
    console.error(e);
    return json({ error: e instanceof Error ? e.message : "Payment service error" }, 500);
  }
});
