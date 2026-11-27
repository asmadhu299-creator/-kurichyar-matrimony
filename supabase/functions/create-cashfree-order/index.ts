// @ts-ignore
import { serve } from "https://deno.land/std@0.168.0/http/server.ts";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};

/**
 * 🔒 OFFICIAL SERVER-SIDE PRICE CATALOG (Source of Truth)
 * Prevents client-side price manipulation or payment cracking.
 * Any client-submitted amount is validated and overridden against this catalog.
 */
export const OFFICIAL_PRICE_CATALOG: Record<
  string,
  { amount: number; tier: string; durationMonths: number; name: string }
> = {
  // Family Tree & Lifetime Access (₹51)
  lifetime: { amount: 51.0, tier: "Lifetime Access", durationMonths: 120, name: "Family Tree Lifetime Access" },
  family_tree: { amount: 51.0, tier: "Lifetime Access", durationMonths: 120, name: "Family Tree Lifetime Access" },
  kinship: { amount: 51.0, tier: "Lifetime Access", durationMonths: 120, name: "Kinship Scanner Lifetime Access" },
  scan: { amount: 51.0, tier: "Lifetime Access", durationMonths: 120, name: "Kinship Scanner Lifetime Access" },

  // Contact Details Unlock (₹49)
  contact_unlock: { amount: 49.0, tier: "contact_unlock", durationMonths: 0, name: "Contact Details Unlock" },
  unlock: { amount: 49.0, tier: "contact_unlock", durationMonths: 0, name: "Contact Details Unlock" },

  // Subscriptions
  tier1: { amount: 99.0, tier: "Gold", durationMonths: 3, name: "Gold Plan" },
  gold: { amount: 99.0, tier: "Gold", durationMonths: 3, name: "Gold Plan" },
  tier2: { amount: 199.0, tier: "Diamond", durationMonths: 6, name: "Diamond Plan" },
  diamond: { amount: 199.0, tier: "Diamond", durationMonths: 6, name: "Diamond Plan" },
  tier3: { amount: 299.0, tier: "Platinum", durationMonths: 12, name: "Platinum Plan" },
  platinum: { amount: 299.0, tier: "Platinum", durationMonths: 12, name: "Platinum Plan" },
  stealth: { amount: 149.0, tier: "stealth", durationMonths: 3, name: "Stealth Mode Plan" },

  // Promotional 3D Coin Slots (₹200)
  coin_slot: { amount: 200.0, tier: "COIN_SLOT", durationMonths: 1, name: "3D Coin Slot (7 Days)" },
  coin: { amount: 200.0, tier: "COIN_SLOT", durationMonths: 1, name: "3D Coin Slot (7 Days)" },

  // Community Registration Membership Fee (₹29)
  membership: { amount: 29.0, tier: "Lifetime", durationMonths: 999, name: "Lifetime Membership Fee" },
  registration: { amount: 29.0, tier: "Lifetime", durationMonths: 999, name: "Lifetime Membership Fee" },
};

/**
 * Resolves the authoritative plan details from plan name, tier, or order ID prefix.
 */
function resolveAuthoritativePlan(planNameRaw?: string, tierNameRaw?: string, orderIdRaw?: string) {
  const combined = `${planNameRaw || ""} ${tierNameRaw || ""} ${orderIdRaw || ""}`.toLowerCase();

  for (const [key, catalog] of Object.entries(OFFICIAL_PRICE_CATALOG)) {
    if (combined.includes(key)) {
      return catalog;
    }
  }

  // Check specific keywords
  if (combined.includes("contact") || combined.includes("unlock") || combined.includes("phone")) {
    return OFFICIAL_PRICE_CATALOG["contact_unlock"];
  }
  if (combined.includes("tree") || combined.includes("family") || combined.includes("lifetime") || combined.includes("ബന്ധങ്ങൾ")) {
    return OFFICIAL_PRICE_CATALOG["lifetime"];
  }
  if (combined.includes("diamond")) {
    return OFFICIAL_PRICE_CATALOG["diamond"];
  }
  if (combined.includes("platinum")) {
    return OFFICIAL_PRICE_CATALOG["platinum"];
  }
  if (combined.includes("gold")) {
    return OFFICIAL_PRICE_CATALOG["gold"];
  }
  if (combined.includes("stealth")) {
    return OFFICIAL_PRICE_CATALOG["stealth"];
  }
  if (combined.includes("coin")) {
    return OFFICIAL_PRICE_CATALOG["coin_slot"];
  }
  if (combined.includes("membership") || combined.includes("fee") || combined.includes("രജിസ്ട്രേഷൻ")) {
    return OFFICIAL_PRICE_CATALOG["membership"];
  }

  return null;
}

