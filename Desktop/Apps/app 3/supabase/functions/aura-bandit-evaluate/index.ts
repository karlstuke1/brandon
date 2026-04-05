import { serve } from "https://deno.land/std@0.168.0/http/server.ts"
import { createClient } from 'https://esm.sh/@supabase/supabase-js@2'

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
}

function betaMean(successes: number, failures: number): number {
  return (successes + 1) / (successes + failures + 2)
}

serve(async (req) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders })
  }

  try {
    const supabase = createClient(
      Deno.env.get('SUPABASE_URL')!,
      Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!
    )

    const { data: experiments, error: experimentsError } = await supabase
      .from('aura_experiments')
      .select('id, experiment_key, approved_variant, status')
      .eq('status', 'active')

    if (experimentsError) {
      console.error('aura-bandit-evaluate experiments query failed:', experimentsError)
      return new Response(
        JSON.stringify({ error: 'Failed to query experiments' }),
        { headers: { ...corsHeaders, 'Content-Type': 'application/json' }, status: 500 }
      )
    }

    const results: Array<{ experiment_key: string; proposed_variant: string | null; confidence: number | null }> = []

    for (const experiment of experiments || []) {
      const { data: statsRows, error: statsError } = await supabase
        .from('aura_variant_stats')
        .select('id, variant_key, successes, failures')
        .eq('experiment_id', experiment.id)

      if (statsError || !statsRows || statsRows.length === 0) {
        console.error('aura-bandit-evaluate stats query failed:', statsError)
        results.push({ experiment_key: experiment.experiment_key, proposed_variant: null, confidence: null })
        continue
      }

      const scored = statsRows.map((row) => ({
        ...row,
        mean: betaMean(row.successes || 0, row.failures || 0),
      }))

      scored.sort((a, b) => b.mean - a.mean)
      const winner = scored[0]
      const runnerUp = scored[1]
      const confidence = runnerUp ? Math.max(0, winner.mean - runnerUp.mean) : winner.mean

      for (const row of scored) {
        const { error: updateError } = await supabase
          .from('aura_variant_stats')
          .update({
            proposed_probability: row.mean,
            is_proposed_winner: row.variant_key === winner.variant_key,
            updated_at: new Date().toISOString(),
          })
          .eq('id', row.id)

        if (updateError) {
          console.error('aura-bandit-evaluate update failed:', updateError)
        }
      }

      results.push({
        experiment_key: experiment.experiment_key,
        proposed_variant: winner.variant_key,
        confidence,
      })
    }

    return new Response(
      JSON.stringify({ results, mode: 'approval-gated' }),
      { headers: { ...corsHeaders, 'Content-Type': 'application/json' }, status: 200 }
    )
  } catch (error) {
    console.error('aura-bandit-evaluate error:', error)
    return new Response(
      JSON.stringify({ error: 'Internal server error' }),
      { headers: { ...corsHeaders, 'Content-Type': 'application/json' }, status: 500 }
    )
  }
})
