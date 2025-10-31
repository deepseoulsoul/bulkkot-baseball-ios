//
//  NotificationModels.swift
//  b2w
//
//  Created by Claude on 10/17/25.
//

import Foundation

// MARK: - 알림 설정
struct NotificationPreferences: Codable {
    var notificationsEnabled: Bool
    var communityNotificationsEnabled: Bool
    var systemNotificationsEnabled: Bool

    static let `default` = NotificationPreferences(
        notificationsEnabled: true,
        communityNotificationsEnabled: true,
        systemNotificationsEnabled: true
    )
}

// MARK: - 인앱 알림
struct InAppNotification: Codable, Identifiable {
    let id: Int
    let type: String
    let title: String
    let message: String
    var isRead: Bool
    let targetId: String?
    let imageUrl: String?  // 발신자 이미지 URL
    let createdAt: Date
    let commentId: String?  // 댓글/답글 ID (커뮤니티 알림용)
    let postTitle: String?  // 게시글 제목 (커뮤니티 알림용)

    enum CodingKeys: String, CodingKey {
        case id, type, title, message, isRead, targetId, imageUrl, createdAt, commentId, postTitle
    }
}

// MARK: - API Response Models
struct NotificationListResponse: Codable {
    let success: Bool
    let data: NotificationListData
}

struct NotificationListData: Codable {
    let notifications: [InAppNotification]
    let pagination: NotificationPagination
    let unreadCount: Int?  // 읽지 않은 알림 개수
}

struct NotificationPagination: Codable {
    let currentPage: Int
    let totalPages: Int
    let hasNext: Bool

    // 편의 프로퍼티
    var hasMore: Bool {
        return hasNext
    }

    var page: Int {
        return currentPage
    }
}

struct UnreadCountResponse: Codable {
    let success: Bool
    let data: UnreadCountData
}

struct UnreadCountData: Codable {
    let count: Int
}

struct PreferencesResponse: Codable {
    let success: Bool
    let data: NotificationPreferences
}

struct GenericSuccessResponse: Codable {
    let success: Bool
    let message: String?
}
