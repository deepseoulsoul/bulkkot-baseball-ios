import Foundation
import SwiftUI

@MainActor
class MvpService: ObservableObject {
    static let shared = MvpService()

    @Published var todayGame: TodayMvpGameData?
    @Published var myVote: MyVote?
    @Published var voteResults: VoteResultsData?
    @Published var isLoading = false
    @Published var errorMessage: String?

    private init() {}

    // MARK: - Countdown Helper

    /// MVP 투표 마감 여부 확인
    func isVoteDeadlinePassed() -> Bool {
        guard let voteEndTime = todayGame?.game?.voteEndTime else {
            return true
        }

        // ISO8601 파싱 (fractionalSeconds 포함/미포함 모두 지원)
        let isoFormatter = ISO8601DateFormatter()
        isoFormatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        var endDate = isoFormatter.date(from: voteEndTime)

        // fractionalSeconds 없는 경우도 시도
        if endDate == nil {
            isoFormatter.formatOptions = [.withInternetDateTime]
            endDate = isoFormatter.date(from: voteEndTime)
        }

        guard let endDate = endDate else {
            return true
        }

        let now = Date()
        let timeInterval = endDate.timeIntervalSince(now)

        return timeInterval <= 0
    }

    /// MVP 투표 마감까지 남은 카운트다운 텍스트 ("HH:MM:SS" 형식)
    func mvpCountdownText() -> String {
        guard let voteEndTime = todayGame?.game?.voteEndTime else {
            return "00:00:00"
        }

        // ISO8601 파싱 (fractionalSeconds 포함/미포함 모두 지원)
        let isoFormatter = ISO8601DateFormatter()
        isoFormatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        var endDate = isoFormatter.date(from: voteEndTime)

        // fractionalSeconds 없는 경우도 시도
        if endDate == nil {
            isoFormatter.formatOptions = [.withInternetDateTime]
            endDate = isoFormatter.date(from: voteEndTime)
        }

        guard let endDate = endDate else {
            return "00:00:00"
        }

        let now = Date()
        let timeInterval = endDate.timeIntervalSince(now)

        if timeInterval <= 0 {
            return "00:00:00"
        }

        let hours = Int(timeInterval) / 3600
        let minutes = (Int(timeInterval) % 3600) / 60
        let seconds = Int(timeInterval) % 60

        return String(format: "%02d:%02d:%02d", hours, minutes, seconds)
    }

    // MARK: - Display Logic Helpers

    /// 커뮤니티 상단에 MVP 섹션을 표시할지 여부
    func shouldShowMvpSection() -> Bool {
        guard let game = todayGame?.game else {
            return false
        }

        // 오늘 날짜 확인
        let calendar = Calendar.current
        let now = Date()
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyy-MM-dd"

        guard let gameDate = dateFormatter.date(from: game.date) else {
            return false
        }

        // 오늘이 아니면 표시 안 함
        if !calendar.isDate(gameDate, inSameDayAs: now) {
            return false
        }

        // 24시(익일 00:00) 이후면 표시 안 함
        let startOfToday = calendar.startOfDay(for: now)
        let endOfToday = calendar.date(byAdding: .day, value: 1, to: startOfToday)!

        if now >= endOfToday {
            return false
        }

        return true
    }

    /// 카운트다운을 표시할지 여부 (경기 시작 전)
    func shouldShowCountdown() -> Bool {
        guard shouldShowMvpSection(),
              let game = todayGame?.game else {
            return false
        }

        // 경기 시작 전이면 카운트다운 표시
        return !game.hasStarted
    }

    /// 투표 순위를 표시할지 여부 (경기 시작 후)
    func shouldShowRanking() -> Bool {
        guard shouldShowMvpSection(),
              let game = todayGame?.game else {
            return false
        }

        // 경기 시작 후이면 순위 표시 (투표 결과가 없어도 표시)
        // MvpRankingContentView에서 빈 상태를 처리함
        return game.hasStarted
    }

