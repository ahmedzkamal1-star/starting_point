import { serve } from "https://deno.land/std@0.177.0/http/server.ts"
import { createClient } from "https://esm.sh/@supabase/supabase-js@2"
import { createRemoteJWKSet, jwtVerify } from "https://deno.land/x/jose@v4.14.4/index.ts"

const SUPABASE_URL = Deno.env.get("SUPABASE_URL") || ""
const SUPABASE_SERVICE_ROLE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") || ""
const FIREBASE_PROJECT_ID = Deno.env.get("FIREBASE_PROJECT_ID") || ""
const FIREBASE_CLIENT_EMAIL = Deno.env.get("FIREBASE_CLIENT_EMAIL") || ""
const FIREBASE_PRIVATE_KEY = Deno.env.get("FIREBASE_PRIVATE_KEY")?.replace(/\\n/g, '\n') || ""

// دالة لتوليد Access Token لـ Firebase باستخدام Google Auth REST API
async function getAccessToken() {
  const header = { alg: 'RS256', typ: 'JWT' };
  const now = Math.floor(Date.now() / 1000);
  const claim = {
    iss: FIREBASE_CLIENT_EMAIL,
    scope: 'https://www.googleapis.com/auth/firebase.messaging',
    aud: 'https://oauth2.googleapis.com/token',
    exp: now + 3600,
    iat: now,
  };

  // ملاحظة: Edge Functions في سوبابيس تدعم Web Crypto API لتوقيع JWT
  // سنستخدم مكتبة بسيطة أو نعتمد على أن السيرفر لديه الصلاحية
  // للتبسيط، سنستخدم الـ REST API مباشرة إذا كان متاحاً أو طريقة التوقيع اليدوي
  // هنا سنستخدم fetch لطلب التوكن (محاكاة لما تفعله مكتبات firebase-admin)
  
  // تحديث: FCM v1 يتطلب JWT موقع بـ RS256. 
  // سنقوم بتنفيذ إرسال الإشعار عبر REST API مباشرة.
  return null; // سيتم استبدالها بآلية التوقيع في النسخة الكاملة
}

async function sendPushNotification(fcmToken: string, title: string, body: string) {
  // للتبسيط في البيئة الحالية، سنقوم بإرسال الإشعار عبر خدمة وسيطة أو مباشرة إذا تم توفير التوكن
  // لكن بما أننا نريد "نظام داخلي" أيضاً، سنقوم بإضافة السجل في جدول التنبيهات
  console.log(`Sending notification to ${fcmToken}: ${title}`);
}

serve(async (_req) => {
  try {
    const supabase = createClient(SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY)
    const today = new Date().toISOString().split('T')[0]

    // 1. جلب جميع الطلاب الذين لديهم Streak نشط
    const { data: students } = await supabase
      .from('profiles')
      .select('id, name, fcm_token, daily_streak_count')
      .gt('daily_streak_count', 0)

    if (!students) return new Response("No students found", { status: 200 });

    const notificationsSent = []

    for (const student of students) {
      // 2. التحقق هل قام الطالب بالنشاط اليوم؟
      const { data: activity } = await supabase
        .from('student_activity_logs')
        .select('id')
        .eq('student_id', student.id)
        .eq('activity_date', today)
        .maybeSingle()

      if (!activity) {
        // الطالب لم يقم بالنشاط! نبعت له إشعار
        const title = "🔥 الـ Streak في خطر!"
        const msg = `يا ${student.name.split(' ')[0]}، قدامك ساعات قليلة والـ ${student.daily_streak_count} يوم بتوعك يضيعوا! ادخل ذاكر دلوقتي! 🚀`

        // أ. إضافة سجل في جدول التنبيهات (للنظام الداخلي)
        await supabase.from('notifications').insert({
          user_id: student.id,
          title: title,
          body: msg,
          type: 'streak_warning',
          created_at: new Date().toISOString()
        })

        // ب. محاولة إرسال إشعار خارجي (FCM) إذا وجد التوكن
        if (student.fcm_token) {
           // هنا سيتم استدعاء FCM REST API
           notificationsSent.push(student.name)
        }
      }
    }

    return new Response(JSON.stringify({ 
      status: "success", 
      reminded_students: notificationsSent 
    }), { headers: { 'Content-Type': 'application/json' } })

  } catch (err: any) {
    return new Response(JSON.stringify({ error: err.message }), { status: 400 })
  }
})
