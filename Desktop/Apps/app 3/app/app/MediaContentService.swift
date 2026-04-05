import Foundation
import Supabase

@MainActor
class MediaContentService {
    static let shared = MediaContentService()
    
    private let supabase = SupabaseManager.shared.client
    private var mediaContentCache: [Int: MediaContent] = [:]
    private var triggerCounts: Set<Int> = []
    
    struct MediaContent: Codable {
        let id: String
        let mediaUrl: String
        let mediaType: String
        let triggerMessageCount: Int
        let caption: String?
        let thumbnailUrl: String?
        
        enum CodingKeys: String, CodingKey {
            case id
            case mediaUrl = "media_url"
            case mediaType = "media_type"
            case triggerMessageCount = "trigger_message_count"
            case caption
            case thumbnailUrl = "thumbnail_url"
        }
    }
    
    private init() {
        Task {
            await loadMediaContent()
        }
    }
    
    /// Load all media content from Supabase and cache it
    func loadMediaContent() async {
        do {
            // Fetch all active media content
            let mediaContent: [MediaContent] = try await supabase
                .from("media_content")
                .select()
                .eq("is_active", value: true)
                .execute()
                .value
            
            // Cache by trigger count
            mediaContentCache.removeAll()
            triggerCounts.removeAll()
            
            for content in mediaContent {
                mediaContentCache[content.triggerMessageCount] = content
                triggerCounts.insert(content.triggerMessageCount)
            }
            
            print("MediaContentService: Loaded \(mediaContent.count) media items with triggers at: \(triggerCounts.sorted())")
        } catch {
            print("MediaContentService: Failed to load media content: \(error)")
        }
    }
    
    /// Get media content for a specific message count
    func getMediaForMessageCount(_ count: Int) -> MediaContent? {
        return mediaContentCache[count]
    }
    
    /// Check if media exists for a message count
    func hasMediaForMessageCount(_ count: Int) -> Bool {
        return triggerCounts.contains(count)
    }
    
    /// Get all trigger counts (for optimization)
    func getAllTriggerCounts() -> [Int] {
        return Array(triggerCounts).sorted()
    }
    
    /// Convert MediaContent to ChatMessage.MediaAttachment
    func convertToMediaAttachment(_ content: MediaContent) -> ChatMessage.MediaAttachment {
        let mediaType: ChatMessage.MediaAttachment.MediaType = content.mediaType == "video" ? .video : .image
        
        return ChatMessage.MediaAttachment(
            id: content.id,
            url: content.mediaUrl,
            type: mediaType,
            thumbnailUrl: content.thumbnailUrl,
            caption: content.caption
        )
    }
    
    /// Refresh media content from server
    func refreshMediaContent() async {
        await loadMediaContent()
    }
}