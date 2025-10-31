import SwiftUI
import AuthenticationServices

struct ProfileView: View {
    @ObservedObject private var authManager = GoogleSignInManager.shared
    @ObservedObject private var cardPackService = CardPackService.shared
    @State private var showNicknameSetup = false
    @State private var hasCheckedNickname = false

    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                if authManager.isSignedIn {
                    // 로그인된 상태
                    LoggedInProfileView()
                        .onAppear {
                            Task {
                                await cardPackService.refreshAll()
                                await CommunityService.shared.fetchCommunityStats()
                                await MysteryBoxService.shared.fetchBoxStatus()
                                await CreditService.shared.fetchCredits()
                            }

                            // 닉네임 설정 여부 확인 (딱 한 번만, 정지된 계정 제외)
                            if let profile = authManager.userProfile {
                                if !profile.hasNickname, !hasCheckedNickname, !profile.isSuspended {
                                    hasCheckedNickname = true
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                                        showNicknameSetup = true
                                    }
                                }
                            }
                        }
                        .onChange(of: authManager.userProfile?.hasNickname) { hasNickname in
                            // 닉네임 설정 완료 시 모달 닫기
                            if hasNickname == true {
                                showNicknameSetup = false
                            }
                        }
                } else {
                    // 로그인 전 상태
                    LoginView()
                }
            }
            .background(Color(hex: "f8f8f8"))
            .navigationTitle("프로필")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbarBackground(Color.white, for: .navigationBar)
            .toolbarColorScheme(.light, for: .navigationBar)
        }
        .onAppear {
            // Set consistent white navigation bar appearance
            let appearance = UINavigationBarAppearance()
            appearance.configureWithOpaqueBackground()
            appearance.backgroundColor = UIColor.white
            appearance.titleTextAttributes = [.foregroundColor: UIColor.black]

            UINavigationBar.appearance().standardAppearance = appearance
            UINavigationBar.appearance().scrollEdgeAppearance = appearance
            UINavigationBar.appearance().compactAppearance = appearance
        }
        .fullScreenCover(isPresented: $showNicknameSetup) {
            NicknameSetupView()
        }
    }
}

// MARK: - 로그인 화면
struct LoginView: View {
    @ObservedObject private var authManager = GoogleSignInManager.shared
    @State private var isLoading = false

