import Foundation
import SwiftUI

// MARK: - Data Models

struct SynthesisRulesResponse: Codable {
    let success: Bool
    let rules: [SynthesisRule]
}

struct SynthesisRule: Codable {
    let rarity: String
    let requiredCount: Int
    let successRate: Int
    let cost: Int
    let targetRarity: String
    let bonusPoints: Int
    let failureCompensation: FailureCompensation
    let consolationPoints: Int
}

struct FailureCompensation: Codable {
    let perFailure: Int
    let maxBonus: Int
}

struct SynthesisCheckResponse: Codable {
    let success: Bool
    let data: SynthesisCheckData
}

struct SynthesisCheckData: Codable {
    let canSynthesize: Bool
    let currentCount: Int
    let requiredCount: Int
    let successRate: Int
    let failureCompensation: Int
    let cost: Int
    let currentPoints: Int
    let targetRarity: String
    let playerId: String
    let playerName: String
    let currentRarity: String
    let baseSuccessRate: Int
    let consecutiveFails: Int
    // Phase 2: 영구 혜택 관련 필드 (옵셔널)
    let baseCost: Int?
    let costDiscount: Int?
    let permanentRateBonus: Int?
    // 랜덤 합성 관련 필드
    let synthesisType: String?
    let positionRandom: Bool?
    let possiblePlayersCount: Int?
}

struct SynthesisResponse: Codable {
    let success: Bool
    let data: SynthesisResult
}

struct SynthesisResult: Codable {
    let synthesisSuccess: Bool
    let resultCard: ResultCard?
    let returnedCard: ReturnedCard?
    let bonusPoints: Int?
    let consolationPoints: Int?
    let pointsSpent: Int
    let remainingPoints: Int
    let stats: SynthesisStats
    let message: String?
    // 랜덤 합성 관련
    let synthesisType: String?
    let wasJackpot: Bool?
}

struct ResultCard: Codable {
    let cardId: String
    let playerName: String
    let rarity: String
    let imageUrl: String
    let videoUrl: String
    let specialVideoUrl: String?  // 플래티넘 카드 특별 영상 (옵셔널)
    let starRating: Int?  // 플래티넘 카드 별점 (1-3, 옵셔널)
}

struct ReturnedCard: Codable {
    let cardId: String
    let playerName: String
    let rarity: String
    let count: Int
}

struct SynthesisStats: Codable {
    let totalAttempts: Int
    let totalSuccess: Int
    let consecutiveFails: Int
    let nextBonusRate: Int?
}

struct SynthesisHistoryResponse: Codable {
    let success: Bool
    let data: SynthesisHistoryData
}

struct SynthesisHistoryData: Codable {
    let logs: [SynthesisLog]
    let pagination: Pagination
}

struct SynthesisLog: Codable, Identifiable {
    let id: Int
    let playerId: String
    let fromRarity: String
    let toRarity: String
    let success: Bool
    let cost: Int
    let compensationRate: Int
    let createdAt: String

    enum CodingKeys: String, CodingKey {
        case id
        case playerId = "player_id"
        case fromRarity = "from_rarity"
        case toRarity = "to_rarity"
        case success
        case cost
        case compensationRate = "compensation_rate"
        case createdAt = "created_at"
    }
}

// MARK: - Random Synthesis Models

struct RandomProbabilityResponse: Codable {
    let success: Bool
    let data: RandomProbabilityData
}

struct RandomProbabilityData: Codable {
    let rarity: String
    let totalPlayers: Int
    let displayMode: String
    let players: [ProbabilityPlayer]
    let positionRandom: Bool
    let hints: [String]
}

struct ProbabilityPlayer: Codable, Identifiable {
    let playerId: String
    let playerName: String
    let position: String
    let cardId: String?
    let playerCount: Int?
    let actualProbability: Double
    let displayProbability: DisplayProbability
    let isBaseMaterial: Bool?
    let isGrouped: Bool?

    var id: String { playerId }

    // isBaseMaterial이 nil이면 false로 처리
    var baseMaterial: Bool {
        return isBaseMaterial ?? false
    }
}

struct DisplayProbability: Codable {
    let type: String
    let min: Int
    let max: Int
    let label: String
    let tier: String
    let visualRatio: Double
}

// MARK: - Card Synthesis Service

@MainActor
class CardSynthesisService: ObservableObject {
    static let shared = CardSynthesisService()

    @Published var isLoading = false
    @Published var errorMessage: String?
    @Published var synthesisRules: [SynthesisRule] = []

    private init() {
        // 앱 시작 시 합성 규칙 로드
        Task {
            await fetchSynthesisRules()
        }
    }

    // MARK: - Fetch Synthesis Rules

