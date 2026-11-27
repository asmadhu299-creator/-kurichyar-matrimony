// @ts-ignore
import { serve } from "https://deno.land/std@0.168.0/http/server.ts";
// @ts-ignore
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type, x-webhook-signature, x-webhook-timestamp",
};

/**
 * 🔒 Cryptographic verification of Cashfree Webhook Signature (HMAC-SHA256)
 */
async function verifyWebhookSignature(
  rawBody: string,
  signature: string,
  timestamp: string,
  secretKey: string
): Promise<boolean> {
  try {
    if (!signature || !timestamp || !secretKey) return false;

    // Cashfree signature payload: timestamp + rawBody
    const dataToSign = `${timestamp}${rawBody}`;
    const encoder = new TextEncoder();
    const keyData = encoder.encode(secretKey);

    const cryptoKey = await crypto.subtle.importKey(
      "raw",
      keyData,
      { name: "HMAC", hash: "SHA-256" },
      false,
      ["sign"]
    );

    const signatureBuffer = await crypto.subtle.sign(
      "HMAC",
      cryptoKey,
      encoder.encode(dataToSign)
    );

    // Convert to Base64
    const computedSignature = btoa(
      String.fromCharCode(...new Uint8Array(signatureBuffer))
    );

    return computedSignature === signature;
  } catch (err) {
    console.error("[Webhook Signature Error]:", err);
    return false;
  }
}

/**
 * Direct Server-to-Server Verification with Cashfree PG API as fallback / double-check
 */
async function verifyOrderDirectlyWithCashfree(
  orderId: string,
  appId: string,
  secretKey: string,
  isProd: boolean
): Promise<boolean> {
  try {
    const baseUrl = isProd
      ? `https://api.cashfree.com/pg/orders/${orderId}`
      : `https://sandbox.cashfree.com/pg/orders/${orderId}`;

    const cfRes = await fetch(baseUrl, {
      method: "GET",
      headers: {
        "x-client-id": appId,
        "x-client-secret": secretKey,
        "x-api-version": "2023-08-01",
        "Content-Type": "application/json",
      },
    });

    if (cfRes.ok) {
      const orderData = await cfRes.json();
      return orderData.order_status === "PAID" || orderData.order_status === "SUCCESS";
    }
    return false;
  } catch (e) {
    console.error("[Webhook Direct PG Verification Error]:", e);
    return false;
  }
}