    var body: some View {
        ScrollView {
            VStack(spacing: 32) {
                Spacer()
                    .frame(height: 80)

                // 로고 또는 앱 아이콘
                Image(systemName: "person.circle.fill")
                    .font(.system(size: 100))
                    .foregroundColor(.gray.opacity(0.3))

                VStack(spacing: 12) {
                    Text("로그인이 필요합니다")
                        .font(.system(size: 24, weight: .bold))
                        .foregroundColor(.black)

                    Text("로그인하고 모든 기능을 사용해보세요")
                        .font(.system(size: 15))
                        .foregroundColor(.gray)
                        .multilineTextAlignment(.center)
                }

                Spacer()
                    .frame(height: 60)

                VStack(spacing: 16) {
                    // Apple Sign-In 버튼 (표준 버튼 사용)
                    SignInWithAppleButton(
                        onRequest: { request in
                            // 필요한 정보만 요청
                            request.requestedScopes = [.fullName, .email]
                        },
                        onCompletion: { result in
                            Task {
                                await handleAppleSignIn(result)
                            }
                        }
                    )
                    .signInWithAppleButtonStyle(.black)
                    .frame(height: 56)
                    .cornerRadius(12)

                    // Google Sign-In 버튼
                    Button(action: {
                        Task {
                            isLoading = true
                            // 에러 메시지 초기화
                            authManager.errorMessage = nil
                            await authManager.signIn()
                            isLoading = false
                        }
                    }) {
                        HStack(spacing: 12) {
                            if isLoading {
                                ProgressView()
                                    .tint(.white)
                            } else {
                                Image(systemName: "g.circle.fill")
                                    .font(.system(size: 24))

                                Text("Google로 로그인")
                                    .font(.system(size: 17, weight: .semibold))
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .frame(height: 56)
                        .background(Color(red: 66/255, green: 133/255, blue: 244/255))
                        .foregroundColor(.white)
                        .cornerRadius(12)
                    }
                    .disabled(isLoading)
                }
                .padding(.horizontal, 20)

                // 에러 메시지
                if let error = authManager.errorMessage {
                    Text(error)
                        .font(.system(size: 14))
                        .foregroundColor(.red)
                        .padding(.horizontal, 20)
                        .padding(.top, 16)
                }

                Spacer()
                    .frame(height: 120)
            }
        }
        .background(Color.white)
    }

    // Apple Sign-In 처리
    private func handleAppleSignIn(_ result: Result<ASAuthorization, Error>) async {
        // 에러 메시지 초기화
        await MainActor.run {
            authManager.errorMessage = nil
        }

        switch result {
        case .success(let authorization):
            if let appleIDCredential = authorization.credential as? ASAuthorizationAppleIDCredential {
                guard let identityToken = appleIDCredential.identityToken,
                      let idTokenString = String(data: identityToken, encoding: .utf8) else {
                    print("Unable to fetch identity token")
                    await MainActor.run {
                        authManager.errorMessage = "Apple 인증 정보를 가져올 수 없습니다."
                    }
                    return
                }

                let userIdentifier = appleIDCredential.user
                let email = appleIDCredential.email
                let fullName = appleIDCredential.fullName

                // 백엔드로 전송
                await sendAppleAuthToBackend(
                    identityToken: idTokenString,
                    userIdentifier: userIdentifier,
                    email: email,
                    fullName: fullName
                )
            }
        case .failure(let error):
            // 사용자가 취소한 경우 에러 메시지 표시 안 함
            if let authError = error as? ASAuthorizationError,
               authError.code == .canceled {
                print("Apple Sign-In canceled by user")
            } else {
                print("Apple Sign-In failed: \(error.localizedDescription)")
                await MainActor.run {
                    authManager.errorMessage = "Apple 로그인 실패: \(error.localizedDescription)"
                }
            }
        }
    }

    // 백엔드로 Apple 인증 정보 전송
    private func sendAppleAuthToBackend(
        identityToken: String,
        userIdentifier: String,
        email: String?,
        fullName: PersonNameComponents?
    ) async {
        guard let url = URL(string: "https://yadug.club/api/auth/apple/login") else {
            print("Invalid URL")
            return
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        // 백엔드 API 형식에 맞춰 Request Body 구성
        var body: [String: Any] = [
            "identityToken": identityToken
        ]

        // 사용자 정보가 있을 때만 user 객체 추가 (첫 로그인 시에만)
        var userInfo: [String: Any] = [:]

        if let fullName = fullName {
            userInfo["name"] = [
                "firstName": fullName.givenName ?? "",
                "lastName": fullName.familyName ?? ""
            ]
        }

        if let email = email {
            userInfo["email"] = email
        }

        if !userInfo.isEmpty {
            body["user"] = userInfo
        }

        do {
            request.httpBody = try JSONSerialization.data(withJSONObject: body)

            print("📤 [Apple Sign-In] Sending request to backend...")
            print("📤 [Apple Sign-In] Body keys: \(body.keys)")

            let (data, response) = try await URLSession.shared.data(for: request)

            guard let httpResponse = response as? HTTPURLResponse else {
                print("❌ [Apple Sign-In] Invalid response")
                return
            }

            print("📥 [Apple Sign-In] Response status: \(httpResponse.statusCode)")

            // 응답 데이터 로깅
            if let responseString = String(data: data, encoding: .utf8) {
                print("📥 [Apple Sign-In] Response body: \(responseString)")
            }

            // 응답 파싱
            let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]

            if let success = json?["success"] as? Bool, success {
                // 로그인 성공
                if let accessToken = json?["accessToken"] as? String,
                   let userData = json?["user"] as? [String: Any] {

                    print("📥 [Apple Sign-In] AccessToken received: \(accessToken.prefix(50))...")
                    print("📥 [Apple Sign-In] User data: \(userData)")

                    // 액세스 토큰 저장
                    KeychainManager.shared.saveAccessToken(accessToken)

                    // 사용자 프로필 직접 설정 (fetchUserProfile 대신)
                    let userProfile = GoogleSignInManager.UserProfile(
                        userId: String(userData["id"] as? Int ?? 0),
                        email: userData["email"] as? String ?? "",
                        name: userData["name"] as? String ?? "",
                        profileImageURL: userData["profileImage"] as? String,
                        nickname: userData["nickname"] as? String,
                        hasNickname: userData["hasNickname"] as? Bool ?? false,
                        hasCustomProfileImage: userData["hasCustomProfileImage"] as? Bool ?? false,
                        googleId: userData["googleId"] as? String,
                        isSuspended: userData["isSuspended"] as? Bool ?? false,
                        suspendReason: userData["suspendReason"] as? String,
                        hasAcceptedTerms: userData["hasAcceptedTerms"] as? Bool ?? false
                    )

                    // 프로필 설정 및 로그인 상태 업데이트
                    await MainActor.run {
                        authManager.userProfile = userProfile
                        authManager.isSignedIn = true
                        authManager.errorMessage = nil  // 성공 시 에러 메시지 초기화
                    }

                    print("✅ [Apple Sign-In] Login successful!")
                    print("✅ [Apple Sign-In] User ID: \(userProfile.userId)")
                    print("✅ [Apple Sign-In] Email: \(userProfile.email)")
                }
            } else {
                // 로그인 실패
                if let errorMsg = json?["error"] as? String {
                    print("❌ [Apple Sign-In] Failed - Status: \(httpResponse.statusCode), Error: \(errorMsg)")

                    // 사용자에게 표시할 에러 메시지 설정
                    await MainActor.run {
                        if httpResponse.statusCode == 403 {
                            authManager.errorMessage = "계정이 정지되었습니다. 자세한 내용은 고객센터에 문의하세요."
                        } else if errorMsg.contains("already exists") || errorMsg.contains("이미 존재") {
                            authManager.errorMessage = "이미 가입된 이메일입니다. Google 로그인을 시도하거나 다른 이메일을 사용하세요."
                        } else {
                            authManager.errorMessage = "로그인 실패: \(errorMsg)"
                        }
                    }
                } else {
                    print("❌ [Apple Sign-In] Failed - Status: \(httpResponse.statusCode), Unknown error")
                    await MainActor.run {
                        authManager.errorMessage = "로그인에 실패했습니다. 잠시 후 다시 시도해주세요."
                    }
                }
            }
        } catch {
            print("❌ [Apple Sign-In] Network error: \(error.localizedDescription)")
            await MainActor.run {
                authManager.errorMessage = "네트워크 오류가 발생했습니다. 인터넷 연결을 확인해주세요."
            }
        }
    }
}

// MARK: - 로그인된 프로필 화면
struct LoggedInProfileView: View {
    @ObservedObject private var authManager = GoogleSignInManager.shared
    @ObservedObject private var cardPackService = CardPackService.shared
    @ObservedObject private var pointsService = PointsService.shared
    @ObservedObject private var communityService = CommunityService.shared
    @ObservedObject private var profileImageService = ProfileImageService.shared
    @ObservedObject private var mysteryBoxService = MysteryBoxService.shared
    @ObservedObject private var creditService = CreditService.shared
    @ObservedObject private var accountLinkingService = AccountLinkingService.shared

    @State private var showImagePicker = false
    @State private var showImageOptions = false
    @State private var selectedImage: UIImage?
    @State private var shopViewID = UUID()
    @State private var showLogoutAlert = false
    @State private var showDeleteAccountAlert = false
    @State private var showAccountLinking = false
    @State private var showUnlinkConfirm = false
    @State private var providerToUnlink: String?

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                // 프로필 헤더
                VStack(spacing: 16) {
                    // 프로필 이미지 (편집 가능)
                    ZStack(alignment: .bottomTrailing) {
                        if let profileImageURL = authManager.userProfile?.profileImageURL,
                           let url = URL(string: profileImageURL) {
                            AsyncImage(url: url) { image in
                                image
                                    .resizable()
                                    .aspectRatio(contentMode: .fill)
                            } placeholder: {
                                Circle()
                                    .fill(Color.gray.opacity(0.3))
                            }
                            .frame(width: 80, height: 80)
                            .clipShape(Circle())
                        } else {
                            Circle()
                                .fill(Color.gray.opacity(0.3))
                                .frame(width: 80, height: 80)
                                .overlay(
                                    Image(systemName: "person.fill")
                                        .font(.system(size: 40))
                                        .foregroundColor(.white)
                                )
                        }

                        // 편집 버튼
                        Button(action: {
                            showImageOptions = true
                        }) {
                            Circle()
                                .fill(Color.black)
                                .frame(width: 28, height: 28)
                                .overlay(
                                    Image(systemName: "camera.fill")
                                        .font(.system(size: 12))
                                        .foregroundColor(.white)
                                )
                        }
                        .offset(x: -4, y: -4)
                    }

                    // 사용자 정보
                    VStack(spacing: 6) {
                        if let nickname = authManager.userProfile?.nickname {
                            Text(nickname)
                                .font(.system(size: 22, weight: .bold))
                                .foregroundColor(.black)
                        } else {
                            Text(authManager.userProfile?.name ?? "사용자")
                                .font(.system(size: 22, weight: .bold))
                                .foregroundColor(.black)
                        }

                        Text(authManager.userProfile?.email ?? "")
                            .font(.system(size: 14))
                            .foregroundColor(.gray)
                    }

                    // 포인트 및 레벨 정보
                    if let userPoints = pointsService.userPoints {
                        VStack(spacing: 12) {
                            // 레벨 표시
                            HStack(spacing: 8) {
                                Text("LV \(userPoints.currentLevel)")
                                    .font(.system(size: 16, weight: .bold))
                                    .foregroundColor(pointsService.levelColor(for: userPoints.currentLevel))

                                Text(userPoints.levelName)
                                    .font(.system(size: 14, weight: .medium))
                                    .foregroundColor(.gray)
                            }

                            // 포인트 표시
                            HStack(spacing: 4) {
                                Text("\(userPoints.totalPoints)")
                                    .font(.system(size: 20, weight: .bold))
                                    .foregroundColor(.black)
                                Text("P")
                                    .font(.system(size: 14, weight: .medium))
                                    .foregroundColor(.gray)
                            }

                            // 다음 레벨까지 진행바
                            VStack(spacing: 4) {
                                GeometryReader { geometry in
                                    ZStack(alignment: .leading) {
                                        // 배경
                                        Rectangle()
                                            .fill(Color.gray.opacity(0.2))
                                            .frame(height: 8)
                                            .cornerRadius(4)

                                        // 진행률
                                        Rectangle()
                                            .fill(pointsService.levelColor(for: userPoints.currentLevel))
                                            .frame(
                                                width: geometry.size.width * progressToNextLevel(userPoints),
                                                height: 8
                                            )
                                            .cornerRadius(4)
                                    }
                                }
                                .frame(height: 8)
                                .padding(.horizontal, 40)

                                // 최고 레벨 여부에 따라 다른 텍스트 표시
                                if let nextLevel = userPoints.nextLevel {
                                    Text("다음 레벨까지 \(nextLevel.pointsToNext)P")
                                        .font(.system(size: 11))
                                        .foregroundColor(.gray)
                                } else {
                                    Text("최고 레벨 달성! 🏆")
                                        .font(.system(size: 11, weight: .medium))
                                        .foregroundColor(pointsService.levelColor(for: userPoints.currentLevel))
                                }
                            }

                            // 영구 혜택 표시
                            if let benefits = userPoints.permanentBenefits,
                               benefits.dailyTicketBonus > 0 || benefits.synthesisCostDiscount > 0 || benefits.synthesisRateBonus > 0 {
                                VStack(spacing: 6) {
                                    HStack(spacing: 4) {
                                        Image(systemName: "star.fill")
                                            .font(.system(size: 10))
                                            .foregroundColor(.yellow)
                                        Text("영구 혜택")
                                            .font(.system(size: 11, weight: .semibold))
                                            .foregroundColor(.gray)
                                    }

                                    HStack(spacing: 12) {
                                        if benefits.dailyTicketBonus > 0 {
                                            HStack(spacing: 3) {
                                                Image(systemName: "ticket.fill")
                                                    .font(.system(size: 10))
                                                    .foregroundColor(.orange)
                                                Text("+\(benefits.dailyTicketBonus)")
                                                    .font(.system(size: 11, weight: .medium))
                                                    .foregroundColor(.black)
                                            }
                                        }

                                        if benefits.synthesisCostDiscount > 0 {
                                            HStack(spacing: 3) {
                                                Image(systemName: "percent")
                                                    .font(.system(size: 10))
                                                    .foregroundColor(.green)
                                                Text("-\(benefits.synthesisCostDiscount)%")
                                                    .font(.system(size: 11, weight: .medium))
                                                    .foregroundColor(.black)
                                            }
                                        }

                                        if benefits.synthesisRateBonus > 0 {
                                            HStack(spacing: 3) {
                                                Image(systemName: "arrow.up.circle.fill")
                                                    .font(.system(size: 10))
                                                    .foregroundColor(.blue)
                                                Text("+\(benefits.synthesisRateBonus)%")
                                                    .font(.system(size: 11, weight: .medium))
                                                    .foregroundColor(.black)
                                            }
                                        }
                                    }
                                }
                                .padding(.horizontal, 16)
                                .padding(.vertical, 8)
                                .background(Color.yellow.opacity(0.1))
                                .cornerRadius(8)
                                .padding(.top, 8)
                            }
                        }
                        .padding(.top, 16)
                        .id("\(userPoints.totalPoints)_\(userPoints.experiencePoints ?? 0)_\(userPoints.nextLevel?.pointsToNext ?? 0)")

                        /* 상점 버튼 - 주석 처리
                        NavigationLink(destination: ShopView().id(shopViewID)) {
                            HStack(spacing: 12) {
                                Image(systemName: "cart.fill")
                                    .font(.system(size: 20))
                                    .foregroundColor(.white)

                                Text("상점")
                                    .font(.system(size: 17, weight: .semibold))
                                    .foregroundColor(.white)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(Color.black)
                            .cornerRadius(12)
                        }
                        .padding(.horizontal, 40)
                        .padding(.top, 20)
                        */
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 32)
                .background(Color.white)

                // 카드팩 및 컬렉션 정보 (첫 번째 줄)
                HStack(spacing: 0) {
                    // 카드팩 정보
                    VStack(spacing: 8) {
                        HStack(spacing: 4) {
                            Image(systemName: "giftcard.fill")
                                .font(.system(size: 16))
                                .foregroundColor(.orange)
                            Text("\(cardPackService.cardPacks)")
                                .font(.system(size: 24, weight: .bold))
                                .foregroundColor(.black)
                        }
                        Text("카드팩")
                            .font(.system(size: 12))
                            .foregroundColor(.gray)
                    }
                    .frame(maxWidth: .infinity)

                    Divider()
                        .frame(height: 40)

                    // 컬렉션 정보
                    VStack(spacing: 8) {
                        HStack(spacing: 4) {
                            Image(systemName: "square.stack.3d.up.fill")
                                .font(.system(size: 16))
                                .foregroundColor(.blue)
                            Text("\(cardPackService.userCollection?.totalCards ?? 0)")
                                .font(.system(size: 24, weight: .bold))
                                .foregroundColor(.black)
                        }
                        Text("보유 카드")
                            .font(.system(size: 12))
                            .foregroundColor(.gray)
                    }
                    .frame(maxWidth: .infinity)

                    Divider()
                        .frame(height: 40)

                    // 크레딧
                    VStack(spacing: 8) {
                        HStack(spacing: 4) {
                            Image(systemName: "creditcard.fill")
                                .font(.system(size: 16))
                                .foregroundColor(.purple)
                            Text("\(creditService.creditInfo?.credits ?? 0)")
                                .font(.system(size: 24, weight: .bold))
                                .foregroundColor(.black)
                        }
                        Text("크레딧")
                            .font(.system(size: 12))
                            .foregroundColor(.gray)
                    }
                    .frame(maxWidth: .infinity)
                }
                .padding(.vertical, 20)
                .background(Color.white)

                Divider()
                    .frame(height: 1)
                    .background(Color.gray.opacity(0.2))

                // 커뮤니티 활동 정보 (두 번째 줄)
                HStack(spacing: 0) {
                    // 게시글
                    VStack(spacing: 8) {
                        Text("\(communityService.communityStats?.totalPosts ?? 0)")
                            .font(.system(size: 24, weight: .bold))
                            .foregroundColor(.black)
                        Text("게시글")
                            .font(.system(size: 12))
                            .foregroundColor(.gray)
                    }
                    .frame(maxWidth: .infinity)

                    Divider()
                        .frame(height: 40)

                    // 댓글
                    VStack(spacing: 8) {
                        Text("\(communityService.communityStats?.totalComments ?? 0)")
                            .font(.system(size: 24, weight: .bold))
                            .foregroundColor(.black)
                        Text("댓글")
                            .font(.system(size: 12))
                            .foregroundColor(.gray)
                    }
                    .frame(maxWidth: .infinity)

                    Divider()
                        .frame(height: 40)

                    // 좋아요
                    VStack(spacing: 8) {
                        Text("\(communityService.communityStats?.totalLikesReceived ?? 0)")
                            .font(.system(size: 24, weight: .bold))
                            .foregroundColor(.black)
                        Text("받은 좋아요")
                            .font(.system(size: 12))
                            .foregroundColor(.gray)
                    }
                    .frame(maxWidth: .infinity)
                }
                .padding(.vertical, 20)
                .background(Color.white)

                Divider()
                    .padding(.vertical, 8)

                // 메뉴 리스트
                VStack(spacing: 0) {
                    // 관리자 전용 메뉴
                    if communityService.isAdmin {
                        ProfileMenuItem(icon: "person.2.fill", title: "유저 관리", destination: AnyView(AdminUserManagementView()))
                        ProfileMenuItem(icon: "wrench.and.screwdriver.fill", title: "개발 도구", destination: AnyView(AdminDevView()))
                    }

                    /* 설정 메뉴 - 주석 처리
                    ProfileMenuItem(icon: "gearshape.fill", title: "설정", destination: AnyView(SettingsView()))
                    */
                }
                .background(Color.white)

                Divider()
                    .padding(.vertical, 8)

                // 계정 연동 섹션
                VStack(spacing: 0) {
                    // 섹션 헤더
                    HStack {
                        Image(systemName: "link.circle.fill")
                            .font(.system(size: 16))
                            .foregroundColor(.blue)

                        Text("계정 연동")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundColor(.black)

                        Spacer()
                    }
                    .padding(.horizontal, 20)
                    .padding(.vertical, 12)
                    .background(Color.gray.opacity(0.05))

                    // Google 계정 연동 상태
                    HStack(spacing: 12) {
                        Image(systemName: "g.circle.fill")
                            .font(.system(size: 20))
                            .foregroundColor(Color(red: 66/255, green: 133/255, blue: 244/255))

                        VStack(alignment: .leading, spacing: 4) {
                            Text("Google")
                                .font(.system(size: 15, weight: .medium))
                                .foregroundColor(.black)

                            if accountLinkingService.isLinked(provider: "google") {
                                if let googleAccount = accountLinkingService.linkedProviders.first(where: { $0.provider == "google" }) {
                                    Text(googleAccount.email ?? "연동됨")
                                        .font(.system(size: 13))
                                        .foregroundColor(.gray)
                                }
                            } else {
                                Text("연동 안 됨")
                                    .font(.system(size: 13))
                                    .foregroundColor(.gray)
                            }
                        }

                        Spacer()

                        if accountLinkingService.isLinked(provider: "google") {
                            Button(action: {
                                providerToUnlink = "google"
                                showUnlinkConfirm = true
                            }) {
                                Text("연동 해제")
                                    .font(.system(size: 13, weight: .medium))
                                    .foregroundColor(.red)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 6)
                                    .background(Color.red.opacity(0.1))
                                    .cornerRadius(6)
                            }
                        } else {
                            Text("준비 중")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundColor(.gray)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(Color.gray.opacity(0.1))
                                .cornerRadius(6)
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.vertical, 16)
                    .background(Color.white)

                    Divider()
                        .padding(.leading, 52)

                    // Apple 계정 연동 상태
                    HStack(spacing: 12) {
                        Image(systemName: "apple.logo")
                            .font(.system(size: 20))
                            .foregroundColor(.black)

                        VStack(alignment: .leading, spacing: 4) {
                            Text("Apple")
                                .font(.system(size: 15, weight: .medium))
                                .foregroundColor(.black)

                            if accountLinkingService.isLinked(provider: "apple") {
                                if let appleAccount = accountLinkingService.linkedProviders.first(where: { $0.provider == "apple" }) {
                                    Text(appleAccount.email ?? "연동됨")
                                        .font(.system(size: 13))
                                        .foregroundColor(.gray)
                                }
                            } else {
                                Text("연동 안 됨")
                                    .font(.system(size: 13))
                                    .foregroundColor(.gray)
                            }
                        }

                        Spacer()

                        if accountLinkingService.isLinked(provider: "apple") {
                            Button(action: {
                                providerToUnlink = "apple"
                                showUnlinkConfirm = true
                            }) {
                                Text("연동 해제")
                                    .font(.system(size: 13, weight: .medium))
                                    .foregroundColor(.red)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 6)
                                    .background(Color.red.opacity(0.1))
                                    .cornerRadius(6)
                            }
                        } else {
                            Button(action: {
                                showAccountLinking = true
                            }) {
                                Text("연동하기")
                                    .font(.system(size: 13, weight: .medium))
                                    .foregroundColor(.blue)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 6)
                                    .background(Color.blue.opacity(0.1))
                                    .cornerRadius(6)
                            }
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.vertical, 16)
                    .background(Color.white)
                }

                Divider()
                    .padding(.vertical, 8)

                // 로그아웃 버튼
                Button(action: {
                    showLogoutAlert = true
                }) {
                    HStack(spacing: 12) {
                        Image(systemName: "rectangle.portrait.and.arrow.right")
                            .font(.system(size: 16))
                            .foregroundColor(.red)

                        Text("로그아웃")
                            .font(.system(size: 16, weight: .medium))
                            .foregroundColor(.red)

                        Spacer()
                    }
                    .padding(.horizontal, 20)
                    .padding(.vertical, 16)
                    .background(Color.white)
                }

                // 계정 삭제 버튼
                Button(action: {
                    showDeleteAccountAlert = true
                }) {
                    HStack(spacing: 12) {
                        Image(systemName: "trash")
                            .font(.system(size: 16))
                            .foregroundColor(.gray)

                        Text("계정 삭제")
                            .font(.system(size: 16, weight: .medium))
                            .foregroundColor(.gray)

                        Spacer()
                    }
                    .padding(.horizontal, 20)
                    .padding(.vertical, 16)
                    .background(Color.white)
                }

                .padding(.bottom, 80)
            }
        }
        .background(Color(hex: "f8f8f8"))
        .onAppear {
            // 포인트 정보 로드
            Task {
                await pointsService.fetchUserPoints()
                // 연동된 계정 정보 로드
                await accountLinkingService.fetchLinkedProviders()
            }
            // 상점 뷰 ID 갱신 (재진입 시 데이터 새로고침용)
            shopViewID = UUID()
        }
        .sheet(isPresented: $showImagePicker) {
            ProfileImagePicker(image: $selectedImage)
        }
        .onChange(of: selectedImage) { newImage in
            if let image = newImage {
                Task {
                    let result = await profileImageService.uploadProfileImage(image)
                    selectedImage = nil
                }
            }
        }
        .confirmationDialog("프로필 사진 변경", isPresented: $showImageOptions, titleVisibility: .visible) {
            Button("사진 업로드") {
                showImagePicker = true
            }

            if authManager.userProfile?.hasCustomProfileImage == true {
                Button("기본 사진으로 복원", role: .destructive) {
                    Task {
                        let result = await profileImageService.deleteProfileImage()
                    }
                }
            }

            Button("취소", role: .cancel) {}
        }
        .alert("로그아웃", isPresented: $showLogoutAlert) {
            Button("취소", role: .cancel) {}
            Button("로그아웃", role: .destructive) {
                authManager.signOut()
            }
        } message: {
            Text("정말 로그아웃하시겠습니까?")
        }
        .alert("계정 삭제", isPresented: $showDeleteAccountAlert) {
            Button("취소", role: .cancel) {}
            Button("삭제", role: .destructive) {
                Task {
                    let result = await authManager.deleteAccount()
                    switch result {
                    case .success:
                        ToastManager.shared.showSuccess("계정이 삭제되었습니다")
                    case .failure(let error):
                        ToastManager.shared.showError("계정 삭제 실패: \(error.localizedDescription)")
                    }
                }
            }
        } message: {
            Text("계정을 삭제하면 모든 데이터가 영구적으로 삭제되며 복구할 수 없습니다. 정말 삭제하시겠습니까?")
        }
        .sheet(isPresented: $showAccountLinking) {
            AppleLinkingView()
        }
        .alert("계정 연동 해제", isPresented: $showUnlinkConfirm) {
            Button("취소", role: .cancel) {}
            Button("연동 해제", role: .destructive) {
                if let provider = providerToUnlink {
                    Task {
                        let success = await accountLinkingService.unlinkProvider(provider)
                        if success {
                            await accountLinkingService.fetchLinkedProviders()
                        }
                    }
                }
            }
        } message: {
            if let provider = providerToUnlink {
                let providerName = provider == "google" ? "Google" : "Apple"
                Text("\(providerName) 계정 연동을 해제하시겠습니까?")
            }
        }
    }

    // 다음 레벨까지 진행률 계산
    // 레벨별 시작 포인트 테이블 생성 (서버와 동일한 값 사용)
    private func getLevelThresholds() -> [Int: Int] {
        var thresholds: [Int: Int] = [:]
        var cumulativePoints = 0

        for level in 1...99 {
            thresholds[level] = cumulativePoints

            // 다음 레벨까지 필요한 포인트 (서버 로직과 일치)
            var pointsToNext = 0
            if level >= 1 && level < 10 {
                pointsToNext = 100
            } else if level >= 10 && level < 20 {
                pointsToNext = 150
            } else if level >= 20 && level < 30 {
                pointsToNext = 200
            } else if level >= 30 && level < 40 {
                pointsToNext = 300
            } else if level >= 40 && level < 50 {
                pointsToNext = 400
            } else if level >= 50 && level < 60 {
                pointsToNext = 1000  // ✅ 수정: 500 → 1000
            } else if level >= 60 && level < 70 {
                pointsToNext = 1500  // ✅ 수정: 700 → 1500
            } else if level >= 70 && level < 80 {
                pointsToNext = 2500  // ✅ 수정: 900 → 2500
            } else if level >= 80 && level < 90 {
                pointsToNext = 5000  // ✅ 수정: 1200 → 5000
            } else if level >= 90 && level < 99 {
                pointsToNext = 8000  // ✅ 수정: 1500 → 8000 (주요 버그!)
            }

            cumulativePoints += pointsToNext
        }

        return thresholds
    }

    private func progressToNextLevel(_ userPoints: UserPoints) -> CGFloat {
        guard let nextLevel = userPoints.nextLevel else {
            // 최고 레벨이면 100% 표시
            return 1.0
        }

        // experiencePoints 사용 (없으면 totalPoints로 폴백)
        let experiencePoints = userPoints.experiencePoints ?? userPoints.totalPoints

        // 레벨 테이블에서 현재 레벨 시작 포인트 가져오기
        let levelThresholds = getLevelThresholds()
        let currentLevelMinPoints = levelThresholds[userPoints.currentLevel] ?? 0
        let nextLevelMinPoints = nextLevel.requiredPoints

        // 현재 레벨에서의 진행 포인트
        let currentProgress = experiencePoints - currentLevelMinPoints

        // 현재 레벨에서 다음 레벨까지 필요한 포인트
        let requiredForNext = nextLevelMinPoints - currentLevelMinPoints

        // 진행률 계산
        let progress = requiredForNext > 0 ? CGFloat(currentProgress) / CGFloat(requiredForNext) : 0

        return min(max(progress, 0), 1)
    }
}

