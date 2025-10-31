import Foundation
import SwiftUI
import GoogleSignIn
import FirebaseMessaging

class GoogleSignInManager: ObservableObject {
    static let shared = GoogleSignInManager()

    @Published var isSignedIn = false
    @Published var userProfile: UserProfile?
    @Published var errorMessage: String?
    @Published var isCheckingStatus = true

    private init() {
        // 토큰이 있으면 즉시 로그인 상태로 설정 (UI 깜빡임 방지)
        let hasToken = KeychainManager.shared.getAccessToken() != nil
        if hasToken {
            isSignedIn = true
        }
        checkSignInStatus()
    }

    struct UserProfile {
        let userId: String
        let email: String
        let name: String
        let profileImageURL: String?
        let nickname: String?
        let hasNickname: Bool
        let hasCustomProfileImage: Bool
        let googleId: String?  // Google ID 추가 (커뮤니티 게시글 작성자 비교용)
        let isSuspended: Bool
        let suspendReason: String?
        let hasAcceptedTerms: Bool  // 이용약관 동의 여부
    }

    // MARK: - Sign In Status
    func checkSignInStatus() {
        GIDSignIn.sharedInstance.restorePreviousSignIn { [weak self] user, error in
            guard let self = self else { return }

            DispatchQueue.main.async {
                if let user = user {
                    // ⚠️ isSignedIn을 여기서 설정하지 않음! (서버 인증 후 설정)

                    // Google ID 저장 (커뮤니티 게시글 작성자 비교용)
                    if let googleId = user.userID {
                        KeychainManager.shared.saveGoogleId(googleId)
                    }

                    // 서버 토큰이 없으면 ID 토큰으로 재인증
                    if KeychainManager.shared.getAccessToken() == nil {
                        if let idToken = user.idToken?.tokenString {
                            Task {
                                await self.sendTokenToServer(idToken: idToken)

                                // ✅ FCM 토큰 등록 (재인증 후에도 호출)
                                await self.registerFCMTokenIfNeeded()

                                // sendTokenToServer에서 isSignedIn 설정함
                                await CardPackService.shared.fetchCardPacks()
                                await NotificationService.shared.fetchUnreadCount()
                                await MainActor.run {
                                    self.isCheckingStatus = false
                                }
                            }
                        } else {
                            self.isSignedIn = false
                            self.isCheckingStatus = false
                        }
                    } else {
                        // 토큰이 있을 때만 즉시 로그인 상태로
                        self.isSignedIn = true

                        // 서버에서 최신 사용자 정보 가져오기 (닉네임 포함)
                        Task {
                            await self.fetchUserProfile()

                            // ✅ FCM 토큰 등록 (토큰 복원 시에도 명시적으로 호출)
                            await self.registerFCMTokenIfNeeded()

                            await CardPackService.shared.fetchCardPacks()
                            await NotificationService.shared.fetchUnreadCount()
                            await MainActor.run {
                                self.isCheckingStatus = false
                            }
                        }
                    }
                } else if let _ = KeychainManager.shared.getAccessToken() {
                    // Keychain에 토큰이 있으면 로그인 상태로 간주
                    self.isSignedIn = true

                    // 서버에서 사용자 정보 가져오기
                    Task {
                        await self.fetchUserProfile()

                        // ✅ FCM 토큰 등록 (Keychain 토큰만 있는 경우에도 호출)
                        await self.registerFCMTokenIfNeeded()

                        await CardPackService.shared.fetchCardPacks()
                        await NotificationService.shared.fetchUnreadCount()
                        await MainActor.run {
                            self.isCheckingStatus = false
                        }
                    }
                } else {
                    self.isSignedIn = false
                    self.isCheckingStatus = false
                }
            }
        }
    }

