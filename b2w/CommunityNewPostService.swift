import Foundation
import SwiftUI

// MARK: - Community New Post Service

@MainActor
class CommunityNewPostService: ObservableObject {
    static let shared = CommunityNewPostService()

    @Published var hasNewPosts: Bool = false
    @Published var newPostCount: Int = 0
    @Published var isChecking: Bool = false

    private var pollingTask: Task<Void, Never>?

    private init() {}

    // MARK: - Check New Posts

    /// 새 게시글이 있는지 확인
    func checkNewPosts() async {
        guard let token = KeychainManager.shared.getAccessToken() else {
            return
        }

        guard let url = APIConfig.Endpoint.communityHasNewPosts.url else {
            return
        }

        isChecking = true

        do {
            var request = URLRequest(url: url)
            request.httpMethod = "GET"
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
            request.cachePolicy = .reloadIgnoringLocalCacheData
            request.timeoutInterval = 10

            let (data, response) = try await URLSession.shared.data(for: request)

            guard let httpResponse = response as? HTTPURLResponse else {
                isChecking = false
                return
            }

            guard (200...299).contains(httpResponse.statusCode) else {
                isChecking = false
                return
            }

            let decoder = JSONDecoder()
            let newPostsResponse = try decoder.decode(CommunityNewPostsResponse.self, from: data)

            // 상태 업데이트
            hasNewPosts = newPostsResponse.data.hasNewPosts
            newPostCount = newPostsResponse.data.newPostCount

        } catch {
            // 에러 무시 (조용히 실패)
        }

        isChecking = false
    }

    // MARK: - Mark as Checked

    /// 커뮤니티 확인 완료 처리
    func markAsChecked() async {
        guard let token = KeychainManager.shared.getAccessToken() else {
            return
        }

        guard let url = APIConfig.Endpoint.communityMarkAsChecked.url else {
            return
        }

        do {
            var request = URLRequest(url: url)
            request.httpMethod = "POST"
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.timeoutInterval = 10

            let (_, response) = try await URLSession.shared.data(for: request)

            guard let httpResponse = response as? HTTPURLResponse,
                  (200...299).contains(httpResponse.statusCode) else {
                return
            }

            // 로컬 상태 즉시 업데이트
            hasNewPosts = false
            newPostCount = 0

        } catch {
            // 에러 무시 (조용히 실패)
        }
    }

    // MARK: - Polling

    /// 주기적인 새 글 확인 시작 (30초 간격 - 실시간에 가깝게)
    func startPolling() {
        stopPolling() // 기존 작업 중지

        pollingTask = Task {
            // 즉시 한번 확인
            await checkNewPosts()

            while !Task.isCancelled {
                // 30초 대기
                try? await Task.sleep(nanoseconds: 30 * 1_000_000_000)

                if !Task.isCancelled {
                    await checkNewPosts()
                }
            }
        }
    }

    /// 주기적인 확인 중지
    func stopPolling() {
        pollingTask?.cancel()
        pollingTask = nil
    }

    // MARK: - Reset

    /// 데이터 초기화 (로그아웃 시 호출)
    func reset() {
        stopPolling()
        hasNewPosts = false
        newPostCount = 0
    }
}
