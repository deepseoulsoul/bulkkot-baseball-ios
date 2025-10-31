import Foundation
import SwiftUI

@MainActor
class MysteryBoxService: ObservableObject {
    static let shared = MysteryBoxService()

    @Published var boxStatus: MysteryBoxStatus?
    @Published var history: [MysteryBoxHistoryItem] = []
    @Published var isLoading = false
    @Published var isOpening = false
    @Published var errorMessage: String?

    private init() {}

    // MARK: - Fetch Box Status

    func fetchBoxStatus() async {
        guard let token = KeychainManager.shared.getAccessToken() else {
            print("❌ [fetchBoxStatus] No access token found")
            errorMessage = "로그인이 필요합니다"
            return
        }

        guard let url = URL(string: "\(APIConfig.baseURL)/api/mystery-boxes") else {
            print("❌ [fetchBoxStatus] Invalid URL")
            return
        }

        isLoading = true

        do {
            var request = URLRequest(url: url)
            request.httpMethod = "GET"
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")

            let (data, response) = try await URLSession.shared.data(for: request)

            guard let httpResponse = response as? HTTPURLResponse else {
                print("❌ [fetchBoxStatus] Invalid HTTP response")
                errorMessage = "미스터리박스 정보를 불러올 수 없습니다"
                isLoading = false
                return
            }

            guard (200...299).contains(httpResponse.statusCode) else {
                if let responseString = String(data: data, encoding: .utf8) {
                    print("❌ [fetchBoxStatus] Error response: \(responseString)")
                }
                errorMessage = "미스터리박스 정보를 불러올 수 없습니다"
                isLoading = false
                return
            }

            let statusResponse = try JSONDecoder().decode(MysteryBoxStatusResponse.self, from: data)
            self.boxStatus = statusResponse.data

        } catch {
            print("❌ [fetchBoxStatus] Error: \(error)")
            errorMessage = "미스터리박스 조회 실패: \(error.localizedDescription)"
        }

        isLoading = false
    }

    // MARK: - Open Box

