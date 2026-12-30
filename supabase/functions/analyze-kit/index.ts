import { serve } from "https://deno.land/std@0.168.0/http/server.ts"
import { createClient } from "https://esm.sh/@supabase/supabase-js@2"

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
}

serve(async (req) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders })
  }

  try {
    const { kit_id, scan_id, image_path, reference_object } = await req.json()

    if (!kit_id || !scan_id || !image_path) {
      return new Response(
        JSON.stringify({ error: 'Missing required fields: kit_id, scan_id, image_path' }),
        { status: 400, headers: { ...corsHeaders, 'Content-Type': 'application/json' } }
      )
    }

    const supabaseUrl = Deno.env.get('SUPABASE_URL') ?? ''
    const supabaseServiceKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? ''
    const supabase = createClient(supabaseUrl, supabaseServiceKey)

    // Generate a 5-minute (300 seconds) signed URL for the image in private bucket 'kit-assets'
    const { data: signedData, error: signError } = await supabase
      .storage
      .from('kit-assets')
      .createSignedUrl(image_path, 300)

    if (signError) {
      throw signError
    }

    // Mock JSON response with 3 fake screws/bolts for initial Flutter UI testing
    const mockDetectionResult = {
      scan_id,
      kit_id,
      signed_image_url: signedData.signedUrl,
      ai_model: "mock-stub-v1",
      latency_ms: 142,
      status: "completed",
      detected_parts: [
        {
          label: "M4x20 Hex Screw",
          category: "Fasteners",
          detected_qty: 4,
          confidence: 0.98,
          bbox_json: { ymin: 100, xmin: 150, ymax: 200, xmax: 250 }
        },
        {
          label: "M4 Washer",
          category: "Fasteners",
          detected_qty: 8,
          confidence: 0.95,
          bbox_json: { ymin: 220, xmin: 150, ymax: 280, xmax: 220 }
        },
        {
          label: "Aluminum Bracket Type-A",
          category: "Structural",
          detected_qty: 2,
          confidence: 0.91,
          bbox_json: { ymin: 300, xmin: 400, ymax: 500, xmax: 600 }
        }
      ]
    }

    return new Response(
      JSON.stringify(mockDetectionResult),
      { headers: { ...corsHeaders, 'Content-Type': 'application/json' } }
    )
  } catch (error) {
    return new Response(
      JSON.stringify({ error: error.message }),
      { status: 500, headers: { ...corsHeaders, 'Content-Type': 'application/json' } }
    )
  }
})