// MARK: - 프로필 메뉴 아이템
struct ProfileMenuItem: View {
    let icon: String
    let title: String
    let destination: AnyView?

    var body: some View {
        Group {
            if let destination = destination {
                NavigationLink(destination: destination) {
                    MenuItemContent(icon: icon, title: title)
                }
            } else {
                Button(action: {
                }) {
                    MenuItemContent(icon: icon, title: title)
                }
            }
        }
    }
}

struct MenuItemContent: View {
    let icon: String
    let title: String

    var body: some View {
        HStack(spacing: 16) {
            Image(systemName: icon)
                .font(.system(size: 20))
                .foregroundColor(.black)
                .frame(width: 24)

            Text(title)
                .font(.system(size: 16))
                .foregroundColor(.black)

            Spacer()

            Image(systemName: "chevron.right")
                .font(.system(size: 14))
                .foregroundColor(.gray.opacity(0.5))
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 16)
        .background(Color.white)
    }
}

// MARK: - Profile Image Picker
struct ProfileImagePicker: UIViewControllerRepresentable {
    @Binding var image: UIImage?
    @Environment(\.dismiss) private var dismiss

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.delegate = context.coordinator
        picker.sourceType = .photoLibrary
        picker.allowsEditing = true
        return picker
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: ProfileImagePicker

