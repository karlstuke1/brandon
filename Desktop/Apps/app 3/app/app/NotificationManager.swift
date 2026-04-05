import Foundation
import UserNotifications
import UIKit

@MainActor
class NotificationManager: NSObject, ObservableObject {
    static let shared = NotificationManager()
    
    @Published var notificationPermissionStatus: UNAuthorizationStatus = .notDetermined
    
    private override init() {
        super.init()
        checkNotificationPermissions()
    }
    
    /// Checks current notification permissions
    func checkNotificationPermissions() {
        UNUserNotificationCenter.current().getNotificationSettings { settings in
            Task { @MainActor in
                self.notificationPermissionStatus = settings.authorizationStatus
            }
        }
    }
    
    /// Requests notification permissions from the user
    func requestNotificationPermissions() async -> Bool {
        do {
            let granted = try await UNUserNotificationCenter.current().requestAuthorization(
                options: [.alert, .sound, .badge]
            )
            
            await MainActor.run {
                self.checkNotificationPermissions()
            }
            
            return granted
        } catch {
            print("Error requesting notification permissions: \(error)")
            return false
        }
    }
    
    /// Schedules a follow-up notification
    func scheduleFollowUpNotification(message: String, delay: TimeInterval = 0) {
        // Create notification content
        let content = UNMutableNotificationContent()
        content.title = "Liora misses you! 💕"
        content.body = message
        content.sound = .default
        content.badge = 1
        
        // Create trigger (immediate or with delay)
        let trigger: UNNotificationTrigger?
        if delay > 0 {
            trigger = UNTimeIntervalNotificationTrigger(timeInterval: delay, repeats: false)
        } else {
            trigger = nil // Immediate notification
        }
        
        // Create request
        let request = UNNotificationRequest(
            identifier: "follow-up-\(Date().timeIntervalSince1970)",
            content: content,
            trigger: trigger
        )
        
        // Schedule notification
        UNUserNotificationCenter.current().add(request) { error in
            if let error = error {
                print("Error scheduling notification: \(error)")
            } else {
                print("Follow-up notification scheduled successfully")
            }
        }
    }
    
    /// Cancels all pending follow-up notifications
    func cancelAllFollowUpNotifications() {
        UNUserNotificationCenter.current().getPendingNotificationRequests { requests in
            let followUpIds = requests
                .filter { $0.identifier.hasPrefix("follow-up-") }
                .map { $0.identifier }
            
            if !followUpIds.isEmpty {
                UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: followUpIds)
                print("Cancelled \(followUpIds.count) pending follow-up notifications")
            }
        }
    }
    
    /// Clears notification badge
    func clearBadge() {
        UIApplication.shared.applicationIconBadgeNumber = 0
    }
}