import Foundation

// MARK: - Models
struct UserCardPacks: Codable {
    let success: Bool
    let cardPacks: Int
    let totalEarned: Int
    let recentHistory: [CardPackHistoryItem]?

    enum CodingKeys: String, CodingKey {
        case success
        case cardPacks = "tickets"
        case totalEarned
        case recentHistory
    }
}

struct CardPackHistoryItem: Codable {
    let type: String
    let amount: Int
    let source: String
    let description: String?
    let createdAt: String
}

struct UserCollection: Codable {
    let success: Bool
    let totalCards: Int
    let uniqueCards: Int
    let cards: [UserCard]
}

struct UserCard: Codable {
    let cardId: String
    let name: String
    let position: String
    let quantity: Int
    let firstObtainedAt: String
    let lastObtainedAt: String
    let imageUrl: String?
    let videoUrl: String?
    let collectionId: String?
    let starRating: Int? // 0 for non-PLATINUM, 1-3 for PLATINUM
    let rarity: String?
}

struct CardInstance: Codable {
    let instanceId: String
    let cardId: String
    let rarity: String
    let obtainedAt: String
    let starRating: Int? // 0 for non-PLATINUM, 1-3 for PLATINUM
}

struct CollectionStats: Codable {
    let success: Bool
    let stats: CollectionStatsData
}

struct CollectionStatsData: Codable {
    let totalCards: Int
    let uniqueCards: Int
    let uniquePlayers: Int?
    let completionRate: Double
    let totalAvailableCards: Int
    let totalAvailablePlayers: Int?
    let recentlyObtained: [RecentCard]?
}

struct RecentCard: Codable {
    let cardId: String
    let obtainedAt: String
}

struct GamePlayResponse: Codable {
    let success: Bool
    let result: GameResult?       // 단일 카드 (하위 호환성)
    let results: [GameResult]?    // 다중 카드 배열 (신규)
    let remainingCardPacks: Int
    let collection: CollectionSummary

    enum CodingKeys: String, CodingKey {
        case success
        case result
        case results
        case remainingCardPacks = "remainingTickets"
        case collection
    }

    // 헬퍼: 모든 결과를 배열로 반환 (하위 호환성)
    var allResults: [GameResult] {
        if let results = results {
            return results
        } else if let result = result {
            return [result]
        }
        return []
    }
}

struct GameResult: Codable {
    let cardId: String
    let instanceId: String
    let rarity: String
    let isNew: Bool
    let quantity: Int
    let specialVideoUrl: String?  // 플래티넘 최초 획득 시 특별 영상 URL
    let starRating: Int? // 0 for non-PLATINUM, 1-3 for PLATINUM
    let isSpecial: Bool?  // 스페셜 카드 여부
    let specialCard: SpecialCardInfo?  // 스페셜 카드 정보
}

// MARK: - Special Card Models
struct SpecialCardInfo: Codable {
    let serialNumber: Int  // 시리얼 번호 (예: 3/1000)
    let maxSupply: Int  // 최대 발행량
    let remainingSupply: Int  // 남은 재고
    let sponsorName: String  // 스폰서명 (예: "카카오페이증권")
    let message: String?  // 안내 메시지
    let eventForm: SpecialCardEventForm?  // 이벤트 폼
}

struct SpecialCardEventForm: Codable {
    let formId: String?
    let title: String?
    let description: String?
    let fields: [EventFormField]?
}

struct EventFormField: Codable {
    let name: String
    let label: String
    let type: String
    let required: Bool?
}

struct CollectionSummary: Codable {
    let totalCards: Int
    let uniqueCards: Int
}

struct RarityStats: Codable {
    let success: Bool
    let byRarity: [String: RarityCount]
}

struct RarityCount: Codable {
    let count: Int
    let total: Int
}

// MARK: - Collection Models
struct CollectionsResponse: Codable {
    let success: Bool
    let collections: [CardCollection]
}

struct CardCollection: Codable {
    let id: String
    let nameKo: String
    let nameEn: String?
    let season: String?
    let releaseDate: String?
    let description: String?
    let totalCards: Int?
    let isActive: Bool?
    let order: Int?
}

// MARK: - Card Pack Service
class CardPackService: ObservableObject {
    static let shared = CardPackService()

    @Published var cardPacks: Int = 0
    @Published var totalEarned: Int = 0
    @Published var userCollection: UserCollection?
    @Published var collectionStats: CollectionStats?
    @Published var rarityStats: RarityStats?
    @Published var collections: [CardCollection] = []
    @Published var isLoading = false
    @Published var errorMessage: String?
    @Published var isProcessing = false  // 중복 요청 방지

    private var hasShownCollectionComplete = false  // 100% 달성 토스트 표시 여부

    private init() {
        // UserDefaults에서 초기값 로드
        hasShownCollectionComplete = UserDefaults.standard.bool(forKey: "hasShownCollectionComplete")
    }

