import Foundation
import SwiftUI

// MARK: - Data Models

struct UserPointsResponse: Codable {
    let success: Bool
    let data: UserPoints
}

struct UserPoints: Codable {
    let userId: Int  // ✅ String → Int로 변경 (서버가 숫자로 전송)
    let totalPoints: Int
    let experiencePoints: Int?  // 순수 활동 포인트 (레벨 계산용)
    let currentLevel: Int
    let levelName: String
    let currentLevelStartPoints: Int?  // 현재 레벨 시작 포인트
    let nextLevel: NextLevel?  // 최고 레벨일 때 null이므로 옵셔널로 변경
    let progress: LevelProgress?  // 프로그레스바용
    let tickets: Int
    let permanentBenefits: PermanentBenefits?  // 영구 혜택 (Phase 2)
}

struct PermanentBenefits: Codable {
    let dailyTicketBonus: Int
    let synthesisCostDiscount: Int
    let synthesisRateBonus: Int
}

struct NextLevel: Codable {
    let level: Int
    let name: String
    let requiredPoints: Int
    let pointsToNext: Int
}

struct LevelProgress: Codable {
    let current: Int      // 현재 레벨에서 획득한 경험치
    let required: Int     // 레벨업에 필요한 경험치
    let percentage: Int   // 진행률 (0-100)
}

struct PointsHistoryResponse: Codable {
    let success: Bool
    let data: PointsHistoryData
}

struct PointsHistoryData: Codable {
    let transactions: [PointTransaction]
    let pagination: Pagination
}

struct PointTransaction: Codable, Identifiable {
    let id: Int
    let points: Int
    let tickets: Int
    let actionType: String
    let description: String
    let referenceId: Int?
    let createdAt: String
}

struct CheckinResponse: Codable {
    let success: Bool
    let data: CheckinData
}

struct CheckinData: Codable {
    let streakCount: Int
    let reward: RewardInfo
    let bonusReward: RewardInfo?
}

struct CheckinStatusResponse: Codable {
    let success: Bool
    let data: CheckinStatusData
}

struct CheckinStatusData: Codable {
    let hasCheckedToday: Bool
    let lastCheckinDate: String?
    let streakCount: Int
}

struct RewardInfo: Codable {
    let points: Int
    let tickets: Int
    let message: String
}

struct LeaderboardResponse: Codable {
    let success: Bool
    let data: LeaderboardData
}

struct LeaderboardData: Codable {
    let period: String
    let leaderboard: [LeaderboardUser]
    let currentUser: CurrentUserRank?
}

struct LeaderboardUser: Codable, Identifiable {
    let rank: Int
    let userId: Int
    let name: String
    let nickname: String?
    let profileImage: String?
    let points: Int
    let totalPoints: Int?
    let level: Int?
    let levelName: String?
    let isCurrentUser: Bool?

    var id: Int { userId }

    var displayName: String {
        nickname ?? name
    }

    // 표시용 포인트 (totalPoints가 있으면 사용, 없으면 points 사용)
    var displayPoints: Int {
        totalPoints ?? points
    }
}

struct CurrentUserRank: Codable {
    let rank: Int
    let userId: Int
    let name: String
    let nickname: String?
    let profileImage: String?
    let points: Int
    let totalPoints: Int?

    // 표시용 포인트 (totalPoints가 있으면 사용, 없으면 points 사용)
    var displayPoints: Int {
        totalPoints ?? points
    }
}

// MARK: - Reward Info (from POST/Comment creation)

struct ActivityReward: Codable {
    let points: Int
    let tickets: Int
    let message: String
}

// MARK: - Points Service

@MainActor
class PointsService: ObservableObject {
    static let shared = PointsService()

    @Published var userPoints: UserPoints?
    @Published var transactions: [PointTransaction] = []
    @Published var isLoading = false
    @Published var errorMessage: String?
    @Published var hasCheckedInToday: Bool? = nil  // ← 전역 체크인 상태 (nil = 아직 로드 안됨)
    @Published var lastCheckinDate: Date?  // ← 마지막 체크인 시간

    // 레벨업 감지를 위한 이전 레벨 저장
    private var previousLevel: Int?
    // 레벨업 토스트를 이미 표시한 레벨 (중복 방지)
    private var shownLevelUpToast: Int?

    private init() {}

    // MARK: - Countdown Helpers

    /// 다음 체크인 가능 시간 (마지막 체크인 + 24시간)
    var nextCheckinTime: Date? {
        guard let lastCheckin = lastCheckinDate else { return nil }
        return Calendar.current.date(byAdding: .hour, value: 24, to: lastCheckin)
    }

    /// 다음 체크인까지 남은 시간 (초)
    func secondsUntilNextCheckin() -> TimeInterval? {
        guard let nextTime = nextCheckinTime else { return nil }
        let now = Date()
        let remaining = nextTime.timeIntervalSince(now)
        return remaining > 0 ? remaining : 0
    }

