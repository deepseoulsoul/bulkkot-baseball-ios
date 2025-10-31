import Foundation

/// 카드 ID 변환 유틸리티
/// 새 형식(0101P1) ↔ 구 형식(010101) 변환
enum CardIDMapper {
    // MARK: - 새 형식 → 구 형식 변환
    /// 신 시스템에서는 사용되지 않음 (하위 호환성 유지)
    /// - Parameter newId: 카드 ID (예: "01011")
    /// - Returns: 원본 반환
    @available(*, deprecated, message: "신 시스템에서는 레어리티가 카드 ID에 포함되지 않음")
    static func mapNewToOld(_ newId: String) -> String {
        return newId
    }

    // MARK: - 구 형식 → 새 형식 변환
    /// 신 시스템에서는 사용되지 않음 (하위 호환성 유지)
    /// - Parameters:
    ///   - oldId: 카드 ID (예: "01011")
    ///   - rarity: 레어리티 (무시됨)
    /// - Returns: 원본 반환
    @available(*, deprecated, message: "신 시스템에서는 레어리티가 카드 ID에 포함되지 않음")
    static func mapOldToNew(_ oldId: String, rarity: String) -> String {
        return oldId
    }

    // MARK: - 카드 ID 분석
    /// 카드 ID 구조 분석
    struct CardIDComponents {
        let collectionId: String    // "01"
        let positionCode: String    // "01", "02", "03", "04"
        let rarityCode: String?     // "P", "G", "S", "B" (새 형식만)
        let playerNumber: String    // "1", "2"
        let isNewFormat: Bool
    }

    /// 카드 ID를 컴포넌트로 분해
    static func parseCardID(_ cardId: String) -> CardIDComponents? {
        // 신 시스템: 5-7자리 (CCPPNNN 형식, 레어리티 없음)
        guard cardId.count >= 5 && cardId.count <= 7 else {
            return nil
        }

        let collection = String(cardId.prefix(2))  // CC
        let position = String(cardId.dropFirst(2).prefix(2))  // PP
        let playerNum = String(cardId.dropFirst(4))  // NNN (1-3자리)

        // 신 시스템에는 레어리티 코드 없음
        return CardIDComponents(
            collectionId: collection,
            positionCode: position,
            rarityCode: nil,
            playerNumber: playerNum,
            isNewFormat: true  // 모두 신 형식
        )
    }

    // MARK: - Player Key 생성
    /// 선수 고유 키 생성 (레어리티 제외)
    /// - Parameter cardId: 카드 ID (구/신 형식 모두 가능)
    /// - Returns: 선수 키 (예: "0101_1")
    static func playerKey(from cardId: String) -> String {
        guard let components = parseCardID(cardId) else {
            return cardId
        }

        return "\(components.collectionId)\(components.positionCode)_\(components.playerNumber)"
    }

    /// 두 카드가 같은 선수인지 확인
    static func isSamePlayer(_ cardId1: String, _ cardId2: String) -> Bool {
        return playerKey(from: cardId1) == playerKey(from: cardId2)
    }
}
