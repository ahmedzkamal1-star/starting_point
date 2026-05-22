import { serve } from "https://deno.land/std@0.177.0/http/server.ts"

const SUPABASE_URL = Deno.env.get("SUPABASE_URL") || ""
const TELEGRAM_BOT_TOKEN = Deno.env.get("TELEGRAM_BOT_TOKEN") || ""
const ADMIN_CHAT_ID = Deno.env.get("TELEGRAM_ADMIN_CHAT_ID") || ""

// قائمة الدوال اللي عايزين نراقبها
const FUNCTIONS_TO_CHECK = [
  'create-paymob-intention',
  'paymob-webhook',
  'financial-telegram-bot',
  'daily-report',
]

async function sendAlert(funcName: string, error: string) {
  const msg = `🏥 <b>تنبيه صحة السيرفر!</b> 🏥\n\n⚠️ الدالة: <b>${funcName}</b>\n❌ الخطأ: <code>${error}</code>\n⏰ ${new Date().toLocaleString('ar-EG')}\n\n🔧 يرجى التحقق فوراً!`
  
  await fetch(`https://api.telegram.org/bot${TELEGRAM_BOT_TOKEN}/sendMessage`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ chat_id: ADMIN_CHAT_ID, text: msg, parse_mode: 'HTML' })
  })
}

serve(async (_req) => {
  const results: Record<string, string> = {}
  let allHealthy = true

  for (const func of FUNCTIONS_TO_CHECK) {
    try {
      const res = await fetch(`${SUPABASE_URL}/functions/v1/${func}`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ type: 'health_ping' }) // رسالة وهمية للاختبار
      })
      
      if (res.status >= 500) {
        results[func] = `❌ Server Error (${res.status})`
        allHealthy = false
        await sendAlert(func, `HTTP ${res.status}`)
      } else {
        results[func] = '✅ OK'
      }
    } catch (err: any) {
      results[func] = `❌ ${err.message}`
      allHealthy = false
      await sendAlert(func, err.message)
    }
  }

  // لو كل حاجة تمام، ابعت رسالة طمأنة
  if (allHealthy) {
    const msg = `✅ <b>فحص صحة السيرفر</b> ✅\n\nجميع الدوال تعمل بشكل سليم 🟢\n⏰ ${new Date().toLocaleString('ar-EG')}`
    await fetch(`https://api.telegram.org/bot${TELEGRAM_BOT_TOKEN}/sendMessage`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ chat_id: ADMIN_CHAT_ID, text: msg, parse_mode: 'HTML' })
    })
  }

  return new Response(JSON.stringify({ healthy: allHealthy, results }), {
    headers: { 'Content-Type': 'application/json' }
  })
})
