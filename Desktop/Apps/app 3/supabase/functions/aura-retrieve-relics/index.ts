import { serve } from "https://deno.land/std@0.168.0/http/server.ts"
import { createClient } from 'https://esm.sh/@supabase/supabase-js@2'

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
}

function hashEmbedding(input: string, dims = 64): number[] {
  const vec = new Array(dims).fill(0)
  for (let i = 0; i < input.length; i++) {
    const code = input.charCodeAt(i)
    const idx = (code + i * 31) % dims
    vec[idx] += ((code % 37) - 18) / 18
  }

  const norm = Math.sqrt(vec.reduce((sum, value) => sum + value * value, 0)) || 1
  return vec.map((value) => Number((value / norm).toFixed(8)))
}

serve(async (req) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders })
  }

  try {
    const { user_id, query, top_k } = await req.json()

    if (!user_id || !query) {
      return new Response(
        JSON.stringify({ error: 'Missing required fields: user_id, query' }),
        { headers: { ...corsHeaders, 'Content-Type': 'application/json' }, status: 400 }
      )
    }

    const supabase = createClient(
      Deno.env.get('SUPABASE_URL')!,
      Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!
    )

    const queryEmbedding = `[${hashEmbedding(String(query)).join(',')}]`

    const { data, error } = await supabase
      .rpc('match_aura_relics', {
        p_user_id: user_id,
        p_query_embedding: queryEmbedding,
        p_limit: Math.min(Math.max(Number(top_k || 3), 1), 10)
      })

    if (error) {
      console.error('aura-retrieve-relics rpc error:', error)
      return new Response(
        JSON.stringify({ error: 'Failed to retrieve relics' }),
        { headers: { ...corsHeaders, 'Content-Type': 'application/json' }, status: 500 }
      )
    }

    const relics = (data || []).map((row: { relic_text?: string }) => row.relic_text).filter(Boolean)

    return new Response(
      JSON.stringify({ relics }),
      { headers: { ...corsHeaders, 'Content-Type': 'application/json' }, status: 200 }
    )
  } catch (error) {
    console.error('aura-retrieve-relics error:', error)
    return new Response(
      JSON.stringify({ error: 'Internal server error' }),
      { headers: { ...corsHeaders, 'Content-Type': 'application/json' }, status: 500 }
    )
  }
})
