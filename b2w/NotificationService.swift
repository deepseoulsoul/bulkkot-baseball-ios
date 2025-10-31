import Foundation
import SwiftUI
import UserNotifications
import UIKit

// MARK: - Notification Type

enum NotificationType: String, CaseIterable {
    case checkin = "checkin"
    case ticket = "ticket"
    case comment = "comment"
    case reply = "reply"
    case leaderboard = "leaderboard"

    var displayName: String {
        switch self {
        case .checkin: return "출석 체크"
        case .ticket: return "티켓 알림"
        case .comment: return "댓글 알림"
        case .reply: return "답글 알림"
        case .leaderboard: return "리더보드 알림"
        }
    }

    var testTitle: String {
        switch self {
        case .checkin: return "🎁 출석 체크 시간이에요!"
        case .ticket: return "🎫 티켓이 지급되었어요"
        case .comment: return "💬 새로운 댓글이 달렸어요"
        case .reply: return "💬 새로운 답글이 달렸어요"
        case .leaderboard: return "🏆 리더보드 순위가 변동되었어요"
        }
    }

    var testBody: String {
        switch self {
        case .checkin: return "오늘의 출석 체크를 하고 보상을 받아가세요!"
        case .ticket: return "새로운 티켓이 지급되었습니다. 지금 확인해보세요!"
        case .comment: return "회원님의 게시글에 새로운 댓글이 달렸습니다."
        case .reply: return "회원님의 댓글에 새로운 답글이 달렸습니다."
        case .leaderboard: return "리더보드에서 회원님의 순위가 올랐습니다!"
        }
    }
}

// MARK: - Notification Service

@MainActor
class NotificationService: ObservableObject {
    static let shared = NotificationService()

    @Published var isRegistering = false
    @Published var errorMessage: String?
    @Published var unreadCount: Int = 0 {
        didSet {
            updateAppBadge()
        }
    }
    @Published var notifications: [InAppNotification] = []
    @Published var isLoading = false

    private init() {}

    /// 앱 아이콘 배지 업데이트
    private func updateAppBadge() {
        Task { @MainActor in
            UIApplication.shared.applicationIconBadgeNumber = unreadCount
        }
    }

    // MARK: - FCM Token Registration

    func registerFCMToken(_ token: String) async {
        guard let authToken = KeychainManager.shared.getAccessToken() else {
            return
        }

        guard let url = APIConfig.Endpoint.registerFCMToken.url else {
            return
        }

        isRegistering = true

        do {
            var request = URLRequest(url: url)
            request.httpMethod = "POST"
            request.setValue("Bearer \(authToken)", forHTTPHeaderField: "Authorization")
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")

            let body: [String: String] = [
                "fcmToken": token,
                "platform": "ios"
            ]
            request.httpBody = try JSONEncoder().encode(body)

            let (_, response) = try await URLSession.shared.data(for: request)

            guard let httpResponse = response as? HTTPURLResponse else {
                errorMessage = "잘못된 응답입니다"
                isRegistering = false
                return
            }

            if !(200...299).contains(httpResponse.statusCode) {
                errorMessage = "FCM 토큰 등록 실패 (상태 코드: \(httpResponse.statusCode))"
            }

        } catch {
            errorMessage = "FCM 토큰 등록 에러: \(error.localizedDescription)"
        }

        isRegistering = false
    }

    /// FCM 토큰 삭제 (로그아웃 시 호출)
    func deleteFCMToken() async {
        guard let authToken = KeychainManager.shared.getAccessToken() else {
            return
        }

        guard let url = APIConfig.Endpoint.deleteFCMToken.url else {
            return
        }

        do {
            var request = URLRequest(url: url)
            request.httpMethod = "DELETE"
            request.setValue("Bearer \(authToken)", forHTTPHeaderField: "Authorization")

            let (_, response) = try await URLSession.shared.data(for: request)

            guard let httpResponse = response as? HTTPURLResponse else {
                return
            }

            if !(200...299).contains(httpResponse.statusCode) {
                // 로그아웃 시에는 에러를 무시 (이미 삭제되었거나 존재하지 않을 수 있음)
            }

        } catch {
            // 로그아웃 시에는 에러를 무시
        }
    }