    func fetchSynthesisRules() async {
        guard let url = APIConfig.Endpoint.synthesisRules.url else {
            errorMessage = "잘못된 URL입니다"
            return
        }

        do {
            var request = URLRequest(url: url)
            request.httpMethod = "GET"

            let (data, response) = try await URLSession.shared.data(for: request)

            guard let httpResponse = response as? HTTPURLResponse else {
                errorMessage = "잘못된 응답입니다"
                return
            }

            if httpResponse.statusCode == 200 {
                let rulesResponse = try JSONDecoder().decode(SynthesisRulesResponse.self, from: data)
                self.synthesisRules = rulesResponse.rules
            } else {
                errorMessage = "합성 규칙 로드 실패"
            }

        } catch {
            errorMessage = "합성 규칙 로드 실패: \(error.localizedDescription)"
        }
    }

    // MARK: - Check Synthesis Availability

    func checkSynthesis(playerId: String, rarity: String, synthesisType: String = "normal") async -> SynthesisCheckData? {
        guard let token = KeychainManager.shared.getAccessToken() else {
            errorMessage = "로그인이 필요합니다"
            return nil
        }

        var urlComponents = URLComponents(url: APIConfig.Endpoint.cardSynthesisCheck(playerId: playerId, rarity: rarity).url!, resolvingAgainstBaseURL: false)!
        urlComponents.queryItems = (urlComponents.queryItems ?? []) + [URLQueryItem(name: "synthesis_type", value: synthesisType)]

        guard let url = urlComponents.url else {
            errorMessage = "잘못된 URL입니다"
            return nil
        }

        isLoading = true

        do {
            var request = URLRequest(url: url)
            request.httpMethod = "GET"
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")

            let (data, response) = try await URLSession.shared.data(for: request)

            guard let httpResponse = response as? HTTPURLResponse else {
                errorMessage = "잘못된 응답입니다"
                isLoading = false
                return nil
            }

            if httpResponse.statusCode == 200 {
                let checkResponse = try JSONDecoder().decode(SynthesisCheckResponse.self, from: data)
                isLoading = false
                return checkResponse.data
            } else {
                let errorData = try? JSONDecoder().decode([String: String].self, from: data)
                errorMessage = errorData?["error"] ?? "합성 확인 실패"
                isLoading = false
                return nil
            }

        } catch {
            errorMessage = "합성 확인 실패: \(error.localizedDescription)"
            isLoading = false
            return nil
        }
    }

    // MARK: - Fetch Random Synthesis Probabilities

    func fetchRandomProbabilities(rarity: String) async -> RandomProbabilityData? {
        guard let baseURL = URL(string: APIConfig.apiBaseURL) else {
            errorMessage = "잘못된 URL입니다"
            return nil
        }

        var urlComponents = URLComponents(url: baseURL.appendingPathComponent("/cards/synthesis/random-probabilities"), resolvingAgainstBaseURL: false)!
        urlComponents.queryItems = [
            URLQueryItem(name: "rarity", value: rarity)
        ]

        guard let url = urlComponents.url else {
            errorMessage = "잘못된 URL입니다"
            return nil
        }

        do {
            var request = URLRequest(url: url)
            request.httpMethod = "GET"

            let (data, response) = try await URLSession.shared.data(for: request)

            guard let httpResponse = response as? HTTPURLResponse else {
                print("❌ [SynthesisService] Invalid HTTP response")
                errorMessage = "잘못된 응답입니다"
                return nil
            }

            print("🔍 [SynthesisService] Probability API Status: \(httpResponse.statusCode)")

            if httpResponse.statusCode == 200 {
                // 원본 JSON 출력
                if let jsonString = String(data: data, encoding: .utf8) {
                    print("🔍 [SynthesisService] Raw JSON: \(jsonString.prefix(500))")
                }

                let probabilityResponse = try JSONDecoder().decode(RandomProbabilityResponse.self, from: data)
                print("✅ [SynthesisService] Probability Response - Rarity: \(probabilityResponse.data.rarity), Players: \(probabilityResponse.data.totalPlayers), PositionRandom: \(probabilityResponse.data.positionRandom)")
                return probabilityResponse.data
            } else {
                // 에러 응답 출력
                if let errorString = String(data: data, encoding: .utf8) {
                    print("❌ [SynthesisService] Error response: \(errorString)")
                }
                errorMessage = "확률 조회 실패: HTTP \(httpResponse.statusCode)"
                return nil
            }

        } catch let decodingError as DecodingError {
            print("❌ [SynthesisService] Decoding error: \(decodingError)")
            errorMessage = "확률 조회 실패: 데이터 파싱 오류"
            return nil
        } catch {
            print("❌ [SynthesisService] Network error: \(error.localizedDescription)")
            errorMessage = "확률 조회 실패: \(error.localizedDescription)"
            return nil
        }
    }

    // MARK: - Execute Synthesis

