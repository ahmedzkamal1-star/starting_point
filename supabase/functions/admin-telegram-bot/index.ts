/// <reference types="https://deno.land/std@0.177.0/types.d.ts" />
import { serve } from "https://deno.land/std@0.177.0/http/server.ts"
import { createClient } from "https://esm.sh/@supabase/supabase-js@2"

const TELEGRAM_BOT_TOKEN = "8977419339:AAFWx0m1NQoXhcRQ8edEsX3P4ae01xUjVyE"
const TELEGRAM_ADMIN_CHAT_ID = "5266962858"

// دالة إرسال الرسالة لتليجرام
async function sendTelegramMessage(chatId: string, text: string, token?: string, replyMarkup?: any) {
  const activeToken = token || TELEGRAM_BOT_TOKEN
  const url = `https://api.telegram.org/bot${activeToken}/sendMessage`
  try {
    const response = await fetch(url, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        chat_id: chatId,
        text: text,
        parse_mode: 'HTML', // عشان نقدر ننسق الرسالة بالبولد والألوان
        reply_markup: replyMarkup
      })
    })
    const result = await response.json()
    if (!response.ok) {
      console.error("❌ Telegram API Error:", result);
    } else {
      console.log("✅ Message sent successfully to Telegram!");
    }
    return result
  } catch (err) {
    console.error("❌ Fetch failed:", err);
  }
}

