import Foundation

// MARK: - Models

struct NicknameCheckResponse: Codable {
    let success: Bool
    let available: Bool
    let message: String
    let code: String?
}

struct NicknameSetResponse: Codable {
    let success: Bool
    let nickname: String?
    let message: String?
    let error: NicknameError?
}

struct NicknameError: Codable {
    let code: String
    let message: String
}

enum NicknameValidationResult {
    case valid
    case invalid(String)
}

// MARK: - Nickname Service

class NicknameService: ObservableObject {
    static let shared = NicknameService()

    @Published var isChecking = false
    @Published var isSetting = false

    private init() {}

    // MARK: - Validation

    /// 클라이언트 측 유효성 검사
    func validateNickname(_ nickname: String) -> NicknameValidationResult {
        let trimmed = nickname.trimmingCharacters(in: .whitespaces)

        // 1. 길이 검사 (2-10자)
        guard trimmed.count >= 2, trimmed.count <= 10 else {
            return .invalid("닉네임은 2-10자여야 합니다")
        }

        // 2. 허용 문자 검사 (한글, 영문, 숫자, 언더스코어)
        let regex = "^[가-힣a-zA-Z0-9_]{2,10}$"
        let predicate = NSPredicate(format: "SELF MATCHES %@", regex)
        guard predicate.evaluate(with: trimmed) else {
            return .invalid("한글, 영문, 숫자, 언더스코어(_)만 사용 가능합니다")
        }

        // 3. 금지어 검사 (선택사항 - 서버에서도 검사함)
        let forbiddenWords = ["관리자", "admin", "운영자", "moderator", "administrator"]
        let lowercased = trimmed.lowercased()
        for word in forbiddenWords {
            if lowercased.contains(word.lowercased()) {
                return .invalid("사용할 수 없는 닉네임입니다")
            }
        }

        return .valid
    }

    // MARK: - API Calls

    /// 닉네임 중복 확인
    func checkNicknameAvailability(_ nickname: String) async -> Result<Bool, Error> {
        await MainActor.run {
            self.isChecking = true
        }

        defer {
            Task { @MainActor in
                self.isChecking = false
            }
        }

        guard let url = APIConfig.Endpoint.checkNickname(nickname: nickname).url else {
            return .failure(NSError(domain: "InvalidURL", code: -1))
        }

        do {
            var request = URLRequest(url: url)
            request.httpMethod = "GET"

            let (data, response) = try await URLSession.shared.data(for: request)

            guard let httpResponse = response as? HTTPURLResponse else {
                return .failure(NSError(domain: "InvalidResponse", code: -1))
            }

            let checkResponse = try JSONDecoder().decode(NicknameCheckResponse.self, from: data)

            if httpResponse.statusCode == 200 {
                return .success(checkResponse.available)
            } else {
                let errorMessage = checkResponse.message
                return .failure(NSError(
                    domain: checkResponse.code ?? "ERROR",
                    code: httpResponse.statusCode,
                    userInfo: [NSLocalizedDescriptionKey: errorMessage]
                ))
            }
        } catch {
            return .failure(error)
        }
    }

    /// 닉네임 설정
    func setNickname(_ nickname: String) async -> Result<String, Error> {
        await MainActor.run {
            self.isSetting = true
        }

        defer {
            Task { @MainActor in
                self.isSetting = false
            }
        }

        guard let token = KeychainManager.shared.getAccessToken() else {
            return .failure(NSError(
                domain: "UNAUTHORIZED",
                code: 401,
                userInfo: [NSLocalizedDescriptionKey: "로그인이 필요합니다"]
            ))
        }

        guard let url = APIConfig.Endpoint.setNickname.url else {
            return .failure(NSError(domain: "InvalidURL", code: -1))
        }

        do {
            var request = URLRequest(url: url)
            request.httpMethod = "POST"
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")

            let body = ["nickname": nickname]
            request.httpBody = try JSONEncoder().encode(body)

            print("📤 [닉네임] 설정 요청: \(nickname)")
            print("📤 [닉네임] URL: \(url.absoluteString)")
            print("📤 [닉네임] Token: \(token.prefix(20))...")

            let (data, response) = try await URLSession.shared.data(for: request)

            guard let httpResponse = response as? HTTPURLResponse else {
                return .failure(NSError(domain: "InvalidResponse", code: -1))
            }

            print("📥 [닉네임] Response status: \(httpResponse.statusCode)")
            if let responseString = String(data: data, encoding: .utf8) {
                print("📥 [닉네임] Response body: \(responseString)")
            }

            let setResponse = try JSONDecoder().decode(NicknameSetResponse.self, from: data)

            if httpResponse.statusCode == 200, setResponse.success {
                print("✅ [닉네임] 설정 완료: \(setResponse.nickname ?? nickname)")

                // UserProfile 업데이트
                await updateUserProfileNickname(nickname)

                return .success(setResponse.nickname ?? nickname)
            } else {
                let errorMessage = setResponse.error?.message ?? setResponse.message ?? "닉네임 설정 실패"
                let errorCode = setResponse.error?.code ?? "ERROR"

                print("❌ [닉네임] 설정 실패: \(errorMessage)")

                return .failure(NSError(
                    domain: errorCode,
                    code: httpResponse.statusCode,
                    userInfo: [NSLocalizedDescriptionKey: errorMessage]
                ))
            }
        } catch {
            print("❌ [닉네임] 네트워크 오류: \(error)")
            return .failure(error)
        }
    }

    // MARK: - Helper

    @MainActor
    private func updateUserProfileNickname(_ nickname: String) {
        guard let currentProfile = GoogleSignInManager.shared.userProfile else { return }

        GoogleSignInManager.shared.userProfile = GoogleSignInManager.UserProfile(
            userId: currentProfile.userId,
            email: currentProfile.email,
            name: currentProfile.name,
            profileImageURL: currentProfile.profileImageURL,
            nickname: nickname,
            hasNickname: true,
            hasCustomProfileImage: currentProfile.hasCustomProfileImage,
            googleId: currentProfile.googleId,
            isSuspended: currentProfile.isSuspended,
            suspendReason: currentProfile.suspendReason,
            hasAcceptedTerms: currentProfile.hasAcceptedTerms
        )
    }
}