        init(_ parent: ProfileImagePicker) {
            self.parent = parent
        }

        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey : Any]) {
            if let editedImage = info[.editedImage] as? UIImage {
                parent.image = editedImage
            } else if let originalImage = info[.originalImage] as? UIImage {
                parent.image = originalImage
            }
            parent.dismiss()
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            parent.dismiss()
        }
    }
}

// MARK: - Notification Test View

struct NotificationTestView: View {
    @ObservedObject private var notificationService = NotificationService.shared
    @State private var hasPermission = false
    @State private var isCheckingPermission = true
    @State private var showAlert = false
    @State private var alertMessage = ""

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                // 권한 상태 표시
                VStack(spacing: 12) {
                    HStack(spacing: 8) {
                        Image(systemName: hasPermission ? "checkmark.circle.fill" : "xmark.circle.fill")
                            .font(.system(size: 24))
                            .foregroundColor(hasPermission ? .green : .red)

                        Text(hasPermission ? "알림 권한 허용됨" : "알림 권한 필요")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundColor(.black)
                    }

                    if !hasPermission {
                        Button(action: {
                            Task {
                                let granted = await notificationService.requestNotificationPermission()
                                hasPermission = granted
                                if granted {
                                    alertMessage = "알림 권한이 허용되었습니다!"
                                    showAlert = true
                                }
                            }
                        }) {
                            Text("알림 권한 요청")
                                .font(.system(size: 15, weight: .medium))
                                .foregroundColor(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                                .background(Color.blue)
                                .cornerRadius(8)
                        }
                    }
                }
                .padding(20)
                .background(Color.white)
                .cornerRadius(12)

                // 안내 문구
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 6) {
                        Image(systemName: "info.circle.fill")
                            .font(.system(size: 14))
                            .foregroundColor(.blue)
                        Text("테스트 방법")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(.black)
                    }

