import Foundation

// MARK: - Mystery Box Models

struct MysteryBoxStatusResponse: Codable {
    let success: Bool
    let data: MysteryBoxStatus
}

struct MysteryBoxStatus: Codable {
    var availableBoxes: Int
    let maxStackedBoxes: Int  // 최대 10개
    let nextResetAt: String   // 12시간마다 (05:00, 17:00 KST)
    var totalOpened: Int
    let stats: MysteryBoxStats
}

struct MysteryBoxStats: Codable {
    let totalCardsReceived: Int
    let totalPointsReceived: Int
    let lastOpenedAt: String?
}

// MARK: - Open Box Response

struct MysteryBoxOpenResponse: Codable {
    let success: Bool
    let data: MysteryBoxReward
}

struct MysteryBoxReward: Codable {
    let rewardType: RewardType
    let cards: [MysteryBoxCard]?
    let points: Int?
    let remainingBoxes: Int
    let collection: CollectionSummary?
    let userPoints: UserPointsSummary?

    enum RewardType: String, Codable {
        case CARDS
        case POINTS
    }
}

struct MysteryBoxCard: Codable, Identifiable {
    let cardId: String
    let instanceId: String
    let rarity: String
    let name: String
    let position: String
    let imageUrl: String
    let videoUrl: String
    let isNew: Bool
    let quantity: Int
    let starRating: Int?  // 별 등급 (플래티넘 카드용)
    let isSpecial: Bool?  // 스페셜 카드 여부
    let specialCard: SpecialCardInfo?  // 스페셜 카드 정보

    var id: String { instanceId }

    var rarityEnum: CardRarity {
        CardRarity(rawValue: rarity) ?? .bronze
    }
}

struct UserPointsSummary: Codable {
    let totalPoints: Int
    let currentLevel: Int?
    let levelName: String?
}

// MARK: - History

struct MysteryBoxHistoryResponse: Codable {
    let success: Bool
    let data: MysteryBoxHistoryData
}

struct MysteryBoxHistoryData: Codable {
    let history: [MysteryBoxHistoryItem]
    let pagination: MysteryBoxPagination
}

struct MysteryBoxHistoryItem: Codable, Identifiable {
    let id: Int
    let openedAt: String
    let rewardType: String
    let cardsReceived: Int
    let pointsReceived: Int
    let cards: [MysteryBoxHistoryCard]?

    var formattedDate: String {
        guard let date = ISO8601DateFormatter().date(from: openedAt) else {
            return openedAt
        }

        let formatter = DateFormatter()
        formatter.dateFormat = "MM/dd HH:mm"
        formatter.locale = Locale(identifier: "ko_KR")
        return formatter.string(from: date)
    }
}

struct MysteryBoxHistoryCard: Codable {
    let cardId: String
    let rarity: String
    let name: String
}

struct MysteryBoxPagination: Codable {
    let currentPage: Int
    let totalPages: Int
    let totalItems: Int
    let itemsPerPage: Int
}
