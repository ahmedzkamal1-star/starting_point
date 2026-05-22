import { serve } from "https://deno.land/std@0.177.0/http/server.ts"
import { createClient } from "https://esm.sh/@supabase/supabase-js@2"

// المفاتيح السرية للاتصال الآمن بقاعدة البيانات والتحقق من التوقيع
const SUPABASE_URL = Deno.env.get("SUPABASE_URL") || ""
const SUPABASE_SERVICE_ROLE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") || ""
const PAYMOB_HMAC_SECRET = Deno.env.get("PAYMOB_HMAC_SECRET") || ""

async function verifyPaymobHmac(obj: any, receivedHmac: string | null): Promise<boolean> {
  if (!receivedHmac || !PAYMOB_HMAC_SECRET) return false;

  // Paymob HMAC String Concatenation Order (Strict order is required)
  const hmacString = [
    obj.amount_cents,
    obj.created_at,
    obj.currency,
    obj.error_occured,
    obj.has_parent_transaction,
    obj.id,
    obj.integration_id,
    obj.is_3d_secure,
    obj.is_auth,
    obj.is_capture,
    obj.is_refunded,
    obj.is_standalone_payment,
    obj.is_voided,
    obj.order?.id,
    obj.owner,
    obj.pending,
    obj.source_data?.pan,
    obj.source_data?.sub_type,
    obj.source_data?.type,
    obj.success
  ].join('');

  // Calculate HMAC-SHA512 using Web Crypto API
  const encoder = new TextEncoder();
  const key = await crypto.subtle.importKey(
    "raw", 
    encoder.encode(PAYMOB_HMAC_SECRET), 
    { name: "HMAC", hash: "SHA-512" }, 
    false, 
    ["sign"]
  );
  
  const signature = await crypto.subtle.sign("HMAC", key, encoder.encode(hmacString));
  const hashArray = Array.from(new Uint8Array(signature));
  const calculatedHmac = hashArray.map(b => b.toString(16).padStart(2, '0')).join('');

  return calculatedHmac === receivedHmac;
}

serve(async (req) => {
  try {
    const url = new URL(req.url);
    const receivedHmac = url.searchParams.get("hmac");

    const bodyText = await req.text()
    const body = JSON.parse(bodyText)
    const obj = body.obj;

    // 🛡️ [SECURITY] HMAC Validation
    const isValid = await verifyPaymobHmac(obj, receivedHmac);
    if (!isValid) {
      console.error("🚨 SECURITY ALERT: Invalid HMAC Signature detected!");
      return new Response(JSON.stringify({ error: "Invalid HMAC signature" }), { status: 403 });
    }

    if (obj.success === true && obj.pending === false) {
      // ✅ عملية الدفع تمت بنجاح!
      const supabase = createClient(SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY);
      
      const merchantOrderId = obj.order.merchant_order_id; // e.g. "userId_timestamp"
      const userId = merchantOrderId.split('_')[0];
      const amount = obj.amount_cents / 100;
      
      // 1. تسجيل المعاملة في جدول الـ transactions (بصلاحية الـ Service Role لتجاوز الـ RLS بأمان)
      await supabase.from('transactions').insert({
        id: obj.id.toString(),
        user_id: userId,
        amount: amount,
        type: 'deposit',
        description: 'إيداع عبر بوابة الدفع Paymob',
        status: 'success',
        timestamp: new Date().toISOString()
      });

      // 2. تحديث رصيد الطالب أوتوماتيكياً (استدعاء RPC آمن)
      await supabase.rpc('increment_balance', { 
        p_user_id: userId, 
        p_amount: amount 
      });

      // 3. 💰 N&N: إرسال تنبيه فوري للبوت المالي على التليجرام
      try {
        const FINANCE_BOT_TOKEN = Deno.env.get("TELEGRAM_FINANCE_BOT_TOKEN") || "";
        const ADMIN_CHAT_ID = Deno.env.get("TELEGRAM_ADMIN_CHAT_ID") || "";
        const paymentMethod = obj.source_data?.type || "card";
        
        // جلب اسم الطالب من قاعدة البيانات
        const { data: profile } = await supabase.from('profiles').select('name').eq('id', userId).single();
        const studentName = profile?.name || "طالب";

        const msg = `💳 <b>دفعة ناجحة</b> 💳\n\n👤 الطالب: <b>${studentName}</b>\n💵 المبلغ: <b>${amount} ج.م</b>\n📦 الطريقة: ${paymentMethod}\n⏰ ${new Date().toLocaleString('ar-EG')}`;
        
        await fetch(`https://api.telegram.org/bot${FINANCE_BOT_TOKEN}/sendMessage`, {
          method: 'POST',
          headers: { 'Content-Type': 'application/json' },
          body: JSON.stringify({ chat_id: ADMIN_CHAT_ID, text: msg, parse_mode: 'HTML' })
        });
      } catch (_) {} // لو التليجرام مردش مش هنوقف الـ Webhook
    }

    return new Response(JSON.stringify({ status: "success" }), { 
      headers: { 'Content-Type': 'application/json' } 
    })
  } catch (error: any) {
    return new Response(JSON.stringify({ error: error.message }), { status: 400 })
  }
})