    // MARK: - Sign In
    func signIn() async {
        await MainActor.run {
            self.errorMessage = nil
        }

        guard let presentingVC = await getRootViewController() else {
            await MainActor.run {
                self.errorMessage = "View Controller를 찾을 수 없습니다"
            }
            return
        }

        do {
            let result = try await GIDSignIn.sharedInstance.signIn(withPresenting: presentingVC)
            let user = result.user

            guard let idToken = user.idToken?.tokenString else {
                await MainActor.run {
                    self.errorMessage = "ID Token을 받지 못했습니다"
                }
                return
            }

            // Google ID 저장 (커뮤니티 게시글 작성자 비교용)
            if let googleId = user.userID {
                KeychainManager.shared.saveGoogleId(googleId)
            }

            // 서버로 ID Token 전송 (서버에서 정확한 사용자 정보를 받아옴)
            await sendTokenToServer(idToken: idToken)

            // ✅ FCM 토큰 등록 (로그인 성공 후 명시적으로 호출)
            await registerFCMTokenIfNeeded()

            // 알림 개수 가져오기
            await NotificationService.shared.fetchUnreadCount()

            // isSignedIn만 설정 (userProfile은 sendTokenToServer에서 이미 설정됨)
            await MainActor.run {
                self.isSignedIn = true
            }

        } catch {
            await MainActor.run {
                self.errorMessage = "로그인 실패: \(error.localizedDescription)"
            }
        }
    }

    // MARK: - Sign Out
    func signOut() {
        // FCM 토큰 삭제 (다른 계정 알림 방지)
        Task {
            await NotificationService.shared.deleteFCMToken()
        }

        GIDSignIn.sharedInstance.signOut()

        // Keychain에서 토큰 및 Google ID 삭제
        KeychainManager.shared.deleteAccessToken()
        KeychainManager.shared.deleteGoogleId()

        self.isSignedIn = false
        self.userProfile = nil

        // 모든 서비스 데이터 초기화
        Task { @MainActor in
            CardPackService.shared.clearAllData()
            PointsService.shared.clearAllData()
            BattleService.shared.clearAllData()
            NotificationService.shared.clearAllData()
            CommunityService.shared.clearAllData()
        }
    }

    // MARK: - Account Deletion
    func deleteAccount() async -> Result<Void, Error> {
        guard let url = APIConfig.Endpoint.deleteAccount.url else {
            return .failure(NSError(domain: "GoogleSignInManager", code: 400, userInfo: [NSLocalizedDescriptionKey: "Invalid URL"]))
        }

        guard let token = KeychainManager.shared.getAccessToken() else {
            return .failure(NSError(domain: "GoogleSignInManager", code: 401, userInfo: [NSLocalizedDescriptionKey: "인증 토큰이 없습니다"]))
        }

        do {
            var request = URLRequest(url: url)
            request.httpMethod = "DELETE"
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")

            let (data, response) = try await URLSession.shared.data(for: request)

            guard let httpResponse = response as? HTTPURLResponse else {
                return .failure(NSError(domain: "GoogleSignInManager", code: 500, userInfo: [NSLocalizedDescriptionKey: "잘못된 응답입니다"]))
            }

            if (200...299).contains(httpResponse.statusCode) {
                print("✅ [Auth] 계정 삭제 성공")

                // 로그아웃 처리 (모든 데이터 삭제)
                await MainActor.run {
                    signOut()
                }

                return .success(())
            } else {
                if let errorString = String(data: data, encoding: .utf8) {
                    print("❌ [Auth] 계정 삭제 실패: \(errorString)")
                }
                return .failure(NSError(domain: "GoogleSignInManager", code: httpResponse.statusCode, userInfo: [NSLocalizedDescriptionKey: "계정 삭제에 실패했습니다"]))
            }
        } catch {
            print("❌ [Auth] 계정 삭제 에러: \(error.localizedDescription)")
            return .failure(error)
        }
    }

