import Foundation
import SwiftUI

// Data models
struct ScheduledMessage {
    let recordId: UUID
    let chatMessage: ChatMessage
    let deliveredAt: Date
    let isNew: Bool
}

struct ChatMessageRecord: Codable {
    let id: UUID
    let user_id: UUID
    let role: String
    let content: String
    let media_attachment: MediaAttachmentData?
    let is_scheduled: Bool
    let created_at: Date
    let scheduled_content: ScheduledContentData?
}

struct ScheduledContentData: Codable {
    let name: String
    let content_type: String
    let media_url: String?
    let thumbnail_url: String?
}

struct MediaAttachmentData: Codable {
    let type: String
    let url: String
    let thumbnail_url: String?
}

struct UpcomingContent: Codable {
    let name: String
    let content_type: String
    let text_content: String
    let days_after_signup: Double
    let scheduled_for: Date
    let delivered_at: Date?
}

// Notification names
extension Notification.Name {
    static let scheduledContentReceived = Notification.Name("scheduledContentReceived")
}

class ScheduledContentService: ObservableObject {
    static let shared = ScheduledContentService()
    private let supabase = SupabaseManager.shared.client
    
    @Published var pendingScheduledMessages: [ScheduledMessage] = []
    private var pollingTimer: Timer?
    
    private init() {}
    
    // Start polling for scheduled messages
    func startPolling() {
        // Check immediately
        Task {
            await checkForScheduledMessages()
        }
        
        // Then check every 30 seconds
        pollingTimer = Timer.scheduledTimer(withTimeInterval: 30, repeats: true) { _ in
            Task {
                await self.checkForScheduledMessages()
            }
        }
    }
    
    // Stop polling
    func stopPolling() {
        pollingTimer?.invalidate()
        pollingTimer = nil
    }
    
    // Check for delivered scheduled messages
    private func checkForScheduledMessages() async {
        guard let userId = UserTrackingService.shared.getCurrentUserId() else { return }
        
        do {
            // Get delivered messages from chat_messages table
            let messages: [ChatMessageRecord] = try await supabase
                .from("chat_messages")
                .select("""
                    *,
                    scheduled_content!inner(
                        name,
                        content_type,
                        media_url,
                        thumbnail_url
                    )
                """)
                .eq("user_id", value: userId)
                .eq("is_scheduled", value: true)
                .order("created_at", ascending: false)
                .limit(10)
                .execute()
                .value
            
            // Convert to our app's ChatMessage format
            let scheduledMessages = messages.compactMap { record -> ScheduledMessage? in
                var chatMessage = ChatMessage(
                    role: .assistant,
                    content: record.content
                )
                
                // Add media attachment if present
                if let mediaUrl = record.scheduled_content?.media_url,
                   let contentType = record.scheduled_content?.content_type {
                    chatMessage.mediaAttachment = ChatMessage.MediaAttachment(
                        id: UUID().uuidString,
                        url: mediaUrl,
                        type: contentType == "image" ? .image : .video,
                        thumbnailUrl: record.scheduled_content?.thumbnail_url,
                        caption: nil
                    )
                }
                
                return ScheduledMessage(
                    recordId: record.id,
                    chatMessage: chatMessage,
                    deliveredAt: record.created_at,
                    isNew: !hasBeenShown(recordId: record.id)
                )
            }
            
            await MainActor.run {
                self.pendingScheduledMessages = scheduledMessages
            }
            
            // Post notification for new messages
            let newMessages = scheduledMessages.filter { $0.isNew }
            if !newMessages.isEmpty {
                NotificationCenter.default.post(
                    name: .scheduledContentReceived,
                    object: newMessages
                )
                
                // Mark as shown
                newMessages.forEach { markAsShown(recordId: $0.recordId) }
            }
        } catch {
            print("ScheduledContentService: Error checking messages: \(error)")
        }
    }
    
    // Track which messages have been shown
    static func shownKey(for recordId: UUID) -> String {
        "ScheduledMessageShown_\(recordId.uuidString)"
    }

    private func hasBeenShown(recordId: UUID) -> Bool {
        UserDefaults.standard.bool(forKey: Self.shownKey(for: recordId))
    }
    
    private func markAsShown(recordId: UUID) {
        UserDefaults.standard.set(true, forKey: Self.shownKey(for: recordId))
    }
    
    // Get upcoming scheduled content
    func getUpcomingScheduledContent() async -> [UpcomingContent] {
        let deviceId = UserTrackingService.shared.getCurrentDeviceId()
        
        do {
            // RPC function will handle the query internally
            let result = try await supabase.rpc("get_user_scheduled_content", params: ["p_device_id": deviceId]).execute()
            
            let data = result.data
            if let items = try? JSONDecoder().decode([UpcomingContent].self, from: data) {
                return items
            }
        } catch {
            print("ScheduledContentService: Error getting upcoming content: \(error)")
        }
        
        return []
    }
}
