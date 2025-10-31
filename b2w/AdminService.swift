import Foundation

// MARK: - Models

struct AdminUserSearchResponse: Codable {
    let success: Bool
    let data: AdminUserSearchData
}

struct AdminUserSearchData: Codable {
    let users: [AdminUser]
    let pagination: AdminPagination
}

struct AdminAutocompleteResponse: Codable {
    let success: Bool
    let data: AdminAutocompleteData
}

struct AdminAutocompleteData: Codable {
    let suggestions: [AdminUserSuggestion]
}

struct AdminUserSuggestion: Codable, Identifiable {
    let googleId: String
    let email: String
    let name: String
    let nickname: String?
    let profileImage: String?
    let isSuspended: Bool

    var id: String { googleId }
}

struct AdminUser: Codable, Identifiable {
    let id: Int
    let googleId: String
    let email: String
    let name: String
    let nickname: String?
    let profileImage: String?
    let level: Int
    let points: Int
    let tickets: Int
    let isSuspended: Bool
    let createdAt: String
    let lastLoginAt: String?
}

struct AdminPagination: Codable {
    let currentPage: Int
    let totalPages: Int
    let totalItems: Int
}

struct AdminUserDetailsResponse: Codable {
    let success: Bool
    let data: AdminUserDetails
}

struct AdminUserDetails: Codable {
    let user: AdminUserInfo
    let points: AdminPointsInfo
    let tickets: AdminTicketsInfo
    let collection: AdminCollectionInfo
    let community: AdminCommunityInfo
    let battle: AdminBattleInfo
    let synthesis: AdminSynthesisInfo
    let mysteryBox: AdminMysteryBoxInfo
    let checkin: AdminCheckinInfo
}

struct AdminUserInfo: Codable {
    let id: Int
    let googleId: String
    let email: String
    let name: String
    let nickname: String?
    let profileImage: String?
    let isSuspended: Bool
    let suspendReason: String?
    let createdAt: String
    let lastLoginAt: String?
}

struct AdminPointsInfo: Codable {
    let total: Int
    let experience: Int
    let level: Int
    let levelName: String
    let nextLevel: AdminNextLevelInfo?
}

struct AdminNextLevelInfo: Codable {
    let level: Int
    let name: String
    let requiredPoints: Int
    let pointsToNext: Int
}

struct AdminTicketsInfo: Codable {
    let current: Int
    let totalEarned: Int
}

struct AdminCollectionInfo: Codable {
    let totalCards: Int
    let uniqueCards: Int
    let uniquePlayers: Int?
    let completionRate: Double
    let totalAvailable: Int
}

struct AdminCommunityInfo: Codable {
    let totalPosts: Int
    let totalComments: Int
    let totalLikesReceived: Int
}

struct AdminBattleInfo: Codable {
    let totalBattles: Int
    let wins: Int
    let losses: Int
    let winRate: String
    let totalPointsEarned: Int
    let totalBetPoints: Int

    enum CodingKeys: String, CodingKey {
        case totalBattles, wins, losses, winRate, totalPointsEarned, totalBetPoints
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)

        totalBattles = try container.decode(Int.self, forKey: .totalBattles)

        // wins와 losses는 Int 또는 String으로 올 수 있음
        if let winsInt = try? container.decode(Int.self, forKey: .wins) {
            wins = winsInt
        } else if let winsString = try? container.decode(String.self, forKey: .wins),
                  let winsInt = Int(winsString) {
            wins = winsInt
        } else {
            wins = 0
        }

        if let lossesInt = try? container.decode(Int.self, forKey: .losses) {
            losses = lossesInt
        } else if let lossesString = try? container.decode(String.self, forKey: .losses),
                  let lossesInt = Int(lossesString) {
            losses = lossesInt
        } else {
            losses = 0
        }

        // winRate는 String 또는 Double로 올 수 있음
        if let winRateString = try? container.decode(String.self, forKey: .winRate) {
            winRate = winRateString
        } else if let winRateDouble = try? container.decode(Double.self, forKey: .winRate) {
            winRate = String(format: "%.1f", winRateDouble)
        } else {
            winRate = "0.0"
        }

