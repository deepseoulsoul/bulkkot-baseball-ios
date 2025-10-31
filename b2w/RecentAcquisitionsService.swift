import Foundation

class RecentAcquisitionsService {
    static let shared = RecentAcquisitionsService()
    private let baseURL = "https://yadug.club/api/cards"

    private init() {}

    enum APIError: Error {
        case unauthorized
        case invalidResponse
        case decodingError(Error)
        case networkError(Error)

        var localizedDescription: String {
            switch self {
            case .unauthorized:
                return "인증이 필요합니다"
            case .invalidResponse:
                return "잘못된 응답입니다"
            case .decodingError(let error):
                return "데이터 파싱 실패: \(error.localizedDescription)"
            case .networkError(let error):
                return "네트워크 에러: \(error.localizedDescription)"
            }
        }
    }

    func fetchRecentAcquisitions(limit: Int = 20) async throws -> [RecentCardAcquisition] {
        guard let token = KeychainManager.shared.getAccessToken() else {
            throw APIError.unauthorized
        }

        guard let url = URL(string: "\(baseURL)/recent-acquisitions?limit=\(limit)") else {
            throw APIError.invalidResponse
        }

        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        do {
            let (data, response) = try await URLSession.shared.data(for: request)

            guard let httpResponse = response as? HTTPURLResponse else {
                throw APIError.invalidResponse
            }

            guard httpResponse.statusCode == 200 else {
                if httpResponse.statusCode == 401 {
                    throw APIError.unauthorized
                }
                throw APIError.invalidResponse
            }

            let decoder = JSONDecoder()
            let result = try decoder.decode(RecentAcquisitionsResponse.self, from: data)

            return result.data

        } catch let error as APIError {
            throw error
        } catch let decodingError as DecodingError {
            throw APIError.decodingError(decodingError)
        } catch {
            throw APIError.networkError(error)
        }
    }
}
