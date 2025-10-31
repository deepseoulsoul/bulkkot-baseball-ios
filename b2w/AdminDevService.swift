import Foundation

// MARK: - Models

struct DevStatus: Codable {
    let points: Int
    let experiencePoints: Int
    let level: Int
    let tickets: Int
    let mysteryBoxes: Int
    let ownedCards: Int
    let totalCards: Int
    let completion: String
}

struct ResetResult: Codable {
    let cards: Int
    let mysteryBoxes: Int
    let tickets: Int
    let points: Int
}

struct GrantResult: Codable {
    let totalCards: Int
}

// MARK: - API Responses

private struct DevStatusResponse: Codable {
    let success: Bool
    let data: DevStatus
}

private struct ResetResponse: Codable {
    let success: Bool
    let message: String
    let data: ResetResult
}

private struct GrantResponse: Codable {
    let success: Bool
    let message: String
    let data: GrantResult
}

// MARK: - Admin Dev Service

class AdminDevService: ObservableObject {
    static let shared = AdminDevService()

    @Published var devStatus: DevStatus?
    @Published var isLoading = false
    @Published var errorMessage: String?

    private init() {}

    // MARK: - Fetch Status

    func fetchDevStatus() async throws -> DevStatus {
        guard let url = URL(string: "https://yadug.club/api/admin/dev/status") else {
            throw AdminDevError.invalidURL
        }

        guard let token = KeychainManager.shared.getAccessToken() else {
            throw AdminDevError.unauthorized
        }

        var request = URLRequest(url: url)
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")

        let (data, response) = try await URLSession.shared.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw AdminDevError.invalidResponse
        }

        if httpResponse.statusCode == 403 {
            throw AdminDevError.forbidden
        }

        guard httpResponse.statusCode == 200 else {
            throw AdminDevError.serverError(httpResponse.statusCode)
        }

        let result = try JSONDecoder().decode(DevStatusResponse.self, from: data)

        await MainActor.run {
            self.devStatus = result.data
        }

        return result.data
    }

    // MARK: - Reset and Grant

    func resetAndGrant() async throws -> ResetResult {
        guard let url = URL(string: "https://yadug.club/api/admin/dev/reset-and-grant") else {
            throw AdminDevError.invalidURL
        }

        guard let token = KeychainManager.shared.getAccessToken() else {
            throw AdminDevError.unauthorized
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let (data, response) = try await URLSession.shared.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw AdminDevError.invalidResponse
        }

        if httpResponse.statusCode == 403 {
            throw AdminDevError.forbidden
        }

        guard httpResponse.statusCode == 200 else {
            throw AdminDevError.serverError(httpResponse.statusCode)
        }

        let result = try JSONDecoder().decode(ResetResponse.self, from: data)
        return result.data
    }

    // MARK: - Grant All Cards

    func grantAllCards() async throws -> GrantResult {
        guard let url = URL(string: "https://yadug.club/api/admin/dev/grant-all-cards") else {
            throw AdminDevError.invalidURL
        }

        guard let token = KeychainManager.shared.getAccessToken() else {
            throw AdminDevError.unauthorized
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let (data, response) = try await URLSession.shared.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw AdminDevError.invalidResponse
        }

        if httpResponse.statusCode == 403 {
            throw AdminDevError.forbidden
        }

        guard httpResponse.statusCode == 200 else {
            throw AdminDevError.serverError(httpResponse.statusCode)
        }

        let result = try JSONDecoder().decode(GrantResponse.self, from: data)
        return result.data
    }
}

// MARK: - Admin Dev Error

enum AdminDevError: LocalizedError {
    case invalidURL
    case unauthorized
    case forbidden
    case serverError(Int)
    case networkError
    case invalidResponse

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "잘못된 URL입니다"
        case .unauthorized:
            return "로그인이 필요합니다"
        case .forbidden:
            return "관리자 권한이 필요합니다"
        case .serverError(let code):
            return "서버 오류 (코드: \(code))"
        case .networkError:
            return "네트워크 오류가 발생했습니다"
        case .invalidResponse:
            return "잘못된 응답입니다"
        }
    }
}
