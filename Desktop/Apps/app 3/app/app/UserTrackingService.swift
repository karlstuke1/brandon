import Foundation
import UIKit

class UserTrackingService {
    static let shared = UserTrackingService()
    private let supabase = SupabaseManager.shared.client
    
    private var currentUserId: UUID?
    private let deviceIdKey = "AppDeviceId"
    
    private init() {}
    
    // Get or create a unique device ID
    private func getDeviceId() -> String {
        if let existingId = UserDefaults.standard.string(forKey: deviceIdKey) {
            return existingId
        }
        
        let newId = UIDevice.current.identifierForVendor?.uuidString ?? UUID().uuidString
        UserDefaults.standard.set(newId, forKey: deviceIdKey)
        return newId
    }
    
    // Register the user when app launches
    func registerUser() async {
        let deviceId = getDeviceId()
        
        do {
            // Check if user already exists
            let existingUsers: [AppUser] = try await supabase
                .from("app_users")
                .select()
                .eq("device_id", value: deviceId)
                .execute()
                .value
            
            if let existingUser = existingUsers.first {
                currentUserId = existingUser.id
                print("UserTrackingService: Existing user found: \(existingUser.id?.uuidString ?? "unknown")")
                
                // Update last active timestamp and reset follow-up count
                struct UpdateData: Encodable {
                    let last_active_at: String
                    let follow_up_count: Int
                }
                
                let updateData = UpdateData(
                    last_active_at: ISO8601DateFormatter().string(from: Date()),
                    follow_up_count: 0
                )
                
                try await supabase
                    .from("app_users")
                    .update(updateData)
                    .eq("id", value: existingUser.id)
                    .execute()
            } else {
                // Create new user
                let newUser = AppUser(
                    device_id: deviceId,
                    device_token: nil,
                    first_opened_at: Date(),
                    last_active_at: Date()
                )
                
                let insertedUsers: [AppUser] = try await supabase
                    .from("app_users")
                    .insert(newUser)
                    .select()
                    .execute()
                    .value
                
                if let insertedUser = insertedUsers.first {
                    currentUserId = insertedUser.id
                    print("UserTrackingService: New user created: \(insertedUser.id?.uuidString ?? "unknown")")
                    
                    // Trigger initial content scheduling
                    await scheduleContentForNewUser()
                }
            }
        } catch {
            print("UserTrackingService: Error registering user: \(error)")
        }
    }
    
    // Update device token for push notifications
    func updateDeviceToken(_ token: String) async {
        guard let userId = currentUserId else { return }
        
        do {
            try await supabase
                .from("app_users")
                .update(["device_token": token])
                .eq("id", value: userId)
                .execute()
            
            print("UserTrackingService: Device token updated")
        } catch {
            print("UserTrackingService: Error updating device token: \(error)")
        }
    }
    
    // Record user message activity
    func recordUserMessage() async {
        guard currentUserId != nil else { return }
        
        // The database trigger will automatically update last_message_at
        // when a message is inserted into chat_messages table
    }
    
    // Get current user ID
    func getCurrentUserId() -> UUID? {
        return currentUserId
    }
    
    // Get device ID
    func getCurrentDeviceId() -> String {
        return getDeviceId()
    }
    
    // Update subscription status
    func updateSubscriptionStatus(_ isSubscriber: Bool) async {
        guard let userId = currentUserId else { return }
        
        do {
            struct SubscriptionUpdate: Encodable {
                let is_subscriber: Bool
                let follow_up_count: Int
            }
            
            let updateData = SubscriptionUpdate(
                is_subscriber: isSubscriber,
                follow_up_count: 0  // Reset follow-ups for subscribers
            )
            
            try await supabase
                .from("app_users")
                .update(updateData)
                .eq("id", value: userId)
                .execute()
            
            print("UserTrackingService: Subscription status updated to \(isSubscriber)")
        } catch {
            print("UserTrackingService: Error updating subscription status: \(error)")
        }
    }
    
    // Trigger content scheduling for new user
    private func scheduleContentForNewUser() async {
        do {
            guard let url = URL(string: "\(SupabaseManager.shared.supabaseURL)/functions/v1/scheduled-content-delivery") else {
                return
            }
            
            var request = URLRequest(url: url)
            request.httpMethod = "POST"
            request.setValue("Bearer \(SupabaseManager.shared.supabaseAnonKey)", forHTTPHeaderField: "Authorization")
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            
            let body = ["action": "schedule_for_new_users"]
            request.httpBody = try JSONEncoder().encode(body)
            
            let (_, response) = try await URLSession.shared.data(for: request)
            
            if let httpResponse = response as? HTTPURLResponse {
                print("UserTrackingService: Schedule content response: \(httpResponse.statusCode)")
            }
        } catch {
            print("UserTrackingService: Error scheduling content: \(error)")
        }
    }
}

// Data models
struct AppUser: Codable {
    var id: UUID?
    let device_id: String
    var device_token: String?
    let first_opened_at: Date
    let last_active_at: Date
}