    // MARK: - Server Communication
    private func sendTokenToServer(idToken: String) async {
        guard let url = APIConfig.Endpoint.googleLogin.url else {
            await MainActor.run {
                self.errorMessage = "Invalid URL"
            }
            return
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let body: [String: Any] = ["idToken": idToken]
        request.httpBody = try? JSONSerialization.data(withJSONObject: body)

        do {
            let (data, response) = try await URLSession.shared.data(for: request)

            guard let httpResponse = response as? HTTPURLResponse else {
                await MainActor.run {
                    self.errorMessage = "서버 응답 오류"
                }
                return
            }

            // 403 ACCOUNT_SUSPENDED 에러 처리
            if httpResponse.statusCode == 403 {
                struct SuspendedError: Codable {
                    struct ErrorDetail: Codable {
                        let code: String
                        let message: String
                        let suspendReason: String?
                    }
                    let success: Bool
                    let error: ErrorDetail
                }

                if let suspendedError = try? JSONDecoder().decode(SuspendedError.self, from: data),
                   suspendedError.error.code == "ACCOUNT_SUSPENDED" {

                    await MainActor.run {
                        // 정지된 계정의 UserProfile 생성 (로그인은 성공했지만 정지 상태)
                        // Google 정보를 사용하되, isSuspended=true로 설정
                        if let googleId = KeychainManager.shared.getGoogleId() {
                            self.userProfile = UserProfile(
                                userId: googleId,
                                email: self.userProfile?.email ?? "",
                                name: self.userProfile?.name ?? "",
                                profileImageURL: self.userProfile?.profileImageURL,
                                nickname: nil,
                                hasNickname: false,
                                hasCustomProfileImage: false,
                                googleId: googleId,
                                isSuspended: true,
                                suspendReason: suspendedError.error.suspendReason ?? "관리자에 의해 정지됨",
                                hasAcceptedTerms: false
                            )
                        }
                        self.isSignedIn = true  // 로그인은 성공 (정지 화면 표시를 위해)
                    }
                    return
                }
            }

            guard (200...299).contains(httpResponse.statusCode) else {
                await MainActor.run {
                    self.errorMessage = "서버 응답 오류"
                }
                return
            }

            let serverResponse = try JSONDecoder().decode(ServerAuthResponse.self, from: data)

            await MainActor.run {
                if serverResponse.success {
                    // JWT 토큰 저장
                    KeychainManager.shared.saveAccessToken(serverResponse.accessToken)

                    // 사용자 정보 저장
                    if let user = serverResponse.user {
                        let hasAcceptedTerms = user.hasAcceptedTerms ?? false
                        print("🔵 [AUTH] 로그인 성공 - hasAcceptedTerms: \(hasAcceptedTerms)")

                        self.userProfile = UserProfile(
                            userId: String(user.id),
                            email: user.email,
                            name: user.name,
                            profileImageURL: user.profileImage,
                            nickname: user.nickname,
                            hasNickname: user.hasNickname,
                            hasCustomProfileImage: user.hasCustomProfileImage ?? false,
                            googleId: user.googleId ?? KeychainManager.shared.getGoogleId(),
                            isSuspended: user.isSuspended ?? false,
                            suspendReason: user.suspendReason,
                            hasAcceptedTerms: hasAcceptedTerms
                        )
                    }
                } else {
                    self.errorMessage = serverResponse.error ?? "인증 실패"
                }
            }

        } catch {
            await MainActor.run {
                self.errorMessage = "서버 통신 오류: \(error.localizedDescription)"
            }
        }
    }

    // MARK: - User Profile

    /// 서버에서 사용자 정보 가져오기 (토큰 복원 시 사용)
    func fetchUserProfile() async {
        guard let token = KeychainManager.shared.getAccessToken() else {
            return
        }

        guard let url = APIConfig.Endpoint.authMe.url else {
            return
        }

        do {
            var request = URLRequest(url: url)
            request.httpMethod = "GET"
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")

            let (data, response) = try await URLSession.shared.data(for: request)

            guard let httpResponse = response as? HTTPURLResponse else {
                return
            }

            if (200...299).contains(httpResponse.statusCode) {
                // 서버 응답이 { "success": true, "user": {...} } 형식
                struct AuthMeResponse: Codable {
                    let success: Bool
                    let user: ServerUser
                }

                let response = try JSONDecoder().decode(AuthMeResponse.self, from: data)
                let userResponse = response.user

                await MainActor.run {
                    let hasAcceptedTerms = userResponse.hasAcceptedTerms ?? false
                    print("🔵 [AUTH] fetchUserProfile - hasAcceptedTerms: \(hasAcceptedTerms)")

                    self.userProfile = UserProfile(
                        userId: String(userResponse.id),
                        email: userResponse.email,
                        name: userResponse.name,
                        profileImageURL: userResponse.profileImage,
                        nickname: userResponse.nickname,
                        hasNickname: userResponse.hasNickname,
                        hasCustomProfileImage: userResponse.hasCustomProfileImage ?? false,
                        googleId: userResponse.googleId ?? KeychainManager.shared.getGoogleId(),
                        isSuspended: userResponse.isSuspended ?? false,
                        suspendReason: userResponse.suspendReason,
                        hasAcceptedTerms: hasAcceptedTerms
                    )
                }
            } else {
                await MainActor.run {
                    self.errorMessage = "사용자 정보를 불러올 수 없습니다"
                }
            }
        } catch {
            await MainActor.run {
                self.errorMessage = "사용자 정보 로드 실패: \(error.localizedDescription)"
            }
        }
    }

    private func updateUserProfile(from user: GIDGoogleUser) {
        self.userProfile = UserProfile(
            userId: user.userID ?? "",
            email: user.profile?.email ?? "",
            name: user.profile?.name ?? "",
            profileImageURL: user.profile?.imageURL(withDimension: 120)?.absoluteString,
            nickname: nil,
            hasNickname: false,
            hasCustomProfileImage: false,
            googleId: user.userID,
            isSuspended: false,
            suspendReason: nil,
            hasAcceptedTerms: false
        )
    }

    // MARK: - FCM Token Registration

    /// FCM 토큰을 가져와서 서버에 등록 (로그인 성공 후 호출)
    private func registerFCMTokenIfNeeded() async {
        // 인증 토큰이 없으면 등록 불가
        guard KeychainManager.shared.getAccessToken() != nil else {
            return
        }


        // Firebase Messaging에서 현재 토큰 가져오기
        do {
            let token = try await Messaging.messaging().token()

            // 서버에 등록
            await NotificationService.shared.registerFCMToken(token)

        } catch {
        }
    }

    // MARK: - Helper
    @MainActor
    private func getRootViewController() -> UIViewController? {
        guard let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
              let rootViewController = scene.windows.first?.rootViewController else {
            return nil
        }
        return rootViewController
    }
}

// MARK: - Server Response Models
struct ServerAuthResponse: Codable {
    let success: Bool
    let accessToken: String
    let user: ServerUser?
    let error: String?
}

struct ServerUser: Codable {
    let id: Int
    let email: String
    let name: String
    let profileImage: String?
    let nickname: String?
    let hasNickname: Bool
    let hasCustomProfileImage: Bool?
    let createdAt: String?
    let googleId: String?  // Google ID 추가
    let isSuspended: Bool?
    let suspendReason: String?
    let hasAcceptedTerms: Bool?  // 이용약관 동의 여부
}

// MARK: - Keychain Manager
class KeychainManager {
    static let shared = KeychainManager()