        totalPointsEarned = try container.decode(Int.self, forKey: .totalPointsEarned)
        totalBetPoints = try container.decode(Int.self, forKey: .totalBetPoints)
    }
}

struct AdminSynthesisInfo: Codable {
    let totalSynthesis: Int
    let successCount: Int
    let successRate: String
    let totalCost: Int

    enum CodingKeys: String, CodingKey {
        case totalSynthesis, successCount, successRate, totalCost
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)

        totalSynthesis = try container.decode(Int.self, forKey: .totalSynthesis)
        successCount = try container.decode(Int.self, forKey: .successCount)
        totalCost = try container.decode(Int.self, forKey: .totalCost)

        // successRate는 String 또는 Double로 올 수 있음
        if let successRateString = try? container.decode(String.self, forKey: .successRate) {
            successRate = successRateString
        } else if let successRateDouble = try? container.decode(Double.self, forKey: .successRate) {
            successRate = String(format: "%.1f", successRateDouble)
        } else {
            successRate = "0.0"
        }
    }
}

struct AdminMysteryBoxInfo: Codable {
    let availableToday: Int
    let totalOpened: Int
    let totalCardsReceived: Int
    let totalPointsReceived: Int
}

struct AdminCheckinInfo: Codable {
    let totalCheckins: Int
    let maxStreak: Int
}

struct AdminActionResponse: Codable {
    let success: Bool
    let data: AdminActionData
}

struct AdminActionData: Codable {
    let message: String
    let amount: Int?
    let card: AdminCardInfo?
    let reason: String?
    let levelUp: AdminLevelUpInfo?
}

struct AdminCardInfo: Codable {
    let cardId: String
    let name: String
    let rarity: String
    let isNew: Bool
    let quantity: Int
}

struct AdminLevelUpInfo: Codable {
    let newLevel: Int
    let levelName: String
}

struct AdminLogsResponse: Codable {
    let success: Bool
    let data: AdminLogsData
}

struct AdminLogsData: Codable {
    let logs: [AdminLog]
    let pagination: AdminPagination
}

struct AdminLog: Codable, Identifiable {
    let id: Int
    let adminEmail: String
    let actionType: String
    let targetUserId: String
    let targetUserName: String
    let details: AdminLogDetails
    let createdAt: String
}

struct AdminLogDetails: Codable {
    let amount: Int?
    let reason: String?
    let cardId: String?
}

// MARK: - Admin Service

@MainActor
class AdminService: ObservableObject {
    static let shared = AdminService()

    @Published var isLoading = false
    @Published var errorMessage: String?

    private init() {}

    // MARK: - Autocomplete Users

