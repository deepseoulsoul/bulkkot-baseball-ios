import Foundation
import SwiftUI

@MainActor
class RecentAcquisitionsViewModel: ObservableObject {
    @Published var recentCards: [RecentCardAcquisition] = []
    @Published var isLoading = false
    @Published var errorMessage: String?

    private let service = RecentAcquisitionsService.shared
    private let cooldownInterval: TimeInterval = 0.5  // 0.5초 쿨다운
    private let cacheInterval: TimeInterval = 10.0   // 10초 캐싱

    private var lastRequestTime: Date?
    private var cacheTimestamp: Date?
    private var cachedCards: [RecentCardAcquisition] = []

    func loadRecentCards(forceRefresh: Bool = false) {
        // 쿨다운 체크
        if let lastTime = lastRequestTime,
           Date().timeIntervalSince(lastTime) < cooldownInterval {
            return
        }

        // 캐시 체크
        if !forceRefresh,
           let timestamp = cacheTimestamp,
           Date().timeIntervalSince(timestamp) < cacheInterval,
           !cachedCards.isEmpty {
            recentCards = cachedCards
            return
        }

        Task {
            await fetchCards()
        }
    }

    private func fetchCards() async {
        guard !isLoading else { return }

        isLoading = true
        errorMessage = nil
        lastRequestTime = Date()

        do {
            let cards = try await service.fetchRecentAcquisitions(limit: 10)

            // 디버깅 로그
            print("✅ Fetched \(cards.count) recent cards")
            for (index, card) in cards.enumerated() {
                print("  Card \(index + 1): \(card.cardName)")
                print("    - Rarity: \(card.rarity)")
                print("    - Owned: \(card.isOwnedByCurrentUser)")
                print("    - Acquired by: \(card.acquiredBy.displayName)")
            }

            // 랜덤으로 섞기
            let shuffledCards = cards.shuffled()

            // 캐시 업데이트
            cachedCards = shuffledCards
            cacheTimestamp = Date()
            recentCards = shuffledCards

        } catch let error as RecentAcquisitionsService.APIError {
            errorMessage = error.localizedDescription
            print("❌ API Error: \(error.localizedDescription)")

        } catch {
            errorMessage = "알 수 없는 오류가 발생했습니다"
            print("❌ Unknown Error: \(error)")
        }

        isLoading = false
    }

    func refresh() {
        loadRecentCards(forceRefresh: true)
    }
}