    /// 경기 시작까지 남은 카운트다운 텍스트 ("HH:MM:SS" 형식)
    func gameStartCountdownText() -> String {
        guard let game = todayGame?.game else {
            return "00:00:00"
        }

        // 경기 날짜와 시간 파싱
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyy-MM-dd"
        dateFormatter.locale = Locale(identifier: "ko_KR")

        guard let gameDate = dateFormatter.date(from: game.date) else {
            return "00:00:00"
        }

        // 시간 파싱 (HH:mm:ss 형식)
        let timeComponents = game.gameTime.split(separator: ":")
        guard timeComponents.count >= 2,
              let hour = Int(timeComponents[0]),
              let minute = Int(timeComponents[1]) else {
            return "00:00:00"
        }

        // 경기 시작 시간 생성
        var calendar = Calendar.current
        calendar.timeZone = TimeZone(identifier: "Asia/Seoul") ?? TimeZone.current
        var dateComponents = calendar.dateComponents([.year, .month, .day], from: gameDate)
        dateComponents.hour = hour
        dateComponents.minute = minute
        dateComponents.second = 0

        guard let gameStartTime = calendar.date(from: dateComponents) else {
            return "00:00:00"
        }

        let now = Date()
        let timeInterval = gameStartTime.timeIntervalSince(now)

        if timeInterval <= 0 {
            return "00:00:00"
        }

        let hours = Int(timeInterval) / 3600
        let minutes = (Int(timeInterval) % 3600) / 60
        let seconds = Int(timeInterval) % 60

        return String(format: "%02d:%02d:%02d", hours, minutes, seconds)
    }

    // MARK: - Games

    /// 오늘의 경기 조회
    func fetchTodayGame() async {
        guard let url = APIConfig.Endpoint.mvpTodayGame.url else {
            return
        }

        do {
            var request = URLRequest(url: url)
            request.httpMethod = "GET"

            let (data, response) = try await URLSession.shared.data(for: request)

            guard let httpResponse = response as? HTTPURLResponse else {
                return
            }

            if httpResponse.statusCode == 200 {
                // 디버깅: 원본 JSON 응답 출력
                if let jsonString = String(data: data, encoding: .utf8) {
                }

                let todayGameResponse = try JSONDecoder().decode(TodayMvpGameResponse.self, from: data)
                self.todayGame = todayGameResponse.data

                // 디버깅: 게임 정보 상세 출력
                if let game = todayGameResponse.data.game {
                }
            } else {
            }
        } catch {
        }
    }

    // MARK: - Vote

    /// 투표하기
    func submitVote(gameId: Int, playerId: Int) async -> VoteResponse? {
        guard let url = APIConfig.Endpoint.mvpVote.url else {
            return nil
        }

        guard let token = KeychainManager.shared.getAccessToken() else {
            errorMessage = "로그인이 필요합니다"
            return nil
        }

        do {
            var request = URLRequest(url: url)
            request.httpMethod = "POST"
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")

            let submission = VoteSubmit(gameId: gameId, playerId: playerId)
            let jsonData = try JSONEncoder().encode(submission)
            request.httpBody = jsonData

            let (data, response) = try await URLSession.shared.data(for: request)

            guard let httpResponse = response as? HTTPURLResponse else {
                return nil
            }

            let voteResponse = try JSONDecoder().decode(VoteResponse.self, from: data)

            if httpResponse.statusCode == 201 || httpResponse.statusCode == 200 {

                // 투표 후 내 투표 및 결과 다시 불러오기
                await fetchMyVote(gameId: gameId)
                await fetchVoteResults(gameId: gameId)

                return voteResponse
            } else {
                if let error = voteResponse.error {
                    errorMessage = error.message
                }
                return voteResponse
            }
        } catch {
            errorMessage = "투표 중 오류가 발생했습니다"
            return nil
        }
    }

    /// 내 투표 조회
    func fetchMyVote(gameId: Int) async {
        guard let url = APIConfig.Endpoint.mvpMyVote(gameId: gameId).url else {
            return
        }

        guard let token = KeychainManager.shared.getAccessToken() else {
            return
        }

        do {
            var request = URLRequest(url: url)
            request.httpMethod = "GET"
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")

            let (data, response) = try await URLSession.shared.data(for: request)

            guard let httpResponse = response as? HTTPURLResponse else {
                return
            }

            if httpResponse.statusCode == 200 {
                let myVoteResponse = try JSONDecoder().decode(MyVoteResponse.self, from: data)
                self.myVote = myVoteResponse.data.vote
            } else {
                self.myVote = nil
            }
        } catch {
            self.myVote = nil
        }
    }

    /// 투표 결과 조회
    func fetchVoteResults(gameId: Int) async {
        guard let url = APIConfig.Endpoint.mvpResults(gameId: gameId).url else {
            return
        }

        do {
            var request = URLRequest(url: url)
            request.httpMethod = "GET"

            let (data, response) = try await URLSession.shared.data(for: request)

            guard let httpResponse = response as? HTTPURLResponse else {
                return
            }

            if httpResponse.statusCode == 200 {
                let resultsResponse = try JSONDecoder().decode(VoteResultsResponse.self, from: data)
                self.voteResults = resultsResponse.data
            } else {
            }
        } catch {
        }
    }
}