    func autocompleteUsers(query: String) async -> [AdminUserSuggestion]? {
        guard let token = KeychainManager.shared.getAccessToken() else {
            errorMessage = "로그인이 필요합니다"
            print("❌ [AdminService] No token found")
            return nil
        }

        // 2글자 미만이면 빈 배열 반환
        guard query.count >= 2 else {
            print("⚠️ [AdminService] Query too short: \(query.count) chars")
            return []
        }

        var urlComponents = URLComponents(string: "\(APIConfig.baseURL)/api/admin/users/autocomplete")!
        urlComponents.queryItems = [
            URLQueryItem(name: "q", value: query)
        ]

        guard let url = urlComponents.url else {
            errorMessage = "잘못된 URL입니다"
            print("❌ [AdminService] Invalid URL")
            return nil
        }

        print("🔍 [AdminService] Autocomplete: \(url.absoluteString)")

        do {
            var request = URLRequest(url: url)
            request.httpMethod = "GET"
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")

            let (data, response) = try await URLSession.shared.data(for: request)

            guard let httpResponse = response as? HTTPURLResponse else {
                errorMessage = "잘못된 응답입니다"
                print("❌ [AdminService] Invalid HTTP response")
                return nil
            }

            print("📡 [AdminService] HTTP Status: \(httpResponse.statusCode)")

            if httpResponse.statusCode == 200 {
                if let jsonString = String(data: data, encoding: .utf8) {
                    print("📦 [AdminService] Autocomplete Response: \(jsonString.prefix(500))")
                }

                let autocompleteResponse = try JSONDecoder().decode(AdminAutocompleteResponse.self, from: data)
                print("✅ [AdminService] Found \(autocompleteResponse.data.suggestions.count) suggestions")
                return autocompleteResponse.data.suggestions
            } else if httpResponse.statusCode == 404 {
                if let errorString = String(data: data, encoding: .utf8) {
                    print("❌ [AdminService] 404 Error: \(errorString)")
                }

                // 404는 엔드포인트가 없거나 검색 결과가 없는 경우
                if let errorJson = try? JSONDecoder().decode([String: String].self, from: data),
                   errorJson["error"] == "User not found" {
                    // 유저를 찾지 못한 경우 - 빈 배열 반환
                    print("ℹ️ [AdminService] No users found matching query")
                    return []
                } else {
                    errorMessage = "자동완성 API를 사용할 수 없습니다. 서버를 확인해주세요."
                    return nil
                }
            } else {
                if let errorString = String(data: data, encoding: .utf8) {
                    print("❌ [AdminService] Error response: \(errorString)")
                }

                let errorData = try? JSONDecoder().decode([String: String].self, from: data)
                errorMessage = errorData?["message"] ?? errorData?["error"] ?? "자동완성 실패"
                return nil
            }

        } catch {
            print("❌ [AdminService] Error: \(error)")
            errorMessage = "자동완성 실패: \(error.localizedDescription)"
            return nil
        }
    }

    // MARK: - Search Users

    func searchUsers(query: String, page: Int = 1, limit: Int = 20) async -> AdminUserSearchData? {
        guard let token = KeychainManager.shared.getAccessToken() else {
            errorMessage = "로그인이 필요합니다"
            print("❌ [AdminService] No token found")
            return nil
        }

        var urlComponents = URLComponents(string: "\(APIConfig.baseURL)/api/admin/users/search")!
        urlComponents.queryItems = [
            URLQueryItem(name: "query", value: query),
            URLQueryItem(name: "page", value: "\(page)"),
            URLQueryItem(name: "limit", value: "\(limit)")
        ]

        guard let url = urlComponents.url else {
            errorMessage = "잘못된 URL입니다"
            print("❌ [AdminService] Invalid URL")
            return nil
        }

        print("🔍 [AdminService] Searching users: \(url.absoluteString)")
        isLoading = true

        do {
            var request = URLRequest(url: url)
            request.httpMethod = "GET"
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")

            let (data, response) = try await URLSession.shared.data(for: request)

            guard let httpResponse = response as? HTTPURLResponse else {
                errorMessage = "잘못된 응답입니다"
                print("❌ [AdminService] Invalid HTTP response")
                isLoading = false
                return nil
            }

            print("📡 [AdminService] HTTP Status: \(httpResponse.statusCode)")

            if httpResponse.statusCode == 200 {
                // Print raw JSON response
                if let jsonString = String(data: data, encoding: .utf8) {
                    print("📦 [AdminService] Response: \(jsonString.prefix(500))")
                }

                let searchResponse = try JSONDecoder().decode(AdminUserSearchResponse.self, from: data)
                print("✅ [AdminService] Found \(searchResponse.data.users.count) users")
                isLoading = false
                return searchResponse.data
            } else {
                // Print error response
                if let errorString = String(data: data, encoding: .utf8) {
                    print("❌ [AdminService] Error response: \(errorString)")
                }

                let errorData = try? JSONDecoder().decode([String: String].self, from: data)
                errorMessage = errorData?["message"] ?? "유저 검색 실패"
                isLoading = false
                return nil
            }

        } catch {
            print("❌ [AdminService] Error: \(error)")
            errorMessage = "유저 검색 실패: \(error.localizedDescription)"
            isLoading = false
            return nil
        }
    }

    // MARK: - Get User Details

