-- Create sent_media_tracking table
CREATE TABLE IF NOT EXISTS public.sent_media_tracking (
    id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
    user_id UUID NOT NULL,
    media_id TEXT NOT NULL,
    media_type TEXT NOT NULL CHECK (media_type IN ('photo', 'video')),
    sent_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Create indexes for better query performance
CREATE INDEX idx_sent_media_user_id ON public.sent_media_tracking(user_id);
CREATE INDEX idx_sent_media_user_type ON public.sent_media_tracking(user_id, media_type);
CREATE INDEX idx_sent_media_composite ON public.sent_media_tracking(user_id, media_id, media_type);

-- Enable RLS
ALTER TABLE public.sent_media_tracking ENABLE ROW LEVEL SECURITY;

-- Create policy to allow the edge function to insert records
CREATE POLICY "Service role can manage sent media" ON public.sent_media_tracking
    FOR ALL
    TO service_role
    USING (true)
    WITH CHECK (true);

-- Create storage buckets for fan content
INSERT INTO storage.buckets (id, name, public)
VALUES 
    ('fan-photos', 'fan-photos', true),
    ('fan-videos', 'fan-videos', true),
    ('fan-videos-thumbnails', 'fan-videos-thumbnails', true)
ON CONFLICT (id) DO NOTHING;

-- Set up storage policies
CREATE POLICY "Anyone can view fan photos" ON storage.objects
    FOR SELECT
    USING (bucket_id = 'fan-photos');

CREATE POLICY "Anyone can view fan videos" ON storage.objects
    FOR SELECT
    USING (bucket_id = 'fan-videos');

CREATE POLICY "Anyone can view video thumbnails" ON storage.objects
    FOR SELECT
    USING (bucket_id = 'fan-videos-thumbnails');

-- Only service role can upload/delete
CREATE POLICY "Service role can manage fan photos" ON storage.objects
    FOR ALL
    TO service_role
    USING (bucket_id = 'fan-photos')
    WITH CHECK (bucket_id = 'fan-photos');

CREATE POLICY "Service role can manage fan videos" ON storage.objects
    FOR ALL
    TO service_role
    USING (bucket_id = 'fan-videos')
    WITH CHECK (bucket_id = 'fan-videos');

CREATE POLICY "Service role can manage video thumbnails" ON storage.objects
    FOR ALL
    TO service_role
    USING (bucket_id = 'fan-videos-thumbnails')
    WITH CHECK (bucket_id = 'fan-videos-thumbnails');