                    Text("• 버튼을 누르면 1초 후 알림이 발송됩니다\n• 앱을 백그라운드로 전환하여 알림을 확인하세요\n• 알림을 탭하면 해당 화면으로 이동합니다")
                        .font(.system(size: 13))
                        .foregroundColor(.gray)
                        .lineSpacing(4)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(16)
                .background(Color.blue.opacity(0.05))
                .cornerRadius(12)

                // 알림 타입별 테스트 버튼
                VStack(spacing: 12) {
                    Text("알림 타입 선택")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundColor(.black)
                        .frame(maxWidth: .infinity, alignment: .leading)

                    ForEach(NotificationType.allCases, id: \.self) { type in
                        NotificationTestButton(
                            type: type,
                            isEnabled: hasPermission,
                            onTap: {
                                Task {
                                    await notificationService.sendTestNotification(type: type)
                                    alertMessage = "\(type.displayName) 테스트 알림이 1초 후 발송됩니다.\n앱을 백그라운드로 전환하세요!"
                                    showAlert = true
                                }
                            }
                        )
                    }
                }
                .padding(20)
                .background(Color.white)
                .cornerRadius(12)
            }
            .padding(16)
        }
        .background(Color(hex: "f8f8f8"))
        .navigationTitle("노티 테스트")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            Task {
                hasPermission = await notificationService.checkNotificationPermission()
                isCheckingPermission = false
            }
        }
        .alert("알림", isPresented: $showAlert) {
            Button("확인", role: .cancel) {}
        } message: {
            Text(alertMessage)
        }
    }
}