    func openBox(count: Int = 1) async -> MysteryBoxReward? {
        if isOpening {
            print("⚠️ [MysteryBoxService] Request already in progress")
        }

        guard let token = KeychainManager.shared.getAccessToken() else {
            print("❌ [MysteryBoxService] No access token found")
            errorMessage = "로그인이 필요합니다"
            return nil
        }

        guard let url = URL(string: "\(APIConfig.baseURL)/api/mystery-boxes/open") else {
            print("❌ [MysteryBoxService] Invalid URL")
            return nil
        }

        isOpening = true
        let requestId = UUID().uuidString

        // 최대 2번 시도 (초기 요청 + 1번 재시도)
        for attempt in 1...2 {
            do {
                var request = URLRequest(url: url)
                request.httpMethod = "POST"
                request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
                request.setValue("application/json", forHTTPHeaderField: "Content-Type")
                request.setValue(requestId, forHTTPHeaderField: "X-Request-ID")
                request.timeoutInterval = 30

                let body: [String: Any] = ["boxesToOpen": count]
                request.httpBody = try? JSONSerialization.data(withJSONObject: body)

                let (data, response) = try await URLSession.shared.data(for: request)

                guard let httpResponse = response as? HTTPURLResponse else {
                    print("❌ [MysteryBoxService] Invalid HTTP response")
                    if attempt < 2 {
                        print("🔄 [MysteryBoxService] Retrying...")
                        try? await Task.sleep(nanoseconds: 500_000_000)
                        continue
                    }
                    errorMessage = "잘못된 응답입니다"
                    isOpening = false
                    return nil
                }

                if (200...299).contains(httpResponse.statusCode) {
                    let openResponse = try JSONDecoder().decode(MysteryBoxOpenResponse.self, from: data)

                    // 박스 상태 업데이트
                    if let status = self.boxStatus {
                        var updatedStatus = status
                        updatedStatus.availableBoxes = openResponse.data.remainingBoxes
                        updatedStatus.totalOpened += count
                        self.boxStatus = updatedStatus
                    }

                    isOpening = false

                    // 보상에 따른 데이터 업데이트 (백그라운드)
                    Task.detached {
                        switch openResponse.data.rewardType {
                        case .CARDS:
                            if let _ = openResponse.data.collection {
                                await CardPackService.shared.fetchCollection()
                                // 컬렉션 100% 달성 체크 (카드 획득 토스트 이후에 실행되도록 지연)
                                try? await Task.sleep(nanoseconds: 3_000_000_000)
                                await CardPackService.shared.checkAndNotifyCollectionComplete()
                            }
                        case .POINTS:
                            if let _ = openResponse.data.points {
                                // ✅ 중복 토스트 방지: 서버 응답의 레벨 정보로 previousLevel 업데이트
                                if let userPoints = openResponse.data.userPoints,
                                   let currentLevel = userPoints.currentLevel {
                                    await PointsService.shared.updatePreviousLevel(currentLevel)
                                }
                                await PointsService.shared.fetchUserPoints()
                            }
                        }
                    }

                    return openResponse.data

                } else {
                    print("❌ [MysteryBoxService] Error status: \(httpResponse.statusCode)")
                    if let jsonString = String(data: data, encoding: .utf8) {
                        print("❌ [MysteryBoxService] Error response: \(jsonString)")
                    }

                    // 계정 정지 체크 (새로운 에러 구조)
                    if httpResponse.statusCode == 403 {
                        struct SuspendedError: Codable {
                            struct ErrorDetail: Codable {
                                let code: String
                                let message: String
                                let suspendReason: String?
                            }
                            let success: Bool
                            let error: ErrorDetail
                        }

                        if let suspendedError = try? JSONDecoder().decode(SuspendedError.self, from: data) {
                            if suspendedError.error.code == "ACCOUNT_SUSPENDED" {
                                let reason = suspendedError.error.suspendReason ?? "관리자에 의해 정지됨"
                                errorMessage = "⛔️ 계정이 정지되었습니다\n사유: \(reason)"
                                print("🚫 [MysteryBoxService] ACCOUNT SUSPENDED: \(reason)")
                                isOpening = false
                                return nil
                            }
                        }
                    }

                    // 기존 에러 처리
                    if let errorData = try? JSONDecoder().decode([String: String].self, from: data),
                       let errorCode = errorData["error"] {
                        switch errorCode {
                        case "INSUFFICIENT_BOXES":
                            errorMessage = "사용 가능한 미스터리박스가 없습니다"
                        case "ACCOUNT_SUSPENDED":
                            errorMessage = "⛔️ 계정이 정지되었습니다"
                            print("🚫 [MysteryBoxService] ACCOUNT SUSPENDED (legacy format)")
                        default:
                            errorMessage = errorData["message"] ?? "미스터리박스 열기 실패"
                        }
                    } else {
                        errorMessage = "미스터리박스 열기 실패"
                    }
                    isOpening = false
                    return nil
                }

            } catch let error as NSError {
                print("❌ [MysteryBoxService] Error: \(error.localizedDescription)")

                // 재시도 조건
                if (error.code == NSURLErrorCancelled || error.code == NSURLErrorTimedOut) && attempt < 2 {
                    print("🔄 [MysteryBoxService] Retrying...")
                    try? await Task.sleep(nanoseconds: 500_000_000)
                    continue
                }

                if error.code == NSURLErrorTimedOut {
                    errorMessage = "네트워크가 불안정합니다. 박스 현황을 확인해주세요."
                } else {
                    errorMessage = "네트워크 오류: \(error.localizedDescription)"
                }
                isOpening = false
                return nil
            }
        }

        // 모든 재시도 실패
        isOpening = false
        return nil
    }

    // MARK: - Fetch History

    func fetchHistory(page: Int = 1, limit: Int = 20) async {
        guard let token = KeychainManager.shared.getAccessToken() else {
            return
        }

        guard let url = URL(string: "\(APIConfig.baseURL)/api/mystery-boxes/history?page=\(page)&limit=\(limit)") else {
            return
        }

        do {
            var request = URLRequest(url: url)
            request.httpMethod = "GET"
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")

            let (data, _) = try await URLSession.shared.data(for: request)
            let historyResponse = try JSONDecoder().decode(MysteryBoxHistoryResponse.self, from: data)

            if page == 1 {
                self.history = historyResponse.data.history
            } else {
                self.history.append(contentsOf: historyResponse.data.history)
            }

        } catch {
            // Silent fail for history
        }
    }

    // MARK: - Refresh All

    func refreshAll() async {
        isLoading = true
        await fetchBoxStatus()
        await fetchHistory()
        isLoading = false
    }

    // MARK: - Clear Data

    func clearAllData() {
        boxStatus = nil
        history = []
        errorMessage = nil
    }
}
