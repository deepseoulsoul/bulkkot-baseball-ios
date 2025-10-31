import SwiftUI

/// UI 상수 및 공통 스타일
enum UIConstants {
    // MARK: - 레어리티 관련
    enum Rarity {
        case platinum
        case gold
        case silver
        case bronze
        case unknown

        /// 문자열에서 레어리티 생성
        init(from string: String) {
            switch string.uppercased() {
            case "PLATINUM", "P":
                self = .platinum
            case "GOLD", "G":
                self = .gold
            case "SILVER", "S":
                self = .silver
            case "BRONZE", "B":
                self = .bronze
            default:
                self = .unknown
            }
        }

        /// 레어리티별 색상
        var color: Color {
            switch self {
            case .platinum:
                return Color(red: 0.7, green: 0.9, blue: 1.0)
            case .gold:
                return Color(red: 1.0, green: 0.84, blue: 0.0)
            case .silver:
                return Color(red: 0.75, green: 0.75, blue: 0.75)
            case .bronze:
                return Color(red: 0.8, green: 0.5, blue: 0.2)
            case .unknown:
                return Color.white
            }
        }

        /// 레어리티별 우선순위 (낮을수록 높은 등급)
        var priority: Int {
            switch self {
            case .platinum: return 0
            case .gold: return 1
            case .silver: return 2
            case .bronze: return 3
            case .unknown: return 4
            }
        }

        /// 레어리티 이름
        var displayName: String {
            switch self {
            case .platinum: return "PLATINUM"
            case .gold: return "GOLD"
            case .silver: return "SILVER"
            case .bronze: return "BRONZE"
            case .unknown: return "UNKNOWN"
            }
        }

        /// 레어리티 코드
        var code: String {
            switch self {
            case .platinum: return "P"
            case .gold: return "G"
            case .silver: return "S"
            case .bronze: return "B"
            case .unknown: return ""
            }
        }
    }

    // MARK: - 게임 상수
    enum Game {
        /// 햅틱 패턴 (지연시간, 강도)
        static let hapticPattern: [(delay: Double, intensity: CGFloat)] = [
            (0.8, 1.0),
            (0.05, 0.9),
            (0.08, 0.7),
            (0.06, 0.95),
            (0.12, 0.8),
            (0.07, 0.6),
            (0.09, 0.75),
            (0.11, 0.5),
            (0.1, 0.4),
            (0.08, 0.65),
            (0.12, 0.45),
            (0.1, 0.3),
            (0.09, 0.2)
        ]
    }

    // MARK: - 캐싱 상수
    enum Cache {
        static let videoFetchInterval: TimeInterval = 300 // 5분
        static let imageCacheLimit = 100 // 100개
        static let imageCacheSizeLimit = 100 * 1024 * 1024 // 100MB
    }
}

// MARK: - Convenience Extensions
extension Color {
    /// 레어리티 색상 가져오기
    static func rarity(_ rarityString: String) -> Color {
        return UIConstants.Rarity(from: rarityString).color
    }
}