// @ts-ignore
serve(async (req: Request) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  try {
    const rawBody = await req.text();
    const signature = req.headers.get("x-webhook-signature") || "";
    const timestamp = req.headers.get("x-webhook-timestamp") || "";

    // @ts-ignore
    const appId = (Deno.env.get("CASHFREE_APP_ID") || "").trim();
    // @ts-ignore
    const secretKey = (Deno.env.get("CASHFREE_SECRET_KEY") || "").trim();
    // @ts-ignore
    const environment = (Deno.env.get("CASHFREE_ENVIRONMENT") || "PRODUCTION").trim().toUpperCase();
    const isProd = environment === "PROD" || environment === "PRODUCTION";

    // @ts-ignore
    const supabaseUrl = Deno.env.get("SUPABASE_URL") || "";
    // @ts-ignore
    const supabaseServiceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") || Deno.env.get("SUPABASE_ANON_KEY") || "";

    let webhookPayload: any = {};
    try {
      webhookPayload = JSON.parse(rawBody);
    } catch {
      return new Response(JSON.stringify({ error: "Invalid JSON payload" }), {
        status: 400,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    const eventType = webhookPayload.type || webhookPayload.event || "";
    const data = webhookPayload.data || {};
    const order = data.order || {};
    const payment = data.payment || {};
    const customer = data.customer_details || {};

    const orderId = order.order_id || webhookPayload.order_id || "";
    const orderAmount = Number(order.order_amount || payment.payment_amount || 0);
    const userId = customer.customer_id || order.order_tags?.user_id || "";
    const planName = order.order_note || order.order_tags?.plan_name || "";
    const cfPaymentId = payment.cf_payment_id || "";

    console.log(`[Cashfree Webhook] Event: ${eventType}, Order: ${orderId}, Amount: ₹${orderAmount}, User: ${userId}`);

    if (!orderId) {
      return new Response(JSON.stringify({ error: "Missing order_id in webhook payload" }), {
        status: 400,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    // 1. Verify Cryptographic Signature OR Direct PG Verification
    let isAuthentic = false;
    if (signature && timestamp) {
      isAuthentic = await verifyWebhookSignature(rawBody, signature, timestamp, secretKey);
      console.log(`[Cashfree Webhook] Signature verification result: ${isAuthentic}`);
    }

    if (!isAuthentic) {
      console.log(`[Cashfree Webhook] Verifying directly with Cashfree PG server...`);
      isAuthentic = await verifyOrderDirectlyWithCashfree(orderId, appId, secretKey, isProd);
    }

    if (!isAuthentic) {
      console.error(`[SECURITY ALERT] Webhook signature & direct verification failed for order ${orderId}! Rejecting.`);
      return new Response(
        JSON.stringify({ success: false, error: "Unauthorized webhook payload" }),
        { status: 401, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    // 2. Connect to Supabase with elevated Service Role Key
    const supabase = createClient(supabaseUrl, supabaseServiceKey);

    // 3. Check for existing payment to ensure idempotency
    const { data: existingPayment } = await supabase
      .from("user_payments")
      .select("payment_status, webhook_verified")
      .eq("order_id", orderId)
      .maybeSingle();

    if (existingPayment?.webhook_verified === true && existingPayment?.payment_status === "PAID") {
      console.log(`[Cashfree Webhook] Order ${orderId} has already been processed. Returning 200 OK.`);
      return new Response(
        JSON.stringify({ success: true, message: "Order already processed" }),
        { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    // 4. Record verified payment in database
    const nowIso = new Date().toISOString();
    await supabase.from("user_payments").upsert(
      {
        order_id: orderId,
        user_id: userId,
        amount: orderAmount,
        purpose: planName,
        payment_status: "PAID",
        cf_payment_id: cfPaymentId,
        gateway: "CASHFREE",
        webhook_verified: true,
        verified_by: "SERVER_WEBHOOK",
        created_at: nowIso,
        verified_at: nowIso,
      },
      { onConflict: "order_id" }
    );

    // 5. Update user profile according to purchased tier/service
    if (userId) {
      const planLower = planName.toLowerCase();
      let monthsToAdd = 3;
      if (planLower.includes("diamond")) monthsToAdd = 6;
      if (planLower.includes("platinum")) monthsToAdd = 12;
      if (planLower.includes("lifetime") || planLower.includes("marriage")) monthsToAdd = 120;

      const expiresAt = new Date();
      expiresAt.setMonth(expiresAt.getMonth() + monthsToAdd);

      const isLifetimeOrFamily =
        planLower.includes("lifetime") ||
        planLower.includes("family") ||
        planLower.includes("tree") ||
        planLower.includes("kinship") ||
        orderAmount === 51.0;

      await supabase
        .from("kurichiyar_profiles")
        .update({
          is_premium: true,
          is_lifetime_paid: isLifetimeOrFamily ? true : undefined,
          subscription_plan: planName || "Premium",
          plan_expires_at: expiresAt.toISOString(),
          payment_order_id: orderId,
          last_paid_at: nowIso,
        })
        .eq("id", userId);

      console.log(`[Cashfree Webhook] kurichiyar_profiles successfully upgraded for user ${userId}!`);
    }

    return new Response(
      JSON.stringify({
        success: true,
        message: "Payment verified and recorded via secure Server-Side Webhook!",
        order_id: orderId,
      }),
      { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } }
    );
  } catch (error: any) {
    console.error("[Cashfree Webhook Internal Error]:", error);
    return new Response(
      JSON.stringify({ success: false, error: error.message || "Webhook processing error" }),
      { status: 500, headers: { ...corsHeaders, "Content-Type": "application/json" } }
    );
  }
});
