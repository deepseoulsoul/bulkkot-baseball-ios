import Foundation
import SwiftUI

@MainActor
class LineupPredictionService: ObservableObject {
    static let shared = LineupPredictionService()

    @Published var players: [Player] = []
    @Published var pitchers: [Player] = []
    @Published var batters: [Player] = []
    @Published var todayGame: TodayGameData?
    @Published var myPrediction: LineupPrediction?
    @Published var myStats: LineupStats?
    @Published var isLoading = false
    @Published var errorMessage: String?

    private init() {}

    // MARK: - Countdown Helper

    /// 라인업 예측 마감 여부 확인
    func isDeadlinePassed() -> Bool {
        guard let deadline = todayGame?.game?.deadline else {
            return true
        }

        // ISO8601 파싱 (fractionalSeconds 포함/미포함 모두 지원)
        let isoFormatter = ISO8601DateFormatter()
        isoFormatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        var deadlineDate = isoFormatter.date(from: deadline)

        // fractionalSeconds 없는 경우도 시도
        if deadlineDate == nil {
            isoFormatter.formatOptions = [.withInternetDateTime]
            deadlineDate = isoFormatter.date(from: deadline)
        }

        guard let deadlineDate = deadlineDate else {
            return true
        }

        let now = Date()
        let timeInterval = deadlineDate.timeIntervalSince(now)

        return timeInterval <= 0
    }

    /// 라인업 예측 마감까지 남은 카운트다운 텍스트 ("HH:MM:SS" 형식)
    func lineupCountdownText() -> String {
        guard let deadline = todayGame?.game?.deadline else {
            return "00:00:00"
        }

        // ISO8601 파싱 (fractionalSeconds 포함/미포함 모두 지원)
        let isoFormatter = ISO8601DateFormatter()
        isoFormatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        var deadlineDate = isoFormatter.date(from: deadline)

        // fractionalSeconds 없는 경우도 시도
        if deadlineDate == nil {
            isoFormatter.formatOptions = [.withInternetDateTime]
            deadlineDate = isoFormatter.date(from: deadline)
        }

        guard let deadlineDate = deadlineDate else {
            return "00:00:00"
        }

        let now = Date()
        let timeInterval = deadlineDate.timeIntervalSince(now)

        if timeInterval <= 0 {
            return "00:00:00"
        }

        let hours = Int(timeInterval) / 3600
        let minutes = (Int(timeInterval) % 3600) / 60
        let seconds = Int(timeInterval) % 60

        return String(format: "%02d:%02d:%02d", hours, minutes, seconds)
    }

    // MARK: - Players

    /// 전체 선수 목록 조회
    func fetchPlayers() async {
        guard let url = APIConfig.Endpoint.lineupPlayers.url else {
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
                let playersResponse = try JSONDecoder().decode(PlayersResponse.self, from: data)
                self.players = playersResponse.data.players
            } else {
            }
        } catch {
        }
    }

    /// 투수 목록 조회
    func fetchPitchers() async {
        guard let url = APIConfig.Endpoint.lineupPitchers.url else {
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
                let pitchersResponse = try JSONDecoder().decode(PitchersResponse.self, from: data)
                self.pitchers = pitchersResponse.data.pitchers
            } else {
            }
        } catch {
        }
    }

    /// 타자 목록 조회
    func fetchBatters() async {
        guard let url = APIConfig.Endpoint.lineupBatters.url else {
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
                let battersResponse = try JSONDecoder().decode(BattersResponse.self, from: data)
                self.batters = battersResponse.data.batters
            } else {
            }
        } catch {
        }
    }

    // MARK: - Games

    /// 오늘의 경기 조회
    func fetchTodayGame() async {
        guard let url = APIConfig.Endpoint.lineupTodayGame.url else {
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
                let todayGameResponse = try JSONDecoder().decode(TodayGameResponse.self, from: data)
                self.todayGame = todayGameResponse.data
            } else {
            }
        } catch {
        }
    }

    // MARK: - Prediction

    /// 라인업 예측 제출
    func submitPrediction(gameDate: String, pitcherId: Int, batters: [Int]) async -> SubmitPredictionResponse? {
        guard let url = APIConfig.Endpoint.lineupSubmit.url else {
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

            let submission = LineupPredictionSubmit(
                gameDate: gameDate,
                pitcherId: pitcherId,
                batters: batters
            )

            let jsonData = try JSONEncoder().encode(submission)
            request.httpBody = jsonData

            let (data, response) = try await URLSession.shared.data(for: request)

            guard let httpResponse = response as? HTTPURLResponse else {
                return nil
            }

            let submitResponse = try JSONDecoder().decode(SubmitPredictionResponse.self, from: data)

            if httpResponse.statusCode == 201 {

                // 제출 후 내 예측 다시 불러오기
                await fetchMyPrediction(gameDate: gameDate)

                return submitResponse
            } else {
                if let error = submitResponse.error {
                    errorMessage = error.message
                }
                return submitResponse
            }
        } catch {
            errorMessage = "예측 제출 중 오류가 발생했습니다"
            return nil
        }
    }

    /// 내 예측 조회
    func fetchMyPrediction(gameDate: String) async {
        guard let url = APIConfig.Endpoint.lineupMyPrediction(gameDate: gameDate).url else {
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
                let myPredictionResponse = try JSONDecoder().decode(MyPredictionResponse.self, from: data)
                self.myPrediction = myPredictionResponse.data.prediction
            } else {
                self.myPrediction = nil
            }
        } catch {
            self.myPrediction = nil
        }
    }

    /// 내 통계 조회
    func fetchMyStats() async {
        guard let url = APIConfig.Endpoint.lineupMyStats.url else {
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
                let myStatsResponse = try JSONDecoder().decode(MyStatsResponse.self, from: data)
                self.myStats = myStatsResponse.data.stats
            } else {
            }
        } catch {
        }
    }
}
