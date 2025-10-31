import Foundation

// MARK: - Player Models

struct Player: Codable, Identifiable, Hashable {
    let id: Int
    let name: String
    let position: PlayerPosition?

    enum CodingKeys: String, CodingKey {
        case id, name, position
    }
}

enum PlayerPosition: String, Codable {
    case pitcher = "pitcher"
    case catcher = "catcher"
    case infielder = "infielder"
    case outfielder = "outfielder"
    case dh = "dh"

    var displayName: String {
        switch self {
        case .pitcher: return "투수"
        case .catcher: return "포수"
        case .infielder: return "내야수"
        case .outfielder: return "외야수"
        case .dh: return "DH"
        }
    }
}

enum PlayerGrade: String, Codable {
    case s = "S"
    case a = "A"
    case b = "B"
    case c = "C"
    case rookie = "rookie"

    var displayName: String {
        switch self {
        case .s: return "S"
        case .a: return "A"
        case .b: return "B"
        case .c: return "C"
        case .rookie: return "루키"
        }
    }

    var color: String {
        switch self {
        case .s: return "#FFD700"  // Gold
        case .a: return "#C0C0C0"  // Silver
        case .b: return "#CD7F32"  // Bronze
        case .c: return "#808080"  // Gray
        case .rookie: return "#90EE90"  // Light Green
        }
    }
}

struct PlayersResponse: Codable {
    let success: Bool
    let data: PlayersData
}

struct PlayersData: Codable {
    let players: [Player]
}

struct PitchersResponse: Codable {
    let success: Bool
    let data: PitchersData
}

struct PitchersData: Codable {
    let pitchers: [Player]
}

struct BattersResponse: Codable {
    let success: Bool
    let data: BattersData
}

struct BattersData: Codable {
    let batters: [Player]
}

// MARK: - Game Models

struct BulkkotGame: Codable, Identifiable, Equatable {
    let id: Int
    let date: String
    let opponent: String
    let gameTime: String
    let deadline: String
    let canSubmit: Bool?
    let isCompleted: Bool

    enum CodingKeys: String, CodingKey {
        case id, date, opponent, gameTime, deadline, canSubmit, isCompleted
    }

    var formattedDate: String {
        // "2025-10-20" -> "10월 20일 (월)"
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyy-MM-dd"
        dateFormatter.locale = Locale(identifier: "ko_KR")

        guard let date = dateFormatter.date(from: date) else { return self.date }

        let outputFormatter = DateFormatter()
        outputFormatter.dateFormat = "M월 d일 (E)"
        outputFormatter.locale = Locale(identifier: "ko_KR")

        return outputFormatter.string(from: date)
    }

    var formattedGameTime: String {
        // "19:00:00" -> "19:00"
        let components = gameTime.split(separator: ":")
        if components.count >= 2 {
            return "\(components[0]):\(components[1])"
        }
        return gameTime
    }
}

struct TodayGameResponse: Codable {
    let success: Bool
    let data: TodayGameData
}

struct TodayGameData: Codable, Equatable {
    let hasGame: Bool
    let game: BulkkotGame?
    let message: String?
}

struct UpcomingGamesResponse: Codable {
    let success: Bool
    let data: UpcomingGamesData
}

struct UpcomingGamesData: Codable {
    let games: [BulkkotGame]
}

// MARK: - Lineup Prediction Models

struct LineupPredictionSubmit: Codable {
    let gameDate: String
    let pitcherId: Int
    let batters: [Int]  // 1번~9번 타순 선수 ID
}

struct SubmitPredictionResponse: Codable {
    let success: Bool
    let data: SubmitPredictionData?
    let error: APIErrorInfo?
}

struct SubmitPredictionData: Codable {
    let predictionId: Int
    let communityPostId: Int
    let message: String
}

struct APIErrorInfo: Codable {
    let code: String
    let message: String
}

struct MyPredictionResponse: Codable {
    let success: Bool
    let data: MyPredictionData
}

struct MyPredictionData: Codable {
    let hasPrediction: Bool
    let prediction: LineupPrediction?
    let message: String?
}

struct LineupPrediction: Codable, Identifiable {
    let id: Int
    let gameDate: String
    let pitcher: PredictionPlayer
    let lineup: [LineupBatter]
    let score: Int?
    let accuracy: Double?
    let rewardTier: String?
    let pointsAwarded: Int?
    let ticketsAwarded: Int?
    let isGraded: Bool
    let communityPostId: Int?
    let createdAt: String

    enum CodingKeys: String, CodingKey {
        case id, gameDate, pitcher, lineup, score, accuracy, rewardTier
        case pointsAwarded, ticketsAwarded, isGraded, communityPostId, createdAt
    }
}

struct PredictionPlayer: Codable {
    let id: Int
    let name: String
}

struct LineupBatter: Codable, Identifiable {
    let order: Int
    let id: Int
    let name: String
}

// MARK: - Stats Models

struct MyStatsResponse: Codable {
    let success: Bool
    let data: MyStatsData
}

struct MyStatsData: Codable {
    let stats: LineupStats
}

struct LineupStats: Codable {
    let totalPredictions: Int
    let averageAccuracy: Double
    let perfectCount: Int
    let godshandCount: Int
    let expertCount: Int
    let decentCount: Int
    let participationCount: Int
    let bestScore: Int
    let bestAccuracy: Double
    let totalPointsEarned: Int
    let totalTicketsEarned: Int
    let lastPredictionDate: String?
}

// MARK: - History Models

struct MyHistoryResponse: Codable {
    let success: Bool
    let data: MyHistoryData
}

struct MyHistoryData: Codable {
    let predictions: [HistoryPrediction]
}

struct HistoryPrediction: Codable, Identifiable {
    let id: Int
    let gameDate: String
    let opponent: String
    let pitcher: PredictionPlayer
    let lineup: [LineupBatter]
    let score: Int?
    let accuracy: Double?
    let rewardTier: String?
    let pointsAwarded: Int?
    let ticketsAwarded: Int?
    let isGraded: Bool
    let createdAt: String
}

// MARK: - Leaderboard Models

struct LineupLeaderboardResponse: Codable {
    let success: Bool
    let data: LineupLeaderboardData
}

struct LineupLeaderboardData: Codable {
    let leaderboard: [LineupLeaderboardEntry]
}

struct LineupLeaderboardEntry: Codable, Identifiable {
    let rank: Int
    let userId: String
    let name: String
    let profileImage: String?
    let level: Int
    let totalPredictions: Int
    let averageAccuracy: Double
    let perfectCount: Int
    let godshandCount: Int
    let expertCount: Int

    var id: String { userId }
}
