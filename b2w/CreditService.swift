//
//  CreditService.swift
//  b2w
//
//  크레딧 시스템 관리 서비스
//

import Foundation

// MARK: - 크레딧 정보 모델

struct CreditInfo: Codable {
    let success: Bool
    let credits: Int
    let totalEarned: Int
    let totalSpent: Int
    let recentHistory: [CreditHistory]
}

struct CreditHistory: Codable {
    let type: String
    let amount: Int
    let source: String
    let description: String
    let createdAt: String
}

// MARK: - 크레딧 구매 응답

struct CreditPurchaseResponse: Codable {
    let success: Bool
    let transaction: Transaction
    let balance: Balance

    struct Transaction: Codable {
        let transactionId: String
        let pointsSpent: Int
        let creditsReceived: Int
        let bonusCredits: Int
    }

    struct Balance: Codable {
        let credits: Int
        let points: Int
    }
}

// MARK: - 티켓 구매 응답

struct TicketPurchaseResponse: Codable {
    let success: Bool
    let transaction: Transaction
    let balance: Balance

    struct Transaction: Codable {
        let transactionId: String
        let creditsSpent: Int
        let ticketsReceived: Int
    }

    struct Balance: Codable {
        let credits: Int
        let tickets: Int
    }
}

// MARK: - 미스터리박스 구매 응답

struct MysteryBoxPurchaseResponse: Codable {
    let success: Bool
    let transaction: Transaction
    let balance: Balance

    struct Transaction: Codable {
        let transactionId: String
        let creditsSpent: Int
        let mysteryBoxesReceived: Int
    }

    struct Balance: Codable {
        let credits: Int
        let mysteryBoxes: Int
    }
}

// MARK: - 크레딧 서비스

@MainActor
class CreditService: ObservableObject {
    static let shared = CreditService()

    @Published var creditInfo: CreditInfo?
    @Published var isLoading = false
    @Published var errorMessage: String?

    private let baseURL = "https://yadug.club/api"

    private init() {}

    // MARK: - 크레딧 잔액 조회

    func fetchCredits() async {
        guard let token = KeychainManager.shared.getAccessToken() else {
            print("🔴 [CreditService] JWT 토큰이 없습니다")
            return
        }

        isLoading = true
        errorMessage = nil

        do {
            let url = URL(string: "\(baseURL)/user/credits")!
            var request = URLRequest(url: url)
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")

            let (data, response) = try await URLSession.shared.data(for: request)

            guard let httpResponse = response as? HTTPURLResponse else {
                throw NSError(domain: "Invalid response", code: -1)
            }

            if httpResponse.statusCode == 200 {
                let result = try JSONDecoder().decode(CreditInfo.self, from: data)
                self.creditInfo = result
                print("✅ [CreditService] 크레딧 조회 성공: \(result.credits)C")
            } else {
                let errorText = String(data: data, encoding: .utf8) ?? "Unknown error"
                throw NSError(domain: errorText, code: httpResponse.statusCode)
            }
        } catch {
            print("🔴 [CreditService] 크레딧 조회 실패: \(error.localizedDescription)")
            errorMessage = error.localizedDescription
        }

        isLoading = false
    }

    // MARK: - 포인트로 크레딧 구매

    func purchaseCredits(packageId: String, pointsToSpend: Int) async -> Result<CreditPurchaseResponse, Error> {
        guard let token = KeychainManager.shared.getAccessToken() else {
            return .failure(NSError(domain: "JWT 토큰이 없습니다", code: 401))
        }

        do {
            let url = URL(string: "\(baseURL)/shop/purchase-credits")!
            var request = URLRequest(url: url)
            request.httpMethod = "POST"
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.setValue(UUID().uuidString, forHTTPHeaderField: "X-Request-ID")

            let body: [String: Any] = [
                "packageId": packageId,
                "pointsToSpend": pointsToSpend
            ]
            request.httpBody = try JSONSerialization.data(withJSONObject: body)

            let (data, response) = try await URLSession.shared.data(for: request)

            guard let httpResponse = response as? HTTPURLResponse else {
                throw NSError(domain: "Invalid response", code: -1)
            }

            if httpResponse.statusCode == 200 {
                let result = try JSONDecoder().decode(CreditPurchaseResponse.self, from: data)
                print("✅ [CreditService] 크레딧 구매 성공: \(result.transaction.creditsReceived)C")

                // 크레딧 정보 새로고침
                await fetchCredits()

                return .success(result)
            } else {
                let errorText = String(data: data, encoding: .utf8) ?? "Unknown error"
                throw NSError(domain: errorText, code: httpResponse.statusCode)
            }
        } catch {
            print("🔴 [CreditService] 크레딧 구매 실패: \(error.localizedDescription)")
            return .failure(error)
        }
    }