    func executeSynthesis(playerId: String, sourceRarity: String, count: Int, synthesisType: String = "normal") async -> SynthesisResult? {
        guard let token = KeychainManager.shared.getAccessToken() else {
            errorMessage = "로그인이 필요합니다"
            return nil
        }

        guard let url = APIConfig.Endpoint.cardSynthesis.url else {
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
                "player_id": playerId,
                "source_rarity": sourceRarity,
                "count": count,
                "synthesis_type": synthesisType
            ]

            request.httpBody = try JSONSerialization.data(withJSONObject: body)

            let (data, response) = try await URLSession.shared.data(for: request)

            guard let httpResponse = response as? HTTPURLResponse else {
                errorMessage = "잘못된 응답입니다"
                isLoading = false
                return nil
            }

            if httpResponse.statusCode == 200 {
                let synthesisResponse = try JSONDecoder().decode(SynthesisResponse.self, from: data)

                // 포인트 정보 새로고침
                await PointsService.shared.fetchUserPoints()

                // 합성 성공 시 컬렉션 100% 달성 체크 (카드 획득 토스트 이후에 실행되도록 지연)
                if synthesisResponse.data.synthesisSuccess {
                    Task.detached {
                        try? await Task.sleep(nanoseconds: 3_000_000_000)
                        await CardPackService.shared.checkAndNotifyCollectionComplete()
                    }
                }

                isLoading = false
                return synthesisResponse.data

            } else {
                let errorData = try? JSONDecoder().decode([String: String].self, from: data)
                errorMessage = errorData?["error"] ?? "합성 실패"
                isLoading = false
                return nil
            }

        } catch {
            errorMessage = "합성 실패: \(error.localizedDescription)"
            isLoading = false
            return nil
        }
    }

    // MARK: - Fetch Synthesis History

    func fetchHistory(page: Int = 1, limit: Int = 20) async -> SynthesisHistoryData? {
        guard let token = KeychainManager.shared.getAccessToken() else {
            errorMessage = "로그인이 필요합니다"
            return nil
        }

        guard let url = APIConfig.Endpoint.cardSynthesisHistory(page: page, limit: limit).url else {
            errorMessage = "잘못된 URL입니다"
            return nil
        }

        do {
            var request = URLRequest(url: url)
            request.httpMethod = "GET"
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")

            let (data, response) = try await URLSession.shared.data(for: request)

            guard let httpResponse = response as? HTTPURLResponse else {
                errorMessage = "잘못된 응답입니다"
                return nil
            }

            if httpResponse.statusCode == 200 {
                let historyResponse = try JSONDecoder().decode(SynthesisHistoryResponse.self, from: data)
                return historyResponse.data
            } else {
                errorMessage = "히스토리 조회 실패"
                return nil
            }

        } catch {
            errorMessage = "히스토리 조회 실패: \(error.localizedDescription)"
            return nil
        }
    }

    // MARK: - Helper: Rarity Normalization

    private func normalizeRarity(_ rarity: String) -> String {
        let upper = rarity.uppercased()
        switch upper {
        case "BRONZE", "B": return "BRONZE"
        case "SILVER", "S": return "SILVER"
        case "GOLD", "G": return "GOLD"
        case "PLATINUM", "P": return "PLATINUM"
        default: return upper
        }
    }

    // MARK: - Helper: Get Synthesis Rules

    func getSynthesisRules(sourceRarity: String) -> (requiredCount: Int, successRate: Int, cost: Int, targetRarity: String)? {
        // 레어리티 정규화 (BRONZE ↔ B, SILVER ↔ S, GOLD ↔ G, PLATINUM ↔ P)
        let normalizedRarity = normalizeRarity(sourceRarity)

        // 서버에서 로드된 규칙 사용 (정규화된 값으로 검색)
        if let rule = synthesisRules.first(where: { normalizeRarity($0.rarity) == normalizedRarity }) {
            return (
                requiredCount: rule.requiredCount,
                successRate: rule.successRate,
                cost: rule.cost,
                targetRarity: rule.targetRarity
            )
        }

        // 폴백: 서버 규칙을 로드하지 못한 경우 하드코딩된 기본값 사용
        switch normalizedRarity {
        case "BRONZE":
            return (requiredCount: 5, successRate: 50, cost: 50, targetRarity: "SILVER")
        case "SILVER":
            return (requiredCount: 7, successRate: 30, cost: 300, targetRarity: "GOLD")
        case "GOLD":
            return (requiredCount: 3, successRate: 15, cost: 1000, targetRarity: "PLATINUM")
        default:
            return nil
        }
    }

    // MARK: - Helper: Rarity Display Name

    func rarityDisplayName(_ rarity: String) -> String {
        switch rarity {
        case "BRONZE", "B": return "브론즈"
        case "SILVER", "S": return "실버"
        case "GOLD", "G": return "골드"
        case "PLATINUM", "P": return "플래티넘"
        default: return rarity
        }
    }
}
