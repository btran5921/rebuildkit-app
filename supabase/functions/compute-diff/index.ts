import { serve } from "https://deno.land/std@0.168.0/http/server.ts"
import { createClient } from "https://esm.sh/@supabase/supabase-js@2"

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
}

interface BomItem {
  id: string
  kit_id: string
  part_code: string
  part_name: string
  category: string
  required_qty: number
}

interface DetectedPart {
  matched_bom_id: string | null
  label: string
  detected_qty: number
  user_verified_qty: number | null
}

serve(async (req) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders })
  }

  try {
    const { kit_id } = await req.json()

    if (!kit_id) {
      return new Response(
        JSON.stringify({ error: 'Missing required field: kit_id' }),
        { status: 400, headers: { ...corsHeaders, 'Content-Type': 'application/json' } }
      )
    }

    const supabaseUrl = Deno.env.get('SUPABASE_URL') ?? ''
    const supabaseServiceKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? ''
    const supabase = createClient(supabaseUrl, supabaseServiceKey)

    // 1. Fetch BOM items for the kit
    const { data: bomItems, error: bomError } = await supabase
      .from('bom_items')
      .select('*')
      .eq('kit_id', kit_id)

    if (bomError) throw bomError

    // 2. Fetch latest scans & detected parts for the kit
    const { data: scans, error: scanError } = await supabase
      .from('scans')
      .select('id')
      .eq('kit_id', kit_id)
      .order('created_at', { ascending: false })
      .limit(1)

    if (scanError) throw scanError

    let detectedParts: DetectedPart[] = []
    if (scans && scans.length > 0) {
      const latestScanId = scans[0].id
      const { data: parts, error: partsError } = await supabase
        .from('detected_parts')
        .select('*')
        .eq('scan_id', latestScanId)

      if (partsError) throw partsError
      detectedParts = parts || []
    }

    // 3. Compute diff (missing, extra, complete)
    const diffResults = (bomItems || []).map((bom: BomItem) => {
      const matchingParts = detectedParts.filter(dp => dp.matched_bom_id === bom.id || dp.label.toLowerCase() === bom.part_name.toLowerCase())

      const totalCount = matchingParts.reduce((sum, p) => {
        const qty = p.user_verified_qty !== null ? p.user_verified_qty : p.detected_qty
        return sum + qty
      }, 0)

      const delta = totalCount - bom.required_qty
      let status = 'complete'
      if (delta < 0) status = 'missing'
      else if (delta > 0) status = 'extra'

      return {
        bom_id: bom.id,
        part_code: bom.part_code,
        part_name: bom.part_name,
        required_qty: bom.required_qty,
        actual_qty: totalCount,
        delta: Math.abs(delta),
        status
      }
    })

    return new Response(
      JSON.stringify({ kit_id, diff: diffResults }),
      { headers: { ...corsHeaders, 'Content-Type': 'application/json' } }
    )
  } catch (error) {
    return new Response(
      JSON.stringify({ error: error.message }),
      { status: 500, headers: { ...corsHeaders, 'Content-Type': 'application/json' } }
    )
  }
})