    // MARK: - 카드팩 조회
    func fetchCardPacks() async {
        guard let token = KeychainManager.shared.getAccessToken() else {
            print("❌ [CardPacks] No token found")
            await MainActor.run {
                self.errorMessage = "로그인이 필요합니다"
            }
            return
        }

        guard let url = APIConfig.Endpoint.userCardPacks.url else {
            print("❌ [CardPacks] Invalid URL")
            return
        }

        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.cachePolicy = .reloadIgnoringLocalCacheData

        do {
            let (data, response) = try await URLSession.shared.data(for: request)

            guard let httpResponse = response as? HTTPURLResponse else {
                print("❌ [CardPacks] Invalid response")
                await MainActor.run {
                    self.errorMessage = "카드팩 정보를 불러올 수 없습니다"
                }
                return
            }

            guard (200...299).contains(httpResponse.statusCode) else {
                print("❌ [CardPacks] Bad status: \(httpResponse.statusCode)")
                await MainActor.run {
                    self.errorMessage = "카드팩 정보를 불러올 수 없습니다"
                }
                return
            }

            let cardPackData = try JSONDecoder().decode(UserCardPacks.self, from: data)

            await MainActor.run {
                self.cardPacks = cardPackData.cardPacks
                self.totalEarned = cardPackData.totalEarned
            }
        } catch {
            print("❌ [CardPacks] Error: \(error)")
            await MainActor.run {
                self.errorMessage = "카드팩 조회 실패: \(error.localizedDescription)"
            }
        }
    }

    // MARK: - 컬렉션 조회
    func fetchCollection() async {
        guard let token = KeychainManager.shared.getAccessToken() else {
            await MainActor.run {
                self.errorMessage = "로그인이 필요합니다"
            }
            return
        }

        guard let url = APIConfig.Endpoint.userCollection.url else { return }

        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")

        do {
            let (data, response) = try await URLSession.shared.data(for: request)

            guard let httpResponse = response as? HTTPURLResponse,
                  (200...299).contains(httpResponse.statusCode) else {
                await MainActor.run {
                    self.errorMessage = "컬렉션 정보를 불러올 수 없습니다"
                }
                return
            }

            let collection = try JSONDecoder().decode(UserCollection.self, from: data)

            await MainActor.run {
                self.userCollection = collection
            }
        } catch {
            await MainActor.run {
                self.errorMessage = "컬렉션 조회 실패: \(error.localizedDescription)"
            }
        }
    }

    // MARK: - 컬렉션 통계 조회
    func fetchCollectionStats() async {
        guard let token = KeychainManager.shared.getAccessToken() else { return }
        guard let url = APIConfig.Endpoint.userCollectionStats.url else { return }

        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")

        do {
            let (data, _) = try await URLSession.shared.data(for: request)
            let stats = try JSONDecoder().decode(CollectionStats.self, from: data)

            await MainActor.run {
                self.collectionStats = stats
            }
        } catch {
            // Silent fail
        }
    }

    // MARK: - 레어리티별 통계 조회
    func fetchRarityStats() async {
        guard let token = KeychainManager.shared.getAccessToken() else { return }
        guard let url = APIConfig.Endpoint.userCollectionRarity.url else { return }

        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")

        do {
            let (data, _) = try await URLSession.shared.data(for: request)
            let stats = try JSONDecoder().decode(RarityStats.self, from: data)

            await MainActor.run {
                self.rarityStats = stats
            }
        } catch {
            // Silent fail
        }
    }

    // MARK: - 컬렉션 목록 조회
    func fetchCollections() async {
        guard let url = APIConfig.Endpoint.cardCollections.url else { return }

        var request = URLRequest(url: url)
        request.httpMethod = "GET"

        do {
            let (data, _) = try await URLSession.shared.data(for: request)
            let response = try JSONDecoder().decode(CollectionsResponse.self, from: data)

            await MainActor.run {
                // order가 있으면 그것으로, 없으면 이름으로 정렬
                self.collections = response.collections.sorted { c1, c2 in
                    if let o1 = c1.order, let o2 = c2.order {
                        return o1 < o2
                    }
                    return c1.nameKo < c2.nameKo
                }
            }
        } catch {
            // Silent fail
            print("❌ [Collections] Fetch failed: \(error)")
        }
    }