// MARK: - Notification Test Button

struct NotificationTestButton: View {
    let type: NotificationType
    let isEnabled: Bool
    let onTap: () -> Void

    var icon: String {
        switch type {
        case .checkin: return "calendar.badge.checkmark"
        case .ticket: return "ticket.fill"
        case .comment: return "text.bubble.fill"
        case .reply: return "arrowshape.turn.up.left.fill"
        case .leaderboard: return "trophy.fill"
        }
    }

    var color: Color {
        switch type {
        case .checkin: return .green
        case .ticket: return .orange
        case .comment: return .blue
        case .reply: return .purple
        case .leaderboard: return .red
        }
    }

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 16) {
                ZStack {
                    Circle()
                        .fill(color.opacity(0.15))
                        .frame(width: 44, height: 44)

                    Image(systemName: icon)
                        .font(.system(size: 20))
                        .foregroundColor(color)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(type.displayName)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(.black)

                    Text(type.testTitle)
                        .font(.system(size: 13))
                        .foregroundColor(.gray)
                        .lineLimit(1)
                }

                Spacer()

                Image(systemName: "paperplane.fill")
                    .font(.system(size: 16))
                    .foregroundColor(isEnabled ? color : .gray.opacity(0.3))
            }
            .padding(16)
            .background(Color.white)
            .cornerRadius(12)
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(isEnabled ? color.opacity(0.2) : Color.gray.opacity(0.1), lineWidth: 1)
            )
        }
        .disabled(!isEnabled)
        .opacity(isEnabled ? 1.0 : 0.5)
    }
}

