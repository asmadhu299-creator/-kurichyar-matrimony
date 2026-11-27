// @ts-ignore
import { serve } from "https://deno.land/std@0.168.0/http/server.ts";
// @ts-ignore
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};

// @ts-ignore
serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });

  try {
    // @ts-ignore
    const body = await req.json();
    const { orderId, userId, planType } = body;

    if (!orderId || !String(orderId).trim()) {
      return new Response(
        JSON.stringify({ success: false, message: "Missing required orderId" }),
        { status: 400, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    const cleanOrderId = String(orderId).trim();

    // @ts-ignore
    const isProduction = body.isProduction !== undefined
      ? Boolean(body.isProduction)
      : ((body.environment || Deno.env.get("CASHFREE_ENVIRONMENT") || "SANDBOX").trim().toUpperCase() === "PROD" ||
         (body.environment || Deno.env.get("CASHFREE_ENVIRONMENT") || "SANDBOX").trim().toUpperCase() === "PRODUCTION");
    // @ts-ignore
    const appId = (Deno.env.get("CASHFREE_APP_ID") || body.appId || "").trim();
    // @ts-ignore
    const secretKey = (Deno.env.get("CASHFREE_SECRET_KEY") || body.secretKey || "").trim();
    // @ts-ignore
    const supabaseUrl = Deno.env.get("SUPABASE_URL") || "";
    // @ts-ignore
    const supabaseServiceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") || Deno.env.get("SUPABASE_ANON_KEY") || "";

    const baseUrl = isProduction ? "https://api.cashfree.com/pg/orders" : "https://sandbox.cashfree.com/pg/orders";

    // 1. Fetch Order Status directly from Cashfree PG API (Server-to-Server)
    console.log(`[verify-cashfree-order] Querying Cashfree API: ${baseUrl}/${cleanOrderId}`);
    const cfResponse = await fetch(`${baseUrl}/${cleanOrderId}`, {
      method: "GET",
      headers: {
        "x-client-id": appId,
        "x-client-secret": secretKey,
        "x-api-version": "2023-08-01",
        "Content-Type": "application/json",
      },
    });

    if (!cfResponse.ok) {
      const errData = await cfResponse.json();
      console.error("[verify-cashfree-order] Cashfree API error:", errData);
      return new Response(
        JSON.stringify({ success: false, message: errData.message || "Order not found on Cashfree" }),
        { status: 400, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    const orderData = await cfResponse.json();
    console.log("[verify-cashfree-order] Cashfree Verification Response:", orderData);

    // 2. Strict Check: order_status must be PAID or SUCCESS
    const isPaid = orderData.order_status === "PAID" || orderData.order_status === "SUCCESS";
    if (!isPaid) {
      return new Response(
        JSON.stringify({
          success: false,
          isPaid: false,
          message: `Payment verification failed. Order status is ${orderData.order_status || "not PAID"}.`,
        }),
        { status: 400, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    const verifiedAmount = Number(orderData.order_amount || 0);
    const orderNote = orderData.order_note || planType || "Payment Order";
    const nowIso = new Date().toISOString();

    // 3. Connect to Supabase using elevated Service Role Key
    const supabase = createClient(supabaseUrl, supabaseServiceKey);

    // Record verified payment
    await supabase.from("user_payments").upsert(
      {
        order_id: cleanOrderId,
        user_id: userId || orderData.customer_details?.customer_id || "",
        amount: verifiedAmount,
        purpose: orderNote,
        payment_status: "PAID",
        gateway: "CASHFREE",
        webhook_verified: true,
        verified_by: "SERVER_API_CHECK",
        created_at: nowIso,
        verified_at: nowIso,
      },
      { onConflict: "order_id" }
    );

    // 4. Update Supabase User Profile to Premium / Lifetime
    const targetUserId = userId || orderData.customer_details?.customer_id;
    if (targetUserId && planType !== "COIN_SLOT") {
      let monthsToAdd = 3;
      const planLower = (planType || "").toLowerCase();
      if (planLower.includes("diamond")) monthsToAdd = 6;
      if (planLower.includes("platinum")) monthsToAdd = 12;
      if (planLower.includes("lifetime") || verifiedAmount === 51.0) monthsToAdd = 120;

      const expiresAt = new Date();
      expiresAt.setMonth(expiresAt.getMonth() + monthsToAdd);

      const isLifetime = planLower.includes("lifetime") || verifiedAmount === 51.0;

      const { error: dbError } = await supabase
        .from("kurichiyar_profiles")
        .update({
          is_premium: true,
          is_lifetime_paid: isLifetime ? true : undefined,
          subscription_plan: planType || "Premium",
          plan_expires_at: expiresAt.toISOString(),
          payment_order_id: cleanOrderId,
          last_paid_at: nowIso,
        })
        .eq("id", targetUserId);

      if (dbError) {
        console.error("[verify-cashfree-order] Database update error on kurichiyar_profiles:", dbError);
      }
    }

    return new Response(
      JSON.stringify({
        success: true,
        isPaid: true,
        orderId: cleanOrderId,
        amount: verifiedAmount,
        message: "Payment verified successfully by server!",
      }),
      { headers: { ...corsHeaders, "Content-Type": "application/json" } }
    );
  } catch (error: any) {
    console.error("[verify-cashfree-order] Catch Error:", error);
    return new Response(
      JSON.stringify({ success: false, error: error.message || "Server verification failed" }),
      { status: 400, headers: { ...corsHeaders, "Content-Type": "application/json" } }
    );
  }
});
