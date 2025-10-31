import Foundation

// MARK: - Models

struct BattleStartResponse: Codable {
    let success: Bool
    let data: BattleStartData?
    let error: String?
}

struct BattleStartData: Codable {
    let battleId: String
    let playerCard: BattleCard
    let aiCardHidden: Bool
    let currentPoints: Int
    let streak: Int?
    let streakBonus: Int?
    let maxBet: Int?
    let consecutiveWins: Int?
    let streakBonusInfo: StreakBonusInfo?
    let activeBonuses: [String]?
    let bonusInfo: BonusInfo?

    enum CodingKeys: String, CodingKey {
        case battleId = "battle_id"
        case playerCard = "player_card"
        case aiCardHidden = "ai_card_hidden"
        case currentPoints = "current_points"
        case streak
        case streakBonus = "streak_bonus"
        case maxBet = "max_bet"
        case consecutiveWins
        case streakBonusInfo = "streakBonus"
        case activeBonuses
        case bonusInfo
    }
}

struct StreakBonusInfo: Codable {
    let level: Int
    let percent: Int
    let message: String
}

struct BonusInfo: Codable {
    let hasComeback: Bool?
    let hasFirstGame: Bool?
    let hasLevelUp: Bool?
    let hasTimeEvent: Bool?
}

struct BattleCard: Codable {
    let cardId: String
    let rarity: String
    let power: Int

    enum CodingKeys: String, CodingKey {
        case cardId = "card_id"
        case rarity
        case power
    }
}

struct BattlePredictResponse: Codable {
    let success: Bool
    let data: BattleResult
}

struct BattleResult: Codable {
    let result: String // "win" or "lose"
    let aiCard: BattleCard
    let reward: Int?
    let lost: Int?
    let newPoints: Int
    let streak: Int?
    let message: String
    let bonusDetails: BonusDetails?

    enum CodingKeys: String, CodingKey {
        case result
        case aiCard = "ai_card"
        case reward
        case lost
        case newPoints = "new_points"
        case streak
        case message
        case bonusDetails
    }
}

struct BonusDetails: Codable {
    let baseReward: Double
    let levelPenalty: String
    let streakBonus: Int
    let streakMessage: String?
    let multiplierBonus: Int
    let totalReward: Int
    let messages: [String]
    let finalMultiplier: String
}

struct BattleHistoryResponse: Codable {
    let success: Bool
    let data: BattleHistoryData
}

struct BattleHistoryData: Codable {
    let totalGames: Int
    let wins: Int
    let losses: Int
    let winRate: Double
    let totalWon: Int
    let totalLost: Int
    let netProfit: Int
    let recentBattles: [BattleHistoryItem]

    enum CodingKeys: String, CodingKey {
        case totalGames = "total_games"
        case wins
        case losses
        case winRate = "win_rate"
        case totalWon = "total_won"
        case totalLost = "total_lost"
        case netProfit = "net_profit"
        case recentBattles = "recent_battles"
    }
}

struct BattleHistoryItem: Codable, Identifiable {
    let id: String
    let result: String
    let bet: Int
    let reward: Int?
    let createdAt: String

    enum CodingKeys: String, CodingKey {
        case id = "battle_id"
        case result
        case bet
        case reward
        case createdAt = "created_at"
    }
}

struct FreeGamesResponse: Codable {
    let success: Bool
    let data: FreeGamesData
}

struct FreeGamesData: Codable {
    let remaining: Int
    let total: Int
}

struct StreakResponse: Codable {
    let success: Bool
    let data: StreakData
}

struct StreakData: Codable {
    let currentStreak: Int
    let bonusActive: Bool
    let bonusPercent: Int

    enum CodingKeys: String, CodingKey {
        case currentStreak = "current_streak"
        case bonusActive = "bonus_active"
        case bonusPercent = "bonus_percent"
    }
}

struct DailyLimitResponse: Codable {
    let success: Bool
    let data: DailyLimitData
}

struct DailyLimitData: Codable {
    let remaining: Int
    let used: Int
    let limit: Int
}

// MARK: - Battle Service

@MainActor
class BattleService: ObservableObject {
    static let shared = BattleService()

    @Published var isLoading = false
    @Published var errorMessage: String?
    @Published var currentBattle: BattleStartData?
    @Published var battleResult: BattleResult?
    @Published var history: BattleHistoryData?
    @Published var freeGames: FreeGamesData?
    @Published var streak: StreakData?
    @Published var dailyLimit: DailyLimitData?

    private init() {}

    // MARK: - Start Battle

