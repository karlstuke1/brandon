-- AURA core schema
CREATE EXTENSION IF NOT EXISTS vector;

CREATE TABLE IF NOT EXISTS public.aura_semantic_relics (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL,
    relic_text TEXT NOT NULL,
    source_date DATE,
    embedding VECTOR(64),
    weight REAL NOT NULL DEFAULT 1.0,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_aura_semantic_relics_user ON public.aura_semantic_relics(user_id);
CREATE INDEX IF NOT EXISTS idx_aura_semantic_relics_source_date ON public.aura_semantic_relics(source_date);
CREATE INDEX IF NOT EXISTS idx_aura_semantic_relics_embedding
    ON public.aura_semantic_relics USING ivfflat (embedding vector_cosine_ops)
    WITH (lists = 100);

CREATE OR REPLACE FUNCTION public.match_aura_relics(
    p_user_id UUID,
    p_query_embedding VECTOR(64),
    p_limit INT DEFAULT 3
)
RETURNS TABLE (
    relic_text TEXT,
    similarity REAL
)
LANGUAGE SQL
STABLE
AS $$
    SELECT
        r.relic_text,
        (1 - (r.embedding <=> p_query_embedding))::REAL AS similarity
    FROM public.aura_semantic_relics r
    WHERE r.user_id = p_user_id
      AND r.embedding IS NOT NULL
    ORDER BY r.embedding <=> p_query_embedding
    LIMIT GREATEST(1, LEAST(p_limit, 20));
$$;

CREATE TABLE IF NOT EXISTS public.aura_user_state (
    user_id UUID PRIMARY KEY,
    vulnerability DOUBLE PRECISION NOT NULL DEFAULT 0,
    dominance DOUBLE PRECISION NOT NULL DEFAULT 0,
    pacing DOUBLE PRECISION NOT NULL DEFAULT 0,
    active_arc TEXT NOT NULL DEFAULT 'Arc 1 - Gentle Distance',
    arc_mode TEXT NOT NULL DEFAULT 'normal',
    arc_directive TEXT NOT NULL DEFAULT '',
    cooldown_until TIMESTAMPTZ,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS public.aura_user_profile_state (
    user_id UUID PRIMARY KEY,
    profile_json JSONB NOT NULL DEFAULT '{}'::jsonb,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS public.aura_memory_jobs (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL,
    timezone TEXT NOT NULL DEFAULT 'UTC',
    last_compressed_at TIMESTAMPTZ,
    next_run_at TIMESTAMPTZ,
    status TEXT NOT NULL DEFAULT 'pending',
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_aura_memory_jobs_next_run ON public.aura_memory_jobs(next_run_at);

CREATE TABLE IF NOT EXISTS public.aura_usage_budget (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL,
    budget_date DATE NOT NULL DEFAULT CURRENT_DATE,
    tier TEXT NOT NULL DEFAULT 'free',
    tokens_used INTEGER NOT NULL DEFAULT 0,
    whisper_count INTEGER NOT NULL DEFAULT 0,
    artifact_count INTEGER NOT NULL DEFAULT 0,
    token_budget INTEGER NOT NULL DEFAULT 2500,
    whisper_cap INTEGER NOT NULL DEFAULT 1,
    artifact_cap INTEGER NOT NULL DEFAULT 2,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE(user_id, budget_date)
);

CREATE TABLE IF NOT EXISTS public.aura_event_log (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID,
    event_name TEXT NOT NULL,
    metadata JSONB NOT NULL DEFAULT '{}'::jsonb,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_aura_event_log_created ON public.aura_event_log(created_at DESC);
CREATE INDEX IF NOT EXISTS idx_aura_event_log_user ON public.aura_event_log(user_id);

CREATE TABLE IF NOT EXISTS public.aura_experiments (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    experiment_key TEXT NOT NULL UNIQUE,
    description TEXT,
    status TEXT NOT NULL DEFAULT 'active',
    approved_variant TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS public.aura_variant_assignment (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    experiment_id UUID NOT NULL REFERENCES public.aura_experiments(id) ON DELETE CASCADE,
    user_id UUID NOT NULL,
    assigned_variant TEXT NOT NULL,
    assigned_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE(experiment_id, user_id)
);

CREATE TABLE IF NOT EXISTS public.aura_variant_stats (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    experiment_id UUID NOT NULL REFERENCES public.aura_experiments(id) ON DELETE CASCADE,
    variant_key TEXT NOT NULL,
    successes INTEGER NOT NULL DEFAULT 0,
    failures INTEGER NOT NULL DEFAULT 0,
    proposed_probability DOUBLE PRECISION,
    is_proposed_winner BOOLEAN NOT NULL DEFAULT FALSE,
    approved BOOLEAN NOT NULL DEFAULT FALSE,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE(experiment_id, variant_key)
);

ALTER TABLE public.aura_semantic_relics ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.aura_user_state ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.aura_user_profile_state ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.aura_memory_jobs ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.aura_usage_budget ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.aura_event_log ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.aura_experiments ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.aura_variant_assignment ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.aura_variant_stats ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Service role can manage aura_semantic_relics" ON public.aura_semantic_relics;
CREATE POLICY "Service role can manage aura_semantic_relics" ON public.aura_semantic_relics
    FOR ALL TO service_role USING (true) WITH CHECK (true);

DROP POLICY IF EXISTS "Service role can manage aura_user_state" ON public.aura_user_state;
CREATE POLICY "Service role can manage aura_user_state" ON public.aura_user_state
    FOR ALL TO service_role USING (true) WITH CHECK (true);

DROP POLICY IF EXISTS "Service role can manage aura_user_profile_state" ON public.aura_user_profile_state;
CREATE POLICY "Service role can manage aura_user_profile_state" ON public.aura_user_profile_state
    FOR ALL TO service_role USING (true) WITH CHECK (true);

DROP POLICY IF EXISTS "Service role can manage aura_memory_jobs" ON public.aura_memory_jobs;
CREATE POLICY "Service role can manage aura_memory_jobs" ON public.aura_memory_jobs
    FOR ALL TO service_role USING (true) WITH CHECK (true);

DROP POLICY IF EXISTS "Service role can manage aura_usage_budget" ON public.aura_usage_budget;
CREATE POLICY "Service role can manage aura_usage_budget" ON public.aura_usage_budget
    FOR ALL TO service_role USING (true) WITH CHECK (true);

DROP POLICY IF EXISTS "Service role can manage aura_event_log" ON public.aura_event_log;
CREATE POLICY "Service role can manage aura_event_log" ON public.aura_event_log
    FOR ALL TO service_role USING (true) WITH CHECK (true);

DROP POLICY IF EXISTS "Service role can manage aura_experiments" ON public.aura_experiments;
CREATE POLICY "Service role can manage aura_experiments" ON public.aura_experiments
    FOR ALL TO service_role USING (true) WITH CHECK (true);

DROP POLICY IF EXISTS "Service role can manage aura_variant_assignment" ON public.aura_variant_assignment;
CREATE POLICY "Service role can manage aura_variant_assignment" ON public.aura_variant_assignment
    FOR ALL TO service_role USING (true) WITH CHECK (true);

DROP POLICY IF EXISTS "Service role can manage aura_variant_stats" ON public.aura_variant_stats;
CREATE POLICY "Service role can manage aura_variant_stats" ON public.aura_variant_stats
    FOR ALL TO service_role USING (true) WITH CHECK (true);

-- Client policies for app-side AURA runtime writes (no Supabase auth user in current app flow).
DROP POLICY IF EXISTS "Client can manage aura_user_state" ON public.aura_user_state;
CREATE POLICY "Client can manage aura_user_state" ON public.aura_user_state
    FOR ALL TO anon, authenticated USING (true) WITH CHECK (true);

DROP POLICY IF EXISTS "Client can manage aura_usage_budget" ON public.aura_usage_budget;
CREATE POLICY "Client can manage aura_usage_budget" ON public.aura_usage_budget
    FOR ALL TO anon, authenticated USING (true) WITH CHECK (true);

DROP POLICY IF EXISTS "Client can insert aura_event_log" ON public.aura_event_log;
CREATE POLICY "Client can insert aura_event_log" ON public.aura_event_log
    FOR INSERT TO anon, authenticated WITH CHECK (true);