    /// 카운트다운 텍스트 ("HH:MM:SS" 형식)
    func countdownText() -> String? {
        guard let seconds = secondsUntilNextCheckin(), seconds > 0 else {
            return nil
        }

        let hours = Int(seconds) / 3600
        let minutes = (Int(seconds) % 3600) / 60
        let secs = Int(seconds) % 60

        return String(format: "%02d:%02d:%02d", hours, minutes, secs)
    }

    // MARK: - Fetch User Points

    func fetchUserPoints() async {
        guard let token = KeychainManager.shared.getAccessToken() else {
            print("❌ [포인트] No access token found")
            errorMessage = "로그인이 필요합니다"
            return
        }

        guard let url = APIConfig.Endpoint.userPoints.url else { return }

        print("📤 [포인트] 포인트 조회 요청")
        print("📤 [포인트] URL: \(url.absoluteString)")
        print("📤 [포인트] Token: \(token.prefix(20))...")

        isLoading = true

        do {
            var request = URLRequest(url: url)
            request.httpMethod = "GET"
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")

            let (data, response) = try await URLSession.shared.data(for: request)

            guard let httpResponse = response as? HTTPURLResponse else {
                print("❌ [포인트] Invalid response")
                errorMessage = "포인트 정보를 불러올 수 없습니다"
                isLoading = false
                return
            }

            print("📥 [포인트] Response status: \(httpResponse.statusCode)")

            guard (200...299).contains(httpResponse.statusCode) else {
                if let errorString = String(data: data, encoding: .utf8) {
                    print("❌ [포인트] 에러 응답: \(errorString)")
                }
                errorMessage = "포인트 정보를 불러올 수 없습니다"
                isLoading = false
                return
            }

            let pointsResponse = try JSONDecoder().decode(UserPointsResponse.self, from: data)
            let newPoints = pointsResponse.data

            print("✅ [포인트] 포인트 조회 성공")
            print("✅ [포인트] 레벨: \(newPoints.currentLevel), 총 포인트: \(newPoints.totalPoints)")

            // ✅ 레벨업 감지 및 토스트 알림 (중복 방지)
            if let oldLevel = self.previousLevel, newPoints.currentLevel > oldLevel {
                // 레벨업 발생! 단, 이미 표시한 레벨이 아닌 경우만
                if self.shownLevelUpToast != newPoints.currentLevel {
                    ToastManager.shared.showLevelUp(newPoints.currentLevel, newPoints.levelName)
                    self.shownLevelUpToast = newPoints.currentLevel
                }
            }

            // 이전 레벨 저장
            self.previousLevel = newPoints.currentLevel
            self.userPoints = newPoints

        } catch {
            print("❌ [포인트] 에러: \(error)")
            errorMessage = "포인트 조회 실패: \(error.localizedDescription)"
        }

        isLoading = false
    }

    // MARK: - Fetch Points History

    func fetchPointsHistory(page: Int = 1, limit: Int = 20) async {
        guard let token = KeychainManager.shared.getAccessToken() else { return }
        guard let url = APIConfig.Endpoint.pointsHistory(page: page, limit: limit).url else { return }

        do {
            var request = URLRequest(url: url)
            request.httpMethod = "GET"
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")

            let (data, _) = try await URLSession.shared.data(for: request)
            let historyResponse = try JSONDecoder().decode(PointsHistoryResponse.self, from: data)

            if page == 1 {
                self.transactions = historyResponse.data.transactions
            } else {
                self.transactions.append(contentsOf: historyResponse.data.transactions)
            }

        } catch {
            // Error handling
        }
    }

    // MARK: - Daily Checkin

    func getCheckinStatus() async -> CheckinStatusData? {
        guard let token = KeychainManager.shared.getAccessToken() else {
            return nil
        }

        guard let url = APIConfig.Endpoint.checkinStatus.url else { return nil }

        do {
            var request = URLRequest(url: url)
            request.httpMethod = "GET"
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")

            let (data, response) = try await URLSession.shared.data(for: request)

            guard let httpResponse = response as? HTTPURLResponse,
                  (200...299).contains(httpResponse.statusCode) else {
                return nil
            }

            let statusResponse = try JSONDecoder().decode(CheckinStatusResponse.self, from: data)

            // ✅ 전역 상태 업데이트
            self.hasCheckedInToday = statusResponse.data.hasCheckedToday

            // ✅ 마지막 체크인 시간 파싱 (fractionalSeconds 포함/미포함 모두 지원)
            if let lastCheckinString = statusResponse.data.lastCheckinDate {
                let formatter = ISO8601DateFormatter()
                formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
                var parsedDate = formatter.date(from: lastCheckinString)

                // fractionalSeconds 없는 경우도 시도
                if parsedDate == nil {
                    formatter.formatOptions = [.withInternetDateTime]
                    parsedDate = formatter.date(from: lastCheckinString)
                }

                self.lastCheckinDate = parsedDate
            } else {
                self.lastCheckinDate = nil
            }

            return statusResponse.data

        } catch {
            print("🔴 [Checkin] Error fetching checkin status: \(error.localizedDescription)")
            return nil
        }
    }