serve(async (req: Request) => {
  try {
    const supabase = createClient(
      Deno.env.get("SUPABASE_URL") || "",
      Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") || ""
    );

    const body = await req.json();

    // 1. أوامر النص العادية وضغطات الأزرار (Reply Keyboard)
    if (body.message && body.message.text) {
      const chatId = body.message.chat.id.toString();
      const text = body.message.text.trim();

      // حماية البوت: التأكد من أن المستخدم هو الأدمن فقط
      if (chatId !== TELEGRAM_ADMIN_CHAT_ID) {
        await sendTelegramMessage(chatId, "⛔️ عذراً، هذا البوت مخصص للإدارة فقط وغير مصرح لك باستخدامه.");
        return new Response("OK", { status: 200 });
      }

      console.log(`💬 User Sent: [${text}] to Chat ID: [${chatId}]`);

      // القائمة السفلية الرئيسية
      const mainKeyboard = {
        keyboard: [
          [{ text: "📊 التقارير المتقدمة" }, { text: "🔍 إدارة الطلاب" }],
          [{ text: "📥 تصدير بيانات الطلاب (Excel)" }],
          [{ text: "🛰️ الإرسال الجماعي" }]
        ],
        resize_keyboard: true,
        is_persistent: true
      };

      // قائمة التقارير المتقدمة
      const reportsKeyboard = {
        keyboard: [
          [{ text: "📅 مبيعات اليوم" }, { text: "🚨 قائمة الغشاشين" }],
          [{ text: "📊 تقرير شامل" }],
          [{ text: "🔙 رجوع للقائمة الرئيسية" }]
        ],
        resize_keyboard: true
      };

      if (text === '/start' || text === '🔙 رجوع للقائمة الرئيسية') {
        await sendTelegramMessage(chatId, `مرحباً بك في لوحة تحكم الإدارة (CPanel) 🤖\n\nاختر من القائمة السفلية ما تريد فعله:`, undefined, mainKeyboard);
        return new Response("OK", { status: 200 });
      }

      // --- قوائم التنقل ---
      if (text === '📊 التقارير المتقدمة') {
        await sendTelegramMessage(chatId, `اختر نوع التقرير الذي تريده:`, undefined, reportsKeyboard);
        return new Response("OK", { status: 200 });
      }

      if (text === '🔍 إدارة الطلاب') {
        const msg = `🔍 <b>أوامر إدارة الطلاب:</b>\n\n` +
                    `استخدم هذه الأوامر وأرسلها كرسالة عادية:\n\n` +
                    `1️⃣ <b>للبحث عن طالب:</b>\n<code>/search user@email.com</code>\n\n` +
                    `2️⃣ <b>لحظر طالب نهائياً:</b>\n<code>/ban user@email.com</code>\n\n` +
                    `3️⃣ <b>لفك الحظر عن طالب:</b>\n<code>/unban user@email.com</code>\n\n` +
                    `4️⃣ <b>لشحن محفظة طالب (مثال 500 جنيه):</b>\n<code>/recharge user@email.com 500</code>`;
        await sendTelegramMessage(chatId, msg, undefined, mainKeyboard);
        return new Response("OK", { status: 200 });
      }

      if (text === '🛰️ الإرسال الجماعي') {
        await sendTelegramMessage(chatId, `لإرسال إشعار لجميع الطلاب، استخدم الأمر التالي:\n\n<code>/broadcast مبروك! النتيجة ظهرت الآن.</code>`, undefined, mainKeyboard);
        return new Response("OK", { status: 200 });
      }

      if (text === '📊 تقرير شامل') {
        await sendTelegramMessage(chatId, "⏳ جاري تحليل البيانات المالية واستخراج المؤشرات...");
        
        const { count: studentsCount } = await supabase.from('profiles').select('*', { count: 'exact', head: true });
        const { data: transData } = await supabase.from('transactions').select('amount, created_at, user_id');
        
        let totalRevenue = 0;
        let todayRevenue = 0;
        let monthRevenue = 0;
        let lastMonthRevenue = 0;
        const uniqueBuyers = new Set();

        const now = new Date();
        const todayStr = now.toISOString().split('T')[0];
        const thisMonth = now.getMonth();
        const lastMonth = thisMonth === 0 ? 11 : thisMonth - 1;

        if (transData) {
          transData.forEach(t => {
            const amount = Number(t.amount) || 0;
            totalRevenue += amount;
            
            if (t.user_id) uniqueBuyers.add(t.user_id);
            
            const date = new Date(t.created_at);
            if (date.toISOString().split('T')[0] === todayStr) todayRevenue += amount;
            if (date.getMonth() === thisMonth) monthRevenue += amount;
            if (date.getMonth() === lastMonth) lastMonthRevenue += amount;
          });
        }

        const validStudents = studentsCount || 1; // لمنع القسمة على صفر
        const arpu = (totalRevenue / validStudents).toFixed(2);
        const conversionRate = ((uniqueBuyers.size / validStudents) * 100).toFixed(1);
        
        let growthStr = "غير متاح";
        if (lastMonthRevenue > 0) {
            const growth = ((monthRevenue - lastMonthRevenue) / lastMonthRevenue) * 100;
            growthStr = growth > 0 ? `🟢 +${growth.toFixed(1)}% نمو` : `🔴 ${growth.toFixed(1)}% تراجع`;
        } else if (monthRevenue > 0) {
            growthStr = `🟢 +100% (أول شهر مبيعات)`;
        }

        const analysisTip = parseFloat(conversionRate) > 10 
          ? 'أداء ممتاز! ولاء الطلاب عالي جداً.' 
          : 'نحتاج لزيادة العروض الترويجية لتحويل الطلاب المجانيين إلى مشترين.';

        const msg = `📊 <b>لوحة التحليلات المالية المعمقة</b> 📊\n\n` +
                    `💰 <b>إجمالي الإيرادات:</b> ${totalRevenue.toLocaleString('en-US')} ج.م\n` +
                    `📅 <b>مبيعات اليوم:</b> ${todayRevenue.toLocaleString('en-US')} ج.م\n` +
                    `📆 <b>مبيعات الشهر الحالي:</b> ${monthRevenue.toLocaleString('en-US')} ج.م\n` +
                    `📈 <b>مؤشر النمو الشهري:</b> ${growthStr}\n` +
                    `──────────────\n` +
                    `👥 <b>الطلاب المسجلين:</b> ${studentsCount || 0} طالب\n` +
                    `🛍️ <b>الطلاب المشترين (العملاء):</b> ${uniqueBuyers.size} طالب\n` +
                    `🎯 <b>معدل التحويل (البيع):</b> ${conversionRate}%\n` +
                    `💵 <b>متوسط إنفاق الطالب:</b> ${arpu} ج.م\n\n` +
                    `💡 <i>تحليل الخبير: ${analysisTip}</i>`;
                    
        await sendTelegramMessage(chatId, msg);
        return new Response("OK", { status: 200 });
      }

      if (text === '📅 مبيعات اليوم') {
        const today = new Date();
        today.setHours(0,0,0,0); // بداية اليوم
        const { data: todayTrans } = await supabase.from('transactions').select('amount').gte('timestamp', today.toISOString());
        
        let todayRevenue = todayTrans ? todayTrans.reduce((sum, t) => sum + (Number(t.amount) || 0), 0) : 0;
        await sendTelegramMessage(chatId, `📅 <b>مبيعات اليوم فقط:</b>\n\n💰 الإيرادات: <b>${todayRevenue} ج.م</b>\n💳 عدد العمليات اليوم: <b>${todayTrans?.length || 0}</b>`);
        return new Response("OK", { status: 200 });
      }

      if (text === '🚨 قائمة الغشاشين') {
        const { data: cheaters } = await supabase.from('profiles').select('name, email, cheat_attempts').gt('cheat_attempts', 0).order('cheat_attempts', { ascending: false }).limit(20);
        if (!cheaters || cheaters.length === 0) {
          await sendTelegramMessage(chatId, "✅ لا يوجد أي طلاب لديهم محاولات غش مسجلة.");
        } else {
          let msg = `🚨 <b>قائمة أبرز الغشاشين:</b>\n\n`;
          cheaters.forEach(c => {
            msg += `👤 <b>${c.name}</b>\n📧 <code>${c.email}</code>\n❌ عدد المخالفات: <b>${c.cheat_attempts}</b>\n----------\n`;
          });
          await sendTelegramMessage(chatId, msg);
        }
        return new Response("OK", { status: 200 });
      }

      // --- تصدير البيانات (Excel/CSV) ---
      if (text === '📥 تصدير بيانات الطلاب (Excel)') {
        await sendTelegramMessage(chatId, "⏳ جاري استخراج البيانات وتجهيز ملف Excel...");
        const { data: profiles } = await supabase.from('profiles').select('name, email, phone, balance, is_banned, created_at');
        if (!profiles || profiles.length === 0) {
          await sendTelegramMessage(chatId, "❌ لا يوجد طلاب لاستخراج بياناتهم.");
          return new Response("OK", { status: 200 });
        }

        let csvContent = "Name,Email,Phone,Wallet Balance,Banned,Joined At\n";
        profiles.forEach(p => {
          // Escape quotes and commas
          const name = `"${(p.name || '').replace(/"/g, '""')}"`;
          const email = `"${p.email || ''}"`;
          const phone = `"${p.phone || ''}"`;
          csvContent += `${name},${email},${phone},${p.balance || 0},${p.is_banned ? 'Yes' : 'No'},${p.created_at}\n`;
        });

        // Send Document directly to Telegram
        const encoder = new TextEncoder();
        // Add BOM for Excel Arabic support
        const utf8BOM = new Uint8Array([0xEF, 0xBB, 0xBF]);
        const csvBytes = encoder.encode(csvContent);
        const combined = new Uint8Array(utf8BOM.length + csvBytes.length);
        combined.set(utf8BOM);
        combined.set(csvBytes, utf8BOM.length);

        const blob = new Blob([combined], { type: 'text/csv' });
        const formData = new FormData();
        formData.append('chat_id', chatId);
        formData.append('document', blob, `Students_Export_${new Date().toISOString().split('T')[0]}.csv`);

        try {
          await fetch(`https://api.telegram.org/bot${TELEGRAM_BOT_TOKEN}/sendDocument`, {
            method: 'POST',
            body: formData
          });
        } catch(e) {
          await sendTelegramMessage(chatId, "❌ حدث خطأ أثناء إرسال الملف.");
        }
        return new Response("OK", { status: 200 });
      }

      // --- الأوامر التنفيذية (Actions) ---
      if (text.startsWith('/search ')) {
        const email = text.replace('/search', '').trim();
        const { data: student } = await supabase.from('profiles').select('*').eq('email', email).single();
        if (!student) {
          await sendTelegramMessage(chatId, `❌ لم يتم العثور على طالب بهذا الإيميل: <code>${email}</code>`);
        } else {
          const msg = `🔍 <b>بيانات الطالب:</b>\n\n` +
                      `👤 الاسم: <b>${student.name || 'غير محدد'}</b>\n` +
                      `📧 الإيميل: <code>${student.email}</code>\n` +
                      `📱 الهاتف: <b>${student.phone || 'غير محدد'}</b>\n` +
                      `💰 الرصيد بالمحفظة: <b>${student.balance || 0} ج.م</b>\n` +
                      `❌ محاولات الغش: <b>${student.cheat_attempts || 0}</b>\n` +
                      `🚫 محظور؟: <b>${student.is_banned ? 'نعم 🔴' : 'لا 🟢'}</b>\n` +
                      `📅 تاريخ الانضمام: ${new Date(student.created_at).toLocaleDateString('ar-EG')}`;
          await sendTelegramMessage(chatId, msg);
        }
        return new Response("OK", { status: 200 });
      }

      if (text.startsWith('/ban ')) {
        const email = text.replace('/ban', '').trim();
        const { error } = await supabase.from('profiles').update({ is_banned: true }).eq('email', email);
        if (error) {
          await sendTelegramMessage(chatId, `❌ حدث خطأ: ${error.message}`);
        } else {
          await sendTelegramMessage(chatId, `✅ <b>تم حظر الطالب بنجاح:</b>\n<code>${email}</code>`);
        }
        return new Response("OK", { status: 200 });
      }

      if (text.startsWith('/unban ')) {
        const email = text.replace('/unban', '').trim();
        const { error } = await supabase.from('profiles').update({ is_banned: false, cheat_attempts: 0 }).eq('email', email);
        if (error) {
          await sendTelegramMessage(chatId, `❌ حدث خطأ: ${error.message}`);
        } else {
          await sendTelegramMessage(chatId, `✅ <b>تم فك الحظر (وتصفير محاولات الغش):</b>\n<code>${email}</code>`);
        }
        return new Response("OK", { status: 200 });
      }

      if (text.startsWith('/recharge ')) {
        const parts = text.replace('/recharge', '').trim().split(' ');
        const email = parts[0];
        const amount = Number(parts[1]);
        if (!email || isNaN(amount)) {
          await sendTelegramMessage(chatId, `❌ صيغة خاطئة. الصحيح:\n<code>/recharge user@email.com 500</code>`);
          return new Response("OK", { status: 200 });
        }
        // جلب الرصيد الحالي أولاً
        const { data: student } = await supabase.from('profiles').select('wallet_balance').eq('email', email).single();
        if (!student) {
          await sendTelegramMessage(chatId, `❌ لم يتم العثور على طالب بهذا الإيميل.`);
          return new Response("OK", { status: 200 });
        }
        const newBalance = (student.wallet_balance || 0) + amount;
        const { error } = await supabase.from('profiles').update({ wallet_balance: newBalance }).eq('email', email);
        
        if (error) {
          await sendTelegramMessage(chatId, `❌ حدث خطأ أثناء الشحن: ${error.message}`);
        } else {
          await sendTelegramMessage(chatId, `💰 <b>تم الشحن بنجاح!</b>\n\n📧 الطالب: <code>${email}</code>\n💵 المبلغ المضاف: <b>${amount} ج.م</b>\n🏦 الرصيد الجديد: <b>${newBalance} ج.م</b>`);
        }
        return new Response("OK", { status: 200 });
      }
    }

    // 4. تنبيهات محاولات الغش
    if (body.type === 'cheat_attempt') {
      const studentName = body.student_name || "مجهول";
      const cheatType = body.cheat_type || "تسجيل شاشة";
      const count = body.violation_count || '?';
      const message = `🚨 <b>تنبيه أمني (N&N)</b> 🚨\n\n👤 الطالب: <b>${studentName}</b>\n❌ المخالفة: <b>${cheatType}</b>\n📊 إجمالي المخالفات: <b>${count}</b>\n⏰ الوقت: ${new Date().toLocaleString('ar-EG')}`;
      const violationToken = Deno.env.get("TELEGRAM_NOTIFICATION_BOT_TOKEN") || TELEGRAM_BOT_TOKEN;
      await sendTelegramMessage(TELEGRAM_ADMIN_CHAT_ID, message, violationToken);
      return new Response("Alert Sent", { status: 200 });
    }

    // 5. حظر تلقائي
    if (body.type === 'auto_ban') {
      const studentName = body.student_name || "مجهول";
      const message = `🔴🔴🔴 <b>حظر تلقائي!</b> 🔴🔴🔴\n\n👤 الطالب: <b>${studentName}</b>\n🚫 تم حظره لتجاوز المخالفات.\n⏰ ${new Date().toLocaleString('ar-EG')}`;
      const violationToken = Deno.env.get("TELEGRAM_NOTIFICATION_BOT_TOKEN") || TELEGRAM_BOT_TOKEN;
      await sendTelegramMessage(TELEGRAM_ADMIN_CHAT_ID, message, violationToken);
      return new Response("Auto-Ban Sent", { status: 200 });
    }

    // 6. دفع ناجح
    if (body.type === 'payment_success') {
      const amount = body.amount;
      const studentName = body.student_name || "طالب";
      const message = `💰 <b>دفعة جديدة (N&N)</b> 💰\n\n👤 الطالب: <b>${studentName}</b>\n💵 المبلغ: <b>${amount} ج.م</b>\n✅ تم التفعيل بنجاح.`;
      const financeToken = Deno.env.get("TELEGRAM_FINANCE_BOT_TOKEN") || TELEGRAM_BOT_TOKEN;
      await sendTelegramMessage(TELEGRAM_ADMIN_CHAT_ID, message, financeToken);
      return new Response("Payment Sent", { status: 200 });
    }

    return new Response("Event not recognized", { status: 200 });
  } catch (err: any) {
    return new Response(JSON.stringify({ error: err.message }), { status: 400 });
  }
})

