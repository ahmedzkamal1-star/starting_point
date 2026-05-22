/// <reference types="https://deno.land/std@0.177.0/types.d.ts" />
import { serve } from "https://deno.land/std@0.177.0/http/server.ts"

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
}

serve(async (req: Request) => {
  // CORS Handling
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders })
  }

  try {
    const { public_id, resource_type = 'image' } = await req.json()

    if (!public_id) {
      return new Response(
        JSON.stringify({ error: 'Missing public_id in request body' }),
        { status: 400, headers: { ...corsHeaders, 'Content-Type': 'application/json' } }
      )
    }

    const cloudName = Deno.env.get('CLOUDINARY_CLOUD_NAME')?.trim()
    const apiKey = Deno.env.get('CLOUDINARY_API_KEY')?.trim()
    const apiSecret = Deno.env.get('CLOUDINARY_API_SECRET')?.trim()

    if (!cloudName || !apiKey || !apiSecret) {
      console.error("[Cloudinary Delete] Missing environment variables.");
      return new Response(
        JSON.stringify({ 
          error: 'CONFIG_ERROR', 
          details: 'يرجى إعداد متغيرات بيئة Cloudinary في لوحة تحكم Supabase.' 
        }),
        { status: 500, headers: { ...corsHeaders, 'Content-Type': 'application/json' } }
      )
    }

    // 1. حساب الـ Timestamp والـ Signature للتوقيع الآمن
    const timestamp = Math.round(new Date().getTime() / 1000)
    const signString = `public_id=${public_id}&timestamp=${timestamp}${apiSecret}`
    
    // 2. توليد SHA-1 Signature في بيئة Deno
    const encoder = new TextEncoder()
    const data = encoder.encode(signString)
    const hashBuffer = await crypto.subtle.digest("SHA-1", data)
    const hashArray = Array.from(new Uint8Array(hashBuffer))
    const signature = hashArray.map(b => b.toString(16).padStart(2, '0')).join('')

    // 3. إرسال طلب الحذف الرسمي لـ Cloudinary
    const formData = new URLSearchParams()
    formData.append("public_id", public_id)
    formData.append("api_key", apiKey)
    formData.append("timestamp", timestamp.toString())
    formData.append("signature", signature)

    console.log(`[Cloudinary Delete] Requesting destruction of ${resource_type} with ID: ${public_id}`)

    const cloudinaryUrl = `https://api.cloudinary.com/v1_1/${cloudName}/${resource_type}/destroy`
    const response = await fetch(cloudinaryUrl, {
      method: 'POST',
      body: formData,
      headers: {
        'Content-Type': 'application/x-www-form-urlencoded'
      }
    })

    const result = await response.json()
    console.log("[Cloudinary Delete] Result:", JSON.stringify(result))

    if (result.result === 'ok' || result.result === 'not found') {
      return new Response(
        JSON.stringify({ success: true, message: 'Asset processed successfully', details: result }),
        { status: 200, headers: { ...corsHeaders, 'Content-Type': 'application/json' } }
      )
    } else {
      return new Response(
        JSON.stringify({ success: false, error: result.error || 'Failed to delete asset', details: result }),
        { status: 400, headers: { ...corsHeaders, 'Content-Type': 'application/json' } }
      )
    }

  } catch (err: any) {
    console.error("[Cloudinary Delete] Runtime Error:", err.message)
    return new Response(
      JSON.stringify({ error: err.message }),
      { status: 500, headers: { ...corsHeaders, 'Content-Type': 'application/json' } }
    )
  }
})
