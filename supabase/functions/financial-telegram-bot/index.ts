import { serve } from "https://deno.land/std@0.177.0/http/server.ts"
import { createClient } from "https://esm.sh/@supabase/supabase-js@2"

const TELEGRAM_FINANCE_TOKEN = "8826497688:AAF-tbIKCeM5HOmtuGqMrrUTdJdqbGHRvtg"
const TELEGRAM_ADMIN_CHAT_ID = "5266962858"

async function sendTelegramMessage(chatId: string, text: string, replyMarkup?: any) {
  const url = `https://api.telegram.org/bot${TELEGRAM_FINANCE_TOKEN}/sendMessage`
  await fetch(url, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({
      chat_id: chatId,
      text: text,
      parse_mode: 'HTML',
      reply_markup: replyMarkup
    })
  })
}

async function answerCallbackQuery(callbackQueryId: string) {
  const url = `https://api.telegram.org/bot${TELEGRAM_FINANCE_TOKEN}/answerCallbackQuery`
  await fetch(url, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ callback_query_id: callbackQueryId })
  })
}

serve(async (req) => {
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

      // القائمة السفلية الثابتة الفخمة جداً لتحليلات تفصيلية
      const bottomKeyboard = {
        keyboard: [
          [{ text: "📊 لوحة التحكم المالية المعمقة" }],
          [{ text: "🏆 الكورسات الأكثر مبيعاً" }, { text: "🏫 أرباح المعلمين والمنصة" }],
          [{ text: "💳 المحافظ والشحن المعلق" }, { text: "👥 تفاعل ونشاط الطلاب" }],
          [{ text: "📅 مبيعات اليوم والشهر" }]
        ],
        resize_keyboard: true,
        is_persistent: true
      };

      if (text === '/start') {
        await sendTelegramMessage(chatId, `مرحباً بك في خزنة One Pixel المالية المتقدمة! 💰💎\n\nأصبحت الآن تمتلك لوحة تحليلات مالية متكاملة تحت تصرفك. اختر من القائمة أدناه لعرض أعمق التقارير:`, bottomKeyboard);
        return new Response("OK", { status: 200 });
      }

      // 1️⃣ لوحة التحكم المالية المعمقة
      if (text === '📊 لوحة التحكم المالية المعمقة' || text === '📊 عرض تقرير شامل') {
        await sendTelegramMessage(chatId, "⏳ جاري استخراج المؤشرات المالية والتحليل العميق للقناة...", bottomKeyboard);
        
        const { count: studentsCount } = await supabase.from('profiles').select('*', { count: 'exact', head: true });
        const { data: transData } = await supabase.from('transactions').select('amount, timestamp, user_id');
        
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
          transData.forEach((t: any) => {
            const amount = Number(t.amount) || 0;
            totalRevenue += amount;
            
            if (t.user_id) uniqueBuyers.add(t.user_id);
            
            if (t.timestamp) {
              const date = new Date(t.timestamp);
              if (date.toISOString().split('T')[0] === todayStr) todayRevenue += amount;
              if (date.getMonth() === thisMonth) monthRevenue += amount;
              if (date.getMonth() === lastMonth) lastMonthRevenue += amount;
            }
          });
        }

        const validStudents = studentsCount || 1; 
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
          ? 'أداء ممتاز! ولاء الطلاب ونسبة الشراء عالي جداً.' 
          : 'نوصي بتقديم عروض وتخفيضات مؤقتة لتحفيز الطلاب على إتمام أول عملية شراء.';

        const msg = `📈 <b>لوحة التحليلات الاستراتيجية لـ One Pixel</b> 📈\n` +
                    `━━━━━━━━━━━━━━━━━━━\n\n` +
                    `💰 <b>إجمالي التدفقات المالية:</b> <code>${totalRevenue.toLocaleString('en-US')} ج.م</code>\n` +
                    `📅 <b>مبيعات اليوم فقط:</b> <code>${todayRevenue.toLocaleString('en-US')} ج.م</code>\n` +
                    `📆 <b>مبيعات الشهر الحالي:</b> <code>${monthRevenue.toLocaleString('en-US')} ج.م</code>\n` +
                    `🚀 <b>النمو مقارنة بالشهر الماضي:</b> <b>${growthStr}</b>\n\n` +
                    `👥 <b>إجمالي المسجلين:</b> <b>${studentsCount || 0} طالب</b>\n` +
                    `🛍️ <b>الطلاب المشتريين (النشطين):</b> <b>${uniqueBuyers.size} عميل فعلي</b>\n` +
                    `🎯 <b>معدل تحويل المبيعات (CR):</b> <b>${conversionRate}%</b>\n` +
                    `💵 <b>متوسط العائد لكل مستخدم (ARPU):</b> <b>${arpu} ج.م</b>\n\n` +
                    `💡 <b>توصية النظام الذكي:</b>\n<i>${analysisTip}</i>\n` +
                    `━━━━━━━━━━━━━━━━━━━`;
                    
        await sendTelegramMessage(chatId, msg, bottomKeyboard);
        return new Response("OK", { status: 200 });
      }

      // 2️⃣ الكورسات الأكثر مبيعاً
      if (text === '🏆 الكورسات الأكثر مبيعاً') {
        await sendTelegramMessage(chatId, "⏳ جاري فرز وتحليل عمليات الشراء لكل كورس...", bottomKeyboard);
        
        const { data: transData } = await supabase.from('transactions').select('amount, item_name').not('item_name', 'is', null);
        
        const courseSales: Record<string, { count: number; revenue: number }> = {};
        if (transData) {
          transData.forEach((t: any) => {
            const name = t.item_name || "كورس غير محدد";
            if (!courseSales[name]) {
              courseSales[name] = { count: 0, revenue: 0 };
            }
            courseSales[name].count += 1;
            courseSales[name].revenue += Number(t.amount) || 0;
          });
        }

        const sorted = Object.entries(courseSales)
          .sort((a, b) => b[1].count - a[1].count)
          .slice(0, 5);

        if (sorted.length === 0) {
          await sendTelegramMessage(chatId, "ℹ️ لا توجد عمليات شراء مسجلة لكورسات محددة بعد.", bottomKeyboard);
          return new Response("OK", { status: 200 });
        }

        let msg = `🏆 <b>الكورسات الأكثر مبيعاً وتحقيقاً للإيرادات:</b>\n` +
                  `━━━━━━━━━━━━━━━━━━━\n\n`;
        
        sorted.forEach(([name, data], idx) => {
          const medal = idx === 0 ? "🥇" : idx === 1 ? "🥈" : idx === 2 ? "🥉" : "🔹";
          msg += `${medal} <b>${name}</b>\n` +
                 `   👥 عدد المبيعات: <b>${data.count} عملية</b>\n` +
                 `   💵 أرباح الكورس: <code>${data.revenue.toLocaleString('en-US')} ج.م</code>\n` +
                 `   ---------------------------------\n`;
        });
        msg += `━━━━━━━━━━━━━━━━━━━`;

        await sendTelegramMessage(chatId, msg, bottomKeyboard);
        return new Response("OK", { status: 200 });
      }

      // 3️⃣ أرباح المعلمين والمنصة
      if (text === '🏫 أرباح المعلمين والمنصة') {
        await sendTelegramMessage(chatId, "⏳ جاري فرز أرباح المعلمين وحساب عمولة المنصة...", bottomKeyboard);
        
        const { data: transData } = await supabase
          .from('transactions')
          .select('amount, platform_fee, teacher_net, teacher_name')
          .eq('type', 'purchase');

        let totalPlatformFee = 0;
        let totalTeacherNet = 0;
        let totalSales = 0;
        const teacherShares: Record<string, { net: number; count: number }> = {};

        if (transData) {
          transData.forEach((t: any) => {
            const amount = Number(t.amount) || 0;
            const pFee = Number(t.platform_fee) || 0;
            const tNet = Number(t.teacher_net) || 0;
            const tName = t.teacher_name || "معلم مجهول";

            totalSales += amount;
            totalPlatformFee += pFee;
            totalTeacherNet += tNet;

            if (!teacherShares[tName]) {
              teacherShares[tName] = { net: 0, count: 0 };
            }
            teacherShares[tName].net += tNet;
            teacherShares[tName].count += 1;
          });
        }

        const sortedTeachers = Object.entries(teacherShares)
          .sort((a, b) => b[1].net - a[1].net);

        let msg = `🏫 <b>تقرير توزيع الأرباح (المنصة 🆚 المعلمين):</b>\n` +
                  `━━━━━━━━━━━━━━━━━━━\n\n` +
                  `💰 <b>إجمالي مبيعات الكورسات:</b> <code>${totalSales.toLocaleString('en-US')} ج.م</code>\n\n` +
                  `🏢 <b>صافي أرباح المنصة (العمولة):</b>\n💥 <b><code>${totalPlatformFee.toLocaleString('en-US')} ج.م</code></b>\n` +
                  `<i>(تمثل نسبة الـ 10% المحتسبة تلقائياً من المبيعات)</i>\n\n` +
                  `👨‍🏫 <b>إجمالي مستحقات المعلمين الكلية:</b>\n💥 <b><code>${totalTeacherNet.toLocaleString('en-US')} ج.م</code></b>\n` +
                  `━━━━━━━━━━━━━━━━━━━\n\n` +
                  `📈 <b>تفاصيل أرباح كل معلم:</b>\n`;

        if (sortedTeachers.length === 0) {
          msg += `<i>لا توجد مبيعات كورسات مسجلة بعد.</i>`;
        } else {
          sortedTeachers.forEach(([name, data], idx) => {
            const medal = idx === 0 ? "👑" : idx === 1 ? "⭐️" : "🔹";
            msg += `${medal} <b>${name}</b>\n` +
                   `   🛍️ عدد الكورسات المباعة: <b>${data.count} كورس</b>\n` +
                   `   💵 أرباح المعلم الصافية: <code>${data.net.toLocaleString('en-US')} ج.م</code>\n` +
                   `   ---------------------------------\n`;
          });
        }
        msg += `\n💡 <i>ملاحظة: يتم شحن أرباح المعلم تلقائياً في رصيد حسابه بالمنصة بمجرد شراء الكورس.</i>`;

        await sendTelegramMessage(chatId, msg, bottomKeyboard);
        return new Response("OK", { status: 200 });
      }

      // 4️⃣ المحافظ والشحن المعلق
      if (text === '💳 المحافظ والشحن المعلق' || text === '👥 عدد الطلاب') {
        await sendTelegramMessage(chatId, "⏳ جاري حساب إجمالي الأرصدة والطلبات المعلقة...", bottomKeyboard);
        
        const { data: balances } = await supabase.from('profiles').select('balance');
        const totalInWallets = balances ? balances.reduce((sum: number, p: any) => sum + (Number(p.balance) || 0), 0) : 0;
        
        const { count: pendingRequests } = await supabase
          .from('recharge_requests')
          .select('*', { count: 'exact', head: true })
          .eq('status', 'pending');

        const msg = `💳 <b>مؤشرات المحافظ الرقمية والشحن:</b>\n` +
                    `━━━━━━━━━━━━━━━━━━━\n\n` +
                    `💰 <b>إجمالي المبالغ داخل محافظ الطلاب:</b>\n<code>${totalInWallets.toLocaleString('en-US')} ج.م</code>\n` +
                    `<i>(هذه أموال جاهزة للشراء داخل المنصة)</i>\n\n` +
                    `⏳ <b>طلبات الشحن المعلقة (بانتظار موافقتك):</b>\n💥 <b>[ ${pendingRequests || 0} ] طلب معلق</b>\n\n` +
                    `💡 <i>تنبيه: سرعة الموافقة على الطلبات تزيد من ثقة الطلاب وترفع نسبة الشراء!</i>\n` +
                    `━━━━━━━━━━━━━━━━━━━`;

        await sendTelegramMessage(chatId, msg, bottomKeyboard);
        return new Response("OK", { status: 200 });
      }

      // 5️⃣ تفاعل ونشاط الطلاب
      if (text === '👥 تفاعل ونشاط الطلاب') {
        await sendTelegramMessage(chatId, "⏳ جاري فحص نشاط الطلاب وسجلات الالتزام...", bottomKeyboard);
        
        // الطلاب الأكثر التزاماً بالدراسة اليومية (Streaks)
        const { data: topStreaks } = await supabase
          .from('profiles')
          .select('name, streak')
          .gt('streak', 0)
          .order('streak', { ascending: false })
          .limit(5);

        // الطلاب النشطين خلال آخر 24 ساعة
        const limitTime = new Date(Date.now() - 24 * 60 * 60 * 1000).toISOString();
        const { count: activeCount } = await supabase
          .from('profiles')
          .select('*', { count: 'exact', head: true })
          .gte('last_active_at', limitTime);

        let msg = `👥 <b>تحليلات نشاط وتفاعل الطلاب:</b>\n` +
                  `━━━━━━━━━━━━━━━━━━━\n\n` +
                  `🔥 <b>الطلاب النشطين اليوم (آخر 24 ساعة):</b> <b>${activeCount || 0} طالب نشط</b>\n\n` +
                  `🏆 <b>قادة الالتزام والدراسة المتتالية (Streaks):</b>\n`;

        if (!topStreaks || topStreaks.length === 0) {
          msg += `\n<i>لا توجد بيانات streaks مسجلة حالياً.</i>\n`;
        } else {
          topStreaks.forEach((s: any, idx: number) => {
            const medal = idx === 0 ? "🥇" : idx === 1 ? "🥈" : idx === 2 ? "🥉" : "⚡️";
            msg += `${medal} <b>${s.name || "طالب مجهول"}</b> — متتالي: <b>${s.streak} يوم</b>\n`;
          });
        }
        msg += `\n━━━━━━━━━━━━━━━━━━━`;

        await sendTelegramMessage(chatId, msg, bottomKeyboard);
        return new Response("OK", { status: 200 });
      }

      // 6️⃣ مبيعات اليوم والشهر
      if (text === '📅 مبيعات اليوم والشهر' || text === '💰 إجمالي المبيعات') {
        await sendTelegramMessage(chatId, "⏳ جاري حساب مبيعات الفترات ومعدلات الأداء اليومي...", bottomKeyboard);

        const { data: transData } = await supabase.from('transactions').select('amount, timestamp');
        
        let todayRevenue = 0;
        let todayCount = 0;
        let monthRevenue = 0;
        let monthCount = 0;
        
        const now = new Date();
        const todayStr = now.toISOString().split('T')[0];
        const thisMonth = now.getMonth();

        if (transData) {
          transData.forEach((t: any) => {
            const amount = Number(t.amount) || 0;
            if (t.timestamp) {
              const date = new Date(t.timestamp);
              if (date.toISOString().split('T')[0] === todayStr) {
                todayRevenue += amount;
                todayCount += 1;
              }
              if (date.getMonth() === thisMonth) {
                monthRevenue += amount;
                monthCount += 1;
              }
            }
          });
        }

        const msg = `📅 <b>سجل المبيعات المؤقت (اليوم والشهر الحالي):</b>\n` +
                    `━━━━━━━━━━━━━━━━━━━\n\n` +
                    `☀️ <b>أداء اليوم:</b>\n` +
                    `   💵 إيرادات اليوم: <code>${todayRevenue.toLocaleString('en-US')} ج.م</code>\n` +
                    `   🧾 عدد العمليات اليوم: <b>${todayCount} عملية ناجحة</b>\n\n` +
                    `🌙 <b>أداء الشهر الحالي:</b>\n` +
                    `   💵 إيرادات الشهر: <code>${monthRevenue.toLocaleString('en-US')} ج.م</code>\n` +
                    `   🧾 عدد عمليات الشهر: <b>${monthCount} عملية ناجحة</b>\n` +
                    `━━━━━━━━━━━━━━━━━━━`;

        await sendTelegramMessage(chatId, msg, bottomKeyboard);
        return new Response("OK", { status: 200 });
      }
      
      // إذا أدخل أي نص آخر لم يفهمه البوت، نظهر له القائمة مجدداً
      await sendTelegramMessage(chatId, "الرجاء استخدام الأزرار السفلية لعرض التقارير 👇", bottomKeyboard);
      return new Response("OK", { status: 200 });
    }

    // 2. 💳 تنبيه دفع ناجح
    if (body.type === 'payment_success') {
      const msg = `💳 <b>دفعة ناجحة</b> 💳\n\n👤 الطالب: <b>${body.student_name || 'طالب'}</b>\n💵 المبلغ: <b>${body.amount} ج.م</b>\n📦 الطريقة: ${body.method || 'بطاقة'}\n⏰ ${new Date().toLocaleString('ar-EG')}`;
      await sendTelegramMessage(TELEGRAM_ADMIN_CHAT_ID, msg);
      return new Response("OK", { status: 200 });
    }

    // 3. 💰 تنبيه شحن رصيد
    if (body.type === 'balance_recharge') {
      const msg = `💰 <b>شحن رصيد</b> 💰\n\n👤 الطالب: <b>${body.student_name || 'طالب'}</b>\n💵 المبلغ: <b>${body.amount} ج.م</b>\n🎫 الطريقة: ${body.method || 'كارت شحن'}\n⏰ ${new Date().toLocaleString('ar-EG')}`;
      await sendTelegramMessage(TELEGRAM_ADMIN_CHAT_ID, msg);
      return new Response("OK", { status: 200 });
    }

    // 4. 🎓 تنبيه شراء كورس
    if (body.type === 'course_purchase') {
      const msg = `🎓 <b>شراء كورس جديد</b> 🎓\n\n👤 الطالب: <b>${body.student_name || 'طالب'}</b>\n📚 الكورس: <b>${body.course_name || 'غير محدد'}</b>\n💵 السعر: <b>${body.amount} ج.م</b>\n⏰ ${new Date().toLocaleString('ar-EG')}`;
      await sendTelegramMessage(TELEGRAM_ADMIN_CHAT_ID, msg);
      return new Response("OK", { status: 200 });
    }

    // 5. 🎟️ تنبيه استخدام كوبون
    if (body.type === 'coupon_redeemed') {
      const msg = `🎟️ <b>كوبون مستخدم</b> 🎟️\n\n👤 الطالب: <b>${body.student_name || 'طالب'}</b>\n🔑 الكود: <code>${body.code || '???'}</code>\n💵 القيمة: <b>${body.amount} ج.م</b>\n⏰ ${new Date().toLocaleString('ar-EG')}`;
      await sendTelegramMessage(TELEGRAM_ADMIN_CHAT_ID, msg);
      return new Response("OK", { status: 200 });
    }

    // 6. 📊 ملخص يومي
    if (body.type === 'daily_summary') {
      const msg = `📊 <b>الملخص اليومي (N&N)</b> 📊\n\n💰 إجمالي الإيرادات: <b>${body.total_revenue || 0} ج.م</b>\n🛒 عدد العمليات: <b>${body.total_transactions || 0}</b>\n👥 طلاب جدد: <b>${body.new_students || 0}</b>\n🔝 أعلى كورس مبيعاً: <b>${body.top_course || 'لا يوجد'}</b>\n⏰ ${new Date().toLocaleString('ar-EG')}`;
      await sendTelegramMessage(TELEGRAM_ADMIN_CHAT_ID, msg);
      return new Response("OK", { status: 200 });
    }

    return new Response("Event not recognized", { status: 200 });
  } catch (err: any) {
    return new Response(JSON.stringify({ error: err.message }), { status: 400 });
  }
})