    func getUserDetails(googleId: String) async -> AdminUserDetails? {
        guard let token = KeychainManager.shared.getAccessToken() else {
            errorMessage = "로그인이 필요합니다"
            print("❌ [AdminService-Details] No token found")
            return nil
        }

        guard let url = URL(string: "\(APIConfig.baseURL)/api/admin/users/\(googleId)/details") else {
            errorMessage = "잘못된 URL입니다"
            print("❌ [AdminService-Details] Invalid URL")
            return nil
        }

        print("🔍 [AdminService-Details] Loading details: \(url.absoluteString)")
        isLoading = true

        do {
            var request = URLRequest(url: url)
            request.httpMethod = "GET"
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")

            let (data, response) = try await URLSession.shared.data(for: request)

            guard let httpResponse = response as? HTTPURLResponse else {
                errorMessage = "잘못된 응답입니다"
                print("❌ [AdminService-Details] Invalid HTTP response")
                isLoading = false
                return nil
            }

            print("📡 [AdminService-Details] HTTP Status: \(httpResponse.statusCode)")

            if httpResponse.statusCode == 200 {
                if let jsonString = String(data: data, encoding: .utf8) {
                    print("📦 [AdminService-Details] Response: \(jsonString.prefix(300))")
                }

                let detailsResponse = try JSONDecoder().decode(AdminUserDetailsResponse.self, from: data)
                print("✅ [AdminService-Details] Details loaded successfully")
                isLoading = false
                return detailsResponse.data
            } else {
                if let errorString = String(data: data, encoding: .utf8) {
                    print("❌ [AdminService-Details] Error response: \(errorString)")
                }

                let errorData = try? JSONDecoder().decode([String: String].self, from: data)
                errorMessage = errorData?["message"] ?? errorData?["error"] ?? "유저 정보 조회 실패"
                isLoading = false
                return nil
            }

        } catch {
            print("❌ [AdminService-Details] Error: \(error)")
            errorMessage = "유저 정보 조회 실패: \(error.localizedDescription)"
            isLoading = false
            return nil
        }
    }

    // MARK: - Give Mystery Boxes

    func giveMysteryBoxes(googleId: String, amount: Int, reason: String) async -> Bool {
        return await performAction(
            googleId: googleId,
            endpoint: "give-mystery-boxes",
            body: ["amount": amount, "reason": reason]
        )
    }

    // MARK: - Adjust Points

    func adjustPoints(googleId: String, amount: Int, reason: String) async -> Bool {
        return await performAction(
            googleId: googleId,
            endpoint: "adjust-points",
            body: ["amount": amount, "reason": reason]
        )
    }

    // MARK: - Adjust Tickets

    func adjustTickets(googleId: String, amount: Int, reason: String) async -> Bool {
        return await performAction(
            googleId: googleId,
            endpoint: "adjust-tickets",
            body: ["amount": amount, "reason": reason]
        )
    }

    // MARK: - Give Card

    func giveCard(googleId: String, cardId: String, reason: String) async -> Bool {
        return await performAction(
            googleId: googleId,
            endpoint: "give-card",
            body: ["cardId": cardId, "reason": reason]
        )
    }

    // MARK: - Suspend User

    func suspendUser(googleId: String, reason: String) async -> Bool {
        print("🔒 [AdminService-Suspend] Suspending user: \(googleId), reason: \(reason)")
        let result = await performAction(
            googleId: googleId,
            endpoint: "suspend",
            body: ["reason": reason]
        )
        print(result ? "✅ [AdminService-Suspend] Success" : "❌ [AdminService-Suspend] Failed")
        return result
    }

    // MARK: - Unsuspend User

