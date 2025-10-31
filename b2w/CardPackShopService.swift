//
//  CardPackShopService.swift
//  b2w
//
//  카드팩 상점 서비스
//

import Foundation

// MARK: - Models

struct CardPackPackage: Codable, Identifiable {
    let id: String
    let name: String
    let type: String  // "VALUE" or "PREMIUM"
    let credits: Int
    let cards: Int
    let guaranteedCard: GuaranteedCard?
    let description: String
}

struct GuaranteedCard: Codable {
    let rarity: String
    let starRating: Int
}

struct CardPackPurchaseRequest: Codable {
    let packageId: String
    let creditsToSpend: Int
}

struct CardPackPurchaseResponse: Codable, Identifiable {
    let success: Bool
    let transaction: TransactionInfo
    let cards: [CardResult]
    let guaranteedCard: CardResult?
    let balance: BalanceInfo
    let summary: SummaryInfo

    var id: String {
        transaction.transactionId
    }
}

struct TransactionInfo: Codable {
    let transactionId: String
    let creditsSpent: Int
    let packageId: String
    let packageName: String
}

struct CardResult: Codable {
    let cardId: String
    let instanceId: String
    let name: String
    let position: String
    let rarity: String
    let starRating: Int
    let imageUrl: String
    let videoUrl: String
    let specialVideoUrl: String?
    let isNew: Bool
    let quantity: Int
    let isPityTriggered: Bool?
    let pityInfo: PityInfo?
    let fallbackOccurred: Bool?
    let fallbackInfo: FallbackInfo?
    let isSpecial: Bool?
    let specialCard: SpecialCardInfo?
    let isGuaranteed: Bool?
    let compensationPoints: Int?
}

struct PityInfo: Codable {
    let totalPulls: Int
    let pullsSincePlatinum: Int
    let softPityProgress: Double
    let hardPityRemaining: Int
}

struct FallbackInfo: Codable {
    let originalRarity: String
    let originalStarRating: Int
    let fallbackRarity: String
    let fallbackStarRating: Int
}

// SpecialCardInfo는 GameTicketService.swift에 정의되어 있음

struct BalanceInfo: Codable {
    let credits: Int
}

struct SummaryInfo: Codable {
    let totalCards: Int
    let newCards: Int
    let rarityDistribution: RarityDistribution
}

struct RarityDistribution: Codable {
    let PLATINUM: Int
    let GOLD: Int
    let SILVER: Int
    let BRONZE: Int
}

// MARK: - Error Types

enum CardPackShopError: LocalizedError {
    case invalidURL
    case unauthorized
    case invalidPackage
    case invalidAmount
    case insufficientCredits(required: Int, current: Int)
    case dailyLimitExceeded(limit: Int, remaining: Int)
    case weeklyLimitExceeded(limit: Int, remaining: Int)
    case rateLimitExceeded
    case transactionFailed
    case noAvailableCards
    case serviceUnavailable
    case networkError
    case invalidResponse
    case serverError(String)

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "잘못된 URL입니다"
        case .unauthorized:
            return "로그인이 필요합니다"
        case .invalidPackage:
            return "존재하지 않는 패키지입니다"
        case .invalidAmount:
            return "크레딧 금액이 일치하지 않습니다"
        case .insufficientCredits(let required, let current):
            return "크레딧이 부족합니다 (필요: \(required)C, 보유: \(current)C)"
        case .dailyLimitExceeded(let limit, let remaining):
            return "일일 벨류팩 구매 한도를 초과했습니다 (오늘 남은 구매 가능: \(remaining)장)"
        case .weeklyLimitExceeded(let limit, let remaining):
            return "주간 벨류팩 구매 한도를 초과했습니다 (이번 주 남은 구매 가능: \(remaining)장)"
        case .rateLimitExceeded:
            return "요청이 너무 많습니다. 잠시 후 다시 시도해주세요"
        case .transactionFailed:
            return "벨류팩 구매 처리 중 오류가 발생했습니다"
        case .noAvailableCards:
            return "현재 사용 가능한 카드가 없습니다"
        case .serviceUnavailable:
            return "일시적으로 서비스를 이용할 수 없습니다"
        case .networkError:
            return "네트워크 오류가 발생했습니다"
        case .invalidResponse:
            return "서버 응답이 올바르지 않습니다"
        case .serverError(let message):
            return message
        }
    }
}

// MARK: - Service

@MainActor
class CardPackShopService: ObservableObject {
    static let shared = CardPackShopService()

    @Published var packages: [CardPackPackage] = []
    @Published var valuePacks: Int = 0  // 벨류팩 개수
    @Published var isLoading = false
    @Published var pendingPurchaseResult: CardPackPurchaseResponse? = nil  // 구매 후 리빌 대기 중인 결과

    private init() {}

    // MARK: - API Methods