    // MARK: - 크레딧으로 티켓 구매

    func buyTickets(quantity: Int, creditsToSpend: Int) async -> Result<TicketPurchaseResponse, Error> {
        guard let token = KeychainManager.shared.getAccessToken() else {
            return .failure(NSError(domain: "JWT 토큰이 없습니다", code: 401))
        }

        do {
            let url = URL(string: "\(baseURL)/shop/buy-tickets-with-credits")!
            var request = URLRequest(url: url)
            request.httpMethod = "POST"
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.setValue(UUID().uuidString, forHTTPHeaderField: "X-Request-ID")

            let body: [String: Any] = [
                "quantity": quantity,
                "creditsToSpend": creditsToSpend
            ]
            request.httpBody = try JSONSerialization.data(withJSONObject: body)

            let (data, response) = try await URLSession.shared.data(for: request)

            guard let httpResponse = response as? HTTPURLResponse else {
                throw NSError(domain: "Invalid response", code: -1)
            }

            if httpResponse.statusCode == 200 {
                let result = try JSONDecoder().decode(TicketPurchaseResponse.self, from: data)
                print("✅ [CreditService] 티켓 구매 성공: \(result.transaction.ticketsReceived)장")

                // 크레딧 정보 및 카드팩 정보 새로고침
                await fetchCredits()
                await CardPackService.shared.refreshAll()

                return .success(result)
            } else {
                let errorText = String(data: data, encoding: .utf8) ?? "Unknown error"
                throw NSError(domain: errorText, code: httpResponse.statusCode)
            }
        } catch {
            print("🔴 [CreditService] 티켓 구매 실패: \(error.localizedDescription)")
            return .failure(error)
        }
    }

    // MARK: - 크레딧으로 미스터리박스 구매

    func buyMysteryBox(quantity: Int, creditsToSpend: Int) async -> Result<MysteryBoxPurchaseResponse, Error> {
        guard let token = KeychainManager.shared.getAccessToken() else {
            return .failure(NSError(domain: "JWT 토큰이 없습니다", code: 401))
        }

        do {
            let url = URL(string: "\(baseURL)/shop/buy-mysterybox-with-credits")!
            var request = URLRequest(url: url)
            request.httpMethod = "POST"
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.setValue(UUID().uuidString, forHTTPHeaderField: "X-Request-ID")

            let body: [String: Any] = [
                "quantity": quantity,
                "creditsToSpend": creditsToSpend
            ]
            request.httpBody = try JSONSerialization.data(withJSONObject: body)

            let (data, response) = try await URLSession.shared.data(for: request)

            guard let httpResponse = response as? HTTPURLResponse else {
                throw NSError(domain: "Invalid response", code: -1)
            }

            if httpResponse.statusCode == 200 {
                let result = try JSONDecoder().decode(MysteryBoxPurchaseResponse.self, from: data)
                print("✅ [CreditService] 미스터리박스 구매 성공: \(result.transaction.mysteryBoxesReceived)개")

                // 크레딧 정보 및 미스터리박스 정보 새로고침
                await fetchCredits()
                await MysteryBoxService.shared.fetchBoxStatus()

                return .success(result)
            } else {
                let errorText = String(data: data, encoding: .utf8) ?? "Unknown error"
                throw NSError(domain: errorText, code: httpResponse.statusCode)
            }
        } catch {
            print("🔴 [CreditService] 미스터리박스 구매 실패: \(error.localizedDescription)")
            return .failure(error)
        }
    }
}
