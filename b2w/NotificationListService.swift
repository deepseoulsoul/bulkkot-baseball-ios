//
//  NotificationListService.swift
//  b2w
//
//  Recreated after data loss
//  Purpose: Notification management service
//

import Foundation

class NotificationListService: ObservableObject {
    static let shared = NotificationListService()

    @Published var notifications: [AppNotification] = []
    @Published var unreadCount: Int = 0

    private init() {}

    func markPostNotificationsAsRead(postId: Int) async {
        // Mark all notifications related to this post as read
        await MainActor.run {
            for i in 0..<notifications.count {
                if let relatedPostId = notifications[i].relatedPostId, relatedPostId == postId {
                    notifications[i].isRead = true
                }
            }
            updateUnreadCount()
        }
    }

    func markAsRead(_ notificationId: String) async {
        await MainActor.run {
            if let index = notifications.firstIndex(where: { $0.id == notificationId }) {
                notifications[index].isRead = true
                updateUnreadCount()
            }
        }
    }

    func markAllAsRead() async {
        await MainActor.run {
            for i in 0..<notifications.count {
                notifications[i].isRead = true
            }
            updateUnreadCount()
        }
    }

    private func updateUnreadCount() {
        unreadCount = notifications.filter { !$0.isRead }.count
    }

    func fetchNotifications() async {
        // TODO: Implement API call to fetch notifications
        // For now, keep existing notifications
    }
}

struct AppNotification: Identifiable {
    let id: String
    let type: NotificationType
    let title: String
    let message: String
    let timestamp: Date
    var isRead: Bool
    let relatedPostId: Int?

    enum NotificationType {
        case comment
        case like
        case reply
        case system
    }
}