    private let accessTokenKey = "com.lowr.xyz.b2w.accessToken"

    private init() {}

    func saveAccessToken(_ token: String) {
        let data = Data(token.utf8)

        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: accessTokenKey,
            kSecValueData as String: data
        ]

        // 기존 항목 삭제
        SecItemDelete(query as CFDictionary)

        // 새 항목 추가
        let status = SecItemAdd(query as CFDictionary, nil)
    }

    private let googleIdKey = "com.lowr.xyz.b2w.googleId"

    func saveGoogleId(_ googleId: String) {
        let data = Data(googleId.utf8)

        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: googleIdKey,
            kSecValueData as String: data
        ]

        SecItemDelete(query as CFDictionary)
        let status = SecItemAdd(query as CFDictionary, nil)
    }

    func getGoogleId() -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: googleIdKey,
            kSecReturnData as String: true
        ]

        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)

        if status == errSecSuccess,
           let data = result as? Data,
           let googleId = String(data: data, encoding: .utf8) {
            return googleId
        }

        return nil
    }

    func deleteGoogleId() {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: googleIdKey
        ]

        let status = SecItemDelete(query as CFDictionary)
    }

    func getAccessToken() -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: accessTokenKey,
            kSecReturnData as String: true
        ]

        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)

        if status == errSecSuccess,
           let data = result as? Data,
           let token = String(data: data, encoding: .utf8) {
            return token
        }

        return nil
    }

    func deleteAccessToken() {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: accessTokenKey
        ]

        let status = SecItemDelete(query as CFDictionary)
    }
}
