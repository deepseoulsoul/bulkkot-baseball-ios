import Foundation
import SwiftUI

@MainActor
class AccountLinkingService: ObservableObject {
    static let shared = AccountLinkingService()

    @Published var linkedProviders: [LinkedProvider] = []
    @Published var isLoading = false
    @Published var errorMessage: String?

    private init() {}

    struct LinkedProvider: Codable {
        let provider: String
        let id: String
        let email: String?
    }

    struct LinkResponse: Codable {
        let success: Bool
        let message: String?
        let user: UserData?
        let error: ErrorInfo?
    }

    struct ErrorInfo: Codable {
        let code: String
        let message: String
    }

    struct UserData: Codable {
        let id: Int
        let googleId: String?
        let appleId: String?
        let loginProvider: String
        let email: String
    }

    // MARK: - Apple 계정 연동

    func linkAppleAccount(identityToken: String, email: String?, fullName: String?) async -> Bool {
        guard let url = URL(string: "https://yadug.club/api/auth/link-provider") else {
            errorMessage = "Invalid URL"
            return false
        }

        guard let accessToken = KeychainManager.shared.getAccessToken() else {
            errorMessage = "로그인이 필요합니다"
            return false
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        var body: [String: Any] = [
            "provider": "apple",
            "identityToken": identityToken
        ]

        // user 정보가 있으면 추가
        var userInfo: [String: Any] = [:]
        if let fullName = fullName, !fullName.isEmpty {
            // fullName이 "성이름" 형식이면 분리
            let nameComponents = fullName.components(separatedBy: " ")
            if nameComponents.count >= 2 {
                userInfo["name"] = [
                    "firstName": nameComponents[1],
                    "lastName": nameComponents[0]
                ]
            }
        }
        if let email = email {
            userInfo["email"] = email
        }
        if !userInfo.isEmpty {
            body["user"] = userInfo
        }

        do {
            request.httpBody = try JSONSerialization.data(withJSONObject: body)

            print("📤 [Account Linking] Linking Apple account...")

            let (data, response) = try await URLSession.shared.data(for: request)

            guard let httpResponse = response as? HTTPURLResponse else {
                errorMessage = "Invalid response"
                return false
            }

            print("📥 [Account Linking] Response status: \(httpResponse.statusCode)")

            let linkResponse = try JSONDecoder().decode(LinkResponse.self, from: data)

            if linkResponse.success {
                print("✅ [Account Linking] Apple account linked successfully!")
                await fetchLinkedProviders()
                return true
            } else {
                if let error = linkResponse.error {
                    errorMessage = error.message
                    print("❌ [Account Linking] Failed: \(error.code) - \(error.message)")
                } else {
                    errorMessage = "계정 연동 실패"
                }
                return false
            }
        } catch {
            errorMessage = "계정 연동 중 오류 발생: \(error.localizedDescription)"
            print("❌ [Account Linking] Error: \(error)")
            return false
        }
    }

    // MARK: - Google 계정 연동

    func linkGoogleAccount(idToken: String) async -> Bool {
        guard let url = URL(string: "https://yadug.club/api/auth/link-provider") else {
            errorMessage = "Invalid URL"
            return false
        }

        guard let accessToken = KeychainManager.shared.getAccessToken() else {
            errorMessage = "로그인이 필요합니다"
            return false
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let body: [String: Any] = [
            "provider": "google",
            "idToken": idToken
        ]

        do {
            request.httpBody = try JSONSerialization.data(withJSONObject: body)

            print("📤 [Account Linking] Linking Google account...")

            let (data, response) = try await URLSession.shared.data(for: request)

            guard let httpResponse = response as? HTTPURLResponse else {
                errorMessage = "Invalid response"
                return false
            }

            print("📥 [Account Linking] Response status: \(httpResponse.statusCode)")

            let linkResponse = try JSONDecoder().decode(LinkResponse.self, from: data)

            if linkResponse.success {
                print("✅ [Account Linking] Google account linked successfully!")
                await fetchLinkedProviders()
                return true
            } else {
                if let error = linkResponse.error {
                    errorMessage = error.message
                    print("❌ [Account Linking] Failed: \(error.code) - \(error.message)")
                } else {
                    errorMessage = "계정 연동 실패"
                }
                return false
            }
        } catch {
            errorMessage = "계정 연동 중 오류 발생: \(error.localizedDescription)"
            print("❌ [Account Linking] Error: \(error)")
            return false
        }
    }

    // MARK: - 연동된 제공자 조회

    func fetchLinkedProviders() async {
        guard let url = URL(string: "https://yadug.club/api/auth/linked-providers") else {
            return
        }

        guard let accessToken = KeychainManager.shared.getAccessToken() else {
            return
        }

        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")

        do {
            let (data, response) = try await URLSession.shared.data(for: request)

            guard let httpResponse = response as? HTTPURLResponse,
                  httpResponse.statusCode == 200 else {
                return
            }

            if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let success = json["success"] as? Bool,
               success,
               let providersData = json["linkedProviders"] as? [[String: Any]] {

                let providers = providersData.compactMap { dict -> LinkedProvider? in
                    guard let provider = dict["provider"] as? String,
                          let id = dict["id"] as? String else {
                        return nil
                    }
                    let email = dict["email"] as? String
                    return LinkedProvider(provider: provider, id: id, email: email)
                }

                self.linkedProviders = providers
                print("✅ [Account Linking] Fetched \(providers.count) linked providers")
            }
        } catch {
            print("❌ [Account Linking] Failed to fetch linked providers: \(error)")
        }
    }

    // MARK: - 연동 해제

    func unlinkProvider(_ provider: String) async -> Bool {
        guard let url = URL(string: "https://yadug.club/api/auth/unlink-provider") else {
            errorMessage = "Invalid URL"
            return false
        }

        guard let accessToken = KeychainManager.shared.getAccessToken() else {
            errorMessage = "로그인이 필요합니다"
            return false
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let body: [String: Any] = [
            "provider": provider
        ]

        do {
            request.httpBody = try JSONSerialization.data(withJSONObject: body)

            print("📤 [Account Linking] Unlinking \(provider) account...")

            let (data, response) = try await URLSession.shared.data(for: request)

            guard let httpResponse = response as? HTTPURLResponse else {
                errorMessage = "Invalid response"
                return false
            }

            let linkResponse = try JSONDecoder().decode(LinkResponse.self, from: data)

            if linkResponse.success {
                print("✅ [Account Linking] \(provider) account unlinked successfully!")
                await fetchLinkedProviders()
                return true
            } else {
                if let error = linkResponse.error {
                    errorMessage = error.message
                    print("❌ [Account Linking] Failed: \(error.code) - \(error.message)")
                } else {
                    errorMessage = "연동 해제 실패"
                }
                return false
            }
        } catch {
            errorMessage = "연동 해제 중 오류 발생: \(error.localizedDescription)"
            print("❌ [Account Linking] Error: \(error)")
            return false
        }
    }

    // MARK: - Helper

    func isLinked(provider: String) -> Bool {
        return linkedProviders.contains { $0.provider == provider }
    }
}
