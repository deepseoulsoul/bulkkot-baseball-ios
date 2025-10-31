import Foundation

// MARK: - Player Models

struct MvpPlayer: Codable, Identifiable, Equatable, Hashable {
    let id: Int
    let name: String
    let position: String  // "pitcher", "catcher", "infielder", "outfielder"

    var displayPosition: String {
        switch position {
        case "pitcher": return "투수"
        case "catcher": return "포수"
        case "infielder": return "내야수"
        case "outfielder": return "외야수"
        default: return position
        }
    }
}

// MARK: - Game Models

struct MvpGame: Codable, Identifiable, Equatable {
    let id: Int
    let date: String  // "2025-10-21"
    let opponent: String
    let gameTime: String  // "18:00:00"
    let voteStartTime: String  // ISO 8601
    let voteEndTime: String    // ISO 8601
    let lineup: [MvpPlayer]
    let canVote: Bool
    let hasStarted: Bool
    let hasEnded: Bool
    let isClosed: Bool
    let totalVotes: Int

    var cleanOpponent: String {
        // "vs 서울 선더스" -> "서울 선더스"
        // "vs " 접두사 제거
        if opponent.hasPrefix("vs ") {
            return String(opponent.dropFirst(3))
        }
        return opponent
    }

    var formattedDate: String {
        // "2025-10-21" -> "10월 21일 (화)"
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
        // "18:00:00" -> "18:00"
        let components = gameTime.split(separator: ":")
        if components.count >= 2 {
            return "\(components[0]):\(components[1])"
        }
        return gameTime
    }
}

struct TodayMvpGameResponse: Codable {
    let success: Bool
    let data: TodayMvpGameData
}

struct TodayMvpGameData: Codable, Equatable {
    let hasGame: Bool
    let game: MvpGame?
    let message: String?
}

struct UpcomingMvpGamesResponse: Codable {
    let success: Bool
    let data: UpcomingMvpGamesData
}

struct UpcomingMvpGamesData: Codable {
    let games: [MvpGame]
}

// MARK: - Vote Models

struct VoteSubmit: Codable {
    let gameId: Int
    let playerId: Int
}

struct VoteResponse: Codable {
    let success: Bool
    let data: VoteData?
    let error: APIErrorInfo?
}

struct VoteData: Codable {
    let vote: Vote
    let message: String
}

struct Vote: Codable {
    let gameId: Int
    let playerId: Int
    let playerName: String
    let votedAt: String
    let updatedAt: String
}

struct MyVoteResponse: Codable {
    let success: Bool
    let data: MyVoteData
}

struct MyVoteData: Codable {
    let hasVoted: Bool
    let vote: MyVote?
    let message: String?
}

struct MyVote: Codable {
    let gameId: Int
    let playerId: Int
    let playerName: String
    let position: String
    let votedAt: String
    let updatedAt: String
}

// MARK: - Vote Result Models

struct VoteResultsResponse: Codable {
    let success: Bool
    let data: VoteResultsData
}

struct VoteResultsData: Codable {
    let gameId: Int
    let totalVotes: Int
    let results: [VoteResult]
}

struct VoteResult: Codable, Identifiable {
    let playerId: Int
    let playerName: String
    let position: String
    let voteCount: Int
    let votePercentage: Double

    var id: Int { playerId }
}

// MARK: - History Models

struct MyVoteHistoryResponse: Codable {
    let success: Bool
    let data: MyVoteHistoryData
}

struct MyVoteHistoryData: Codable {
    let history: [VoteHistory]
}

struct VoteHistory: Codable, Identifiable {
    let gameId: Int
    let gameDate: String
    let opponent: String
    let playerId: Int
    let playerName: String
    let position: String
    let votedAt: String
    let updatedAt: String
    let isClosed: Bool

    var id: Int { gameId }
}

// MARK: - Leaderboard Models

struct MvpLeaderboardResponse: Codable {
    let success: Bool
    let data: MvpLeaderboardData
}

struct MvpLeaderboardData: Codable {
    let leaderboard: [MvpLeaderboardEntry]
}

struct MvpLeaderboardEntry: Codable, Identifiable {
    let rank: Int
    let playerId: Int
    let playerName: String
    let position: String
    let mvpCount: Int

    var id: Int { playerId }
}
