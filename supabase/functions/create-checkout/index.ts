// @ts-nocheck  (the editor does not know Deno; Supabase runs this file on Deno, so it is fine)
// Creates a Stripe Checkout Session: the first payment of a pending booking, or a
// monthly payment (send installment_id) of an approved booking.
// The AMOUNT comes from the database, never from the app.
// Deploy:  supabase functions deploy create-checkout
// Secrets: supabase secrets set STRIPE_SECRET_KEY=sk_test_... PAYMENT_RETURN_URL=https://your-site/paid
import Stripe from "npm:stripe@17";
import { createClient } from "npm:@supabase/supabase-js@2";

const stripeKey = Deno.env.get("STRIPE_SECRET_KEY") ?? "";
const stripe = new Stripe(stripeKey || "sk_missing", {
  httpClient: Stripe.createFetchHttpClient(),
});
const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};
const json = (b: unknown, status = 200) =>
  new Response(JSON.stringify(b), { status, headers: { ...cors, "Content-Type": "application/json" } });

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  try {
    // Clear errors instead of a vague 500 when the setup is incomplete.
    if (!stripeKey.startsWith("sk_"))
      return json({ error: "Stripe is not configured: set the STRIPE_SECRET_KEY secret (sk_test_...)." }, 500);
    const authHeader = req.headers.get("Authorization") ?? "";
    const userClient = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_ANON_KEY")!, {
      global: { headers: { Authorization: authHeader } },
    });
    const { data: { user } } = await userClient.auth.getUser();
    if (!user) return json({ error: "Please sign in first" }, 401);

    const { booking_id, installment_id, return_origin } = await req.json();
    const admin = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!);
    const { data: b } = await admin.from("bookings").select("*")
      .eq("id", booking_id).eq("user_id", user.id).maybeSingle();

    if (!b) return json({ error: "Booking not found" }, 404);
    // Where Stripe sends the customer afterwards. PAYMENT_RETURN_URL is the default;
    // a web app may pass its own origin if it is listed in ALLOWED_RETURN_ORIGINS
    // (comma separated, e.g. http://localhost:5000,https://nestfinder.app).
    let back = Deno.env.get("PAYMENT_RETURN_URL") ?? "";
    const allowed = (Deno.env.get("ALLOWED_RETURN_ORIGINS") ?? "").split(",").map((x) => x.trim()).filter(Boolean);
    if (typeof return_origin === "string" && allowed.includes(return_origin)) back = `${return_origin}/paid.html`;
    if (!/^https?:\/\//.test(back))
      return json({ error: "Set the PAYMENT_RETURN_URL secret to a public https page (see supabase/paid.html)." }, 500);

    // ---------- a MONTHLY payment (month 2, 3, ...) ----------
    if (installment_id) {
      const { data: inst } = await admin.from("booking_installments").select("*")
        .eq("id", installment_id).eq("booking_id", b.id).maybeSingle();
      if (!inst) return json({ error: "Monthly payment not found" }, 404);
      if (b.status !== "paid") return json({ error: "The landlord has not approved this booking yet" }, 409);
      if (inst.paid_at) return json({ error: "This month is already paid" }, 409);
      // opens when the month starts (one day of slack for time zones)
      const limit = new Date(Date.now() + 36 * 3600 * 1000).toISOString().slice(0, 10);
      if (String(inst.due_date) > limit)
        return json({ error: `Month ${inst.month_no} opens on ${inst.due_date}.` }, 409);

      const instTotal = Math.round(Number(inst.amount) * 100);
      const instSst = Math.min(Math.round(Number(b.sst_amount ?? 0) * 100), instTotal);
      const instSession = await stripe.checkout.sessions.create({
        mode: "payment",
        currency: "myr",
        customer_email: user.email ?? undefined,
        client_reference_id: b.id,
        metadata: { booking_id: b.id, installment_id: inst.id, reference: b.reference, kind: "installment" },
        payment_intent_data: { metadata: { booking_id: b.id, installment_id: inst.id, reference: b.reference } },
        line_items: [
          {
            quantity: 1,
            price_data: {
              currency: "myr",
              unit_amount: instTotal - instSst,
              product_data: {
                name: `Month ${inst.month_no} rent: ${b.property_title}`,
                description: `Due ${inst.due_date} · Ref ${b.reference}`,
              },
            },
          },
          ...(instSst > 0
            ? [{
              quantity: 1,
              price_data: {
                currency: "myr", unit_amount: instSst,
                product_data: { name: `SST (${Math.round(Number(b.sst_rate ?? 0) * 1000) / 10}%)` },
              },
            }]
            : []),
        ],
        expires_at: Math.floor(Date.now() / 1000) + 31 * 60,
        success_url: `${back}?status=success&ref=${b.reference}`,
        cancel_url: `${back}?status=cancelled&ref=${b.reference}`,
      });
      await admin.from("booking_installments").update({ stripe_session_id: instSession.id }).eq("id", inst.id);
      return json({ url: instSession.url });
    }

    if (b.status !== "pending") return json({ error: "This booking is no longer payable" }, 409);
    if (b.payment_received_at)
      return json({ error: "You already paid for this booking. It is waiting for the landlord to review." }, 409);
    if (b.expires_at && new Date(b.expires_at) < new Date())
      return json({ error: "The 30-minute hold expired. Please start again." }, 409);

    // bookings.amount = what is charged now (first month + SST). SST is split out
    // so the Stripe page shows it as its own line.
    const totalSen = Math.round(Number(b.amount) * 100);
    const sstSen = Math.round(Number(b.sst_amount ?? 0) * 100);
    const rentSen = totalSen - sstSen;

    const session = await stripe.checkout.sessions.create({
      mode: "payment",
      // Leave payment_method_types out: methods (cards, FPX, GrabPay...) are
      // controlled in Stripe Dashboard -> Settings -> Payment methods.
      currency: "myr",
      customer_email: user.email ?? undefined,
      client_reference_id: b.id,
      metadata: { booking_id: b.id, reference: b.reference },
      payment_intent_data: { metadata: { booking_id: b.id, reference: b.reference } },
      line_items: [
        {
          quantity: 1,
          price_data: {
            currency: "myr",
            unit_amount: rentSen, // FIRST MONTH only (the database decided the amount)
            product_data: {
              name: `First month rent: ${b.property_title}`,
              description: `${b.start_date} to ${b.end_date} · Ref ${b.reference}`,
            },
          },
        },
        ...(sstSen > 0
          ? [{
            quantity: 1,
            price_data: {
              currency: "myr",
              unit_amount: sstSen,
              product_data: { name: `SST (${Math.round(Number(b.sst_rate ?? 0) * 1000) / 10}%)` },
            },
          }]
          : []),
      ],
      expires_at: Math.floor(Date.now() / 1000) + 31 * 60, // Stripe requires at least 30 min ahead
      success_url: `${back}?status=success&ref=${b.reference}`,
      cancel_url: `${back}?status=cancelled&ref=${b.reference}`,
    });

    await admin.from("bookings").update({ stripe_session_id: session.id, payment_method: "stripe" }).eq("id", b.id);
    return json({ url: session.url });
  } catch (e) {
    return json({ error: (e as Error).message }, 500);
  }
});