    func startBattle(cardId: String, betPoints: Int, difficulty: String = "normal", isFreeGame: Bool = false) async -> BattleStartData? {
        guard let token = KeychainManager.shared.getAccessToken() else {
            errorMessage = "로그인이 필요합니다"
            return nil
        }

        guard let url = APIConfig.Endpoint.battleStart.url else {
            errorMessage = "잘못된 URL입니다"
            return nil
        }

        isLoading = true

        do {
            var request = URLRequest(url: url)
            request.httpMethod = "POST"
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")

            let body: [String: Any] = [
                "card_id": cardId,
                "bet_points": betPoints,
                "difficulty": difficulty,
                "is_free_game": isFreeGame
            ]

            request.httpBody = try JSONSerialization.data(withJSONObject: body)

            let (data, response) = try await URLSession.shared.data(for: request)

            guard let httpResponse = response as? HTTPURLResponse else {
                errorMessage = "잘못된 응답입니다"
                isLoading = false
                return nil
            }

            // 성공/실패 관계없이 디코딩 시도
            let battleResponse = try JSONDecoder().decode(BattleStartResponse.self, from: data)

            if battleResponse.success, let data = battleResponse.data {
                currentBattle = data
                isLoading = false
                return data
            } else {
                // 실패 응답
                errorMessage = battleResponse.error ?? "배틀 시작 실패"
                isLoading = false
                return nil
            }

        } catch {
            errorMessage = "배틀 시작 실패: \(error.localizedDescription)"
            isLoading = false
            return nil
        }
    }

    // MARK: - Predict

    func predict(battleId: String, prediction: String) async -> BattleResult? {
        guard let token = KeychainManager.shared.getAccessToken() else {
            errorMessage = "로그인이 필요합니다"
            return nil
        }

        guard let url = APIConfig.Endpoint.battlePredict.url else {
            errorMessage = "잘못된 URL입니다"
            return nil
        }

        isLoading = true

        do {
            var request = URLRequest(url: url)
            request.httpMethod = "POST"
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")

            let body: [String: Any] = [
                "battle_id": battleId,
                "prediction": prediction
            ]

            request.httpBody = try JSONSerialization.data(withJSONObject: body)

            let (data, response) = try await URLSession.shared.data(for: request)

            guard let httpResponse = response as? HTTPURLResponse else {
                errorMessage = "잘못된 응답입니다"
                isLoading = false
                return nil
            }

            if httpResponse.statusCode == 200 {
                let predictResponse = try JSONDecoder().decode(BattlePredictResponse.self, from: data)
                battleResult = predictResponse.data

                // 포인트 정보 새로고침
                await PointsService.shared.fetchUserPoints()

                // 결과에 따라 효과음 재생
                if predictResponse.data.result == "win" {
                    AudioManager.shared.playAchievementSound()
                    if let reward = predictResponse.data.reward {
                        ToastManager.shared.showPoints(reward)
                    }
                } else {
                    AudioManager.shared.playFailedSound()
                }

                isLoading = false
                return predictResponse.data
            } else {
                let errorData = try? JSONDecoder().decode([String: String].self, from: data)
                errorMessage = errorData?["error"] ?? "예측 실패"
                isLoading = false
                return nil
            }

        } catch {
            errorMessage = "예측 실패: \(error.localizedDescription)"
            isLoading = false
            return nil
        }
    }

    // MARK: - Fetch History

    func fetchHistory() async {
        guard let token = KeychainManager.shared.getAccessToken() else {
            errorMessage = "로그인이 필요합니다"
            return
        }

        guard let url = APIConfig.Endpoint.battleHistory.url else {
            return
        }

        do {
            var request = URLRequest(url: url)
            request.httpMethod = "GET"
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")

            let (data, _) = try await URLSession.shared.data(for: request)

            let historyResponse = try JSONDecoder().decode(BattleHistoryResponse.self, from: data)
            history = historyResponse.data

        } catch {
        }
    }

    // MARK: - Fetch Free Games

    func fetchFreeGames() async {
        guard let token = KeychainManager.shared.getAccessToken() else {
            return
        }

        guard let url = APIConfig.Endpoint.battleFreeGames.url else {
            return
        }

        do {
            var request = URLRequest(url: url)
            request.httpMethod = "GET"
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")

            let (data, _) = try await URLSession.shared.data(for: request)

            let freeGamesResponse = try JSONDecoder().decode(FreeGamesResponse.self, from: data)
            freeGames = freeGamesResponse.data

        } catch {
        }
    }

    // MARK: - Fetch Streak

    func fetchStreak() async {
        guard let token = KeychainManager.shared.getAccessToken() else {
            return
        }

        guard let url = APIConfig.Endpoint.battleStreak.url else {
            return
        }

        do {
            var request = URLRequest(url: url)
            request.httpMethod = "GET"
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")

            let (data, _) = try await URLSession.shared.data(for: request)

            let streakResponse = try JSONDecoder().decode(StreakResponse.self, from: data)
            streak = streakResponse.data

        } catch {
        }
    }

    // MARK: - Fetch Daily Limit

    func fetchDailyLimit() async {
        guard let token = KeychainManager.shared.getAccessToken() else {
            return
        }

        guard let url = APIConfig.Endpoint.battleDailyLimit.url else {
            return
        }

        do {
            var request = URLRequest(url: url)
            request.httpMethod = "GET"
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")

            let (data, _) = try await URLSession.shared.data(for: request)

            let limitResponse = try JSONDecoder().decode(DailyLimitResponse.self, from: data)
            dailyLimit = limitResponse.data

        } catch {
        }
    }

    // MARK: - Reset Battle

    func resetBattle() {
        currentBattle = nil
        battleResult = nil
    }

    // MARK: - 데이터 초기화
    func clearAllData() {
        currentBattle = nil
        battleResult = nil
        history = nil
        freeGames = nil
        streak = nil
        dailyLimit = nil
        errorMessage = nil
    }
}
