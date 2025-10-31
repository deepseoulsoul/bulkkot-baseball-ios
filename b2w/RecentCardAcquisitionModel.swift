import Foundation

// MARK: - API Response Models
struct RecentAcquisitionsResponse: Codable {
    let success: Bool
    let data: [RecentCardAcquisition]
}

struct RecentCardAcquisition: Codable, Identifiable, Equatable {
    let cardId: String
    let cardName: String
    let cardImageUrl: String
    let rarity: String
    let acquiredBy: AcquiredByUser
    let acquiredAt: String
    let isOwnedByCurrentUser: Bool

    var id: String { cardId }

    static func == (lhs: RecentCardAcquisition, rhs: RecentCardAcquisition) -> Bool {
        return lhs.cardId == rhs.cardId &&
               lhs.acquiredAt == rhs.acquiredAt &&
               lhs.acquiredBy.userId == rhs.acquiredBy.userId
    }

    // Computed properties
    var rarityEnum: CardRarity {
        CardRarity(rawValue: rarity) ?? .bronze
    }

    var timeAgo: String {
        guard let date = ISO8601DateFormatter().date(from: acquiredAt) else {
            return "방금"
        }

        let now = Date()
        let interval = now.timeIntervalSince(date)

        if interval < 60 {
            return "방금"
        } else if interval < 3600 {
            let minutes = Int(interval / 60)
            return "\(minutes)분 전"
        } else if interval < 86400 {
            let hours = Int(interval / 3600)
            return "\(hours)시간 전"
        } else {
            let days = Int(interval / 86400)
            return "\(days)일 전"
        }
    }
}

struct AcquiredByUser: Codable, Equatable {
    let userId: String
    let username: String
    let displayName: String
}

enum CardRarity: String, Codable {
    case bronze = "BRONZE"
    case silver = "SILVER"
    case gold = "GOLD"
    case platinum = "PLATINUM"

    var displayName: String {
        switch self {
        case .bronze: return "브론즈"
        case .silver: return "실버"
        case .gold: return "골드"
        case .platinum: return "플래티넘"
        }
    }

    var emoji: String {
        switch self {
        case .bronze: return "🥉"
        case .silver: return "🥈"
        case .gold: return "🥇"
        case .platinum: return "⭐️"
        }
    }

    var badgeColor: String {
        switch self {
        case .bronze: return "#CD7F32"
        case .silver: return "#C0C0C0"
        case .gold: return "#FFD700"
        case .platinum: return "#E5E4E2"
        }
    }
}
