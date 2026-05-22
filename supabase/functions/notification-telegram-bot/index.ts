import { serve } from "https://deno.land/std@0.177.0/http/server.ts"
import { createClient } from "https://esm.sh/@supabase/supabase-js@2"

const SUPABASE_URL = Deno.env.get("SUPABASE_URL") || ""
const SUPABASE_SERVICE_ROLE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") || ""
const NOTIFY_BOT_TOKEN = Deno.env.get("TELEGRAM_NOTIFICATION_BOT_TOKEN") || Deno.env.get("TELEGRAM_BOT_TOKEN") || ""
const ADMIN_CHAT_ID = Deno.env.get("TELEGRAM_ADMIN_CHAT_ID") || ""

async function sendTelegramMessage(chatId: string, text: string) {
  await fetch(`https://api.telegram.org/bot${NOTIFY_BOT_TOKEN}/sendMessage`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ chat_id: chatId, text, parse_mode: 'HTML' })
  })
}

serve(async (req) => {
  try {
    const body = await req.json();
    const supabase = createClient(SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY);

    // التحقق من أن المرسل هو الأدمن
    const senderId = body.message?.from?.id?.toString();
    if (senderId !== ADMIN_CHAT_ID) {
       // لو حد غريب حاول يستخدم البوت
       return new Response("Unauthorized", { status: 200 });
    }

    const text = body.message?.text || "";

    if (text === "/start") {
      await sendTelegramMessage(ADMIN_CHAT_ID, "🚀 <b>أهلاً بك في مدفع الإشعارات!</b>\n\nأرسل أي رسالة هنا وسيتم إرسالها فوراً لجميع الطلاب كإشعار على الموبايل.");
      return new Response("OK", { status: 200 });
    }

    // أي رسالة تانية تتبعت هيتم اعتبارها إشعار (Broadcast)
    const notificationBody = text;
    
    await sendTelegramMessage(ADMIN_CHAT_ID, "⏳ جاري الإرسال لجميع الطلاب عبر Firebase...");

    // 1. إضافة الإشعار لجدول التنبيهات (للنظام الداخلي)
    await supabase.from('notifications').insert({
      title: "📢 إعلان من الإدارة",
      body: notificationBody,
      type: 'broadcast',
      created_at: new Date().toISOString()
    });

    // 2. إرسال عبر FCM لجميع الطلاب (عبر Topic global)
    const fcmResult = await sendFCMNotification("global", "📢 إعلان من الإدارة", notificationBody);
    
    if (fcmResult.success) {
      await sendTelegramMessage(ADMIN_CHAT_ID, `✅ <b>تم الإرسال بنجاح!</b>\n\n📝 المحتوى: ${notificationBody}`);
    } else {
      await sendTelegramMessage(ADMIN_CHAT_ID, `⚠️ تم الإرسال داخلياً فقط.\n❌ فشل Firebase: <code>${fcmResult.error}</code>`);
    }

    return new Response("OK", { status: 200 });
  } catch (err: any) {
    return new Response(JSON.stringify({ error: err.message }), { status: 400 });
  }
})

import * as jose from "https://deno.land/x/jose@v4.14.4/index.ts"

// --- دالة لتوليد Access Token لـ Firebase FCM v1 ---
async function getAccessToken(clientEmail: string, privateKey: string) {
  try {
    const now = Math.floor(Date.now() / 1000);
    const jwt = await new jose.SignJWT({
      iss: clientEmail,
      scope: 'https://www.googleapis.com/auth/firebase.messaging',
      aud: 'https://oauth2.googleapis.com/token',
      exp: now + 3600,
      iat: now,
    })
      .setProtectedHeader({ alg: 'RS256' })
      .sign(await jose.importPKCS8(privateKey, 'RS256'));

    const res = await fetch('https://oauth2.googleapis.com/token', {
      method: 'POST',
      headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
      body: new URLSearchParams({
        grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer',
        assertion: jwt,
      }),
    });

    const data = await res.json();
    return data.access_token;
  } catch (e) {
    console.error("JWT Signing Error:", e);
    return null;
  }
}

// --- دالة إرسال الإشعارات عبر Firebase FCM v1 (Real-Time) ---
async function sendFCMNotification(topic: string, title: string, bodyText: string) {
  try {
    const CONFIG_B64 = Deno.env.get("FIREBASE_CONFIG_B64");
    if (!CONFIG_B64) {
      return { success: false, error: "Missing FIREBASE_CONFIG_B64" };
    }

    // فك شفرة الملف بالكامل
    const config = JSON.parse(atob(CONFIG_B64));
    const PROJECT_ID = config.project_id;
    const CLIENT_EMAIL = config.client_email;
    const PRIVATE_KEY = config.private_key;

    if (!PROJECT_ID || !CLIENT_EMAIL || !PRIVATE_KEY) {
      return { success: false, error: "Invalid Config Structure" };
    }

    // 1. جلب التوكن
    const accessToken = await getAccessToken(CLIENT_EMAIL, PRIVATE_KEY);
    if (!accessToken) {
      return { success: false, error: "Auth Failed (JWT signing failed - check key format)" };
    }

    // 2. إرسال الإشعار لـ Topic global
    const fcmUrl = `https://fcm.googleapis.com/v1/projects/${PROJECT_ID}/messages:send`;
    const res = await fetch(fcmUrl, {
      method: 'POST',
      headers: {
        'Authorization': `Bearer ${accessToken}`,
        'Content-Type': 'application/json',
      },
      body: JSON.stringify({
        message: {
          topic: topic,
          notification: { title, body: bodyText },
          android: {
            priority: "high",
            notification: { sound: "default" }
          }
        },
      }),
    });

    const resData = await res.json();
    if (!res.ok) {
      return { success: false, error: resData.error?.message || "FCM API Rejection" };
    }
    return { success: true };
  } catch (e: any) {
    return { success: false, error: e.message };
  }
}