    /// 패키지 목록 조회
    func fetchPackages() async throws {
        isLoading = true

        guard let url = URL(string: "\(APIConfig.baseURL)/api/shop/card-packs") else {
            print("❌ [CardPackShop] Invalid URL")
            isLoading = false
            throw CardPackShopError.invalidURL
        }

        guard let token = KeychainManager.shared.getAccessToken() else {
            print("❌ [CardPackShop] No access token")
            isLoading = false
            throw CardPackShopError.unauthorized
        }

        print("📦 [CardPackShop] Fetching packages from: \(url)")

        var request = URLRequest(url: url)
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")

        do {
            let (data, response) = try await URLSession.shared.data(for: request)

            guard let httpResponse = response as? HTTPURLResponse else {
                print("❌ [CardPackShop] Invalid HTTP response")
                isLoading = false
                throw CardPackShopError.invalidResponse
            }

            print("📦 [CardPackShop] Response status: \(httpResponse.statusCode)")

            switch httpResponse.statusCode {
            case 200:
                let decoder = JSONDecoder()
                let result = try decoder.decode(PackagesResponse.self, from: data)
                print("✅ [CardPackShop] Fetched \(result.packages.count) packages")
                await MainActor.run {
                    self.packages = result.packages
                    self.isLoading = false
                }

            case 401:
                print("❌ [CardPackShop] Unauthorized")
                isLoading = false
                throw CardPackShopError.unauthorized

            default:
                if let errorResponse = try? JSONDecoder().decode(CardPackErrorResponse.self, from: data) {
                    print("❌ [CardPackShop] Server error: \(errorResponse.message)")
                    isLoading = false
                    throw CardPackShopError.serverError(errorResponse.message)
                }
                print("❌ [CardPackShop] Unknown error: \(httpResponse.statusCode)")
                isLoading = false
                throw CardPackShopError.invalidResponse
            }
        } catch {
            print("❌ [CardPackShop] Network error: \(error)")
            isLoading = false
            throw error
        }
    }

    /// 벨류팩 구매
    func buyCardPack(packageId: String, creditsToSpend: Int) async throws -> CardPackPurchaseResponse {
        guard let url = URL(string: "\(APIConfig.baseURL)/api/shop/buy-card-pack") else {
            throw CardPackShopError.invalidURL
        }

        guard let token = KeychainManager.shared.getAccessToken() else {
            throw CardPackShopError.unauthorized
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(UUID().uuidString, forHTTPHeaderField: "X-Request-Id")

        let body = CardPackPurchaseRequest(packageId: packageId, creditsToSpend: creditsToSpend)
        request.httpBody = try JSONEncoder().encode(body)

        let (data, response) = try await URLSession.shared.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw CardPackShopError.invalidResponse
        }

        switch httpResponse.statusCode {
        case 200:
            let decoder = JSONDecoder()
            let result = try decoder.decode(CardPackPurchaseResponse.self, from: data)

            // 벨류팩 개수 업데이트 (구매한 팩 개수만큼 증가)
            valuePacks += 1

            return result

        case 400:
            if let errorResponse = try? JSONDecoder().decode(CardPackErrorResponse.self, from: data) {
                switch errorResponse.error {
                case "INVALID_PACKAGE":
                    throw CardPackShopError.invalidPackage
                case "INVALID_AMOUNT":
                    throw CardPackShopError.invalidAmount
                case "INSUFFICIENT_CREDITS":
                    throw CardPackShopError.insufficientCredits(
                        required: errorResponse.required ?? 0,
                        current: errorResponse.current ?? 0
                    )
                default:
                    throw CardPackShopError.serverError(errorResponse.message)
                }
            }
            throw CardPackShopError.invalidResponse

        case 401:
            throw CardPackShopError.unauthorized

        case 429:
            if let errorResponse = try? JSONDecoder().decode(LimitErrorResponse.self, from: data) {
                switch errorResponse.error {
                case "DAILY_LIMIT_EXCEEDED":
                    throw CardPackShopError.dailyLimitExceeded(
                        limit: errorResponse.limit?.daily ?? 0,
                        remaining: errorResponse.limit?.remaining ?? 0
                    )
                case "WEEKLY_LIMIT_EXCEEDED":
                    throw CardPackShopError.weeklyLimitExceeded(
                        limit: errorResponse.limit?.weekly ?? 0,
                        remaining: errorResponse.limit?.remaining ?? 0
                    )
                default:
                    throw CardPackShopError.rateLimitExceeded
                }
            }
            throw CardPackShopError.rateLimitExceeded

        case 500:
            if let errorResponse = try? JSONDecoder().decode(CardPackErrorResponse.self, from: data) {
                switch errorResponse.error {
                case "NO_AVAILABLE_CARDS":
                    throw CardPackShopError.noAvailableCards
                default:
                    throw CardPackShopError.transactionFailed
                }
            }
            throw CardPackShopError.transactionFailed

        case 503:
            throw CardPackShopError.serviceUnavailable

        default:
            throw CardPackShopError.invalidResponse
        }
    }

    /// 벨류팩 개수 조회
    func fetchValuePackCount() async {
        // 벨류팩은 로컬 카운터로 관리 (구매 시 +1, 오픈 시 -1)
        // 향후 별도 API가 생기면 여기서 호출
        // valuePacks는 이미 로컬에서 관리되므로 아무것도 하지 않음
    }
}

// MARK: - Response Models

struct PackagesResponse: Codable {
    let success: Bool
    let packages: [CardPackPackage]
}

struct CardPackErrorResponse: Codable {
    let success: Bool
    let error: String
    let message: String
    let required: Int?
    let current: Int?
}

struct LimitErrorResponse: Codable {
    let success: Bool
    let error: String
    let message: String
    let limit: LimitInfo?
}

struct LimitInfo: Codable {
    let daily: Int?
    let weekly: Int?
    let current: Int
    let remaining: Int
    let requested: Int
}