    func unsuspendUser(googleId: String) async -> Bool {
        print("🔓 [AdminService-Unsuspend] Unsuspending user: \(googleId)")

        guard let token = KeychainManager.shared.getAccessToken() else {
            errorMessage = "로그인이 필요합니다"
            print("❌ [AdminService-Unsuspend] No token")
            return false
        }

        guard let url = URL(string: "\(APIConfig.baseURL)/api/admin/users/\(googleId)/unsuspend") else {
            errorMessage = "잘못된 URL입니다"
            print("❌ [AdminService-Unsuspend] Invalid URL")
            return false
        }

        print("🔍 [AdminService-Unsuspend] URL: \(url.absoluteString)")
        isLoading = true

        do {
            var request = URLRequest(url: url)
            request.httpMethod = "POST"
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")

            let (data, response) = try await URLSession.shared.data(for: request)

            guard let httpResponse = response as? HTTPURLResponse else {
                errorMessage = "잘못된 응답입니다"
                print("❌ [AdminService-Unsuspend] Invalid HTTP response")
                isLoading = false
                return false
            }

            print("📡 [AdminService-Unsuspend] HTTP Status: \(httpResponse.statusCode)")

            if httpResponse.statusCode == 200 {
                if let jsonString = String(data: data, encoding: .utf8) {
                    print("📦 [AdminService-Unsuspend] Response: \(jsonString)")
                }
                print("✅ [AdminService-Unsuspend] Success")
                isLoading = false
                return true
            } else {
                if let errorString = String(data: data, encoding: .utf8) {
                    print("❌ [AdminService-Unsuspend] Error response: \(errorString)")
                }
                let errorData = try? JSONDecoder().decode([String: String].self, from: data)
                errorMessage = errorData?["message"] ?? "정지 해제 실패"
                isLoading = false
                return false
            }

        } catch {
            print("❌ [AdminService-Unsuspend] Error: \(error)")
            errorMessage = "정지 해제 실패: \(error.localizedDescription)"
            isLoading = false
            return false
        }
    }

    // MARK: - Get Admin Logs

    func getAdminLogs(page: Int = 1, limit: Int = 50) async -> AdminLogsData? {
        guard let token = KeychainManager.shared.getAccessToken() else {
            errorMessage = "로그인이 필요합니다"
            return nil
        }

        var urlComponents = URLComponents(string: "\(APIConfig.baseURL)/api/admin/users/logs")!
        urlComponents.queryItems = [
            URLQueryItem(name: "page", value: "\(page)"),
            URLQueryItem(name: "limit", value: "\(limit)")
        ]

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
                let logsResponse = try JSONDecoder().decode(AdminLogsResponse.self, from: data)
                isLoading = false
                return logsResponse.data
            } else {
                let errorData = try? JSONDecoder().decode([String: String].self, from: data)
                errorMessage = errorData?["message"] ?? "로그 조회 실패"
                isLoading = false
                return nil
            }

        } catch {
            errorMessage = "로그 조회 실패: \(error.localizedDescription)"
            isLoading = false
            return nil
        }
    }

    // MARK: - Helper: Perform Action

    private func performAction(googleId: String, endpoint: String, body: [String: Any]) async -> Bool {
        guard let token = KeychainManager.shared.getAccessToken() else {
            errorMessage = "로그인이 필요합니다"
            return false
        }

        guard let url = URL(string: "\(APIConfig.baseURL)/api/admin/users/\(googleId)/\(endpoint)") else {
            errorMessage = "잘못된 URL입니다"
            return false
        }

        isLoading = true

        do {
            var request = URLRequest(url: url)
            request.httpMethod = "POST"
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = try JSONSerialization.data(withJSONObject: body)

            let (data, response) = try await URLSession.shared.data(for: request)

            guard let httpResponse = response as? HTTPURLResponse else {
                errorMessage = "잘못된 응답입니다"
                isLoading = false
                return false
            }

            if httpResponse.statusCode == 200 {
                let actionResponse = try JSONDecoder().decode(AdminActionResponse.self, from: data)
                ToastManager.shared.showSuccess(actionResponse.data.message)
                isLoading = false
                return true
            } else {
                let errorData = try? JSONDecoder().decode([String: String].self, from: data)
                errorMessage = errorData?["message"] ?? "작업 실패"
                isLoading = false
                return false
            }

        } catch {
            errorMessage = "작업 실패: \(error.localizedDescription)"
            isLoading = false
            return false
        }
    }
}