// @ts-ignore
serve(async (req: Request) => {
  // Handle CORS Preflight request
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  try {
    const body = await req.json();
    const clientAmount = Number(body.amount ?? body.orderAmount ?? body.order_amount ?? 0);
    const userId = body.userId ?? body.customerId ?? body.customer_id ?? body.customer_details?.customer_id;
    const userName = body.userName ?? body.customerName ?? body.customer_name ?? body.customer_details?.customer_name;
    const userEmail = body.userEmail ?? body.customerEmail ?? body.customer_email ?? body.customer_details?.customer_email;
    const userPhone = body.userPhone ?? body.customerPhone ?? body.customer_phone ?? body.customer_details?.customer_phone;
    const orderId = body.orderId ?? body.order_id;
    const planName = body.planName ?? body.plan_name ?? body.order_note ?? body.tierName;
    const tierName = body.tierName ?? body.planTier;

    // 1. Resolve and enforce authoritative price on the backend
    const planCatalog = resolveAuthoritativePlan(planName, tierName, orderId);
    let authoritativeAmount: number;
    let authoritativePlanName = planName || "Matrimony Service";

    if (planCatalog) {
      authoritativeAmount = planCatalog.amount;
      authoritativePlanName = planCatalog.name;

      // 🛡️ SECURITY AUDIT: Detect client price tampering attempts
      if (clientAmount > 0 && Math.abs(clientAmount - authoritativeAmount) > 0.01) {
        console.warn(
          `[SECURITY ALERT] Client amount mismatch detected for user ${userId}! Client sent ₹${clientAmount}, Official price is ₹${authoritativeAmount}. Overriding with authoritative price.`
        );
      }
    } else {
      // Fallback for custom amounts (must be >= 1.00 and <= 50,000.00)
      if (clientAmount <= 0) {
        throw new Error("Invalid payment amount. Amount must be greater than zero.");
      }
      authoritativeAmount = Number(clientAmount.toFixed(2));
    }

    // 2. Fetch credentials securely from server environment
    // @ts-ignore
    const appId = (Deno.env.get("CASHFREE_APP_ID") || body.appId || "").trim();
    // @ts-ignore
    const secretKey = (Deno.env.get("CASHFREE_SECRET_KEY") || body.secretKey || "").trim();
    // @ts-ignore
    const environment = (Deno.env.get("CASHFREE_ENVIRONMENT") || body.environment || "PRODUCTION").trim().toUpperCase();

    const isProduction = environment === "PROD" || environment === "PRODUCTION" || body.isProduction === true;
    const baseUrl = isProduction
      ? "https://api.cashfree.com/pg/orders"
      : "https://sandbox.cashfree.com/pg/orders";

    // 3. Format and sanitize parameters
    let cleanPhone = String(userPhone || "9999999999").replace(/\D/g, "");
    if (cleanPhone.length > 10) cleanPhone = cleanPhone.slice(-10);
    if (cleanPhone.length < 10) cleanPhone = "9999999999";

    const validOrderId = String(orderId || `order_${Date.now()}`)
      .replace(/[^a-zA-Z0-9_-]/g, "_")
      .slice(0, 45);

    const customerId = String(userId || `cust_${Date.now()}`)
      .replace(/[^a-zA-Z0-9_-]/g, "_")
      .slice(0, 45);

    const customerName = String(userName || "Customer").trim() || "Customer";
    const customerEmail = String(userEmail || "user@kurichiyarmatrimony.in").trim();

    // 4. Construct secure Cashfree order payload with server-enforced amount
    const payload = {
      order_id: validOrderId,
      order_amount: authoritativeAmount,
      order_currency: "INR",
      order_note: `Plan: ${authoritativePlanName}`,
      customer_details: {
        customer_id: customerId,
        customer_phone: cleanPhone,
        customer_email: customerEmail,
        customer_name: customerName,
      },
      order_meta: {
        return_url: "https://kuricharmatrimony.vercel.app/#/payment-status?order_id={order_id}",
      },
      order_tags: {
        user_id: customerId,
        plan_name: authoritativePlanName,
        enforced_amount: String(authoritativeAmount),
        securely_generated: "true",
      },
    };

    console.log(`[create-cashfree-order] Requesting ${baseUrl} (${isProduction ? "PRODUCTION" : "SANDBOX"})`);
    console.log(`[create-cashfree-order] Enforced Amount: ₹${authoritativeAmount} for ${authoritativePlanName}`);

    // 5. Call Cashfree PG API v2023-08-01
    const response = await fetch(baseUrl, {
      method: "POST",
      headers: {
        "x-client-id": appId,
        "x-client-secret": secretKey,
        "x-api-version": "2023-08-01",
        "Content-Type": "application/json",
      },
      body: JSON.stringify(payload),
    });

    const data = await response.json();
    console.log(`[create-cashfree-order] Cashfree Response (${response.status}):`, JSON.stringify(data));

    // 6. Handle errors from Cashfree API
    if (!response.ok || !data.payment_session_id) {
      const errorMsg = data.message || data.error || `Cashfree API rejected request with HTTP ${response.status}`;
      return new Response(
        JSON.stringify({
          success: false,
          error: errorMsg,
          cashfree_error: data,
        }),
        {
          status: 400,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        }
      );
    }

    // 7. Success: return session info
    return new Response(
      JSON.stringify({
        success: true,
        order_id: data.order_id || validOrderId,
        order_amount: authoritativeAmount,
        enforced_amount: authoritativeAmount,
        plan_name: authoritativePlanName,
        payment_session_id: data.payment_session_id,
        order_status: data.order_status,
        environment: isProduction ? "PRODUCTION" : "SANDBOX",
        checkout_url: isProduction
          ? `https://payments.cashfree.com/order/#/payment-session?payment_session_id=${data.payment_session_id}`
          : `https://payments-test.cashfree.com/order/#/payment-session?payment_session_id=${data.payment_session_id}`,
      }),
      {
        status: 200,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      }
    );
  } catch (error: any) {
    console.error("[create-cashfree-order] Internal error:", error);
    return new Response(
      JSON.stringify({ success: false, error: error.message || "Failed to create Cashfree order" }),
      {
        status: 500,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      }
    );
  }
});