    func dailyCheckin() async -> CheckinData? {
        guard let token = KeychainManager.shared.getAccessToken() else {
            errorMessage = "로그인이 필요합니다"
            return nil
        }

        guard let url = APIConfig.Endpoint.dailyCheckin.url else { return nil }

        do {
            var request = URLRequest(url: url)
            request.httpMethod = "POST"
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")

            let (data, response) = try await URLSession.shared.data(for: request)

            guard let httpResponse = response as? HTTPURLResponse else {
                errorMessage = "출석 체크 실패"
                return nil
            }

            guard (200...299).contains(httpResponse.statusCode) else {
                // 이미 출석한 경우
                if httpResponse.statusCode == 400 {
                    errorMessage = "오늘은 이미 출석했습니다"
                } else {
                    errorMessage = "출석 체크 실패"
                }
                return nil
            }

            let checkinResponse = try JSONDecoder().decode(CheckinResponse.self, from: data)

            // ✅ 전역 상태 업데이트 (체크인 성공)
            self.hasCheckedInToday = true
            self.lastCheckinDate = Date()  // 현재 시간을 마지막 체크인 시간으로 설정

            // 포인트 정보 새로고침
            await fetchUserPoints()
            await CardPackService.shared.fetchCardPacks()

            // 토스트 알림 표시
            if checkinResponse.data.reward.points > 0 {
                ToastManager.shared.showPoints(checkinResponse.data.reward.points)
            }

            if checkinResponse.data.reward.tickets > 0 {
                ToastManager.shared.showTickets(checkinResponse.data.reward.tickets)
            }

            // 보너스 보상
            if let bonus = checkinResponse.data.bonusReward {
                if bonus.points > 0 {
                    ToastManager.shared.showPoints(bonus.points)
                }
                if bonus.tickets > 0 {
                    ToastManager.shared.showTickets(bonus.tickets)
                }
            }

            return checkinResponse.data

        } catch {
            errorMessage = "출석 체크 실패: \(error.localizedDescription)"
            return nil
        }
    }

    // MARK: - Helper: Get Level Color

    func levelColor(for level: Int) -> Color {
        switch level {
        case 1...10:   return Color(red: 0.8, green: 0.5, blue: 0.2)   // Bronze
        case 11...20:  return Color(red: 0.75, green: 0.75, blue: 0.75) // Silver
        case 21...30:  return Color(red: 1.0, green: 0.84, blue: 0.0)  // Gold
        case 31...40:  return Color(red: 0.7, green: 0.9, blue: 1.0)   // Platinum
        case 41...50:  return Color(red: 0.7, green: 0.9, blue: 1.0)   // Diamond
        case 51...60:  return Color(red: 0.6, green: 0.4, blue: 0.8)   // Master (Purple)
        case 61...70:  return Color(red: 0.5, green: 0.2, blue: 0.7)   // Grandmaster (Deep Purple)
        case 71...80:  return Color(red: 1.0, green: 0.6, blue: 0.0)   // Challenger (Orange)
        case 81...90:  return Color(red: 1.0, green: 0.84, blue: 0.0)  // Legend (Gold)
        case 91...99:  return Color(red: 1.0, green: 0.2, blue: 0.4)   // Immortal (Red/Pink)
        default: return .gray
        }
    }

    // MARK: - Leaderboard

    func fetchLeaderboard(period: String, limit: Int = 100) async -> Result<LeaderboardData, Error> {
        guard let url = APIConfig.Endpoint.leaderboard(period: period, limit: limit).url else {
            return .failure(NSError(domain: "InvalidURL", code: -1))
        }

        do {
            var request = URLRequest(url: url)
            request.httpMethod = "GET"

            // 토큰이 있으면 추가 (선택적)
            if let token = KeychainManager.shared.getAccessToken() {
                request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
            }

            let (data, response) = try await URLSession.shared.data(for: request)

            guard let httpResponse = response as? HTTPURLResponse else {
                return .failure(NSError(domain: "InvalidResponse", code: -1))
            }

            if httpResponse.statusCode == 200 {
                let leaderboardResponse = try JSONDecoder().decode(LeaderboardResponse.self, from: data)
                return .success(leaderboardResponse.data)
            } else {
                return .failure(NSError(domain: "HTTPError", code: httpResponse.statusCode))
            }
        } catch {
            return .failure(error)
        }
    }

    // MARK: - Level Management

    /// 외부에서 레벨업 토스트를 이미 표시한 경우, 중복 방지를 위해 이전 레벨 업데이트
    func updatePreviousLevel(_ level: Int) {
        self.previousLevel = level
    }

    // MARK: - 데이터 초기화
    func clearAllData() {
        userPoints = nil
        errorMessage = nil
        previousLevel = nil  // 레벨업 토스트 중복 방지
        shownLevelUpToast = nil  // 레벨업 토스트 표시 기록 초기화
        hasCheckedInToday = nil
        lastCheckinDate = nil
        transactions = []
    }
}