    // MARK: - 게임 플레이
    func playGame(cardPacksToUse: Int = 1) async -> GamePlayResponse? {
        // 중복 요청 방지 - MainActor에서 체크와 설정을 원자적으로 수행
        let shouldProceed = await MainActor.run { () -> Bool in
            guard !isProcessing else { return false }
            isProcessing = true
            return true
        }

        guard shouldProceed else {
            return nil
        }

        guard let token = KeychainManager.shared.getAccessToken() else {
            await MainActor.run {
                self.errorMessage = "로그인이 필요합니다"
                self.isProcessing = false
            }
            return nil
        }

        guard let url = APIConfig.Endpoint.gamePlay.url else {
            await MainActor.run {
                self.isProcessing = false
            }
            return nil
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(UUID().uuidString, forHTTPHeaderField: "X-Request-ID")
        request.timeoutInterval = 10 // 10초 타임아웃

        let body: [String: Any] = ["cardPacksToUse": cardPacksToUse]
        request.httpBody = try? JSONSerialization.data(withJSONObject: body)

        print("📤 [카드 리빌] 요청 시작")
        print("📤 [카드 리빌] URL: \(url.absoluteString)")
        print("📤 [카드 리빌] 카드팩 개수: \(cardPacksToUse)")
        print("📤 [카드 리빌] Token: \(token.prefix(20))...")

        do {
            let (data, response) = try await URLSession.shared.data(for: request)

            guard let httpResponse = response as? HTTPURLResponse else {
                print("❌ [카드 리빌] Invalid HTTP response")
                await MainActor.run {
                    self.errorMessage = "잘못된 응답입니다"
                    self.isProcessing = false
                }
                return nil
            }

            print("📥 [카드 리빌] Response status: \(httpResponse.statusCode)")

            if (200...299).contains(httpResponse.statusCode) {
                let gameResponse = try JSONDecoder().decode(GamePlayResponse.self, from: data)

                print("✅ [카드 리빌] 성공 - \(gameResponse.allResults.count)장 획득")

                await MainActor.run {
                    self.cardPacks = gameResponse.remainingCardPacks
                    self.isProcessing = false
                }

                // 컬렉션 100% 달성 체크 (카드 획득 토스트 이후에 실행되도록 지연)
                Task.detached {
                    // 카드 애니메이션 + 토스트 표시 시간을 고려하여 3초 지연
                    try? await Task.sleep(nanoseconds: 3_000_000_000)
                    await CardPackService.shared.checkAndNotifyCollectionComplete()
                }

                return gameResponse
            } else {
                // 서버 에러 응답 파싱
                if let errorString = String(data: data, encoding: .utf8) {
                    print("❌ [카드 리빌] 에러 응답: \(errorString)")
                }

                if let errorData = try? JSONDecoder().decode([String: String].self, from: data),
                   let errorCode = errorData["error"] {
                    await MainActor.run {
                        switch errorCode {
                        case "INSUFFICIENT_TICKETS":
                            self.errorMessage = "티켓이 부족합니다"
                        case "NO_AVAILABLE_CARDS":
                            self.errorMessage = "사용 가능한 카드가 없습니다"
                        default:
                            self.errorMessage = errorData["message"] ?? "게임 플레이 실패"
                        }
                        self.isProcessing = false
                    }
                } else {
                    await MainActor.run {
                        self.errorMessage = "게임 플레이 실패"
                        self.isProcessing = false
                    }
                }
                return nil
            }
        } catch let error as NSError {
            print("❌ [카드 리빌] 네트워크 에러: \(error)")
            await MainActor.run {
                // 타임아웃 에러는 특별히 처리
                if error.code == NSURLErrorTimedOut {
                    self.errorMessage = "네트워크가 불안정합니다. 카드팩 내역을 확인해주세요."
                } else {
                    self.errorMessage = "네트워크 오류: \(error.localizedDescription)"
                }
                self.isProcessing = false
            }
            return nil
        }
    }

    // MARK: - 데이터 새로고침
    func refreshAll() async {
        await MainActor.run {
            self.isLoading = true
        }

        await fetchCardPacks()
        await fetchCollection()
        await fetchCollectionStats()
        await fetchRarityStats()
        await fetchCollections()

        await MainActor.run {
            self.isLoading = false
        }
    }

    // MARK: - 컬렉션 100% 달성 체크
    func checkAndNotifyCollectionComplete() async {
        // 이미 토스트를 보여줬으면 스킵
        guard !hasShownCollectionComplete else { return }

        // 컬렉션 통계 새로고침
        await fetchCollectionStats()

        // 100% 달성 확인
        if let stats = collectionStats, stats.stats.completionRate >= 100.0 {
            await MainActor.run {
                // 토스트 표시
                ToastManager.shared.showCollectionComplete()

                // 표시 여부 저장
                hasShownCollectionComplete = true
                UserDefaults.standard.set(true, forKey: "hasShownCollectionComplete")
            }
        }
    }

    // MARK: - 데이터 초기화
    func clearAllData() {
        cardPacks = 0
        totalEarned = 0
        userCollection = nil
        collectionStats = nil
        rarityStats = nil
        errorMessage = nil
        hasShownCollectionComplete = false
        UserDefaults.standard.set(false, forKey: "hasShownCollectionComplete")
    }
}