    // MARK: - Notification Handling

    func handleNotification(type: NotificationType, userInfo: [AnyHashable: Any]) {
        switch type {
        case .checkin:
            // 출석 체크 화면으로 이동 (커뮤니티 탭)
            NotificationCenter.default.post(name: .navigateToTab, object: 3)

        case .ticket:
            // 게임 탭으로 이동
            NotificationCenter.default.post(name: .navigateToTab, object: 2)

        case .comment, .reply:
            // 게시글 상세로 이동
            if let postIdString = userInfo["targetId"] as? String,
               let postId = Int(postIdString) {
                NotificationCenter.default.post(
                    name: .navigateToPost,
                    object: nil,
                    userInfo: ["postId": postId]
                )
            }

        case .leaderboard:
            // 게임 탭 > 리더보드
            NotificationCenter.default.post(name: .navigateToTab, object: 2)
            NotificationCenter.default.post(name: .showLeaderboard, object: nil)
        }
    }

    // MARK: - Test Notification

    func sendTestNotification(type: NotificationType) async {
        let content = UNMutableNotificationContent()
        content.title = type.testTitle
        content.body = type.testBody
        content.sound = .default
        content.badge = 1

        // 알림 타입을 userInfo에 추가
        content.userInfo = [
            "type": type.rawValue,
            "targetId": "123" // 테스트용 ID
        ]

        // 즉시 발송 (1초 후)
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false)

        let request = UNNotificationRequest(
            identifier: UUID().uuidString,
            content: content,
            trigger: trigger
        )

