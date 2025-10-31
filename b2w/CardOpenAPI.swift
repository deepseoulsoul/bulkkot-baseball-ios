import Foundation

// MARK: - Card Open API Models
struct CardOpenResponse: Codable {
    let success: Bool
    let card: ServerCardInfo?
    let message: String?
}

struct CardDetailResponse: Codable {
    let success: Bool
    let card: ServerCardInfo?
    let message: String?
}

// 서버에서 받는 카드 정보 (id 필드 포함)
struct ServerCardInfo: Codable {
    let id: String
    let name: String
    let position: String
    let rarity: String
    let totalQuantity: Int
    let remainingQuantity: Int

    // 모먼츠 (하이라이트 영상) 정보
    let momentVideoUrl: String?
    let momentInfo: MomentInfo?

    var imageUrl: String {
        "https://yadug.club/cards/\(id).png"
    }
    var videoUrl: String {
        "https://yadug.club/cards/\(id).mp4"
    }
}

// 모먼츠 상세 정보
struct MomentInfo: Codable {
    let type: String           // "홈런", "슈퍼캐치", "완봉승" 등
    let description: String    // "시즌 통산 2000안타 달성 기념 홈런"
    let gameDate: String       // "2015-09-05"
    let opponent: String       // "vs 롯데 자이언츠"
}

// MARK: - Card Open API Service
class CardOpenAPI {
    static let shared = CardOpenAPI()
    private let baseURL = "https://yadug.club"

    private init() {}

    /// 카드팩 열기 (뽑기)
    func openCard(retryCount: Int = 0) async throws -> ServerCardInfo {
        let url = URL(string: "\(baseURL)/cards/open")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.timeoutInterval = 10

        let (data, response) = try await URLSession.shared.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw CardOpenError.invalidResponse
        }

        guard httpResponse.statusCode == 200 else {
            if httpResponse.statusCode == 400 {
                throw CardOpenError.noCardsAvailable
            }
            if httpResponse.statusCode == 429 {
                // Rate limit - 최대 3번까지만 재시도
                if retryCount < 3 {
                    print("⏳ Rate limited, retrying in 2 seconds... (attempt \(retryCount + 1)/3)")
                    try await Task.sleep(nanoseconds: 2_000_000_000)
                    return try await openCard(retryCount: retryCount + 1)
                } else {
                    print("❌ Max retry attempts reached, falling back to local")
                    throw CardOpenError.serverError(statusCode: httpResponse.statusCode)
                }
            }
            throw CardOpenError.serverError(statusCode: httpResponse.statusCode)
        }

        let decoder = JSONDecoder()
        let cardResponse = try decoder.decode(CardOpenResponse.self, from: data)

        guard cardResponse.success, let card = cardResponse.card else {
            throw CardOpenError.invalidData
        }

        return card
    }

    /// 개별 카드 조회
    func getCard(cardId: String) async throws -> ServerCardInfo {
        let url = URL(string: "\(baseURL)/cards/\(cardId)")!

        let (data, response) = try await URLSession.shared.data(from: url)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw CardOpenError.invalidResponse
        }

        guard httpResponse.statusCode == 200 else {
            if httpResponse.statusCode == 404 {
                throw CardOpenError.cardNotFound
            }
            throw CardOpenError.serverError(statusCode: httpResponse.statusCode)
        }

        let decoder = JSONDecoder()
        let cardResponse = try decoder.decode(CardDetailResponse.self, from: data)

        guard cardResponse.success, let card = cardResponse.card else {
            throw CardOpenError.invalidData
        }

        return card
    }
}

// MARK: - Errors
enum CardOpenError: Error, LocalizedError {
    case invalidResponse
    case invalidData
    case noCardsAvailable
    case cardNotFound
    case serverError(statusCode: Int)

    var errorDescription: String? {
        switch self {
        case .invalidResponse:
            return "서버 응답이 유효하지 않습니다"
        case .invalidData:
            return "데이터 형식이 올바르지 않습니다"
        case .noCardsAvailable:
            return "사용 가능한 카드가 없습니다"
        case .cardNotFound:
            return "카드를 찾을 수 없습니다"
        case .serverError(let statusCode):
            return "서버 오류 (코드: \(statusCode))"
        }
    }
}