// MARK: - Apple 계정 연동 화면
struct AppleLinkingView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var accountLinkingService = AccountLinkingService.shared
    @State private var isProcessing = false
    @State private var errorMessage: String?
    @State private var showSuccess = false

    var body: some View {
        NavigationView {
            VStack(spacing: 32) {
                Spacer()

                // 아이콘
                Image(systemName: "link.circle.fill")
                    .font(.system(size: 80))
                    .foregroundColor(.blue)

                // 설명
                VStack(spacing: 12) {
                    Text("Apple 계정 연동")
                        .font(.system(size: 24, weight: .bold))
                        .foregroundColor(.black)

                    Text("현재 로그인된 계정에\nApple 계정을 연동합니다")
                        .font(.system(size: 15))
                        .foregroundColor(.gray)
                        .multilineTextAlignment(.center)
                }

                Spacer()

                // Apple Sign-In 버튼
                SignInWithAppleButton(
                    onRequest: { request in
                        request.requestedScopes = [.fullName, .email]
                    },
                    onCompletion: { result in
                        Task {
                            await handleAppleSignIn(result)
                        }
                    }
                )
                .signInWithAppleButtonStyle(.black)
                .frame(height: 56)
                .cornerRadius(12)
                .disabled(isProcessing)

                // 에러 메시지
                if let error = errorMessage {
                    Text(error)
                        .font(.system(size: 14))
                        .foregroundColor(.red)
                        .padding(.horizontal, 20)
                        .multilineTextAlignment(.center)
                }

                Button(action: {
                    dismiss()
                }) {
                    Text("취소")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundColor(.gray)
                        .padding(.vertical, 16)
                }
            }
            .padding(.horizontal, 40)
            .padding(.vertical, 32)
            .navigationTitle("계정 연동")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(action: {
                        dismiss()
                    }) {
                        Image(systemName: "xmark")
                            .foregroundColor(.gray)
                    }
                }
            }
        }
        .alert("연동 완료", isPresented: $showSuccess) {
            Button("확인") {
                dismiss()
            }
        } message: {
            Text("Apple 계정이 성공적으로 연동되었습니다!")
        }
    }

    private func handleAppleSignIn(_ result: Result<ASAuthorization, Error>) async {
        isProcessing = true
        errorMessage = nil

        switch result {
        case .success(let authorization):
            if let appleIDCredential = authorization.credential as? ASAuthorizationAppleIDCredential {
                guard let identityToken = appleIDCredential.identityToken,
                      let idTokenString = String(data: identityToken, encoding: .utf8) else {
                    await MainActor.run {
                        errorMessage = "Apple 인증 정보를 가져올 수 없습니다"
                        isProcessing = false
                    }
                    return
                }

                let email = appleIDCredential.email
                var fullName: String? = nil

                if let nameComponents = appleIDCredential.fullName {
                    let firstName = nameComponents.givenName ?? ""
                    let lastName = nameComponents.familyName ?? ""
                    if !firstName.isEmpty || !lastName.isEmpty {
                        fullName = "\(lastName) \(firstName)".trimmingCharacters(in: .whitespaces)
                    }
                }

                // 계정 연동 API 호출
                let success = await accountLinkingService.linkAppleAccount(
                    identityToken: idTokenString,
                    email: email,
                    fullName: fullName
                )

                await MainActor.run {
                    if success {
                        showSuccess = true
                    } else {
                        errorMessage = accountLinkingService.errorMessage ?? "연동에 실패했습니다"
                    }
                    isProcessing = false
                }
            }
        case .failure(let error):
            await MainActor.run {
                if let authError = error as? ASAuthorizationError,
                   authError.code == .canceled {
                    // 사용자가 취소한 경우 에러 메시지 표시 안 함
                } else {
                    errorMessage = "Apple 로그인 실패: \(error.localizedDescription)"
                }
                isProcessing = false
            }
        }
    }
}

#Preview {
    ProfileView()
}
