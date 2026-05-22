import { serve } from "https://deno.land/std@0.177.0/http/server.ts"

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
}

serve(async (req) => {
  // Handle CORS preflight requests
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders })
  }

  try {
    const { prompt } = await req.json()
    const apiKey = Deno.env.get('GEMINI_API_KEY')?.trim() || "AIzaSyDWIYKODgtYoWJNiXP-2IxRLOaDLtN88II";

    if (!apiKey) {
      console.error("[Gemini AI] Error: GEMINI_API_KEY is not defined in environment variables.");
      return new Response(
        JSON.stringify({ 
          error: 'KEY_NOT_FOUND', 
          details: 'يرجى إعداد مفتاح GEMINI_API_KEY في متغيرات بيئة Supabase.' 
        }), 
        { status: 500, headers: corsHeaders }
      )
    }

    // List of reliable Gemini models to fallback through
    const models = [
      'gemini-1.5-flash',
      'gemini-2.0-flash',
      'gemini-1.5-pro'
    ];
    
    let lastError = "";

    for (const modelName of models) {
      try {
        console.log(`[Gemini AI] Trying model: ${modelName}`);
        const API_URL = `https://generativelanguage.googleapis.com/v1beta/models/${modelName}:generateContent?key=${apiKey}`;
        
        const res = await fetch(API_URL, {
          method: 'POST',
          headers: { 'Content-Type': 'application/json' },
          body: JSON.stringify({ 
            contents: [{ 
              parts: [{ text: prompt || "Hi" }] 
            }] 
          }),
        });

        const result = await res.json();

        if (res.ok) {
          const replyText = result.candidates?.[0]?.content?.parts?.[0]?.text;
          if (replyText) {
            console.log(`[Gemini AI] Success with model ${modelName}`);
            return new Response(
              JSON.stringify({ success: true, response: replyText }), 
              { 
                headers: { ...corsHeaders, 'Content-Type': 'application/json' }, 
                status: 200 
              }
            );
          } else {
            // Check if blocked by safety settings or returned empty
            const finishReason = result.candidates?.[0]?.finishReason;
            lastError = `Model returned empty response. Finish reason: ${finishReason || 'Unknown'}`;
            console.warn(`[Gemini AI] Model ${modelName} returned empty. Reason: ${finishReason}`);
          }
        } else {
          lastError = result.error?.message || JSON.stringify(result);
          console.error(`[Gemini AI] API Error from model ${modelName}:`, lastError);
        }
      } catch (e: any) {
        lastError = e.message;
        console.error(`[Gemini AI] Network/Parsing Error with ${modelName}:`, e);
      }
    }

    // If all models failed
    return new Response(
      JSON.stringify({ 
        error: "فشلت جميع محاولات الاتصال بنماذج Gemini", 
        details: lastError 
      }), 
      { status: 500, headers: corsHeaders }
    );

  } catch (error: any) {
    console.error("[Gemini AI] Global Catch Error:", error);
    return new Response(
      JSON.stringify({ error: error.message }), 
      { status: 500, headers: corsHeaders }
    )
  }
})
