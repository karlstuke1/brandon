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
    const idx = (code + i * 17) % dims
    vec[idx] += ((code % 53) - 26) / 26
  }
  const norm = Math.sqrt(vec.reduce((sum, value) => sum + value * value, 0)) || 1
  return vec.map((value) => Number((value / norm).toFixed(8)))
}

function buildProfileSummary(events: Array<{ event_name: string; metadata: Record<string, unknown> }>) {
  const shardSelections = events.filter((e) => e.event_name === 'shard_selected').length
  const whisperCompletions = events.filter((e) => e.event_name === 'whisper_hold_complete').length
  const leanIn = events.filter((e) => e.event_name === 'lean_in').length
  const leanOut = events.filter((e) => e.event_name === 'lean_out').length

  return {
    interaction_counts: {
      shard_selections: shardSelections,
      whisper_completions: whisperCompletions,
      lean_in: leanIn,
      lean_out: leanOut,
    },
    inferred_engagement: whisperCompletions + shardSelections > 0 ? 'active' : 'passive',
    updated_at: new Date().toISOString(),
  }
}

function extractRelics(events: Array<{ event_name: string; metadata: Record<string, unknown> }>): string[] {
  const relics: string[] = []
  for (const event of events) {
    if (event.event_name === 'shard_selected') {
      const label = String(event.metadata?.label || '')
      if (label) relics.push(`User selected shard: ${label}`)
    }

    if (event.event_name === 'whisper_hold_complete') {
      const duration = Number(event.metadata?.duration_seconds || 0)
      if (duration > 0) relics.push(`Held whisper for ${duration.toFixed(1)} seconds`)
    }
  }

  return Array.from(new Set(relics)).slice(0, 3)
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

    const nowISO = new Date().toISOString()
    const { data: jobs, error: jobsError } = await supabase
      .from('aura_memory_jobs')
      .select('id, user_id, timezone, next_run_at')
      .or(`next_run_at.is.null,next_run_at.lte.${nowISO}`)
      .limit(100)

    if (jobsError) {
      console.error('aura-nightly-compress jobs query failed:', jobsError)
      return new Response(
        JSON.stringify({ error: 'Failed to query jobs' }),
        { headers: { ...corsHeaders, 'Content-Type': 'application/json' }, status: 500 }
      )
    }

    let processed = 0

    for (const job of jobs || []) {
      const { data: events, error: eventsError } = await supabase
        .from('aura_event_log')
        .select('event_name, metadata, created_at')
        .eq('user_id', job.user_id)
        .gte('created_at', new Date(Date.now() - 24 * 60 * 60 * 1000).toISOString())
        .order('created_at', { ascending: false })
        .limit(200)

      if (eventsError) {
        console.error('aura-nightly-compress events query failed:', eventsError)
        continue
      }

      const profile = buildProfileSummary(events || [])
      const relics = extractRelics(events || [])

      const { error: profileError } = await supabase
        .from('aura_user_profile_state')
        .upsert({
          user_id: job.user_id,
          profile_json: profile,
          updated_at: new Date().toISOString(),
        })

      if (profileError) {
        console.error('aura-nightly-compress profile upsert failed:', profileError)
        continue
      }

      if (relics.length > 0) {
        const relicRows = relics.map((relic) => ({
          user_id: job.user_id,
          relic_text: relic,
          source_date: new Date().toISOString().slice(0, 10),
          embedding: `[${hashEmbedding(relic).join(',')}]`,
          weight: 1,
        }))

        const { error: relicError } = await supabase
          .from('aura_semantic_relics')
          .insert(relicRows)

        if (relicError) {
          console.error('aura-nightly-compress relic insert failed:', relicError)
        }
      }

      const nextRun = new Date(Date.now() + 24 * 60 * 60 * 1000).toISOString()
      const { error: updateJobError } = await supabase
        .from('aura_memory_jobs')
        .update({
          last_compressed_at: new Date().toISOString(),
          next_run_at: nextRun,
          status: 'completed',
          updated_at: new Date().toISOString(),
        })
        .eq('id', job.id)

      if (updateJobError) {
        console.error('aura-nightly-compress job update failed:', updateJobError)
      }

      processed += 1
    }

    return new Response(
      JSON.stringify({ processed }),
      { headers: { ...corsHeaders, 'Content-Type': 'application/json' }, status: 200 }
    )
  } catch (error) {
    console.error('aura-nightly-compress error:', error)
    return new Response(
      JSON.stringify({ error: 'Internal server error' }),
      { headers: { ...corsHeaders, 'Content-Type': 'application/json' }, status: 500 }
    )
  }
})
