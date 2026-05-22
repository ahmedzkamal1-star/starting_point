import { serve } from "https://deno.land/std@0.177.0/http/server.ts"

// ⚠️ المفاتيح دي لازم تتسجل في لوحة تحكم Supabase Secrets
const PAYMOB_SECRET_KEY = Deno.env.get("PAYMOB_SECRET_KEY") || ""
const CARD_INTEGRATION_ID = Deno.env.get("PAYMOB_CARD_INTEGRATION_ID") || ""
const WALLET_INTEGRATION_ID = Deno.env.get("PAYMOB_WALLET_INTEGRATION_ID") || ""
const FAWRY_INTEGRATION_ID = Deno.env.get("PAYMOB_FAWRY_INTEGRATION_ID") || ""
const IFRAME_ID = Deno.env.get("PAYMOB_IFRAME_ID") || ""

serve(async (req) => {
  // CORS Headers
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: { 'Access-Control-Allow-Origin': '*', 'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type' } })
  }

  try {
    const { amount, courseId, userId, userName, userEmail, userPhone, method } = await req.json()
    const amountCents = Math.round(amount * 100);
    
    // 1. إنشاء نية دفع (Intention) من خلال الـ Backend حصرياً
    const intentionRes = await fetch('https://accept.paymob.com/v1/intention', {
      method: 'POST',
      headers: {
        'Authorization': `Token ${PAYMOB_SECRET_KEY}`,
        'Content-Type': 'application/json'
      },
      body: JSON.stringify({
        amount: amountCents,
        currency: "EGP",
        payment_methods: [
          method === 'wallet' ? Number(WALLET_INTEGRATION_ID) :
          method === 'fawry' ? Number(FAWRY_INTEGRATION_ID) : 
          Number(CARD_INTEGRATION_ID)
        ],
        items: [{
          name: "One Pixel Course",
          amount: amountCents,
          description: `Course ID: ${courseId}`,
          quantity: 1
        }],
        merchant_order_id: `${userId}_${Date.now()}`,
        billing_data: {
          first_name: userName.split(' ')[0] || "Student",
          last_name: userName.split(' ').slice(1).join(' ') || "OnePixel",
          email: userEmail || "student@onepixel.app",
          phone_number: userPhone || "01000000000",
          apartment: "NA", floor: "NA", street: "NA", building: "NA", city: "Cairo", country: "EG"
        }
      })
    })

    const intentionData = await intentionRes.json();
    if (!intentionRes.ok) throw new Error(`Paymob API Error`);

    const paymentKey = intentionData.payment_keys[0].key;
    const orderId = intentionData.intention_order_id;
    let resultData = { orderId, paymentKey, type: method, url: "", refCode: "" };

    // 2. تجهيز الروابط أو الأكواد للتطبيق عشان الفلاتر ميعملش أي عمليات حسابية
    if (method === 'card') {
      resultData.url = `https://accept.paymob.com/api/acceptance/iframes/${IFRAME_ID}?payment_token=${paymentKey}`;
    } else if (method === 'wallet') {
      const walletRes = await fetch('https://accept.paymob.com/api/acceptance/payments/pay', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          source: { identifier: userPhone || "01000000000", subtype: "WALLET" },
          payment_token: paymentKey
        })
      });
      const walletData = await walletRes.json();
      resultData.url = walletData.iframe_redirection_url || walletData.redirect_url;
    } else if (method === 'fawry') {
      const fawryRes = await fetch('https://accept.paymob.com/api/acceptance/payments/pay', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          source: { identifier: "AGGREGATOR", subtype: "AGGREGATOR" },
          payment_token: paymentKey
        })
      });
      const fawryData = await fawryRes.json();
      resultData.refCode = fawryData.data?.billReference || fawryData.id?.toString();
    }

    return new Response(JSON.stringify(resultData), {
      headers: { 'Content-Type': 'application/json', 'Access-Control-Allow-Origin': '*' }
    })
  } catch (error: any) {
    return new Response(JSON.stringify({ error: error.message }), {
      status: 400,
      headers: { 'Content-Type': 'application/json', 'Access-Control-Allow-Origin': '*' }
    })
  }
})
