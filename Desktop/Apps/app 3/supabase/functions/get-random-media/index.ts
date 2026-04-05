import { serve } from "https://deno.land/std@0.168.0/http/server.ts"
import { createClient } from 'https://esm.sh/@supabase/supabase-js@2'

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
    const { user_id, media_type } = await req.json()
    
    // Validate input
    if (!user_id || !media_type) {
      return new Response(
        JSON.stringify({ error: 'Missing required parameters' }),
        { headers: { ...corsHeaders, 'Content-Type': 'application/json' }, status: 400 }
      )
    }

    if (media_type !== 'photo' && media_type !== 'video') {
      return new Response(
        JSON.stringify({ error: 'Invalid media type' }),
        { headers: { ...corsHeaders, 'Content-Type': 'application/json' }, status: 400 }
      )
    }

    // Create Supabase client
    const supabaseUrl = Deno.env.get('SUPABASE_URL')!
    const supabaseServiceKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!
    const supabase = createClient(supabaseUrl, supabaseServiceKey)

    // Get all media from the appropriate storage bucket
    const bucketName = `fan-${media_type}s`
    const { data: allMedia, error: listError } = await supabase.storage
      .from(bucketName)
      .list()

    if (listError) {
      console.error('Error listing media:', listError)
      return new Response(
        JSON.stringify({ error: 'Failed to list media' }),
        { headers: { ...corsHeaders, 'Content-Type': 'application/json' }, status: 500 }
      )
    }

    if (!allMedia || allMedia.length === 0) {
      return new Response(
        JSON.stringify({ error: 'No media available' }),
        { headers: { ...corsHeaders, 'Content-Type': 'application/json' }, status: 404 }
      )
    }

    // Get sent media for this user
    const { data: sentMedia, error: sentError } = await supabase
      .from('sent_media_tracking')
      .select('media_id')
      .eq('user_id', user_id)
      .eq('media_type', media_type)

    if (sentError) {
      console.error('Error fetching sent media:', sentError)
      // Continue anyway - worst case we might send duplicate
    }

    // Filter out already sent media
    const sentMediaIds = new Set(sentMedia?.map(item => item.media_id) || [])
    const availableMedia = allMedia.filter(media => !sentMediaIds.has(media.name))

    // If no unsent media available, reset and use all media
    const mediaPool = availableMedia.length > 0 ? availableMedia : allMedia

    // Select random media
    const randomIndex = Math.floor(Math.random() * mediaPool.length)
    const selectedMedia = mediaPool[randomIndex]

    // Get public URL for the selected media
    const { data: urlData } = supabase.storage
      .from(bucketName)
      .getPublicUrl(selectedMedia.name)

    // Generate thumbnail URL for videos
    let thumbnailUrl = null
    if (media_type === 'video') {
      // Check if there's a corresponding thumbnail
      const thumbnailName = selectedMedia.name.replace(/\.[^/.]+$/, '') + '_thumb.jpg'
      const { data: thumbExists } = await supabase.storage
        .from(`${bucketName}-thumbnails`)
        .list('', { search: thumbnailName })
      
      if (thumbExists && thumbExists.length > 0) {
        const { data: thumbUrlData } = supabase.storage
          .from(`${bucketName}-thumbnails`)
          .getPublicUrl(thumbnailName)
        thumbnailUrl = thumbUrlData.publicUrl
      }
    }

    // Record this media as sent
    const { error: insertError } = await supabase
      .from('sent_media_tracking')
      .insert({
        user_id: user_id,
        media_id: selectedMedia.name,
        media_type: media_type,
        sent_at: new Date().toISOString()
      })

    if (insertError) {
      console.error('Error recording sent media:', insertError)
      // Continue anyway - the media was selected successfully
    }

    // Return the selected media
    return new Response(
      JSON.stringify({
        id: selectedMedia.name,
        url: urlData.publicUrl,
        thumbnail_url: thumbnailUrl,
        media_type: media_type
      }),
      { headers: { ...corsHeaders, 'Content-Type': 'application/json' }, status: 200 }
    )

  } catch (error) {
    console.error('Edge function error:', error)
    return new Response(
      JSON.stringify({ error: 'Internal server error' }),
      { headers: { ...corsHeaders, 'Content-Type': 'application/json' }, status: 500 }
    )
  }
})