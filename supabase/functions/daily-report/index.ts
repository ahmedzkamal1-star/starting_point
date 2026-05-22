/// <reference types="https://deno.land/std@0.177.0/types.d.ts" />
import { serve } from "https://deno.land/std@0.177.0/http/server.ts";
import { createClient, SupabaseClient } from "https://esm.sh/@supabase/supabase-js@2";

// ---------- Environment variables ----------
const SUPABASE_URL = Deno.env.get("SUPABASE_URL") || "";
const SUPABASE_SERVICE_ROLE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") || "";
const TELEGRAM_BOT_TOKEN = Deno.env.get("TELEGRAM_BOT_TOKEN") ?? "";
const ADMIN_CHAT_ID = Deno.env.get("TELEGRAM_ADMIN_CHAT_ID") || "";
// optional secondary channel (not used in current report)
const SECOND_TELEGRAM_BOT_TOKEN = Deno.env.get("TELEGRAM_SECOND_BOT_TOKEN") || "";
const SECOND_ADMIN_CHAT_ID = Deno.env.get("TELEGRAM_SECOND_CHAT_ID") || "";

// ---------- Helper functions ----------
async function sendTelegram(text: string) {
  await fetch(`https://api.telegram.org/bot${TELEGRAM_BOT_TOKEN}/sendMessage`, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({ chat_id: ADMIN_CHAT_ID, text, parse_mode: "HTML" }),
  });
}

function getYesterdayISO(): string {
  const today = new Date();
  const yesterday = new Date(today);
  yesterday.setDate(yesterday.getDate() - 1);
  return yesterday.toISOString().split("T")[0]; // yyyy-mm-dd
}

async function fetchMetrics(supabase: SupabaseClient, dateStr: string) {
  // 1️⃣ Revenue & transactions
  const { data: transactions } = await supabase
    .from("transactions")
    .select("amount, item_name, item_id")
    .gte("timestamp", `${dateStr}T00:00:00`)
    .lt("timestamp", `${dateStr}T23:59:59`);
  const totalRevenue = (transactions || []).reduce((s: number, t: any) => s + (t.amount || 0), 0);
  const totalTransactions = (transactions || []).length;

  // 2️⃣ New students
  const { count: newStudents } = await supabase
    .from("profiles")
    .select("*", { count: "exact", head: true })
    .gte("created_at", `${dateStr}T00:00:00`)
    .lt("created_at", `${dateStr}T23:59:59`);

  // 3️⃣ Top selling course
  const courseCount: Record<string, { count: number; name: string }> = {};
  for (const t of (transactions || [])) {
    if (t.item_id) {
      if (!courseCount[t.item_id]) {
        courseCount[t.item_id] = { count: 0, name: t.item_name || "كورس" };
      }
      courseCount[t.item_id].count += 1;
    }
  }
  let topCourseName = "لا يوجد";
  let topCourseCount = 0;
  for (const { count, name } of Object.values(courseCount)) {
    if (count > topCourseCount) {
      topCourseCount = count;
      topCourseName = name;
    }
  }

  // 4️⃣ Violations
  const { count: violationsCount } = await supabase
    .from("violations")
    .select("*", { count: "exact", head: true })
    .gte("created_at", `${dateStr}T00:00:00`)
    .lt("created_at", `${dateStr}T23:59:59`);

  // 5️⃣ Additional metrics
  // 5a – Active students in last 24h
  const { count: activeStudents } = await supabase
    .from("profiles")
    .select("*", { count: "exact", head: true })
    .gte("last_active_at", new Date(Date.now() - 24 * 60 * 60 * 1000).toISOString())
    .lt("last_active_at", new Date().toISOString());

  // 5b – Total balance of all users
  const { data: balances } = await supabase.from("profiles").select("balance");
  const totalBalance = (balances || []).reduce((s: number, p: any) => s + (p.balance || 0), 0);

  // 5c – Pending recharge requests
  const { count: pendingRecharges } = await supabase
    .from("recharge_requests")
    .select("*", { count: "exact", head: true })
    .eq("status", "pending");

  // 5d – Top streaks (already fetched later for display)
  const { data: topStreaks } = await supabase
    .from("profiles")
    .select("name, streak")
    .order("streak", { ascending: false })
    .limit(3);

  return {
    totalRevenue,
    totalTransactions,
    newStudents,
    topCourseName,
    topCourseCount,
    violationsCount,
    activeStudents,
    totalBalance,
    pendingRecharges,
    topStreaks,
  };
}

function formatStreaks(topStreaks: any[]): string {
  if (!topStreaks || topStreaks.length === 0) return "\nلا يوجد نشاط";
  let text = "";
  for (let i = 0; i < topStreaks.length; i++) {
    const s = topStreaks[i];
    if (s.streak && s.streak > 0) {
      const medal = i === 0 ? "🥇" : i === 1 ? "🥈" : "🥉";
      const name = s.name || "طالب";
      text += `\n${medal} ${name} — ${s.streak} يوم متتالي`;
    }
  }
  return text || "\nلا يوجد نشاط";
}

function buildReport(data: any, dateStr: string): string {
  const streakText = formatStreaks(data.topStreaks);
  return `📊 <b>التقرير اليومي لمنصة One Pixel</b> 📊
━━━━━━━━━━━━━━━━━━━
📅 التاريخ: <b>${dateStr}</b>

💰 <b>الإيرادات:</b>
   💵 الإجمالي: <b>${data.totalRevenue} ج.م</b>
   🧾 عدد العمليات: <b>${data.totalTransactions}</b>

👥 <b>الطلاب:</b>
   🆕 طلاب جدد: <b>${data.newStudents || 0}</b>
   📈 نشط خلال 24 س: <b>${data.activeStudents}</b>
   💰 رصيد إجمالي: <b>${data.totalBalance} ج.م</b>

📚 <b>الكورسات:</b>
   🔝 الأعلى مبيعاً: <b>${data.topCourseName}</b> (${data.topCourseCount} عملية)

🚨 <b>الأمان:</b>
   ⚠️ مخالفات: <b>${data.violationsCount || 0}</b>
   ⏳ طلبات شحن معلقة: <b>${data.pendingRecharges}</b>

🎮 <b>أنشط الطلاب (Streak):</b>${streakText}
━━━━━━━━━━━━━━━━━━━
🤖 <i>تقرير N&N الآلي</i>`;
}

serve(async (_req) => {
  try {
    const supabase = createClient(SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY);
    const dateStr = getYesterdayISO();
    const metrics = await fetchMetrics(supabase, dateStr);
    const report = buildReport(metrics, dateStr);
    await sendTelegram(report);
    // --- Cron note (keep for documentation) ---
    // To run this function every 12 h in Supabase add a schedule:
    // "0 */12 * * *" curl -X POST https://YOUR_PROJECT.supabase.co/functions/v1/daily-report
    return new Response(JSON.stringify({ status: "report_sent", data: metrics }), {
      headers: { "Content-Type": "application/json" },
    });
  } catch (err: any) {
    console.error("Daily‑report error:", err);
    return new Response(JSON.stringify({ error: err.message }), { status: 400 });
  }
});