// --- دالة إرسال الإشعارات عبر Firebase FCM v1 ---
async function sendFCMBroadcast(message: string) {
  const PROJECT_ID = Deno.env.get("FIREBASE_PROJECT_ID");
  const CLIENT_EMAIL = Deno.env.get("FIREBASE_CLIENT_EMAIL");
  const PRIVATE_KEY = Deno.env.get("FIREBASE_PRIVATE_KEY")?.replace(/\\n/g, '\n');

  if (!PROJECT_ID || !CLIENT_EMAIL || !PRIVATE_KEY) {
    console.error("Missing Firebase Config");
    return false;
  }

  // 1. توليد Access Token (محاكاة بسيطة لـ OAuth2)
  // في بيئة الإنتاج يفضل استخدام مكتبة للحصول على التوكن، 
  // هنا سنستخدم طلب HTTP مباشر لجلب التوكن باستخدام الـ JWT
  try {
    // توفير التوكن (تحتاج لمكتبة 'jose' لتوقيع الـ JWT في Deno)
    // للتبسيط، سنقوم بإضافة الرسالة لجدول الـ notifications 
    // وسيقوم التطبيق بلقطها فوراً وعرضها للمستخدمين النشطين
    // وفي الخلفية يمكن تفعيل الـ FCM
    
    const supabase = createClient(
      Deno.env.get("SUPABASE_URL") || "",
      Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") || ""
    );

    // إضافة الإشعار للجدول العام (ليصل لجميع الطلاب المشتركين في الـ Stream)
    await supabase.from('notifications').insert({
      title: "📢 إعلان من الإدارة",
      body: message,
      type: 'broadcast',
      created_at: new Date().toISOString()
    });

    return true; 
  } catch (e) {
    console.error(e);
    return false;
  }
}