        do {
            try await UNUserNotificationCenter.current().add(request)
        } catch {
            errorMessage = "알림 전송 실패: \(error.localizedDescription)"
        }
    }

    // MARK: - Permission Check

    func checkNotificationPermission() async -> Bool {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        return settings.authorizationStatus == .authorized
    }

    func requestNotificationPermission() async -> Bool {
        do {
            let granted = try await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .badge, .sound])
            return granted
        } catch {
            return false
        }
    }

    // MARK: - In-App Notifications

    /// 읽지 않은 알림 개수 조회
    func fetchUnreadCount() async {
        guard let token = KeychainManager.shared.getAccessToken() else {
            return
        }

        guard let url = APIConfig.Endpoint.notificationUnreadCount.url else {
            return
        }

        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.cachePolicy = .reloadIgnoringLocalCacheData

        do {
            let (data, response) = try await URLSession.shared.data(for: request)

            guard let httpResponse = response as? HTTPURLResponse else {
                return
            }

            guard (200...299).contains(httpResponse.statusCode) else {
                return
            }

            let decoder = JSONDecoder()

            // 먼저 JSON 구조 확인
            if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
                // unreadCount가 직접 있는지 확인 (flat structure)
                if let count = json["unreadCount"] as? Int {
                    self.unreadCount = count
                    return
                }
                // 또는 count 키로도 확인 (호환성)
                if let count = json["count"] as? Int {
                    self.unreadCount = count
                    return
                }
            }

            // nested structure 시도: {"data": {"count": ...}}
            let countResponse = try decoder.decode(UnreadCountResponse.self, from: data)
            self.unreadCount = countResponse.data.count
        } catch {
            // 에러 처리
        }
    }

    /// 알림 목록 조회
    func fetchNotifications(page: Int = 1, limit: Int = 20) async throws -> NotificationListData {
        guard let token = KeychainManager.shared.getAccessToken() else {
            throw URLError(.userAuthenticationRequired)
        }

        guard let url = APIConfig.Endpoint.notifications(page: page, limit: limit).url else {
            throw URLError(.badURL)
        }

        var request = URLRequest(url: url)
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.cachePolicy = .reloadIgnoringLocalCacheData

        let (data, response) = try await URLSession.shared.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw URLError(.badServerResponse)
        }

        guard (200...299).contains(httpResponse.statusCode) else {
            throw URLError(.badServerResponse)
        }

        let decoder = JSONDecoder()

        // ISO8601 날짜 포맷 (밀리초 포함)
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSS'Z'"
        dateFormatter.timeZone = TimeZone(abbreviation: "UTC")
        dateFormatter.locale = Locale(identifier: "en_US_POSIX")

        decoder.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            let dateString = try container.decode(String.self)

            // 먼저 밀리초 포함 형식 시도
            if let date = dateFormatter.date(from: dateString) {
                return date
            }

            // 밀리초 없는 형식 시도
            dateFormatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ss'Z'"
            if let date = dateFormatter.date(from: dateString) {
                return date
            }

            // ISO8601 기본 파서 시도
            let iso8601Formatter = ISO8601DateFormatter()
            iso8601Formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            if let date = iso8601Formatter.date(from: dateString) {
                return date
            }

            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Cannot decode date string: \(dateString)")
        }

        let listResponse = try decoder.decode(NotificationListResponse.self, from: data)

        // unreadCount 업데이트 (응답에 포함되어 있으면)
        if let unreadCount = listResponse.data.unreadCount {
            self.unreadCount = unreadCount
        }

        return listResponse.data
    }

    /// 알림 읽음 처리 (단일)
    func markAsRead(notificationId: Int) async throws {
        guard let token = KeychainManager.shared.getAccessToken() else {
            throw URLError(.userAuthenticationRequired)
        }

        guard let url = APIConfig.Endpoint.notificationMarkAsRead(notificationId: notificationId).url else {
            throw URLError(.badURL)
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")

        let (_, response) = try await URLSession.shared.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse,
              (200...299).contains(httpResponse.statusCode) else {
            throw URLError(.badServerResponse)
        }

        // 읽지 않은 개수 업데이트
        await fetchUnreadCount()
    }

    /// 모든 알림 읽음 처리
    func markAllAsRead() async throws {
        guard let token = KeychainManager.shared.getAccessToken() else {
            throw URLError(.userAuthenticationRequired)
        }

        guard let url = APIConfig.Endpoint.notificationMarkAllAsRead.url else {
            throw URLError(.badURL)
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")

        let (_, response) = try await URLSession.shared.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse,
              (200...299).contains(httpResponse.statusCode) else {
            throw URLError(.badServerResponse)
        }

        // 읽지 않은 개수 업데이트
        await fetchUnreadCount()
    }

    /// 알림 삭제 (단일)
    func deleteNotification(notificationId: Int) async throws {
        guard let token = KeychainManager.shared.getAccessToken() else {
            throw URLError(.userAuthenticationRequired)
        }

        guard let url = APIConfig.Endpoint.notificationDelete(notificationId: notificationId).url else {
            throw URLError(.badURL)
        }

        var request = URLRequest(url: url)
        request.httpMethod = "DELETE"
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")

        let (_, response) = try await URLSession.shared.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse,
              (200...299).contains(httpResponse.statusCode) else {
            throw URLError(.badServerResponse)
        }

        // 읽지 않은 개수 업데이트
        await fetchUnreadCount()
    }

    /// 모든 알림 삭제
    func deleteAllNotifications() async throws {
        guard let token = KeychainManager.shared.getAccessToken() else {
            throw URLError(.userAuthenticationRequired)
        }

        guard let url = APIConfig.Endpoint.notificationDeleteAll.url else {
            throw URLError(.badURL)
        }

        var request = URLRequest(url: url)
        request.httpMethod = "DELETE"
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")

        let (_, response) = try await URLSession.shared.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse,
              (200...299).contains(httpResponse.statusCode) else {
            throw URLError(.badServerResponse)
        }

        // 읽지 않은 개수 업데이트
        await fetchUnreadCount()
    }

    /// 데이터 초기화
    func clearAllData() {
        unreadCount = 0
        notifications = []
        errorMessage = nil
    }
}

// MARK: - Notification Names

extension Notification.Name {
    static let navigateToTab = Notification.Name("navigateToTab")
    static let navigateToPost = Notification.Name("navigateToPost")
    static let showLeaderboard = Notification.Name("showLeaderboard")
    static let refreshNotifications = Notification.Name("refreshNotifications")
    static let scrollCollectionToTop = Notification.Name("scrollCollectionToTop")
}
