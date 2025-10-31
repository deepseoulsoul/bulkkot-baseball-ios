import SwiftUI
import AVKit
import WebKit
import PhotosUI

extension Color {
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch hex.count {
        case 3: // RGB (12-bit)
            (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6: // RGB (24-bit)
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8: // ARGB (32-bit)
            (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default:
            (a, r, g, b) = (1, 1, 1, 0)
        }
        self.init(
            .sRGB,
            red: Double(r) / 255,
            green: Double(g) / 255,
            blue:  Double(b) / 255,
            opacity: Double(a) / 255
        )
    }
}

// 특정 모서리만 둥글게 처리하기 위한 Extension
extension View {
    func cornerRadius(_ radius: CGFloat, corners: UIRectCorner) -> some View {
        clipShape(RoundedCorner(radius: radius, corners: corners))
    }
}

struct RoundedCorner: Shape {
    var radius: CGFloat = .infinity
    var corners: UIRectCorner = .allCorners

    func path(in rect: CGRect) -> Path {
        let path = UIBezierPath(
            roundedRect: rect,
            byRoundingCorners: corners,
            cornerRadii: CGSize(width: radius, height: radius)
        )
        return Path(path.cgPath)
    }
}

struct MainTabView: View {
    @State private var selectedTab = 0
    @State private var previousTab = 0 // 이전 탭 추적
    @State private var revealedCardURL: String?
    @State private var isGameInProgress = false // 게임 진행 중 플래그
    @State private var isMysteryBoxOpening = false // 미스터리박스 열기 중 플래그
    @State private var communityRefreshTrigger = false // 커뮤니티 새로고침 트리거
    @State private var communityNavigationPath: [CommunityDestination] = [] // 커뮤니티 네비게이션 경로
    @State private var shareCardObserver: NSObjectProtocol?  // 카드 공유 네비게이션 observer
    @State private var pendingSharedCard: SharedCardInfo?  // 공유할 카드 정보 임시 저장
    @ObservedObject private var assetManager = AssetManager.shared
    @ObservedObject private var updateManager = UpdateNotificationManager.shared
    @ObservedObject private var mysteryBoxService = MysteryBoxService.shared
    @ObservedObject private var cardPackService = CardPackService.shared
    @ObservedObject private var authManager = GoogleSignInManager.shared
    @ObservedObject private var communityNewPostService = CommunityNewPostService.shared
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        ZStack {
            // Content - 각 뷰를 숨기기만 하고 조건부 렌더링 방지
            HomeView(selectedTab: $selectedTab, isMysteryBoxOpening: $isMysteryBoxOpening)
                .opacity(selectedTab == 0 ? 1 : 0)
                .zIndex(selectedTab == 0 ? 1 : 0)

            CollectionView(selectedTab: $selectedTab, highlightedCardURL: revealedCardURL)
                .opacity(selectedTab == 1 ? 1 : 0)
                .zIndex(selectedTab == 1 ? 1 : 0)

            GameView(selectedTab: $selectedTab, revealedCardURL: $revealedCardURL, isGameInProgress: $isGameInProgress)
                .opacity(selectedTab == 2 ? 1 : 0)
                .zIndex(selectedTab == 2 ? 1 : 0)

            CommunityView(refreshTrigger: $communityRefreshTrigger, navigationPath: $communityNavigationPath, pendingSharedCard: $pendingSharedCard)
                .opacity(selectedTab == 3 ? 1 : 0)
                .zIndex(selectedTab == 3 ? 1 : 0)

            ProfileView()
                .opacity(selectedTab == 4 ? 1 : 0)
                .zIndex(selectedTab == 4 ? 1 : 0)

            // Custom Bottom Tab Bar
            VStack {
                Spacer()
                HStack(spacing: 0) {
                    TabBarItem(icon: "house.fill", title: "홈", isSelected: selectedTab == 0) {
                        guard !isGameInProgress && !isMysteryBoxOpening else {
                            return
                        }
                        selectedTab = 0
                    }

                    ZStack(alignment: .topTrailing) {
                        TabBarItem(icon: "square.grid.2x2.fill", title: "컬렉션", isSelected: selectedTab == 1) {
                            guard !isGameInProgress && !isMysteryBoxOpening else {
                                return
                            }

                            // 이미 컬렉션 탭에 있으면 최상단으로 스크롤
                            if selectedTab == 1 {
                                NotificationCenter.default.post(name: .scrollCollectionToTop, object: nil)
                            } else {
                                selectedTab = 1
                            }

                            // 컬렉션 탭 진입 시 배지 제거
                            if updateManager.hasNewCards {
                                updateManager.markAsViewed()
                            }
                        }

                        // Tab Badge
                        if updateManager.hasNewCards {
                            TabBadge()
                        }
                    }

                    TabBarItem(icon: "sparkles", title: "PLAY", isSelected: selectedTab == 2) {
                        guard !isGameInProgress && !isMysteryBoxOpening else { return }
                        selectedTab = 2
                    }

                    ZStack(alignment: .topTrailing) {
                        TabBarItem(icon: "bubble.left.and.bubble.right.fill", title: "커뮤니티", isSelected: selectedTab == 3) {
                            guard !isGameInProgress && !isMysteryBoxOpening else { return }

                            // 이미 커뮤니티 탭에 있고 + 최상위 화면일 때만 새로고침 트리거
                            if selectedTab == 3 {
                                if communityNavigationPath.isEmpty {
                                    communityRefreshTrigger.toggle()
                                }
                            } else {
                                selectedTab = 3
                            }

                            // 커뮤니티 탭 진입 시 새 글 확인 완료 처리
                            Task {
                                await communityNewPostService.markAsChecked()
                            }
                        }

                        // 새 글 알림 Dot
                        if communityNewPostService.hasNewPosts {
                            TabBadge()
                        }
                    }

                    TabBarItem(icon: "person.fill", title: "프로필", isSelected: selectedTab == 4) {
                        guard !isGameInProgress && !isMysteryBoxOpening else { return }
                        selectedTab = 4
                    }
                }
                .opacity(isGameInProgress || isMysteryBoxOpening ? 0.5 : 1.0) // 게임 중이거나 미스터리박스 열 때 탭바를 반투명하게
                .padding(.vertical, 12)
                .padding(.bottom, 20)
                .background(
                    .ultraThinMaterial.opacity(0.9),
                    in: Rectangle()
                )
                .background(Color.black.opacity(0.6))
                .shadow(color: .black.opacity(0.3), radius: 10, y: -5)
            }
            .zIndex(999) // 탭바를 가장 위에 표시

            // Update Toast Notification
            if updateManager.showUpdateToast {
                UpdateToastView(
                    count: updateManager.newCardsCount,
                    isShowing: $updateManager.showUpdateToast
                )
                .onTapGesture {
                    selectedTab = 1 // 컬렉션 탭으로 이동
                    updateManager.showUpdateToast = false
                }
            }
        }
        .toast() // Add toast support to entire app
        .ignoresSafeArea(edges: .bottom)
        .onChange(of: scenePhase) { oldPhase, newPhase in
            if newPhase == .active {
                // 앱이 foreground로 올 때마다 메타데이터 새로고침
                Task {
                    await assetManager.refreshMetadata()
                    // 체크인 상태도 새로고침
                    _ = await PointsService.shared.getCheckinStatus()
                    // 알림 배지 업데이트
                    await NotificationService.shared.fetchUnreadCount()
                }
                // 비디오 목록도 백그라운드에서 조용히 새로고침 (조회수 업데이트)
                VideoDataManager.shared.refreshInBackground()

                // 커뮤니티 새 글 폴링 재시작
                communityNewPostService.startPolling()
            } else if newPhase == .background {
                // 백그라운드로 전환 시 폴링 중지
                communityNewPostService.stopPolling()
            }
        }
        .onAppear {
            // 저장된 새 카드 ID 로드
            assetManager.loadNewCardIds()

            // Notification observers 등록
            setupNotificationObservers()

            // 알림 배지 및 체크인 상태 로드
            Task {
                await NotificationService.shared.fetchUnreadCount()
                _ = await PointsService.shared.getCheckinStatus()
            }

            // 커뮤니티 새 글 폴링 시작
            communityNewPostService.startPolling()
        }
        .onDisappear {
            // Notification observers 제거
            removeNotificationObservers()
        }
        .onChange(of: selectedTab) { oldTab, newTab in
            // 각 탭으로 진입할 때 데이터 새로고침
            Task {
                switch newTab {
                case 0: // 홈 탭
                    await mysteryBoxService.fetchBoxStatus()
                    await cardPackService.fetchCollectionStats()
                    await NotificationService.shared.fetchUnreadCount()

                    // MVP & 라인업 예측 데이터 새로고침
                    let mvpService = MvpService.shared
                    await mvpService.fetchTodayGame()
                    if let gameId = mvpService.todayGame?.game?.id {
                        await mvpService.fetchVoteResults(gameId: gameId)
                        await mvpService.fetchMyVote(gameId: gameId)
                    }
                    await LineupPredictionService.shared.fetchTodayGame()

                case 1: // 컬렉션 탭
                    await cardPackService.fetchCollection()
                    await cardPackService.fetchRarityStats()
                    await cardPackService.fetchCollections()

                case 2: // 게임 탭
                    await cardPackService.fetchCardPacks()

                case 3: // 커뮤니티 탭
                    // 다른 탭에서 온 경우: 위치 유지 + 백그라운드 데이터 업데이트만
                    // (탭 재클릭은 TabBarItem에서 처리 → communityRefreshTrigger.toggle())
                    if oldTab != 3 {
                        // 백그라운드에서 조용히 데이터 업데이트
                        await CommunityService.shared.fetchCategories()

                        let mvpService = MvpService.shared
                        await mvpService.fetchTodayGame()
                        if let gameId = mvpService.todayGame?.game?.id {
                            await mvpService.fetchVoteResults(gameId: gameId)
                        }
                    }

                case 4: // 프로필 탭
                    await cardPackService.refreshAll()
                    await CommunityService.shared.fetchCommunityStats()
                    await mysteryBoxService.fetchBoxStatus()

                default:
                    break
                }
            }

            // 이전 탭 저장
            previousTab = newTab
        }
        .fullScreenCover(isPresented: Binding(
            get: {
                authManager.isSignedIn &&
                authManager.userProfile?.isSuspended == false &&
                authManager.userProfile?.hasAcceptedTerms == false
            },
            set: { _ in }
        )) {
            let _ = print("📋 [EULA] 동의 화면 표시 - isSignedIn: \(authManager.isSignedIn), hasAcceptedTerms: \(authManager.userProfile?.hasAcceptedTerms ?? true)")
            EULAConsentView()
        }
        .fullScreenCover(isPresented: .constant(authManager.isSignedIn && authManager.userProfile?.isSuspended == true)) {
            if let reason = authManager.userProfile?.suspendReason {
                SuspendedAccountView(suspendReason: reason)
            }
        }
    }

    // MARK: - Notification Handling

    private func setupNotificationObservers() {
        NotificationCenter.default.addObserver(
            forName: .navigateToTab,
            object: nil,
            queue: .main
        ) { notification in
            if let tab = notification.object as? Int {
                selectedTab = tab
            }
        }

        NotificationCenter.default.addObserver(
            forName: .navigateToPost,
            object: nil,
            queue: .main
        ) { [self] notification in
            if let userInfo = notification.userInfo,
               let postId = userInfo["postId"] as? Int {
                selectedTab = 3 // 커뮤니티 탭으로 이동
                // 커뮤니티 탭으로 전환 후 약간의 지연을 두고 게시글 상세로 이동
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                    communityNavigationPath.append(.postDetail(postId))
                }
            }
        }

        NotificationCenter.default.addObserver(
            forName: .showLeaderboard,
            object: nil,
            queue: .main
        ) { _ in
            selectedTab = 2 // 게임 탭으로 이동
            // TODO: 리더보드 표시 로직 추가
        }

        // 카드 공유 NotificationCenter 리스너 등록
        shareCardObserver = NotificationCenter.default.addObserver(
            forName: NSNotification.Name("ShareCardToCommunity"),
            object: nil,
            queue: .main
        ) { [self] notification in
            // userInfo에서 SharedCardInfo 추출
            if let userInfo = notification.userInfo,
               let sharedCard = userInfo["sharedCard"] as? SharedCardInfo {
                // 카드 정보 저장하고 커뮤니티 탭으로 전환 후 글쓰기 뷰로 이동
                pendingSharedCard = sharedCard
                selectedTab = 3  // 커뮤니티 탭
                // 커뮤니티 탭으로 전환 후 약간의 지연을 두고 글쓰기 뷰로 이동
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                    communityNavigationPath.append(.writePost)
                }
                print("📤 [카드 공유] 글쓰기 뷰로 이동, cardId=\(sharedCard.cardId)")
            }
        }
    }

    private func removeNotificationObservers() {
        NotificationCenter.default.removeObserver(self, name: .navigateToTab, object: nil)
        NotificationCenter.default.removeObserver(self, name: .navigateToPost, object: nil)
        NotificationCenter.default.removeObserver(self, name: .showLeaderboard, object: nil)

        // 카드 공유 observer 제거
        if let observer = shareCardObserver {
            NotificationCenter.default.removeObserver(observer)
            shareCardObserver = nil
        }
    }
}

struct TabBarItem: View {
    let icon: String
    let title: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 20))
                Text(title)
                    .font(.system(size: 10, weight: .medium))
            }
            .foregroundColor(isSelected ? .white : .gray)
            .frame(maxWidth: .infinity)
        }
    }
}

// Home View Destination
enum HomeDestination: Hashable {
    case notifications
    case postDetail(postId: Int, commentId: Int? = nil)
    case lineupPrediction
    case mvpVote
}

// Home View
struct HomeView: View {
    @Binding var selectedTab: Int
    @Binding var isMysteryBoxOpening: Bool
    @ObservedObject private var videoManager = VideoDataManager.shared
    @ObservedObject private var mysteryBoxService = MysteryBoxService.shared
    @ObservedObject private var notificationService = NotificationService.shared
    @State private var selectedVideo: VideoItem?
    @State private var navigationPath = NavigationPath()
    @Environment(\.scenePhase) var scenePhase

    var body: some View {
        NavigationStack(path: $navigationPath) {
            ZStack {
                if videoManager.isLoading && videoManager.videos.isEmpty {
                    // 로딩 중 - 스켈레톤 효과
                    ScrollView {
                        VStack(spacing: 0) {
                            // Hero 스켈레톤
                            SkeletonHeroVideo()
                                .padding(.bottom, 32)

                            // Recent Videos 스켈레톤
                            VStack(alignment: .leading, spacing: 16) {
                                Rectangle()
                                    .fill(Color.gray.opacity(0.2))
                                    .frame(width: 120, height: 28)
                                    .cornerRadius(6)
                                    .padding(.horizontal, 20)

                                LazyVStack(spacing: 16) {
                                    ForEach(0..<5, id: \.self) { _ in
                                        SkeletonVideoCard()
                                    }
                                }
                                .padding(.horizontal, 20)
                            }
                            .padding(.bottom, 100)
                        }
                    }
                    .background(Color(hex: "f8f8f8"))
                } else if let errorMessage = videoManager.errorMessage, videoManager.videos.isEmpty {
                    // 에러 발생
                    VStack(spacing: 16) {
                        Image(systemName: "exclamationmark.triangle")
                            .font(.system(size: 48))
                            .foregroundColor(.gray)
                        Text(errorMessage)
                            .font(.system(size: 14, weight: .medium))
                            .foregroundColor(.gray)
                            .multilineTextAlignment(.center)
                        Button("다시 시도") {
                            videoManager.fetchVideos()
                        }
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 20)
                        .padding(.vertical, 10)
                        .background(Color.black)
                        .cornerRadius(8)
                    }
                    .padding()
                } else {
                    // 비디오 목록 표시
                    ScrollView {
                        VStack(spacing: 0) {
                            // Hero Section - Latest Video
                            if let latestVideo = videoManager.latestVideo {
                                HeroVideoSection(video: latestVideo, selectedVideo: $selectedVideo, selectedTab: $selectedTab)
                                    .padding(.bottom, 32)
                            }

                            // Recent Acquisitions Carousel
                            // TODO: 나중에 활성화
                            // RecentAcquisitionsCarouselView()
                            //     .padding(.bottom, 32)

                            // 미스터리박스 배너
                            MysteryBoxBannerView(
                                selectedTab: $selectedTab,
                                isMysteryBoxOpening: $isMysteryBoxOpening,
                                navigationPath: $navigationPath
                            )
                                .padding(.bottom, 32)

                            // Banner Section
                            BannerSection()
                                .padding(.bottom, 32)

                            // Recent Videos Grid
                            VStack(alignment: .leading, spacing: 16) {
                                HStack(alignment: .center) {
                                    Text("최신 영상")
                                        .font(.system(size: 22, weight: .bold))
                                        .foregroundColor(.black)

                                    Spacer()

                                    NavigationLink(destination: AllVideosView(videoManager: videoManager, selectedVideo: $selectedVideo)) {
                                        Text("더보기")
                                            .font(.system(size: 15, weight: .medium))
                                            .foregroundColor(.gray)
                                    }
                                }
                                .padding(.horizontal, 20)

                                VideoGridSection(videos: Array(videoManager.allVideos.prefix(3)), selectedVideo: $selectedVideo)
                            }
                            .padding(.bottom, 100)
                        }
                    }
                    .background(Color(hex: "f8f8f8"))
                    .refreshable {
                        videoManager.fetchVideos(forceRefresh: true)
                    }
                }
            }
            .background(Color(hex: "f8f8f8"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    HStack(spacing: 4) {
                        Image("logo")
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(height: 22)
                    }
                }

                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(action: {
                        navigationPath.append(HomeDestination.notifications)
                    }) {
                        ZStack(alignment: .topTrailing) {
                            Image(systemName: "bell.fill")
                                .font(.system(size: 14))
                                .foregroundColor(.white)

                            if notificationService.unreadCount > 0 {
                                ZStack {
                                    Circle()
                                        .fill(Color.red)
                                        .frame(width: 14, height: 14)

                                    Text("\(min(notificationService.unreadCount, 99))")
                                        .font(.system(size: 8, weight: .bold))
                                        .foregroundColor(.white)
                                }
                                .offset(x: 6, y: -6)
                            }
                        }
                        .frame(width: 28, height: 28)
                    }
                }
            }
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbarBackground(.ultraThinMaterial, for: .navigationBar)
            .toolbarBackground(Color.black.opacity(0.3), for: .navigationBar)
            .navigationDestination(for: HomeDestination.self) { destination in
                switch destination {
                case .notifications:
                    NotificationView(navigationPath: $navigationPath)
                case .postDetail(let postId, let commentId):
                    PostDetailView(postId: postId, highlightCommentId: commentId)
                case .lineupPrediction:
                    LineupPredictionView(onNavigateToPost: navigateToPostFromLineup)
                case .mvpVote:
                    MvpVoteView()
                }
            }
        }
        .fullScreenCover(item: $selectedVideo) { video in
            VideoPlayerView(
                videoURL: video.videoURL,
                isPresented: Binding(
                    get: { selectedVideo != nil },
                    set: { if !$0 { selectedVideo = nil } }
                )
            )
        }
        .onAppear {
            // 읽지 않은 알림 개수 조회
            Task {
                await notificationService.fetchUnreadCount()
                // 라인업 예상 게임 정보 조회
                await LineupPredictionService.shared.fetchTodayGame()
                // MVP 투표 게임 정보 조회
                await MvpService.shared.fetchTodayGame()
            }
        }
        .onChange(of: scenePhase) { oldPhase, newPhase in
            if newPhase == .active {
                Task {
                    await notificationService.fetchUnreadCount()
                    await LineupPredictionService.shared.fetchTodayGame()
                    await MvpService.shared.fetchTodayGame()
                }
            }
        }
    }

    func navigateToPostFromLineup(postId: Int) {
        // 라인업 화면만 제거하고 포스트 추가 (스와이프로 뒤로가기 가능하도록)
        if navigationPath.count > 0 {
            navigationPath.removeLast()  // 라인업 화면만 제거
        }
        // 커뮤니티 포스트로 이동
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            self.navigationPath.append(HomeDestination.postDetail(postId: postId, commentId: nil))
        }
    }
}

// Hero Video Section
struct HeroVideoSection: View {
    let video: VideoItem
    @Binding var selectedVideo: VideoItem?
    @Binding var selectedTab: Int
    @StateObject private var playerViewModel = HeroVideoPlayerViewModel()

    /* 비디오 플레이어 - 나중에 다시 사용 가능
    var body: some View {
        ZStack {
            // 비디오 플레이어
            if let player = playerViewModel.player {
                VideoPlayer(player: player)
                    .disabled(true)
            } else {
                Rectangle()
                    .fill(Color.gray)
            }
        }
        .aspectRatio(16/9, contentMode: .fit)
        .clipped()
        .allowsHitTesting(false)
        .onAppear {
            playerViewModel.setupPlayer()
        }
        .onDisappear {
            playerViewModel.cleanup()
        }
    }
    */

    // 이미지 슬라이더
    @State private var currentIndex = 0
    @State private var timer: Timer?
    let heroImages = ["hero01", "hero02", "hero03", "0005"]

    var body: some View {
        // 무한 스크롤을 위해 이미지 3배 복제
        let infiniteImages = heroImages + heroImages + heroImages
        let actualIndex = currentIndex % heroImages.count

        return GeometryReader { geometry in
            ZStack(alignment: .bottom) {
                TabView(selection: $currentIndex) {
                    ForEach(0..<infiniteImages.count, id: \.self) { index in
                        if let uiImage = UIImage(named: infiniteImages[index]) {
                            Image(uiImage: uiImage)
                                .resizable()
                                .aspectRatio(contentMode: .fill)
                                .frame(width: geometry.size.width)
                                .clipped()
                                .tag(index)
                        } else {
                            Rectangle()
                                .fill(Color.gray)
                                .frame(width: geometry.size.width)
                                .overlay(
                                    Text("\(infiniteImages[index]).png를 Assets에 추가해주세요")
                                        .foregroundColor(.white)
                                )
                                .tag(index)
                        }
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
                .allowsHitTesting(false)

                // 터치 영역 (탭으로 플레이 탭 이동)
                Color.clear
                    .contentShape(Rectangle())
                    .onTapGesture {
                        selectedTab = 2 // 플레이 탭으로 이동
                    }
                .onChange(of: currentIndex) { newValue in
                    // 마지막 세트에 도달하면 중간 세트로 점프 (애니메이션 없이)
                    if newValue >= heroImages.count * 2 {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                            currentIndex = heroImages.count
                        }
                    }
                }

                // Custom minimal page indicator
                HStack(spacing: 6) {
                    ForEach(0..<heroImages.count, id: \.self) { index in
                        Circle()
                            .fill(actualIndex == index ? Color.white : Color.white.opacity(0.4))
                            .frame(width: 6, height: 6)
                    }
                }
                .padding(.bottom, 12)
            }
        }
        .aspectRatio(5000.0 / 3338.0, contentMode: .fit)
        .onAppear {
            // 중간 세트에서 시작
            currentIndex = heroImages.count
            startAutoSlide()
        }
        .onDisappear {
            stopAutoSlide()
        }
    }

    private func startAutoSlide() {
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 4.5, repeats: true) { _ in
            withAnimation(.easeInOut(duration: 0.5)) {
                currentIndex += 1
            }
        }
    }

    private func stopAutoSlide() {
        timer?.invalidate()
        timer = nil
    }
}

// Hero Video Player ViewModel
class HeroVideoPlayerViewModel: ObservableObject {
    @Published var player: AVQueuePlayer?
    private var playerLooper: AVPlayerLooper?

    func setupPlayer() {
        guard let url = Bundle.main.url(forResource: "proposal_251021", withExtension: "mp4") else {
            print("❌ [HeroVideo] proposal_251021.mp4 not found")
            return
        }

        let playerItem = AVPlayerItem(url: url)
        let queuePlayer = AVQueuePlayer(playerItem: playerItem)
        queuePlayer.isMuted = true // 소리 끄기
        queuePlayer.automaticallyWaitsToMinimizeStalling = true

        // 무한 루프 설정
        playerLooper = AVPlayerLooper(player: queuePlayer, templateItem: playerItem)

        self.player = queuePlayer
        queuePlayer.play()
    }

    func cleanup() {
        player?.pause()
        playerLooper = nil
        player = nil
    }
}

// Video Grid Section
struct VideoGridSection: View {
    let videos: [VideoItem]
    @Binding var selectedVideo: VideoItem?

    var body: some View {
        LazyVStack(spacing: 16) {
            ForEach(Array(videos.enumerated()), id: \.element.id) { index, video in
                VideoCardView(video: video, selectedVideo: $selectedVideo, isLatest: index == 0)
            }
        }
        .padding(.horizontal, 20)
    }
}

// Video Card View
struct VideoCardView: View {
    let video: VideoItem
    @Binding var selectedVideo: VideoItem?
    var isLatest: Bool = false

    var body: some View {
        Button(action: {
            selectedVideo = video
        }) {
            HStack(alignment: .top, spacing: 12) {
                // Thumbnail
                ZStack(alignment: .bottomTrailing) {
                    if video.thumbnailURL.hasPrefix("http") {
                        CachedAsyncImage(url: video.thumbnailURL)
                            .aspectRatio(16/9, contentMode: .fill)
                    } else {
                        Image(video.thumbnailURL)
                            .resizable()
                            .aspectRatio(16/9, contentMode: .fill)
                    }

                    // Duration Badge
                    Text(video.duration)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background(Color.black.opacity(0.8))
                        .cornerRadius(4)
                        .padding(6)
                }
                .overlay(
                    // NEW Badge (top-left)
                    Group {
                        if isLatest {
                            VStack {
                                HStack {
                                    Text("NEW")
                                        .font(.system(size: 10, weight: .bold))
                                        .foregroundColor(.white)
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 4)
                                        .background(Color.red)
                                        .cornerRadius(4)
                                        .padding(6)
                                    Spacer()
                                }
                                Spacer()
                            }
                        }
                    }
                    , alignment: .topLeading
                )
                .frame(width: 160, height: 90)
                .cornerRadius(8)
                .clipped()

                // Video Info
                VStack(alignment: .leading, spacing: 6) {
                    Text(video.title)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(.black)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)

                    Text(video.description)
                        .font(.system(size: 13))
                        .foregroundColor(.gray)
                        .lineLimit(1)

                    HStack(spacing: 6) {
                        Text(video.viewCountString)
                            .font(.system(size: 12))
                        Text("•")
                            .font(.system(size: 10))
                        Text(video.relativeTimeString)
                            .font(.system(size: 12))
                    }
                    .foregroundColor(.gray.opacity(0.8))
                }

                Spacer()
            }
            .padding(.vertical, 8)
            .padding(.horizontal, 12)
            .background(Color.white)
            .cornerRadius(12)
            .shadow(color: .black.opacity(0.05), radius: 4, x: 0, y: 2)
        }
        .buttonStyle(PlainButtonStyle())
    }
}

// Video Player View Wrapper
struct VideoPlayerView: View {
    let videoURL: String
    @Binding var isPresented: Bool

    var body: some View {
        if let url = URL(string: videoURL) {
            PlayerView(url: url, isPresented: $isPresented)
        } else {
            ZStack {
                Color.black.ignoresSafeArea()
                VStack {
                    Text("Invalid URL")
                        .foregroundColor(.white)
                        .font(.system(size: 24))

                    Text(videoURL)
                        .foregroundColor(.red)
                        .font(.system(size: 12))
                        .padding()

                    Button("닫기") {
                        isPresented = false
                    }
                    .foregroundColor(.white)
                    .padding()
                }
            }
        }
    }
}

// Skeleton Components for Home View
struct SkeletonHeroVideo: View {
    @State private var isAnimating = false

    var body: some View {
        Rectangle()
            .fill(Color.gray.opacity(0.2))
            .aspectRatio(16/9, contentMode: .fill)
            .overlay(
                VStack(alignment: .leading) {
                    Spacer()
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(spacing: 8) {
                            Rectangle()
                                .fill(Color.gray.opacity(0.3))
                                .frame(width: 50, height: 20)
                                .cornerRadius(4)

                            Rectangle()
                                .fill(Color.gray.opacity(0.3))
                                .frame(width: 60, height: 20)
                                .cornerRadius(4)
                        }

                        Rectangle()
                            .fill(Color.gray.opacity(0.3))
                            .frame(height: 24)
                            .cornerRadius(6)

                        Rectangle()
                            .fill(Color.gray.opacity(0.3))
                            .frame(width: 200, height: 16)
                            .cornerRadius(4)
                    }
                    .padding(20)
                }
            )
            .clipped()
            .opacity(isAnimating ? 0.5 : 1.0)
            .onAppear {
                withAnimation(.easeInOut(duration: 0.8).repeatForever(autoreverses: true)) {
                    isAnimating = true
                }
            }
    }
}

struct SkeletonVideoCard: View {
    @State private var isAnimating = false

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            // Thumbnail skeleton
            Rectangle()
                .fill(Color.gray.opacity(0.2))
                .frame(width: 160, height: 90)
                .cornerRadius(8)

            // Info skeleton
            VStack(alignment: .leading, spacing: 6) {
                Rectangle()
                    .fill(Color.gray.opacity(0.2))
                    .frame(height: 16)
                    .cornerRadius(4)

                Rectangle()
                    .fill(Color.gray.opacity(0.2))
                    .frame(height: 16)
                    .cornerRadius(4)

                Rectangle()
                    .fill(Color.gray.opacity(0.2))
                    .frame(height: 14)
                    .cornerRadius(4)

                Spacer()

                Rectangle()
                    .fill(Color.gray.opacity(0.2))
                    .frame(width: 120, height: 12)
                    .cornerRadius(4)
            }

            Spacer()
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 12)
        .background(Color.white)
        .cornerRadius(12)
        .shadow(color: .black.opacity(0.05), radius: 4, x: 0, y: 2)
        .opacity(isAnimating ? 0.5 : 1.0)
        .onAppear {
            withAnimation(.easeInOut(duration: 0.8).repeatForever(autoreverses: true)) {
                isAnimating = true
            }
        }
    }
}

struct GameView: View {
    @Binding var selectedTab: Int
    @Binding var revealedCardURL: String?
    @Binding var isGameInProgress: Bool
    @StateObject private var viewModel = GameViewModel()
    @ObservedObject private var cardPackService = CardPackService.shared
    @ObservedObject private var authManager = GoogleSignInManager.shared
    @State private var dragOffset: CGFloat = 0
    @State private var blinkOpacity: Double = 0.3
    @State private var showCardDetail = false
    @State private var packCounterScale: CGFloat = 1.0
    @State private var showNoPacksOverlay = false
    @State private var showLoginAlert = false
    @State private var delayedCardDetailTask: Task<Void, Never>? = nil
    @State private var showLeaderboard = false
    @State private var showBattleView = false
    @State private var specialCardToShow: (info: SpecialCardInfo, cardId: String)? = nil
    @State private var showSpecialCardEvent = false

    // 남은 팩 개수에 따른 색상
    private var counterColor: Color {
        switch cardPackService.cardPacks {
        case 3...Int.max:
            return .white
        case 1...2:
            return Color(red: 1.0, green: 0.84, blue: 0.0) // 노란색
        case 0:
            return .red
        default:
            return .white
        }
    }

    init(selectedTab: Binding<Int>, revealedCardURL: Binding<String?>, isGameInProgress: Binding<Bool>) {
        self._selectedTab = selectedTab
        self._revealedCardURL = revealedCardURL
        self._isGameInProgress = isGameInProgress

        // NavigationBar 투명하게 설정
        let appearance = UINavigationBarAppearance()
        appearance.configureWithTransparentBackground()
        appearance.backgroundColor = .clear
        appearance.titleTextAttributes = [.foregroundColor: UIColor.black]

        UINavigationBar.appearance().standardAppearance = appearance
        UINavigationBar.appearance().scrollEdgeAppearance = appearance
        UINavigationBar.appearance().compactAppearance = appearance
    }

    // MARK: - Extracted Views

    @ViewBuilder
    private var noPacksOverlayView: some View {
        if showNoPacksOverlay {
            VStack(spacing: 20) {
                Text("모든 카드팩을 사용했습니다!")
                    .font(.system(size: 24, weight: .bold))
                    .foregroundColor(.white)

                Text("커뮤니티 활동으로\n더 많은 카드팩을 획득하세요")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundColor(.white.opacity(0.8))
                    .multilineTextAlignment(.center)

                Text("탭하면 닫힙니다")
                    .font(.system(size: 13, weight: .regular))
                    .foregroundColor(.white.opacity(0.5))
                    .padding(.top, 8)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color.black.opacity(0.7))
            .transition(.opacity)
            .zIndex(100)
            .onTapGesture {
                withAnimation(.easeInOut(duration: 0.3)) {
                    showNoPacksOverlay = false
                }
                // 게임 상태 초기화 및 썸네일 다시 로드
                viewModel.reset()
                viewModel.loadThumbnail()
            }
        }
    }

    @ViewBuilder
    private func thumbnailView(geometry: GeometryProxy) -> some View {
        if !viewModel.showVideo, let thumbnail = viewModel.thumbnail {
            Image(uiImage: thumbnail)
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(width: geometry.size.width)
                .offset(y: min(dragOffset, 0))
        }
    }

    @ViewBuilder
    private var dragInstructionView: some View {
        if !viewModel.showVideo && viewModel.thumbnail != nil {
            ZStack {
                // 메인 안내 (항상 깜빡임)
                VStack(spacing: 16) {
                    Image(systemName: "chevron.down")
                        .font(.system(size: 30, weight: .semibold))
                    Text("아래로 드래그해서 포장을 뜯으세요")
                        .font(.system(size: 16, weight: .medium))
                }
                .foregroundColor(.white)
                .opacity(blinkOpacity)
                .offset(y: 40)
                .onAppear {
                    // 초기값으로 명시적 리셋 후 애니메이션 시작
                    blinkOpacity = 0.3
                    withAnimation(.easeInOut(duration: 1.0).repeatForever(autoreverses: true)) {
                        blinkOpacity = 0.8
                    }
                }

                // 한번에 열기 버튼 (별도 레이어, 2개 이상일 때만 보임)
                if cardPackService.cardPacks >= 2 {
                    VStack {
                        Spacer()
                        Button(action: {
                            if !authManager.isSignedIn {
                                showLoginAlert = true
                            } else {
                                let packsToOpen = min(cardPackService.cardPacks, 10)
                                openMultiplePacks(count: packsToOpen)
                            }
                        }) {
                            HStack(spacing: 6) {
                                Image(systemName: "square.stack.3d.up.fill")
                                    .font(.system(size: 13, weight: .semibold))
                                Text("한번에 \(min(cardPackService.cardPacks, 10))팩 열기")
                                    .font(.system(size: 14, weight: .semibold))
                            }
                            .foregroundColor(.white)
                            .padding(.horizontal, 20)
                            .padding(.vertical, 10)
                            .background(
                                Capsule()
                                    .fill(Color.white.opacity(0.15))
                                    .overlay(
                                        Capsule()
                                            .stroke(Color.white.opacity(0.3), lineWidth: 1)
                                    )
                            )
                        }
                        .opacity(blinkOpacity)
                        .padding(.bottom, 50)
                    }
                }
            }
            .offset(y: -20)
        }
    }

    @ViewBuilder
    private func packageVideoView(geometry: GeometryProxy) -> some View {
        if let player = viewModel.player {
            PackageVideoPlayer(player: player)
                .frame(width: geometry.size.width)
                .opacity(viewModel.showVideo ? 1 : 0)
        }
    }

    @ViewBuilder
    private var cardPopupView: some View {
        if viewModel.showCard {
            Group {
                if let cardId = viewModel.selectedCardURL.components(separatedBy: "/").last?.replacingOccurrences(of: ".png", with: "") {
                    // 1. 로컬 파일 시도
                    if let localURL = AssetManager.shared.getLocalCardImageURL(cardId: cardId),
                       let imageData = try? Data(contentsOf: localURL),
                       let uiImage = UIImage(data: imageData) {
                        Image(uiImage: uiImage)
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(width: 250)
                    }
                    // 2. 원격에서 로딩 (에러 처리 및 타임아웃 추가)
                    else {
                        if viewModel.imageLoadFailed {
                            // 로딩 실패 시 플레이스홀더 + 재시도 버튼
                            VStack(spacing: 12) {
                                Image(systemName: "photo.fill")
                                    .font(.system(size: 60))
                                    .foregroundColor(.gray.opacity(0.5))

                                Text("카드 이미지 로딩 실패")
                                    .font(.system(size: 14, weight: .medium))
                                    .foregroundColor(.gray)

                                if viewModel.isDownloadingAsset {
                                    ProgressView()
                                        .tint(.white)
                                } else {
                                    Button(action: {
                                        retryCardImageLoad(cardId: cardId)
                                    }) {
                                        Text("재시도")
                                            .font(.system(size: 13, weight: .semibold))
                                            .foregroundColor(.white)
                                            .padding(.horizontal, 16)
                                            .padding(.vertical, 8)
                                            .background(Color.blue)
                                            .cornerRadius(8)
                                    }
                                }
                            }
                            .frame(width: 250, height: 350)
                        } else {
                            AsyncImage(url: URL(string: viewModel.selectedCardURL)) { phase in
                                switch phase {
                                case .success(let image):
                                    image
                                        .resizable()
                                        .aspectRatio(contentMode: .fit)
                                        .frame(width: 250)
                                        .onAppear {
                                            viewModel.imageLoadTimeout?.cancel()
                                        }
                                case .failure:
                                    // 실패 시 에셋 다운로드 시도
                                    Color.clear
                                        .frame(width: 250, height: 350)
                                        .onAppear {
                                            downloadMissingCardAsset(cardId: cardId)
                                        }
                                case .empty:
                                    ProgressView()
                                        .tint(.white)
                                        .onAppear {
                                            startImageLoadTimeout(cardId: cardId)
                                        }
                                @unknown default:
                                    ProgressView()
                                        .tint(.white)
                                }
                            }
                        }
                    }
                } else {
                    ProgressView()
                        .tint(.white)
                }
            }
            .scaleEffect(viewModel.cardScale)
            .opacity(viewModel.cardOpacity)
        }
    }

    @ViewBuilder
    private var topUIView: some View {
        VStack(spacing: 0) {
            // 상단 버튼들 (배틀 좌측, 리더보드 우측)
            HStack {
                /* 배틀 버튼 (좌측 상단) - 주석 처리
                NavigationLink(destination: BattleView(), isActive: $showBattleView) {
                    EmptyView()
                }
                .frame(width: 0, height: 0)
                .hidden()

                Button(action: {
                    if !authManager.isSignedIn {
                        showLoginAlert = true
                    } else {
                        showBattleView = true
                    }
                }) {
                    HStack(spacing: 4) {
                        Image(systemName: "flame.fill")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(.orange)
                        Text("배틀")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundColor(.white)
                    }
                }
                .padding(.leading, 20)
                .padding(.top, 10)
                */

                Spacer()

                // 리더보드 버튼 (우측 상단)
                Button(action: {
                    showLeaderboard = true
                }) {
                    HStack(spacing: 4) {
                        Image(systemName: "trophy.fill")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(.yellow)
                        Text("리더보드")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundColor(.white)
                    }
                }
                .padding(.trailing, 20)
                .padding(.top, 10)
            }

            // 팩 카운터 (중앙)
            HStack(spacing: 6) {
                Image(systemName: "shippingbox.fill")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(counterColor)

                Text("카드팩")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(.white.opacity(0.7))

                Text("\(cardPackService.cardPacks)")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(counterColor)
                    .animation(nil, value: cardPackService.cardPacks)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .background(
                Capsule()
                    .fill(Color.black.opacity(0.5))
                    .overlay(
                        Capsule()
                            .stroke(counterColor.opacity(0.2), lineWidth: 1)
                    )
            )
            .scaleEffect(packCounterScale)
            .padding(.top, 30)
            .frame(maxWidth: .infinity)

            Spacer()
        }
        .zIndex(10)
    }

    // MARK: - Card Image Loading Helpers

    /// 이미지 로딩 타임아웃 시작 (10초)
    private func startImageLoadTimeout(cardId: String) {
        viewModel.imageLoadTimeout?.cancel()
        viewModel.imageLoadTimeout = Task {
            try? await Task.sleep(nanoseconds: 10_000_000_000) // 10초 대기

            guard !Task.isCancelled else { return }

            await MainActor.run {
                // 타임아웃 발생 - 에셋 다운로드 시도
                print("⏱️ [CardReveal] Image load timeout for \(cardId)")
                downloadMissingCardAsset(cardId: cardId)
            }
        }
    }

    /// 누락된 카드 에셋 다운로드 (이미지 + 비디오)
    private func downloadMissingCardAsset(cardId: String) {
        guard !viewModel.isDownloadingAsset else { return }

        Task {
            await MainActor.run {
                viewModel.isDownloadingAsset = true
            }

            print("📥 [CardReveal] Downloading missing asset for \(cardId)")

            // 메타데이터가 최신인지 확인 후 갱신
            let cardExists = AssetManager.shared.cards.contains(cardId)
            if !cardExists {
                print("🔄 [CardReveal] Card not in manifest, refreshing metadata...")
                await AssetManager.shared.refreshMetadata()
            }

            // 이미지 다운로드
            await AssetManager.shared.downloadAndSaveImage(cardId: cardId)

            // 비디오도 백그라운드에서 다운로드
            Task.detached(priority: .background) {
                await AssetManager.shared.downloadAndSaveVideo(cardId: cardId)
            }

            // 다운로드 완료 후 재시도
            try? await Task.sleep(nanoseconds: 500_000_000) // 0.5초 대기

            await MainActor.run {
                viewModel.isDownloadingAsset = false

                // 다운로드 성공 여부 확인
                if AssetManager.shared.getLocalCardImageURL(cardId: cardId) != nil {
                    print("✅ [CardReveal] Asset downloaded, reloading...")
                    // 이미지가 로컬에 있으면 뷰 새로고침 (selectedCardURL 재설정)
                    let currentURL = viewModel.selectedCardURL
                    viewModel.selectedCardURL = ""
                    viewModel.selectedCardURL = currentURL
                    viewModel.imageLoadFailed = false
                } else {
                    print("❌ [CardReveal] Asset download failed")
                    viewModel.imageLoadFailed = true
                }
            }
        }
    }

    /// 카드 이미지 로딩 재시도
    private func retryCardImageLoad(cardId: String) {
        viewModel.imageLoadFailed = false
        viewModel.imageLoadTimeout?.cancel()

        // selectedCardURL 재설정으로 AsyncImage 재로딩
        let currentURL = viewModel.selectedCardURL
        viewModel.selectedCardURL = ""
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            viewModel.selectedCardURL = currentURL
        }
    }

    // MARK: - Multi-Pack Opening Function
    private func openMultiplePacks(count: Int) {
        guard authManager.isSignedIn else {
            showLoginAlert = true
            return
        }

        guard cardPackService.cardPacks >= count else {
            ToastManager.shared.showInfo("카드팩이 부족합니다")
            return
        }

        // 게임 시작 - 탭 전환 차단
        isGameInProgress = true

        // 게임 플레이 API 호출
        Task {
            if let gameResponse = await cardPackService.playGame(cardPacksToUse: count) {
                // 모든 결과를 가져옴
                let allResults = gameResponse.allResults

                guard let firstResult = allResults.first else {
                    print("❌ [MultiPack] 첫 번째 결과 없음")
                    return
                }

                // 스페셜 카드 감지
                let specialCard = allResults.first(where: { $0.isSpecial == true })
                if let specialCard = specialCard, let specialInfo = specialCard.specialCard {
                    await MainActor.run {
                        specialCardToShow = (info: specialInfo, cardId: specialCard.cardId)
                    }
                }

                // CardInstance 배열 생성
                let cardInstances = allResults.map { result in
                    CardInstance(
                        instanceId: result.instanceId,
                        cardId: result.cardId,
                        rarity: result.rarity,
                        obtainedAt: ISO8601DateFormatter().string(from: Date()),
                        starRating: result.starRating
                    )
                }

                // 컬렉션 데이터 갱신 (백그라운드에서 먼저 진행)
                await cardPackService.fetchCollection()
                await cardPackService.fetchCollectionStats()
                await cardPackService.fetchRarityStats()

                // 서버에서 받은 첫 번째 카드로 게임 시작 (다중 뽑기 모드)
                await MainActor.run {
                    viewModel.startGame(
                        withCardId: firstResult.cardId,
                        cardInstance: cardInstances.first!,
                        specialVideoUrl: firstResult.specialVideoUrl,
                        skipCardAnimation: true,
                        onVideoComplete: {
                            Task { @MainActor in
                                // 카드 획득 토스트 먼저 표시 (다중 뽑기)
                                ToastManager.shared.showCards(cardInstances.count)

                                // 팩 카운터 애니메이션
                                withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
                                    self.packCounterScale = 1.3
                                }

                                try? await Task.sleep(nanoseconds: 200_000_000)

                                withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
                                    self.packCounterScale = 1.0
                                }

                                // 카드 디테일 표시
                                self.showCardDetail = true
                            }
                        }
                    )

                    // 모든 카드 인스턴스 저장
                    viewModel.currentCardInstances = cardInstances

                    // revealedCardURL 업데이트
                    revealedCardURL = "https://yadug.club/cards/\(firstResult.cardId).png"
                }
            }
        }
    }

    var body: some View {
        NavigationView {
            GeometryReader { geometry in
                ZStack {
                    Color(hex: "1a1a1a").ignoresSafeArea()

                    noPacksOverlayView
                    thumbnailView(geometry: geometry)
                    dragInstructionView
                    packageVideoView(geometry: geometry)
                    cardPopupView
                    topUIView
                }
            .frame(width: geometry.size.width, height: geometry.size.height)
            .gesture(
                DragGesture()
                    .onChanged { value in
                        if !viewModel.showVideo && value.translation.height > 0 {
                            dragOffset = value.translation.height
                        }
                    }
                    .onEnded { value in
                        if !viewModel.showVideo && value.translation.height > 100 {
                            // 로그인 확인
                            guard authManager.isSignedIn else {
                                showLoginAlert = true
                                dragOffset = 0
                                return
                            }

                            // 카드팩 확인
                            guard cardPackService.cardPacks > 0 else {
                                // 카드팩 부족 알림 표시
                                let generator = UINotificationFeedbackGenerator()
                                generator.notificationOccurred(.warning)
                                dragOffset = 0

                                // 카드팩 부족 알림
                                Task { @MainActor in
                                    let alert = UIAlertController(
                                        title: "카드팩이 부족합니다",
                                        message: "커뮤니티 활동으로 카드팩을 획득해보세요",
                                        preferredStyle: .alert
                                    )
                                    alert.addAction(UIAlertAction(title: "확인", style: .default))

                                    if let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
                                       let rootVC = windowScene.windows.first?.rootViewController {
                                        rootVC.present(alert, animated: true)
                                    }
                                }
                                return
                            }

                            // 햅틱 피드백 (드래그 완료)
                            let generator = UIImpactFeedbackGenerator(style: .medium)
                            generator.impactOccurred()

                            // 게임 시작 - 탭 전환 차단
                            isGameInProgress = true

                            // 게임 플레이 API 호출 및 카드팩 감소
                            Task {
                                if let gameResponse = await cardPackService.playGame() {
                                    // 모든 결과를 가져옴 (단일 또는 다중)
                                    let allResults = gameResponse.allResults

                                    guard let firstResult = allResults.first else { return }

                                    // 스페셜 카드 감지
                                    let specialCard = allResults.first(where: { $0.isSpecial == true })
                                    if let specialCard = specialCard, let specialInfo = specialCard.specialCard {
                                        await MainActor.run {
                                            specialCardToShow = (info: specialInfo, cardId: specialCard.cardId)
                                        }
                                    }

                                    // CardInstance 배열 생성
                                    let cardInstances = allResults.map { result in
                                        CardInstance(
                                            instanceId: result.instanceId,
                                            cardId: result.cardId,
                                            rarity: result.rarity,
                                            obtainedAt: ISO8601DateFormatter().string(from: Date()),
                                            starRating: result.starRating
                                        )
                                    }

                                    // 서버에서 받은 첫 번째 카드로 게임 시작 (specialVideoUrl 포함)
                                    await MainActor.run {
                                        viewModel.startGame(
                                            withCardId: firstResult.cardId,
                                            cardInstance: cardInstances.first!,
                                            specialVideoUrl: firstResult.specialVideoUrl
                                        )

                                        // 여러 장인 경우를 위해 모든 카드 인스턴스 저장
                                        viewModel.currentCardInstances = cardInstances

                                        // revealedCardURL 업데이트 (컬렉션에 하이라이트)
                                        revealedCardURL = "https://yadug.club/cards/\(firstResult.cardId).png"
                                    }

                                    // 컬렉션 데이터 갱신
                                    await cardPackService.fetchCollection()
                                    await cardPackService.fetchCollectionStats()
                                    await cardPackService.fetchRarityStats()

                                    // ✅ 카드팩 오픈 이벤트 로깅
                                    await EventLogger.shared.logCardPackOpen(
                                        source: "home",
                                        result: firstResult,
                                        collectionProgress: [
                                            "total_cards": gameResponse.collection.totalCards,
                                            "unique_cards": gameResponse.collection.uniqueCards
                                        ]
                                    )
                                }

                                try? await Task.sleep(nanoseconds: 800_000_000)
                                await MainActor.run {
                                    withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
                                        packCounterScale = 1.3
                                    }

                                    // 햅틱 피드백 (카운터 감소)
                                    let generator = UIImpactFeedbackGenerator(style: .medium)
                                    generator.impactOccurred()

                                    // 스케일 복원
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                                        withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
                                            packCounterScale = 1.0
                                        }
                                    }
                                }
                            }
                        }
                        dragOffset = 0
                    }
            )
        }
        .onAppear {
            packCounterScale = 1.0
            showNoPacksOverlay = false

            // 카드팩 정보 로드
            if authManager.isSignedIn {
                Task {
                    await cardPackService.fetchCardPacks()
                }
            }

            // 초기 로딩만 수행
            if viewModel.thumbnail == nil {
                viewModel.loadThumbnail()
            }
        }
        .onDisappear {
            // 탭을 벗어날 때 상태 초기화
            viewModel.reset()
        }
        .onChange(of: selectedTab) { oldValue, newValue in
            // PLAY 탭(2)으로 이동할 때마다 카드팩 정보 새로고침
            if newValue == 2 && authManager.isSignedIn {
                Task {
                    await cardPackService.fetchCardPacks()
                }
            }
        }
        .onChange(of: viewModel.showCard) { oldValue, newValue in
            if newValue && !showCardDetail {
                // 단일 뽑기: 카드가 나타나면 2초 후 CardDetailView 열기
                // 다중 뽑기는 onVideoComplete에서 바로 열리므로 이미 showCardDetail = true

                // 이전 Task가 있으면 취소
                delayedCardDetailTask?.cancel()

                delayedCardDetailTask = Task {
                    try? await Task.sleep(nanoseconds: 1_000_000_000)
                    if !Task.isCancelled && !showCardDetail {  // Task가 취소되지 않았고, 아직 열리지 않았으면
                        showCardDetail = true
                    }
                }
            }
        }
        .fullScreenCover(isPresented: $showCardDetail) {
            // 다중 뽑기: currentCardInstances 사용, 없으면 단일 카드
            let instances = viewModel.currentCardInstances.isEmpty
                ? (viewModel.currentCardInstance.map { [$0] } ?? [])
                : viewModel.currentCardInstances

            CardDetailView(
                videoURL: viewModel.selectedCardURL.replacingOccurrences(of: ".png", with: ".mp4"),
                specialVideoUrl: viewModel.specialVideoUrl,
                playSound: true,
                cardInstances: instances
            )
        }
        .onChange(of: showCardDetail) { oldValue, newValue in
            if !newValue {
                // CardDetailView가 닫힐 때 - Task 취소 및 상태 초기화
                delayedCardDetailTask?.cancel()
                delayedCardDetailTask = nil
                viewModel.currentCardInstances = []  // 카드 인스턴스 초기화

                // 시트가 닫힐 때 - 스페셜 카드 이벤트 체크
                /* 스페셜 카드 이벤트 뷰 임시 중지
                if specialCardToShow != nil {
                    // 스페셜 카드가 있으면 이벤트 뷰 즉시 표시
                    showSpecialCardEvent = true
                } else {
                */
                    // 스페셜 카드가 없으면 바로 게임 종료 처리
                    specialCardToShow = nil  // 스페셜 카드 정보 초기화
                    isGameInProgress = false

                    if cardPackService.cardPacks == 0 {
                        // 모든 팩을 열었으면 오버레이 표시
                        withAnimation(.easeInOut(duration: 0.3)) {
                            showNoPacksOverlay = true
                        }
                    } else {
                        // 아직 팩이 남아있으면 상태 초기화 + 썸네일 다시 로드
                        viewModel.reset()
                        viewModel.loadThumbnail()
                    }
                // }
            }
        }
        .navigationBarHidden(true)
        .sheet(isPresented: $showLeaderboard) {
            LeaderboardView()
        }
        .fullScreenCover(isPresented: $showSpecialCardEvent) {
            // 스페셜 카드 이벤트 뷰
            if let specialCard = specialCardToShow {
                SpecialCardEventView(
                    specialCardInfo: specialCard.info,
                    cardId: specialCard.cardId,
                    isPresented: $showSpecialCardEvent
                )
                .interactiveDismissDisabled(true)  // 스와이프로 닫기 방지
            } else {
                Color.clear
            }
        }
        .onChange(of: showSpecialCardEvent) { oldValue, newValue in
            if !newValue {
                // 스페셜 카드 이벤트 뷰가 닫힐 때 - 게임 종료 처리
                specialCardToShow = nil
                isGameInProgress = false

                if cardPackService.cardPacks == 0 {
                    // 모든 팩을 열었으면 오버레이 표시
                    withAnimation(.easeInOut(duration: 0.3)) {
                        showNoPacksOverlay = true
                    }
                } else {
                    // 아직 팩이 남아있으면 상태 초기화 + 썸네일 다시 로드
                    viewModel.reset()
                    viewModel.loadThumbnail()
                }
            }
        }
        }
        .alert("로그인이 필요합니다", isPresented: $showLoginAlert) {
            Button("로그인하러 가기") {
                selectedTab = 4 // 프로필 탭으로 이동
            }
            Button("취소", role: .cancel) {}
        } message: {
            Text("게임을 플레이하려면 로그인이 필요합니다")
        }
        .navigationViewStyle(StackNavigationViewStyle())
        .accentColor(.white)
    }
}

class GameViewModel: ObservableObject {
    @Published var player: AVPlayer?
    @Published var thumbnail: UIImage?
    @Published var showVideo = false
    @Published var showCard = false
    @Published var cardScale: CGFloat = 0.3
    @Published var cardOpacity: Double = 0
    @Published var selectedCardURL: String = ""
    @Published var currentCardInstance: CardInstance? // 현재 뽑은 카드 인스턴스
    @Published var currentCardInstances: [CardInstance] = [] // 다중 뽑기 시 모든 카드 인스턴스
    @Published var specialVideoUrl: String? // 플래티넘 카드 특별 영상
    @Published var imageLoadFailed = false // 이미지 로딩 실패 여부
    @Published var isDownloadingAsset = false // 에셋 다운로드 중 여부

    private var hasPlayed = false
    private var timeObserver: Any?
    private var skipCardAnimation = false // 다중 뽑기 시 카드 애니메이션 스킵
    private var onVideoComplete: (() -> Void)? // 비디오 종료 시 콜백
    var imageLoadTimeout: Task<Void, Never>? // 이미지 로딩 타임아웃 태스크 (PlayTab에서 접근 필요)

    var cards: [String] {
        AssetManager.shared.cards.map { APIConfig.cardImageURL(cardId: $0) }
    }

    func loadThumbnail() {
        Task {
            // package03.mp4 사용
            guard let url = Bundle.main.url(forResource: "package03", withExtension: "mp4") else {
                print("❌ [GameViewModel] package03.mp4 not found")
                return
            }

            let asset = AVAsset(url: url)
            let imageGenerator = AVAssetImageGenerator(asset: asset)
            imageGenerator.appliesPreferredTrackTransform = true

            do {
                let cgImage = try imageGenerator.copyCGImage(at: .zero, actualTime: nil)
                await MainActor.run {
                    self.thumbnail = UIImage(cgImage: cgImage)
                }
            } catch {
            }
        }
    }

    func startGame(withCardId cardId: String? = nil, cardInstance: CardInstance? = nil, specialVideoUrl: String? = nil, skipCardAnimation: Bool = false, onVideoComplete: (() -> Void)? = nil) {
        guard !hasPlayed else { return }
        hasPlayed = true

        // 다중 뽑기 플래그 및 콜백 저장
        self.skipCardAnimation = skipCardAnimation
        self.onVideoComplete = onVideoComplete

        // 서버에서 받은 카드 ID와 인스턴스 정보 저장
        if let cardId = cardId {
            self.selectedCardURL = APIConfig.cardImageURL(cardId: cardId)
        }
        self.currentCardInstance = cardInstance
        self.specialVideoUrl = specialVideoUrl

        // 포장지 찢는 효과음 + 햅틱
        Task {
            // 효과음 1초 지연
            try? await Task.sleep(nanoseconds: 1_000_000_000) // 1초 대기
            await MainActor.run {
                AudioManager.shared.playRipSound()
            }

            // 햅틱 추가 0.5초 지연 (총 1.5초)
            try? await Task.sleep(nanoseconds: 500_000_000) // 0.5초 대기
            await HapticManager.shared.playCardRipSequence()
        }

        // Setup video - package03.mp4 사용
        guard let url = Bundle.main.url(forResource: "package03", withExtension: "mp4") else {
            print("❌ [GameViewModel] package03.mp4 not found")
            return
        }

        let playerItem = AVPlayerItem(asset: AVURLAsset(url: url))
        let avPlayer = AVPlayer(playerItem: playerItem)

        self.player = avPlayer

        // 비디오 종료 감지
        NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime,
            object: playerItem,
            queue: .main
        ) { [weak self] _ in
            // 비디오가 끝나면 첫 프레임으로 돌아가기
            avPlayer.seek(to: .zero)
            avPlayer.pause()

            // 썸네일 다시 표시
            Task { @MainActor in
                withAnimation(.easeOut(duration: 0.3)) {
                    self?.showVideo = false
                }
            }
        }

        // Show card animation during video (at 60% of video duration)
        let interval = CMTime(seconds: 0.1, preferredTimescale: 600)
        timeObserver = avPlayer.addPeriodicTimeObserver(forInterval: interval, queue: .main) { [weak self] time in
            guard let self = self,
                  let duration = avPlayer.currentItem?.duration.seconds,
                  duration.isFinite else { return }

            let progress = time.seconds / duration

            // 45% 지점에서 처리 (1초 앞당김)
            if progress >= 0.45 && !self.showCard {
                if self.skipCardAnimation {
                    // 다중 뽑기: 카드 이미지 대신 CardDetailView 표시
                    self.showCard = true // 플래그 설정으로 재실행 방지 (onChange는 트리거하지 않음)
                    self.onVideoComplete?()
                    self.onVideoComplete = nil // 한 번만 실행
                } else {
                    // 단일 뽑기: 카드 애니메이션
                    self.showCardAnimation()
                }
            }
        }


        // Play video
        withAnimation {
            showVideo = true
        }
        avPlayer.play()
    }

    private func showCardAnimation() {
        showCard = true

        // 카드 나타날 때 효과음 재생
        AudioManager.shared.playWhooshSound()

        // Card pop-up animation
        withAnimation(.spring(response: 0.6, dampingFraction: 0.7)) {
            cardScale = 1.0
            cardOpacity = 1.0
        }

        // 토스트 즉시 표시
        Task { @MainActor in
            ToastManager.shared.showCards(1)
        }
    }

    func reset() {
        // 즉시 상태 초기화 (UI가 깜박이지 않도록)
        if let observer = timeObserver {
            player?.removeTimeObserver(observer)
        }
        timeObserver = nil

        player?.pause()
        player = nil

        hasPlayed = false
        showVideo = false
        showCard = false
        cardScale = 0.3
        cardOpacity = 0
        currentCardInstance = nil
        currentCardInstances = []
        specialVideoUrl = nil
        skipCardAnimation = false
        onVideoComplete = nil
        imageLoadFailed = false
        isDownloadingAsset = false
        imageLoadTimeout?.cancel()
        imageLoadTimeout = nil
    }

    deinit {
        if let observer = timeObserver {
            player?.removeTimeObserver(observer)
        }
        imageLoadTimeout?.cancel()
    }
}

struct PackageVideoPlayer: UIViewControllerRepresentable {
    let player: AVPlayer

    func makeUIViewController(context: Context) -> AVPlayerViewController {
        let controller = AVPlayerViewController()
        controller.player = player
        controller.showsPlaybackControls = false
        controller.videoGravity = .resizeAspect
        controller.view.backgroundColor = .clear
        return controller
    }

    func updateUIViewController(_ uiViewController: AVPlayerViewController, context: Context) {
        // player가 변경되면 뷰컨트롤러의 player도 업데이트
        if uiViewController.player !== player {
            uiViewController.player = player
        }
    }
}

// 게시글 데이터 모델
struct PostData: Identifiable {
    let id: Int
    let category: String
    let title: String
    let user: String
    let time: String
    let hasThumbnail: Bool
    let isHot: Bool?  // ← 서버에서 제거됨, 옵셔널로 변경
    let commentCount: Int
    let likeCount: Int
}

// 네비게이션 목적지 타입
enum CommunityDestination: Hashable {
    case writePost
    case postDetail(Int)
    case newPostDetail(Int)  // 신규 작성 게시글 상세 (해시태그 스켈레톤 표시)
    case search
    case partnershipEvent
    case mvpVote  // MVP 투표 뷰
}

struct CommunityView: View {
    @Binding var refreshTrigger: Bool  // 새로고침 트리거
    @Binding var navigationPath: [CommunityDestination]  // 네비게이션 경로 (부모와 공유)
    @Binding var pendingSharedCard: SharedCardInfo?  // 공유할 카드 정보 (부모와 공유)
    @State private var selectedCategory = 0
    @ObservedObject private var communityService = CommunityService.shared
    @ObservedObject private var authManager = GoogleSignInManager.shared
    @State private var isFilterLoading = false
    @State private var postToDelete: Post?
    @State private var showDeleteAlert = false
    @State private var scrollProxy: ScrollViewProxy?  // ScrollViewProxy 저장
    @State private var bannerPosition = Int.random(in: 10...20) // event02 배너 랜덤 위치 (10~20번째 글)
    @State private var mvpVoteObserver: NSObjectProtocol?  // MVP 투표 네비게이션 observer

    // ✅ Analytics 추적
    @State private var feedStartTime: Date?
    @State private var viewedPostIds: Set<Int> = []

    // API에서 받은 카테고리 + "전체" 추가 (공지 제외)
    private var categories: [String] {
        ["전체"] + communityService.categories
            .filter { $0.id != "notice" && (!$0.isAdminOnly || communityService.isAdmin) }
            .map { $0.name }
    }

    private var currentCategory: String {
        guard selectedCategory < categories.count else { return "전체" }
        return categories[selectedCategory]
    }

    // API 호출 시 카테고리 ID 전달 (전체일 때는 nil)
    private var apiCategory: String? {
        if selectedCategory == 0 {
            return nil  // "전체" 선택 시 nil
        }

        // selectedCategory가 1이면 첫 번째 API 카테고리
        let categoryIndex = selectedCategory - 1
        let apiCategories = communityService.categories.filter {
            $0.id != "notice" && (!$0.isAdminOnly || communityService.isAdmin)
        }

        guard categoryIndex < apiCategories.count else { return nil }
        return apiCategories[categoryIndex].id  // ← ID 반환 (예: "free", "trade")
    }

    // 필터 바 뷰 (컴파일러 타입 체크 최적화를 위해 분리)
    private func filterBarView(scrollProxy: ScrollViewProxy) -> some View {
        HStack(spacing: 0) {
            // 좌측: 정렬 토글
            sortToggleView(scrollProxy: scrollProxy)
                .padding(.leading, 16)

            // 구분선
            Rectangle()
                .fill(Color.gray.opacity(0.2))
                .frame(width: 1, height: 24)
                .padding(.horizontal, 16)

            // 우측: 카테고리 칩
            categoryChipsView
        }
        .frame(height: 52)
        .background(Color.white)
    }

    // 정렬 토글 버튼
    private func sortToggleView(scrollProxy: ScrollViewProxy) -> some View {
        HStack(spacing: 1) {
            sortButton(mode: "trending", icon: "flame.fill", label: "트렌딩", scrollProxy: scrollProxy)
            sortButton(mode: "recent", icon: "clock.fill", label: "최신", scrollProxy: scrollProxy)
        }
        .background(
            RoundedRectangle(cornerRadius: 8)
                .stroke(Color.gray.opacity(0.3), lineWidth: 1)
        )
    }

    // 정렬 버튼 (단일)
    private func sortButton(mode: String, icon: String, label: String, scrollProxy: ScrollViewProxy) -> some View {
        let isSelected = communityService.currentSortMode == mode
        let corners: UIRectCorner = mode == "trending" ? [.topLeft, .bottomLeft] : [.topRight, .bottomRight]

        return Button(action: {
            if communityService.currentSortMode != mode {
                communityService.setSortMode(mode)

                // 필터 변경 시 스켈레톤 표시
                withAnimation(.easeInOut(duration: 0.15)) {
                    isFilterLoading = true
                }

                Task { @MainActor in
                    // 최소 표시 시간을 보장하기 위한 타이머
                    let minimumDelay = 1.0

                    // API 호출과 최소 대기 시간을 병렬로 실행
                    async let apiCall: () = communityService.fetchPosts(category: apiCategory, page: 1, sort: mode, forceRefresh: true)
                    async let delayTask: () = {
                        try? await Task.sleep(nanoseconds: UInt64(minimumDelay * 1_000_000_000))
                    }()

                    // 둘 다 완료될 때까지 대기
                    let _ = await (apiCall, delayTask)

                    withAnimation(.easeInOut(duration: 0.2)) {
                        isFilterLoading = false
                    }

                    // 스크롤을 최상단으로 이동 (MVP 섹션/배너부터 보이도록)
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                        withAnimation(.easeInOut(duration: 0.3)) {
                            scrollProxy.scrollTo("mvpRanking", anchor: .top)
                        }
                    }
                }
            }
        }) {
            HStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 13))
                Text(label)
                    .font(.system(size: 13, weight: .medium))
            }
            .foregroundColor(isSelected ? .white : Color.gray)
            .frame(width: 70, height: 36)
            .background(isSelected ? Color(red: 0.0, green: 0.48, blue: 1.0) : Color.clear)
            .cornerRadius(8, corners: corners)
        }
    }

    // 카테고리 칩
    private var categoryChipsView: some View {
        ZStack(alignment: .trailing) {
            // 스크롤뷰
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 20) {
                    ForEach(0..<categories.count, id: \.self) { index in
                        categoryChip(index: index)
                    }
                }
                .padding(.trailing, 40)  // 페이드 영역을 위한 추가 패딩
            }

            // 오른쪽 페이드 그라데이션 (스크롤 힌트)
            LinearGradient(
                gradient: Gradient(colors: [
                    Color.white.opacity(0),
                    Color.white.opacity(0.8),
                    Color.white
                ]),
                startPoint: .leading,
                endPoint: .trailing
            )
            .frame(width: 40)
            .allowsHitTesting(false)  // 터치 이벤트가 아래로 전달되도록
        }
    }

    // 카테고리 칩 (단일)
    private func categoryChip(index: Int) -> some View {
        Button(action: {
            withAnimation(.easeInOut(duration: 0.2)) {
                selectedCategory = index
            }
        }) {
            VStack(spacing: 6) {
                Text(categories[index])
                    .font(.system(size: 15, weight: selectedCategory == index ? .semibold : .medium))
                    .foregroundColor(selectedCategory == index ? .black : Color.gray)

                Rectangle()
                    .fill(selectedCategory == index ? Color.black : Color.clear)
                    .frame(height: 2)
            }
            .frame(minWidth: 44)
            .frame(height: 36)
        }
    }

    // 배민 이벤트 배너 (최상단)
    @ViewBuilder
    private var baeminEventBanner: some View {
        NavigationLink(value: CommunityDestination.partnershipEvent) {
            Image("event01")
                .resizable()
                .aspectRatio(contentMode: .fill)
                .frame(maxWidth: .infinity)
                .clipped()
                .cornerRadius(12)
                .padding(.vertical, 16)
                .padding(.horizontal, 20)
        }
        .buttonStyle(.plain)
    }

    // Event02 배너 (10~20번째 글 사이, 공지글 연결)
    @ViewBuilder
    private var event02Banner: some View {
        if let noticePost = communityService.posts.first(where: { $0.category == "notice" }) {
            NavigationLink(value: CommunityDestination.postDetail(noticePost.id)) {
                Image("event02")
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(maxWidth: .infinity)
                    .clipped()
                    .cornerRadius(12)
                    .padding(.vertical, 16)
                    .padding(.horizontal, 20)
            }
            .buttonStyle(.plain)
        } else {
            // 공지글이 없으면 event02 이미지만 표시
            Image("event02")
                .resizable()
                .aspectRatio(contentMode: .fill)
                .frame(maxWidth: .infinity)
                .clipped()
                .cornerRadius(12)
                .padding(.vertical, 16)
                .padding(.horizontal, 20)
        }
    }

    // Posts List Content
    @ViewBuilder
    private var postsListContent: some View {
        LazyVStack(spacing: 0) {
            // MVP 투표 순위 롤링 뷰
            MvpRankingRollingView()
                .id("mvpRanking")

            Divider()

            /* 배민 이벤트 배너 (최상단) - 주석 처리
            baeminEventBanner
                .id("baeminBanner")

            Divider()
            */

            // 글이 없을 때 플레이스홀더 표시
            if communityService.posts.isEmpty && !communityService.isLoading {
                emptyStatePlaceholder
            }

            ForEach(Array(communityService.posts.enumerated()), id: \.element.id) { index, post in
                // event02 배너를 랜덤 위치에 삽입 (10~20번째 글 사이)
                if index == bannerPosition {
                    event02Banner
                        .id("event02Banner")

                    Divider()
                }

                PostItemView(post: post, showCategoryPrefix: apiCategory == nil)
                    .id(post.id)
                    .onAppear {
                        // ✅ Analytics: 본 게시글 ID 추적
                        viewedPostIds.insert(post.id)
                    }
                    .task(id: post.id) {
                        // Threshold-based prefetching: 마지막 3개 항목 중 하나에 도달하면 다음 페이지 로드
                        let thresholdIndex = communityService.posts.count - 3
                        if let currentIndex = communityService.posts.firstIndex(where: { $0.id == post.id }),
                           currentIndex >= thresholdIndex,
                           communityService.hasNextPage,
                           !communityService.isLoading {
                            await communityService.loadMorePosts()
                        }
                    }
                    .contextMenu {
                        if communityService.isAdmin {
                            Button(role: .destructive) {
                                postToDelete = post
                                showDeleteAlert = true
                            } label: {
                                Label("삭제", systemImage: "trash")
                            }
                        }
                    }
                Divider()
                    .padding(.leading, 20)
            }

            // 로딩 인디케이터 (다음 페이지 로드 중일 때만 표시)
            if communityService.isLoading && communityService.posts.count > 0 {
                HStack {
                    Spacer()
                    ProgressView()
                        .padding()
                    Spacer()
                }
            }
        }
        .padding(.bottom, 80)
        .id("posts")
    }

    // Empty State Placeholder
    @ViewBuilder
    private var emptyStatePlaceholder: some View {
        VStack(spacing: 24) {
            Spacer()
                .frame(height: 80)

            Image(systemName: "bubble.left.and.bubble.right")
                .font(.system(size: 60))
                .foregroundColor(.gray.opacity(0.4))

            VStack(spacing: 12) {
                Text("아직 작성된 글이 없어요")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundColor(.black)

                Text("첫 번째 글을 작성해보세요!")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundColor(.gray)
            }

            Button(action: {
                navigationPath.append(.writePost)
            }) {
                HStack(spacing: 8) {
                    Image(systemName: "plus.circle.fill")
                        .font(.system(size: 16))
                    Text("글 작성하기")
                        .font(.system(size: 16, weight: .semibold))
                }
                .foregroundColor(.white)
                .padding(.horizontal, 24)
                .padding(.vertical, 14)
                .background(Color.black)
                .cornerRadius(12)
            }

            Spacer()
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 20)
    }

    // Skeleton Loading View
    @ViewBuilder
    private var skeletonLoadingView: some View {
        LazyVStack(spacing: 0) {
            ForEach(0..<10, id: \.self) { _ in
                SkeletonPostItem()
                Divider()
                    .padding(.leading, 20)
            }
        }
        .padding(.bottom, 80)
        .id("skeleton")
    }

    // Main Content ScrollView with TabView for Swipe
    @ViewBuilder
    private func mainContentView(scrollProxy: ScrollViewProxy) -> some View {
        TabView(selection: $selectedCategory) {
            ForEach(0..<categories.count, id: \.self) { index in
                ScrollView {
                    if isFilterLoading {
                        skeletonLoadingView
                    } else {
                        postsListContent
                    }
                }
                .background(Color.white)
                .refreshable {
                    await performRefresh()
                }
                .tag(index)
            }
        }
        .tabViewStyle(.page(indexDisplayMode: .never))
        .onChange(of: selectedCategory) { oldValue, newValue in
            // 카테고리 변경 시 스크롤 및 데이터 로딩
            if oldValue != newValue {
                performCategoryChange(scrollProxy: scrollProxy)
            }
        }
    }

    // Floating Action Buttons
    @ViewBuilder
    private var floatingActionButtons: some View {
        VStack(alignment: .trailing, spacing: 12) {
            // 검색 버튼 (글래스모픽)
            NavigationLink(value: CommunityDestination.search) {
                floatingButton(icon: "magnifyingglass")
            }

            // 글쓰기 버튼 (글래스모픽)
            NavigationLink(value: CommunityDestination.writePost) {
                floatingButton(icon: "pencil")
            }
        }
        .padding(.trailing, 20)
        .padding(.bottom, 100)
    }

    // Floating Button Style
    @ViewBuilder
    private func floatingButton(icon: String) -> some View {
        Image(systemName: icon)
            .font(.system(size: 18, weight: .semibold))
            .foregroundColor(.white)
            .frame(width: 52, height: 52)
            .background(
                ZStack {
                    // 블러 배경
                    Color.white.opacity(0.4)

                    // 글래스 효과
                    .blur(radius: 10)
                    .background(
                        RoundedRectangle(cornerRadius: 26)
                            .fill(.ultraThinMaterial)
                    )

                    // 테두리
                    RoundedRectangle(cornerRadius: 26)
                        .stroke(Color.white.opacity(0.5), lineWidth: 1)
                }
            )
            .cornerRadius(26)
            .shadow(color: Color.white.opacity(0.3), radius: 10, x: 0, y: 5)
    }

    var body: some View {
        NavigationStack(path: $navigationPath) {
            ZStack(alignment: .bottomTrailing) {
                // ScrollViewReader를 최상위로 이동
                ScrollViewReader { proxy in
                    VStack(spacing: 0) {
                        // 통합 필터 바
                        filterBarView(scrollProxy: proxy)

                        Divider()

                        // ScrollViewProxy 저장
                        Color.clear
                            .frame(height: 0)
                            .onAppear {
                                scrollProxy = proxy
                            }

                        // Posts List with Lazy Loading
                        mainContentView(scrollProxy: proxy)
                    }
                }

                // FAB (Floating Action Buttons) - 검색 & 글쓰기
                floatingActionButtons
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Text("커뮤니티")
                        .font(.system(size: 20, weight: .bold))
                        .foregroundColor(.black)
                }

                ToolbarItem(placement: .navigationBarTrailing) {
                    UserInfoButton()
                }
            }
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbarBackground(Color.white, for: .navigationBar)
            .toolbarColorScheme(.light, for: .navigationBar)
            .navigationDestination(for: CommunityDestination.self) { destination in
                switch destination {
                case .writePost:
                    WritePostView(sharedCard: pendingSharedCard) { postId in
                        // 카드 공유 정보 초기화
                        pendingSharedCard = nil

                        // Step 1: WritePostView를 제거하여 목록으로 돌아가기
                        if let writePostIndex = navigationPath.lastIndex(where: {
                            if case .writePost = $0 { return true }
                            return false
                        }) {
                            navigationPath.remove(at: writePostIndex)
                        }

                        // Step 2: 충분한 딜레이 후 상세페이지로 이동 (목록이 완전히 렌더링된 후)
                        Task { @MainActor in
                            try? await Task.sleep(nanoseconds: 800_000_000)  // 0.8초 (목록 화면 보여줌)
                            navigationPath.append(.newPostDetail(postId))
                        }

                        // 백그라운드에서 목록 새로고침 (해시태그 생성될 때까지 폴링)
                        Task {
                            // 즉시 새로고침 (해시태그 없는 상태)
                            await communityService.refreshPosts(category: apiCategory)

                            // 3초, 6초, 9초, 12초 후 재시도 (해시태그 생성 대기)
                            for _ in 1...4 {
                                try? await Task.sleep(nanoseconds: 3_000_000_000)
                                await communityService.refreshPosts(category: apiCategory)
                            }
                        }
                    }
                case .postDetail(let postId):
                    PostDetailView(postId: postId)
                        .id("post_\(postId)")
                case .newPostDetail(let postId):
                    // 신규 작성 게시글: 해시태그 스켈레톤 효과 활성화
                    PostDetailView(postId: postId, isNewPost: true)
                        .id("newPost_\(postId)")  // 뷰를 강제로 재생성하여 네비게이션바 초기화
                case .search:
                    CommunitySearchView()
                case .partnershipEvent:
                    PartnershipEventView()
                case .mvpVote:
                    MvpVoteView()
                }
            }
            .tint(.black)
            .onChange(of: refreshTrigger) { _, _ in
                performTabRefresh()
            }
            .onAppear {
                performOnAppear()
            }
            .onDisappear {
                performOnDisappear()
            }
            .onChange(of: authManager.isSignedIn) { _, newValue in
                // 로그인 상태 변경 시 데이터 재로딩
                if newValue {
                    // 로그인됨 - 데이터 로드
                    Task {
                        await communityService.fetchCategories()
                        await communityService.fetchPosts(category: apiCategory, page: 1, forceRefresh: true)
                    }
                } else {
                    // 로그아웃됨 - 데이터는 이미 clearAllData()로 정리됨
                }
            }
            .alert("게시글 삭제", isPresented: $showDeleteAlert) {
                Button("취소", role: .cancel) {}
                Button("삭제", role: .destructive) {
                    if let post = postToDelete {
                        deletePost(post)
                    }
                }
            } message: {
                Text("이 게시글을 삭제하시겠습니까?")
            }
        }
    }

    private func deletePost(_ post: Post) {
        Task {
            let success = await communityService.adminDeletePost(postId: post.id)
            if success {
                // 삭제 성공
            } else if let errorMessage = communityService.errorMessage {
                // 에러 메시지 표시
                print("삭제 실패: \(errorMessage)")
            }
        }
    }

    // Refresh Handler
    private func performRefresh() async {
        // 햅틱 피드백 (새로고침 시작)
        let generator = UIImpactFeedbackGenerator(style: .light)
        generator.impactOccurred()

        // 스켈레톤 표시를 위한 Task 생성
        let task = Task { @MainActor in
            // 스켈레톤 표시
            withAnimation(.easeInOut(duration: 0.15)) {
                isFilterLoading = true
            }

            // 최소 표시 시간을 보장하기 위한 타이머
            let minimumDelay = 1.0

            // API 호출과 최소 대기 시간을 병렬로 실행
            async let apiCall: () = communityService.refreshPosts(category: currentCategory)
            async let delayTask: () = {
                try? await Task.sleep(nanoseconds: UInt64(minimumDelay * 1_000_000_000))
            }()

            // 둘 다 완료될 때까지 대기
            let _ = await (apiCall, delayTask)

            // 스켈레톤 숨김
            withAnimation(.easeInOut(duration: 0.2)) {
                isFilterLoading = false
            }

            // 햅틱 피드백 (새로고침 완료)
            let completionGenerator = UINotificationFeedbackGenerator()
            completionGenerator.notificationOccurred(.success)
        }

        await task.value
    }

    // Category Change Handler
    private func performCategoryChange(scrollProxy: ScrollViewProxy) {
        // 필터 변경 시 스켈레톤 표시
        withAnimation(.easeInOut(duration: 0.15)) {
            isFilterLoading = true
        }

        // API 호출
        Task { @MainActor in
            // 최소 표시 시간을 보장하기 위한 타이머
            let minimumDelay = 1.0

            // API 호출과 최소 대기 시간을 병렬로 실행
            async let apiCall: () = communityService.fetchPosts(category: apiCategory, page: 1, forceRefresh: true)
            async let delayTask: () = {
                try? await Task.sleep(nanoseconds: UInt64(minimumDelay * 1_000_000_000))
            }()

            // 둘 다 완료될 때까지 대기
            let _ = await (apiCall, delayTask)

            withAnimation(.easeInOut(duration: 0.2)) {
                isFilterLoading = false
            }

            // 카테고리 변경 시 MVP 섹션(최상단)으로 스크롤
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                withAnimation(.easeInOut(duration: 0.3)) {
                    scrollProxy.scrollTo("mvpRanking", anchor: .top)
                }
            }
        }
    }

    // Tab Refresh Handler
    private func performTabRefresh() {
        // 탭 재선택 시 최상단으로 스크롤하면서 새로고침
        guard let proxy = scrollProxy else { return }

        // 스켈레톤 표시
        withAnimation(.easeInOut(duration: 0.15)) {
            isFilterLoading = true
        }

        Task { @MainActor in
            // 최소 표시 시간을 보장하기 위한 타이머
            let minimumDelay = 1.0

            // API 호출과 최소 대기 시간을 병렬로 실행
            async let categoriesCall: () = communityService.fetchCategories()
            async let apiCall: () = communityService.refreshPosts(category: apiCategory)
            async let delayTask: () = {
                try? await Task.sleep(nanoseconds: UInt64(minimumDelay * 1_000_000_000))
            }()

            // 모두 완료될 때까지 대기
            let _ = await (categoriesCall, apiCall, delayTask)

            // 스켈레톤 숨김
            withAnimation(.easeInOut(duration: 0.2)) {
                isFilterLoading = false
            }

            // 스크롤을 최상단으로 이동 (MVP 섹션부터 보이도록)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                withAnimation(.easeInOut(duration: 0.3)) {
                    proxy.scrollTo("mvpRanking", anchor: .top)
                }
            }

            // 햅틱 피드백
            let generator = UINotificationFeedbackGenerator()
            generator.notificationOccurred(.success)
        }
    }

    // OnAppear Handler
    private func performOnAppear() {
        // ✅ Analytics 추적 시작
        feedStartTime = Date()
        viewedPostIds = []

        // 카테고리 로드 (로그인 여부와 관계없이 항상 로드)
        Task {
            await communityService.fetchCategories()
        }

        // 초기 데이터 로드 (posts가 비어있고 로그인된 경우에만)
        if communityService.posts.isEmpty && authManager.isSignedIn {
            Task {
                await communityService.fetchPosts(category: apiCategory, page: 1)
            }
        }

        // MVP 투표 데이터 로드
        Task {
            let mvpService = MvpService.shared
            await mvpService.fetchTodayGame()
            if let gameId = mvpService.todayGame?.game?.id {
                await mvpService.fetchVoteResults(gameId: gameId)
            }
        }

        // MVP 투표 뷰로 이동 NotificationCenter 리스너 등록 (중복 방지)
        if mvpVoteObserver == nil {
            mvpVoteObserver = NotificationCenter.default.addObserver(
                forName: NSNotification.Name("NavigateToMvpVote"),
                object: nil,
                queue: .main
            ) { [self] _ in
                navigationPath.append(.mvpVote)
            }
        }
    }

    // OnDisappear Handler
    private func performOnDisappear() {
        // MVP 투표 observer 제거
        if let observer = mvpVoteObserver {
            NotificationCenter.default.removeObserver(observer)
            mvpVoteObserver = nil
        }

        // ✅ Analytics: 피드 조회 이벤트 로깅
        if let startTime = feedStartTime {
            let duration = Date().timeIntervalSince(startTime)

            Task {
                await EventLogger.shared.logCommunityFeedView(
                    category: currentCategory,
                    postsViewed: Array(viewedPostIds),
                    sessionDuration: duration,
                    scrollDistance: nil
                )
            }
        }
    }
}

// Skeleton PostItem
struct SkeletonPostItem: View {
    @State private var isAnimating = false

    var body: some View {
        HStack(alignment: .center, spacing: 14) {
            // Left Content
            VStack(alignment: .leading, spacing: 8) {
                // Title skeleton (2 lines)
                VStack(alignment: .leading, spacing: 4) {
                    Rectangle()
                        .fill(Color.gray.opacity(0.2))
                        .frame(height: 16)
                        .cornerRadius(4)

                    Rectangle()
                        .fill(Color.gray.opacity(0.2))
                        .frame(width: 200, height: 16)
                        .cornerRadius(4)
                }

                // Category + User skeleton
                HStack(spacing: 6) {
                    Rectangle()
                        .fill(Color.gray.opacity(0.2))
                        .frame(width: 40, height: 12)
                        .cornerRadius(4)

                    Rectangle()
                        .fill(Color.gray.opacity(0.2))
                        .frame(width: 60, height: 12)
                        .cornerRadius(4)
                }

                // Time + Engagement skeleton
                HStack(spacing: 10) {
                    Rectangle()
                        .fill(Color.gray.opacity(0.2))
                        .frame(width: 50, height: 11)
                        .cornerRadius(4)

                    Rectangle()
                        .fill(Color.gray.opacity(0.2))
                        .frame(width: 30, height: 11)
                        .cornerRadius(4)

                    Rectangle()
                        .fill(Color.gray.opacity(0.2))
                        .frame(width: 30, height: 11)
                        .cornerRadius(4)
                }
            }

            Spacer(minLength: 12)

            // Thumbnail skeleton
            Rectangle()
                .fill(Color.gray.opacity(0.2))
                .frame(width: 70, height: 70)
                .cornerRadius(8)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 16)
        .background(Color.white)
        .opacity(isAnimating ? 0.5 : 1.0)
        .onAppear {
            withAnimation(.easeInOut(duration: 0.8).repeatForever(autoreverses: true)) {
                isAnimating = true
            }
        }
    }
}

struct PostItemView: View {
    let post: Post
    let showCategoryPrefix: Bool  // 카테고리 접두사 표시 여부 (전체 보기일 때 true)
    @ObservedObject private var authManager = GoogleSignInManager.shared
    @ObservedObject private var communityService = CommunityService.shared

    private var isAdmin: Bool {
        guard let userProfile = authManager.userProfile else {
            return false
        }
        return userProfile.email == "djdeevy@gmail.com"
    }

    // 카테고리 이름 가져오기
    private var categoryName: String? {
        guard showCategoryPrefix && post.category != "notice" else {
            return nil
        }
        return communityService.categories.first(where: { $0.id == post.category })?.name
    }

    private func levelColor(for level: Int) -> Color {
        switch level {
        case 1...10:   return Color(red: 0.8, green: 0.5, blue: 0.2)   // Bronze
        case 11...20:  return Color(red: 0.75, green: 0.75, blue: 0.75) // Silver
        case 21...30:  return Color(red: 1.0, green: 0.84, blue: 0.0)  // Gold
        case 31...40:  return Color(red: 0.7, green: 0.9, blue: 1.0)   // Platinum
        case 41...50:  return Color(red: 0.7, green: 0.9, blue: 1.0)   // Diamond
        case 51...60:  return Color(red: 0.6, green: 0.4, blue: 0.8)   // Master (Purple)
        case 61...70:  return Color(red: 0.5, green: 0.2, blue: 0.7)   // Grandmaster (Deep Purple)
        case 71...80:  return Color(red: 1.0, green: 0.6, blue: 0.0)   // Challenger (Orange)
        case 81...90:  return Color(red: 1.0, green: 0.84, blue: 0.0)  // Legend (Gold)
        case 91...99:  return Color(red: 1.0, green: 0.2, blue: 0.4)   // Immortal (Red/Pink)
        default: return .gray
        }
    }

    private func formatTime(_ dateString: String) -> String {
        // ISO8601 포맷으로 파싱
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]

        guard let utcDate = formatter.date(from: dateString) else {
            // fallback: 밀리초 없는 포맷 시도
            formatter.formatOptions = [.withInternetDateTime]
            guard let date = formatter.date(from: dateString) else {
                return dateString
            }
            return formatTimeInterval(from: date)
        }

        return formatTimeInterval(from: utcDate)
    }

    private func formatTimeInterval(from date: Date) -> String {
        let interval = Date().timeIntervalSince(date)
        let minutes = Int(interval / 60)
        let hours = Int(interval / 3600)
        let days = Int(interval / 86400)
        let weeks = Int(interval / 604800)
        let months = Int(interval / 2592000)

        if months > 0 {
            return "\(months)개월 전"
        } else if weeks > 0 {
            return "\(weeks)주 전"
        } else if days > 0 {
            return "\(days)일 전"
        } else if hours > 0 {
            return "\(hours)시간 전"
        } else if minutes > 0 {
            return "\(minutes)분 전"
        } else {
            return "방금"
        }
    }

    var body: some View {
        NavigationLink(value: CommunityDestination.postDetail(post.id)) {
            HStack(alignment: .center, spacing: 14) {
                // Left Content
                VStack(alignment: .leading, spacing: 8) {
                    // 제목 + 공지 배지 (인라인)
                    HStack(spacing: 6) {
                        // 공지 배지
                        if post.category == "notice" {
                            HStack(spacing: 4) {
                                Image(systemName: "megaphone.fill")
                                    .font(.system(size: 11))
                                Text("공지")
                                    .font(.system(size: 12, weight: .bold))
                            }
                            .foregroundColor(.white)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Color(red: 0.0, green: 0.48, blue: 1.0))
                            .cornerRadius(4)
                        }

                        // Title (카테고리 접두사 포함 가능)
                        if let categoryName = categoryName {
                            // 전체 보기: [카테고리명] 제목 (수평 중앙 정렬)
                            HStack(alignment: .center, spacing: 4) {
                                Text("[\(categoryName)]")
                                    .font(.system(size: 13, weight: .medium))
                                    .foregroundColor(.gray)

                                Text(post.title)
                                    .font(.system(size: 16, weight: .semibold))
                                    .foregroundColor(.black)
                                    .lineLimit(2)
                                    .multilineTextAlignment(.leading)
                            }
                        } else {
                            // 필터 적용 또는 공지: 제목만
                            Text(post.title)
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundColor(.black)
                                .lineLimit(post.category == "notice" ? nil : 2)
                                .multilineTextAlignment(.leading)
                        }
                    }

                    // User + Level + Hashtags (공지글은 제외)
                    if post.category != "notice" {
                        HStack(spacing: 6) {
                            Text(post.user.displayName)
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(.black)

                            if let level = post.user.level {
                                Text("Lv.\(level)")
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundColor(levelColor(for: level))
                            }

                            // Hashtags
                            if let hashtags = post.hashtags, !hashtags.isEmpty {
                                HStack(spacing: 4) {
                                    ForEach(hashtags, id: \.self) { tag in
                                        Text("#\(tag)")
                                            .font(.system(size: 11, weight: .medium))
                                            .foregroundColor(Color(red: 0.0, green: 0.48, blue: 1.0))
                                    }
                                }
                            }
                        }
                    }

                    // Time + Engagement
                    HStack(spacing: 10) {
                        Text(formatTime(post.createdAt))
                            .font(.system(size: 11))
                            .foregroundColor(.gray.opacity(0.5))

                        HStack(spacing: 8) {
                            HStack(spacing: 3) {
                                Image(systemName: "bubble.left")
                                    .font(.system(size: 11))
                                    .foregroundColor(.gray.opacity(0.6))
                                Text("\(post.commentCount)")
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundColor(.gray.opacity(0.6))
                            }

                            if isAdmin {
                                HStack(spacing: 3) {
                                    Image(systemName: post.isLiked ? "heart.fill" : "heart")
                                        .font(.system(size: 11))
                                        .foregroundColor(post.isLiked ? .red : .gray.opacity(0.6))
                                    Text("\(post.likeCount)")
                                        .font(.system(size: 11, weight: .medium))
                                        .foregroundColor(.gray.opacity(0.6))
                                }

                                HStack(spacing: 3) {
                                    Image(systemName: "eye")
                                        .font(.system(size: 11))
                                        .foregroundColor(.gray.opacity(0.6))
                                    Text("\(post.viewCount ?? 0)")
                                        .font(.system(size: 11, weight: .medium))
                                        .foregroundColor(.gray.opacity(0.6))
                                }
                            }
                        }
                    }
                }

                Spacer(minLength: 12)

                // Right Thumbnail (공지글은 썸네일 제거)
                if post.category != "notice" {
                    Group {
                        if let cardImageUrl = post.sharedCardImageUrl {
                            // 카드 공유글: 카드 이미지 사용 (비율 유지)
                            CachedAsyncImage(url: cardImageUrl)
                                .aspectRatio(contentMode: .fit)
                        } else if let thumbnails = post.thumbnails, let firstThumbnail = thumbnails.first {
                            // 일반 글: 첫 번째 썸네일 사용
                            CachedAsyncImage(url: firstThumbnail)
                                .aspectRatio(contentMode: .fill)
                        } else {
                            Rectangle()
                                .fill(Color.clear)
                        }
                    }
                    .frame(width: 70, height: 70)
                    .cornerRadius(8)
                    .clipped()
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(PlainButtonStyle())
        .padding(.horizontal, 20)
        .padding(.vertical, 16)
        .background(Color.white)
    }
}

struct CommentData: Identifiable {
    let id = UUID()
    let username: String
    let time: String
    let content: String
    let hasImage: Bool
    var likes: Int
}


struct CommentItemView: View {
    let comment: Comment
    let onDelete: () -> Void
    let onLike: () -> Void
    let onReply: () -> Void
    let isNested: Bool
    @ObservedObject private var communityService = CommunityService.shared
    @ObservedObject private var authManager = GoogleSignInManager.shared
    @State private var showDeleteAlert = false

    private func levelColor(for level: Int) -> Color {
        switch level {
        case 1...10:   return Color(red: 0.8, green: 0.5, blue: 0.2)   // Bronze
        case 11...20:  return Color(red: 0.75, green: 0.75, blue: 0.75) // Silver
        case 21...30:  return Color(red: 1.0, green: 0.84, blue: 0.0)  // Gold
        case 31...40:  return Color(red: 0.7, green: 0.9, blue: 1.0)   // Platinum
        case 41...50:  return Color(red: 0.7, green: 0.9, blue: 1.0)   // Diamond
        case 51...60:  return Color(red: 0.6, green: 0.4, blue: 0.8)   // Master (Purple)
        case 61...70:  return Color(red: 0.5, green: 0.2, blue: 0.7)   // Grandmaster (Deep Purple)
        case 71...80:  return Color(red: 1.0, green: 0.6, blue: 0.0)   // Challenger (Orange)
        case 81...90:  return Color(red: 1.0, green: 0.84, blue: 0.0)  // Legend (Gold)
        case 91...99:  return Color(red: 1.0, green: 0.2, blue: 0.4)   // Immortal (Red/Pink)
        default: return .gray
        }
    }

    private func formatTime(_ dateString: String) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]

        guard let utcDate = formatter.date(from: dateString) else {
            formatter.formatOptions = [.withInternetDateTime]
            guard let date = formatter.date(from: dateString) else {
                return dateString
            }
            return formatTimeInterval(from: date)
        }

        return formatTimeInterval(from: utcDate)
    }

    private func formatTimeInterval(from date: Date) -> String {
        let interval = Date().timeIntervalSince(date)
        let minutes = Int(interval / 60)
        let hours = Int(interval / 3600)
        let days = Int(interval / 86400)
        let weeks = Int(interval / 604800)
        let months = Int(interval / 2592000)

        if months > 0 {
            return "\(months)개월 전"
        } else if weeks > 0 {
            return "\(weeks)주 전"
        } else if days > 0 {
            return "\(days)일 전"
        } else if hours > 0 {
            return "\(hours)시간 전"
        } else if minutes > 0 {
            return "\(minutes)분 전"
        } else {
            return "방금"
        }
    }

    private func deleteComment() {
        Task {
            let success = await communityService.deleteComment(commentId: comment.id)

            if success {
                // 햅틱 피드백
                let generator = UINotificationFeedbackGenerator()
                generator.notificationOccurred(.success)

                // 댓글 목록 새로고침
                onDelete()
            }
        }
    }

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            // 대댓글 들여쓰기
            if isNested {
                Spacer()
                    .frame(width: 20)

                // 대댓글 연결선
                Rectangle()
                    .fill(Color.gray.opacity(0.2))
                    .frame(width: 2)
                    .padding(.trailing, 10)
            }

            HStack(alignment: .top, spacing: 12) {
                // Avatar (프로필 사진)
                if let profileImageURL = comment.user.profileImage, let url = URL(string: profileImageURL) {
                    AsyncImage(url: url) { image in
                        image
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                    } placeholder: {
                        Circle()
                            .fill(Color.gray.opacity(0.3))
                    }
                    .frame(width: 36, height: 36)
                    .clipShape(Circle())
                } else {
                    Circle()
                        .fill(Color.gray.opacity(0.3))
                        .frame(width: 36, height: 36)
                        .overlay(
                            Text(String(comment.user.displayName.prefix(1)))
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundColor(.white)
                        )
                }

            VStack(alignment: .leading, spacing: 10) {
                // Username + Level & Time
                HStack(spacing: 6) {
                    // Nickname + Level
                    HStack(spacing: 4) {
                        Text(comment.user.displayName)
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(.black)

                        if let level = comment.user.level {
                            Text("Lv.\(level)")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundColor(levelColor(for: level))
                        }
                    }

                    Text(formatTime(comment.createdAt))
                        .font(.system(size: 12))
                        .foregroundColor(.gray)

                    Spacer()

                    // Delete button (for comment author or admin)
                    if let userId = authManager.userProfile?.userId,
                       let userIdInt = Int(userId),
                       (userIdInt == comment.user.id || communityService.isAdmin) {
                        Button(action: {
                            showDeleteAlert = true
                        }) {
                            Image(systemName: "ellipsis")
                                .font(.system(size: 14))
                                .foregroundColor(.gray)
                                .frame(width: 32, height: 32)
                        }
                    }
                }

                // Comment content
                Text(comment.content)
                    .font(.system(size: 14))
                    .foregroundColor(.black)
                    .fixedSize(horizontal: false, vertical: true)

                // Image attachment
                if let imageURL = comment.image {
                    NavigationLink(destination: ImageDetailView(imageURL: imageURL)) {
                        CachedAsyncImage(url: imageURL)
                            .aspectRatio(contentMode: .fill)
                            .frame(width: 140, height: 140)
                            .cornerRadius(8)
                            .clipped()
                    }
                }

                // Comment actions
                HStack(spacing: 16) {
                    Button(action: {
                        onLike()
                    }) {
                        HStack(spacing: 4) {
                            Image(systemName: comment.isLiked ? "heart.fill" : "heart")
                                .font(.system(size: 13))
                            if comment.likeCount > 0 {
                                Text("\(comment.likeCount)")
                                    .font(.system(size: 13))
                            }
                        }
                        .foregroundColor(comment.isLiked ? .red : .gray)
                    }

                    // 답글 버튼 (대댓글에서는 숨김)
                    if !isNested {
                        Button(action: {
                            onReply()
                        }) {
                            Text("답글")
                                .font(.system(size: 13))
                                .foregroundColor(.gray)
                        }
                    }
                }
                .padding(.top, 2)
            }

            Spacer()
        }
        }  // HStack 닫기
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .background(Color.white)
        .alert("댓글 삭제", isPresented: $showDeleteAlert) {
            Button("취소", role: .cancel) {}
            Button("삭제", role: .destructive) {
                deleteComment()
            }
        } message: {
            Text("댓글을 삭제하시겠습니까?")
        }
    }
}

// Banner Section
// Mystery Box Banner View
struct MysteryBoxBannerView: View {
    @Binding var selectedTab: Int
    @Binding var isMysteryBoxOpening: Bool
    @Binding var navigationPath: NavigationPath
    @ObservedObject var mysteryBoxService = MysteryBoxService.shared
    @ObservedObject var cardPackService = CardPackService.shared
    @ObservedObject var pointsService = PointsService.shared  // ← 전역 상태 사용
    @ObservedObject var authManager = GoogleSignInManager.shared
    @State private var showVideoPlayer = false
    @State private var initialBoxCount: Int?
    @State private var timeUntilReset: String = ""
    @State private var countdownTimer: Timer?
    @State private var showLoginSheet = false
    @State private var pendingAction: PendingAction? = nil
    @State private var specialCardToShow: (info: SpecialCardInfo, cardId: String)? = nil
    @State private var showSpecialCardEvent = false

    enum PendingAction {
        case openMysteryBox
        case performCheckIn
        case goToCollection
    }

    // hasCheckedIn은 이제 pointsService.hasCheckedInToday로 대체

    private func performCheckIn() {
        // 햅틱 피드백
        let generator = UINotificationFeedbackGenerator()
        generator.notificationOccurred(.success)

        // API 호출
        Task {
            let result = await pointsService.dailyCheckin()

            if result != nil {
                // 출석 성공 (상태는 PointsService에서 자동 업데이트)
            } else {
                // 실패 시 토스트는 이미 PointsService에서 처리됨
                print("❌ [DailyCheckIn] 출석 체크 실패")
            }
        }
    }

    private func updateCountdown(resetTime: String) {
        // ISO8601 파싱 (fractionalSeconds 포함/미포함 모두 지원)
        let isoFormatter = ISO8601DateFormatter()
        isoFormatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]

        var resetDate = isoFormatter.date(from: resetTime)

        // fractionalSeconds 없는 경우도 시도
        if resetDate == nil {
            isoFormatter.formatOptions = [.withInternetDateTime]
            resetDate = isoFormatter.date(from: resetTime)
        }

        guard let resetDate = resetDate else {
            print("🔴 [MysteryBox] Failed to parse resetTime: \(resetTime)")
            timeUntilReset = ""
            return
        }

        let now = Date()
        let timeInterval = resetDate.timeIntervalSince(now)

        if timeInterval <= 0 {
            timeUntilReset = ""
            // 리셋 시간이 지났으면 박스 상태 새로고침
            Task {
                await mysteryBoxService.fetchBoxStatus()
            }
            return
        }

        let hours = Int(timeInterval) / 3600
        let minutes = (Int(timeInterval) % 3600) / 60
        let seconds = Int(timeInterval) % 60

        timeUntilReset = String(format: "%02d:%02d:%02d", hours, minutes, seconds)
    }

    private func startCountdownTimer(resetTime: String) {
        countdownTimer?.invalidate()
        updateCountdown(resetTime: resetTime)

        countdownTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { _ in
            updateCountdown(resetTime: resetTime)
        }
    }

    private func stopCountdownTimer() {
        countdownTimer?.invalidate()
        countdownTimer = nil
    }

    var body: some View {
        return ZStack {
            if let videoURL = Bundle.main.url(forResource: "mb", withExtension: "mp4") {
                // 로그인하지 않은 경우 미리보기 표시
                let isLoggedIn = authManager.isSignedIn
                let boxStatus = mysteryBoxService.boxStatus
                let hasBoxes = isLoggedIn ? (boxStatus?.availableBoxes ?? 0) > 0 : false

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(0..<5, id: \.self) { index in
                            if index == 0 {
                                // 미스터리박스 버튼
                                Button(action: {
                                    if !isLoggedIn {
                                        pendingAction = .openMysteryBox
                                        showLoginSheet = true
                                        return
                                    }
                                    guard hasBoxes else {
                                        return
                                    }
                                    initialBoxCount = boxStatus?.availableBoxes
                                    isMysteryBoxOpening = true
                                    showVideoPlayer = true
                                }) {
                                    VStack(spacing: 6) {
                                        Image(systemName: "shippingbox.fill")
                                            .font(.system(size: 18))
                                            .foregroundColor(.black)

                                        Text("미스터리 박스")
                                            .font(.system(size: 10, weight: .semibold))
                                            .foregroundColor(.black)

                                        if !isLoggedIn {
                                            Text("×5")
                                                .font(.system(size: 13, weight: .bold))
                                                .foregroundColor(.black)
                                                .padding(.horizontal, 8)
                                                .padding(.vertical, 3)
                                                .background(Color.black.opacity(0.05))
                                                .cornerRadius(10)
                                        } else if hasBoxes {
                                            Text("×\(boxStatus?.availableBoxes ?? 0)")
                                                .font(.system(size: 13, weight: .bold))
                                                .foregroundColor(.black)
                                                .padding(.horizontal, 8)
                                                .padding(.vertical, 3)
                                                .background(Color.black.opacity(0.05))
                                                .cornerRadius(10)
                                        } else {
                                            Text(timeUntilReset.isEmpty ? "×0" : timeUntilReset)
                                                .font(.system(size: 13, weight: .bold))
                                                .foregroundColor(.black)
                                                .monospacedDigit()
                                                .padding(.horizontal, 8)
                                                .padding(.vertical, 3)
                                                .background(Color.black.opacity(0.05))
                                                .cornerRadius(10)
                                        }
                                    }
                                    .frame(width: 100)
                                    .padding(.vertical, 14)
                                    .background(Color.white)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 10)
                                            .stroke(Color.black.opacity(0.1), lineWidth: 1)
                                    )
                                    .cornerRadius(10)
                                    .shadow(color: Color.black.opacity(0.05), radius: 4, x: 0, y: 2)
                                }
                                .buttonStyle(.plain)
                            } else if index == 1 {
                                // 데일리 체크인 버튼
                                Button(action: {
                                    if !isLoggedIn {
                                        pendingAction = .performCheckIn
                                        showLoginSheet = true
                                        return
                                    }
                                    guard pointsService.hasCheckedInToday != true else {
                                        print("⚠️ [DailyCheckIn] 이미 출석 완료")
                                        ToastManager.shared.showInfo("이미 출석 체크를 완료했습니다")
                                        return
                                    }
                                    performCheckIn()
                                }) {
                                    VStack(spacing: 6) {
                                        Image(systemName: !isLoggedIn ? "calendar.badge.plus" : (pointsService.hasCheckedInToday == true ? "calendar.badge.checkmark" : "calendar.badge.plus"))
                                            .font(.system(size: 18))
                                            .foregroundColor(.black)

                                        Text("데일리 체크인")
                                            .font(.system(size: 10, weight: .semibold))
                                            .foregroundColor(.black)

                                        // 로그인 안했을 때 "TAP!", 체크인 완료 시 카운트다운, 미완료 시 "TAP!"
                                        if !isLoggedIn {
                                            Text("TAP!")
                                                .font(.system(size: 13, weight: .bold))
                                                .foregroundColor(.black)
                                                .padding(.horizontal, 8)
                                                .padding(.vertical, 3)
                                                .background(Color.black.opacity(0.05))
                                                .cornerRadius(10)
                                        } else if pointsService.hasCheckedInToday == true {
                                            CountdownTimerView()
                                        } else {
                                            Text("TAP!")
                                                .font(.system(size: 13, weight: .bold))
                                                .foregroundColor(.black)
                                                .padding(.horizontal, 8)
                                                .padding(.vertical, 3)
                                                .background(Color.black.opacity(0.05))
                                                .cornerRadius(10)
                                        }
                                    }
                                    .frame(width: 100)
                                    .padding(.vertical, 14)
                                    .background(Color.white)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 10)
                                            .stroke(Color.black.opacity(0.1), lineWidth: 1)
                                    )
                                    .cornerRadius(10)
                                    .shadow(color: Color.black.opacity(0.05), radius: 4, x: 0, y: 2)
                                }
                                .buttonStyle(.plain)
                            } else if index == 2 {
                                // 라인업 예상 버튼
                                Button(action: {
                                    if !isLoggedIn {
                                        showLoginSheet = true
                                        return
                                    }
                                    navigationPath.append(HomeDestination.lineupPrediction)
                                }) {
                                    VStack(spacing: 6) {
                                        Image(systemName: "list.number")
                                            .font(.system(size: 18))
                                            .foregroundColor(.black)

                                        Text("라인업 예상")
                                            .font(.system(size: 10, weight: .semibold))
                                            .foregroundColor(.black)

                                        LineupCountdownView()
                                    }
                                    .frame(width: 100)
                                    .padding(.vertical, 14)
                                    .background(Color.white)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 10)
                                            .stroke(Color.black.opacity(0.1), lineWidth: 1)
                                    )
                                    .cornerRadius(10)
                                    .shadow(color: Color.black.opacity(0.05), radius: 4, x: 0, y: 2)
                                }
                                .buttonStyle(.plain)
                            } else if index == 3 {
                                // MVP 투표 버튼
                                Button(action: {
                                    if !isLoggedIn {
                                        showLoginSheet = true
                                        return
                                    }
                                    navigationPath.append(HomeDestination.mvpVote)
                                }) {
                                    VStack(spacing: 6) {
                                        Image(systemName: "star.fill")
                                            .font(.system(size: 18))
                                            .foregroundColor(.black)

                                        Text("MVP 투표")
                                            .font(.system(size: 10, weight: .semibold))
                                            .foregroundColor(.black)

                                        MvpCountdownView()
                                    }
                                    .frame(width: 100)
                                    .padding(.vertical, 14)
                                    .background(Color.white)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 10)
                                            .stroke(Color.black.opacity(0.1), lineWidth: 1)
                                    )
                                    .cornerRadius(10)
                                    .shadow(color: Color.black.opacity(0.05), radius: 4, x: 0, y: 2)
                                }
                                .buttonStyle(.plain)
                            } else if index == 4 {
                                // 컬렉션 완성도 버튼
                                Button(action: {
                                    if !isLoggedIn {
                                        pendingAction = .goToCollection
                                        showLoginSheet = true
                                        return
                                    }
                                    selectedTab = 1  // Navigate to collection tab
                                }) {
                                    VStack(spacing: 6) {
                                        Image(systemName: "square.grid.3x3.fill")
                                            .font(.system(size: 18))
                                            .foregroundColor(.black)

                                        Text("컬렉션 완성도")
                                            .font(.system(size: 10, weight: .semibold))
                                            .foregroundColor(.black)

                                        Text(String(format: "%.1f%%", isLoggedIn ? (cardPackService.collectionStats?.stats.completionRate ?? 0.0) : 0.0))
                                            .font(.system(size: 13, weight: .bold))
                                            .foregroundColor(.black)
                                            .padding(.horizontal, 8)
                                            .padding(.vertical, 3)
                                            .background(Color.black.opacity(0.05))
                                            .cornerRadius(10)
                                    }
                                    .frame(width: 100)
                                    .padding(.vertical, 14)
                                    .background(Color.white)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 10)
                                            .stroke(Color.black.opacity(0.1), lineWidth: 1)
                                    )
                                    .cornerRadius(10)
                                    .shadow(color: Color.black.opacity(0.05), radius: 4, x: 0, y: 2)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .padding(.horizontal, 20)
                }
                .padding(.trailing, -20)
                .background(
                    NavigationLink(
                        destination: FullscreenVideoPlayerView(
                            isMysteryBoxOpening: $isMysteryBoxOpening,
                            videoURL: videoURL,
                            onVideoEnd: { rewardType in
                                // 아무 동작도 하지 않음 - 원래 탭에 머물기
                            },
                            onSpecialCard: { info, cardId in
                                specialCardToShow = (info: info, cardId: cardId)
                                // 스페셜 카드 이벤트 뷰 임시 중지
                                /* 미스터리박스 뷰가 완전히 닫힐 때까지 갭 추가
                                Task { @MainActor in
                                    try? await Task.sleep(nanoseconds: 1_000_000_000) // 1초
                                    showSpecialCardEvent = true
                                }
                                */
                            }
                        ),
                        isActive: $showVideoPlayer
                    ) {
                        EmptyView()
                    }
                    .hidden()
                )
            }
        }
        .fullScreenCover(isPresented: $showLoginSheet) {
            NavigationView {
                LoginView()
                    .toolbar {
                        ToolbarItem(placement: .navigationBarLeading) {
                            Button(action: {
                                showLoginSheet = false
                            }) {
                                Image(systemName: "xmark")
                                    .font(.system(size: 16, weight: .semibold))
                                    .foregroundColor(.black)
                            }
                        }
                    }
                    .navigationBarTitleDisplayMode(.inline)
            }
        }
        .fullScreenCover(isPresented: $showSpecialCardEvent, onDismiss: {
            specialCardToShow = nil
        }) {
            if let specialCard = specialCardToShow {
                SpecialCardEventView(
                    specialCardInfo: specialCard.info,
                    cardId: specialCard.cardId,
                    isPresented: $showSpecialCardEvent
                )
                .interactiveDismissDisabled(true)
            } else {
                Color.clear
            }
        }
        .onAppear {
            initialBoxCount = nil
            Task {
                await mysteryBoxService.fetchBoxStatus()
                await cardPackService.fetchCollectionStats()

                // 서버에서 체크인 상태 가져오기 (전역 상태 자동 업데이트)
                _ = await pointsService.getCheckinStatus()

                // 타이머 시작
                if let boxStatus = mysteryBoxService.boxStatus, boxStatus.availableBoxes == 0 {
                    startCountdownTimer(resetTime: boxStatus.nextResetAt)
                }
            }
        }
        .onDisappear {
            stopCountdownTimer()
        }
        .onChange(of: authManager.isSignedIn) { isSignedIn in
            if isSignedIn {
                showLoginSheet = false

                // 로그인 성공 후 모든 데이터 새로고침
                Task {
                    await mysteryBoxService.fetchBoxStatus()
                    await cardPackService.fetchCollectionStats()
                    await pointsService.getCheckinStatus()

                    // 박스 상태에 따라 타이머 시작
                    await MainActor.run {
                        if let boxStatus = mysteryBoxService.boxStatus, boxStatus.availableBoxes == 0 {
                            startCountdownTimer(resetTime: boxStatus.nextResetAt)
                        }
                    }

                    // 데이터 로드 완료 후 pendingAction 실행
                    if let action = pendingAction {
                        // UI 업데이트를 위해 메인 스레드에서 실행
                        await MainActor.run {
                            // 약간의 딜레이를 주어 시트가 닫히는 애니메이션 후 실행
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                                switch action {
                                case .openMysteryBox:
                                    // 미스터리박스 열기
                                    if let boxStatus = mysteryBoxService.boxStatus, boxStatus.availableBoxes > 0 {
                                        initialBoxCount = boxStatus.availableBoxes
                                        isMysteryBoxOpening = true
                                        showVideoPlayer = true
                                    } else {
                                        // 미스터리박스가 없을 경우 안내
                                        ToastManager.shared.showInfo("미스터리 박스가 모두 소진되었습니다")
                                    }

                                case .performCheckIn:
                                    // 체크인 실행
                                    if pointsService.hasCheckedInToday == true {
                                        ToastManager.shared.showInfo("이미 출석 체크를 완료했습니다")
                                    } else {
                                        performCheckIn()
                                    }

                                case .goToCollection:
                                    // 컬렉션 탭으로 이동
                                    selectedTab = 1
                                }

                                // pendingAction 초기화
                                pendingAction = nil
                            }
                        }
                    }
                }
            }
        }
    }
}

struct BannerSection: View {
    @State private var showWebView = false

    var body: some View {
        Button(action: {
            showWebView = true
        }) {
            CachedAsyncImage(url: "https://yadug.club/banners/banner01.png")
                .aspectRatio(contentMode: .fill)
                .frame(maxWidth: .infinity)
                .clipped()
        }
        .buttonStyle(.plain)
        .background(
            NavigationLink(destination: WebViewScreen(url: "https://team-fighters.store/"), isActive: $showWebView) {
                EmptyView()
            }
            .hidden()
        )
    }
}

// WebView Screen
struct WebViewScreen: View {
    let url: String
    @Environment(\.presentationMode) var presentationMode
    @StateObject private var webViewModel = WebViewModel()

    var body: some View {
        WebView(urlString: url, viewModel: webViewModel)
            .padding(.bottom, 49) // TabBar height
            .navigationBarTitleDisplayMode(.inline)
            .navigationBarBackButtonHidden(true)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button(action: {
                        webViewModel.goBack()
                    }) {
                        HStack(spacing: 4) {
                            Image(systemName: "chevron.left")
                                .font(.system(size: 16, weight: .semibold))
                            Text("뒤로")
                                .font(.system(size: 16))
                        }
                        .foregroundColor(.black)
                    }
                    .disabled(!webViewModel.canGoBack)
                    .opacity(webViewModel.canGoBack ? 1 : 0.3)
                }

                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(action: {
                        presentationMode.wrappedValue.dismiss()
                    }) {
                        Image(systemName: "xmark")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundColor(.black)
                    }
                }
            }
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbarBackground(Color.white, for: .navigationBar)
            .toolbarColorScheme(.light, for: .navigationBar)
    }
}

class WebViewModel: ObservableObject {
    @Published var canGoBack = false
    var webView: WKWebView?

    func goBack() {
        webView?.goBack()
    }
}

struct WebView: UIViewRepresentable {
    let urlString: String
    let viewModel: WebViewModel

    func makeUIView(context: Context) -> WKWebView {
        let webView = WKWebView()
        webView.navigationDelegate = context.coordinator
        viewModel.webView = webView
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        if webView.url == nil, let url = URL(string: urlString) {
            let request = URLRequest(url: url)
            webView.load(request)
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(viewModel: viewModel)
    }

    class Coordinator: NSObject, WKNavigationDelegate {
        let viewModel: WebViewModel

        init(viewModel: WebViewModel) {
            self.viewModel = viewModel
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            viewModel.canGoBack = webView.canGoBack
        }

        func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) {
            viewModel.canGoBack = webView.canGoBack
        }
    }
}

// Inline Reply Input View (댓글 아래에 표시되는 답글 입력 폼)
struct InlineReplyInputView: View {
    @Binding var commentText: String
    @Binding var commentImage: UIImage?
    @FocusState.Binding var isCommentFocused: Bool
    @Binding var showCommentImagePicker: Bool
    @Binding var isSubmitting: Bool
    let replyToUsername: String
    let onSubmit: () -> Void
    let onCancel: () -> Void

    @ObservedObject private var authManager = GoogleSignInManager.shared

    var body: some View {
        VStack(spacing: 0) {
            // 답글 모드 헤더
            HStack(spacing: 8) {
                Image(systemName: "arrowshape.turn.up.left")
                    .font(.system(size: 12))
                    .foregroundColor(.blue)

                Text("\(replyToUsername)님에게 답글")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(.blue)

                Spacer()

                Button(action: onCancel) {
                    Text("취소")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(.gray)
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 10)
            .background(Color.blue.opacity(0.05))

            // 입력 필드
            HStack(spacing: 12) {
                // 내 프로필 사진
                if let profileImageURL = authManager.userProfile?.profileImageURL, let url = URL(string: profileImageURL) {
                    AsyncImage(url: url) { image in
                        image
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                    } placeholder: {
                        Circle()
                            .fill(Color.gray.opacity(0.3))
                    }
                    .frame(width: 32, height: 32)
                    .clipShape(Circle())
                } else {
                    Circle()
                        .fill(Color.gray.opacity(0.3))
                        .frame(width: 32, height: 32)
                        .overlay(
                            Text(authManager.userProfile?.nickname?.prefix(1).uppercased() ?? "나")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(.white)
                        )
                }

                HStack(spacing: 8) {
                    // 이미지 추가 버튼
                    Button(action: {
                        showCommentImagePicker = true
                    }) {
                        Image(systemName: "photo")
                            .font(.system(size: 18))
                            .foregroundColor(commentImage == nil ? .gray : .blue)
                    }
                    .disabled(commentImage != nil || isSubmitting)

                    TextField("답글을 입력하세요", text: $commentText, axis: .vertical)
                        .font(.system(size: 14))
                        .foregroundColor(.black)
                        .lineLimit(1...3)
                        .focused($isCommentFocused)
                        .submitLabel(.send)
                        .disabled(isSubmitting)
                        .onSubmit {
                            onSubmit()
                        }

                    if !commentText.isEmpty {
                        if isSubmitting {
                            ProgressView()
                                .frame(width: 24, height: 24)
                        } else {
                            Button(action: onSubmit) {
                                Image(systemName: "arrow.up.circle.fill")
                                    .font(.system(size: 24))
                                    .foregroundColor(.blue)
                            }
                            .disabled(isSubmitting)
                        }
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(Color.gray.opacity(isSubmitting ? 0.1 : 0.15))
                .cornerRadius(20)
                .animation(.easeInOut(duration: 0.2), value: commentText.isEmpty)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 10)

            // 이미지 미리보기
            if let commentImage = commentImage {
                HStack {
                    ZStack(alignment: .topTrailing) {
                        Image(uiImage: commentImage)
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                            .frame(width: 60, height: 60)
                            .cornerRadius(8)
                            .clipped()
                            .opacity(isSubmitting ? 0.5 : 1.0)

                        if !isSubmitting {
                            Button(action: {
                                self.commentImage = nil
                            }) {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.system(size: 18))
                                    .foregroundColor(.white)
                                    .background(Circle().fill(Color.black.opacity(0.6)))
                            }
                            .offset(x: 6, y: -6)
                        }
                    }
                    .padding(.leading, 44)

                    Spacer()
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 10)
            }
        }
        .background(Color.white)
        .overlay(
            Rectangle()
                .stroke(Color.blue.opacity(0.3), lineWidth: 2)
        )
        .padding(.bottom, 300)  // 키보드를 위한 충분한 공간 확보
    }
}

// Comment Input View
struct CommentInputView: View {
    @Binding var commentText: String
    @Binding var commentImage: UIImage?
    @FocusState.Binding var isCommentFocused: Bool
    @Binding var showCommentImagePicker: Bool
    @Binding var isSubmitting: Bool
    let onSubmit: () -> Void
    let scrollProxy: ScrollViewProxy
    let replyToUsername: String?
    let onCancelReply: (() -> Void)?
    let profileImageURL: String?
    let nickname: String?

    var body: some View {
        VStack(spacing: 0) {
            // 답글 모드 표시
            if let replyToUsername = replyToUsername {
                HStack(spacing: 8) {
                    Image(systemName: "arrowshape.turn.up.left")
                        .font(.system(size: 12))
                        .foregroundColor(.gray)

                    Text("\(replyToUsername)님에게 답글")
                        .font(.system(size: 13))
                        .foregroundColor(.gray)

                    Spacer()

                    Button(action: {
                        onCancelReply?()
                    }) {
                        Image(systemName: "xmark")
                            .font(.system(size: 12))
                            .foregroundColor(.gray)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 8)
                .background(Color.blue.opacity(0.05))
            }

            // 업로드 중 상태 표시
            if isSubmitting {
                HStack(spacing: 8) {
                    ProgressView()
                        .progressViewStyle(CircularProgressViewStyle(tint: .black))
                        .scaleEffect(0.8)
                    Text(commentImage != nil ? "이미지 업로드 중..." : "댓글 등록 중...")
                        .font(.system(size: 13))
                        .foregroundColor(.black.opacity(0.6))
                }
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity)
                .background(Color.gray.opacity(0.1))
            }

            // 이미지 미리보기
            if let commentImage = commentImage {
                HStack {
                    ZStack(alignment: .topTrailing) {
                        Image(uiImage: commentImage)
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                            .frame(width: 60, height: 60)
                            .cornerRadius(8)
                            .clipped()
                            .opacity(isSubmitting ? 0.5 : 1.0)

                        if !isSubmitting {
                            Button(action: {
                                self.commentImage = nil
                            }) {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.system(size: 18))
                                    .foregroundColor(.white)
                                    .background(Circle().fill(Color.black.opacity(0.6)))
                            }
                            .offset(x: 6, y: -6)
                        }
                    }
                    .padding(.leading, 48)

                    Spacer()
                }
                .padding(.top, 8)
                .padding(.horizontal, 20)
            }

            HStack(spacing: 12) {
                // 내 프로필 사진
                if let profileImageURL = profileImageURL, let url = URL(string: profileImageURL) {
                    AsyncImage(url: url) { image in
                        image
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                    } placeholder: {
                        Circle()
                            .fill(Color.gray.opacity(0.3))
                    }
                    .frame(width: 36, height: 36)
                    .clipShape(Circle())
                } else {
                    Circle()
                        .fill(Color.gray.opacity(0.3))
                        .frame(width: 36, height: 36)
                        .overlay(
                            Text(nickname?.prefix(1).uppercased() ?? "나")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundColor(.white)
                        )
                }

                HStack(spacing: 8) {
                    // 이미지 추가 버튼
                    Button(action: {
                        showCommentImagePicker = true
                    }) {
                        Image(systemName: "photo")
                            .font(.system(size: 20))
                            .foregroundColor(commentImage == nil ? .gray : .blue)
                    }
                    .disabled(commentImage != nil || isSubmitting)

                    TextField("댓글을 입력하세요", text: $commentText, axis: .vertical)
                        .font(.system(size: 14))
                        .foregroundColor(.black)
                        .lineLimit(1...3)
                        .focused($isCommentFocused)
                        .submitLabel(.return)
                        .disabled(isSubmitting)

                    if !commentText.isEmpty {
                        if isSubmitting {
                            ProgressView()
                                .frame(width: 28, height: 28)
                        } else {
                            Button(action: onSubmit) {
                                Image(systemName: "arrow.up.circle.fill")
                                    .font(.system(size: 28))
                                    .foregroundColor(.black)
                            }
                            .disabled(isSubmitting)
                        }
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(Color.gray.opacity(isSubmitting ? 0.1 : 0.15))
                .cornerRadius(20)
                .animation(.easeInOut(duration: 0.2), value: commentText.isEmpty)
            }
            .id("commentInput")
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
        }
        .background(Color.white)
        .onChange(of: replyToUsername) { oldValue, newValue in
            // 답글 모드로 전환될 때 자동으로 포커싱
            if newValue != nil && oldValue == nil {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                    isCommentFocused = true
                }
            }
        }
    }
}

// Comment Image Picker (single image only)
struct CommentImagePicker: UIViewControllerRepresentable {
    @Binding var selectedImage: UIImage?
    @Environment(\.dismiss) var dismiss

    func makeUIViewController(context: Context) -> PHPickerViewController {
        var config = PHPickerConfiguration()
        config.filter = .images
        config.selectionLimit = 1

        let picker = PHPickerViewController(configuration: config)
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: PHPickerViewController, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    class Coordinator: NSObject, PHPickerViewControllerDelegate {
        let parent: CommentImagePicker

        init(_ parent: CommentImagePicker) {
            self.parent = parent
        }

        func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
            parent.dismiss()

            guard let result = results.first else { return }

            if result.itemProvider.canLoadObject(ofClass: UIImage.self) {
                result.itemProvider.loadObject(ofClass: UIImage.self) { image, error in
                    if let image = image as? UIImage {
                        DispatchQueue.main.async {
                            self.parent.selectedImage = image
                        }
                    }
                }
            }
        }
    }
}

// MARK: - Leaderboard View

struct LeaderboardView: View {
    @Environment(\.dismiss) var dismiss
    @State private var selectedPeriod: LeaderboardPeriod = .daily
    @State private var isLoading = false
    @State private var leaderboard: [LeaderboardUser] = []
    @State private var currentUserRank: CurrentUserRank? = nil
    @ObservedObject private var pointsService = PointsService.shared

    enum LeaderboardPeriod: String, CaseIterable {
        case daily = "일간"
        case weekly = "주간"
        case monthly = "월간"
        case allTime = "전체"

        var apiValue: String {
            switch self {
            case .daily: return "daily"
            case .weekly: return "weekly"
            case .monthly: return "monthly"
            case .allTime: return "all"
            }
        }
    }

    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                // Period Selector
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 12) {
                        ForEach(LeaderboardPeriod.allCases, id: \.self) { period in
                            Button(action: {
                                selectedPeriod = period
                                Task {
                                    await loadLeaderboard()
                                }
                            }) {
                                Text(period.rawValue)
                                    .font(.system(size: 14, weight: selectedPeriod == period ? .bold : .medium))
                                    .foregroundColor(selectedPeriod == period ? .white : .black)
                                    .padding(.horizontal, 16)
                                    .padding(.vertical, 8)
                                    .background(
                                        Capsule()
                                            .fill(selectedPeriod == period ? Color.black : Color.gray.opacity(0.1))
                                    )
                            }
                        }
                    }
                    .padding(.horizontal, 20)
                }
                .padding(.vertical, 16)
                .background(Color.white)

                Divider()

                // Leaderboard List
                ScrollView {
                    VStack(spacing: 0) {
                        if isLoading {
                            // 스켈레톤 로딩
                            ForEach(0..<15, id: \.self) { _ in
                                SkeletonLeaderboardItem()
                                Divider()
                                    .padding(.leading, 70)
                            }
                            .padding(.vertical, 12)
                        } else {
                            // 실제 데이터
                            ForEach(leaderboard) { user in
                                LeaderboardItemView(
                                    rank: user.rank,
                                    username: user.displayName,
                                    points: selectedPeriod == .allTime ? (user.totalPoints ?? user.points) : user.points,
                                    level: user.level,
                                    levelName: user.levelName,
                                    profileImage: user.profileImage,
                                    isCurrentUser: user.isCurrentUser ?? false
                                )

                                if user.id != leaderboard.last?.id {
                                    Divider()
                                        .padding(.leading, 70)
                                }
                            }

                            // 현재 사용자가 100위 밖이면 별도 표시
                            if let currentUser = currentUserRank, !leaderboard.contains(where: { $0.userId == currentUser.userId }) {
                                Divider()
                                    .padding(.vertical, 12)

                                Text("내 순위")
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundColor(.gray)
                                    .padding(.bottom, 8)

                                LeaderboardItemView(
                                    rank: currentUser.rank,
                                    username: currentUser.nickname ?? currentUser.name,
                                    points: selectedPeriod == .allTime ? (currentUser.totalPoints ?? currentUser.points) : currentUser.points,
                                    level: nil,
                                    levelName: nil,
                                    profileImage: currentUser.profileImage,
                                    isCurrentUser: true
                                )
                            }
                        }
                    }
                    .padding(.vertical, 12)
                }
                .background(Color(hex: "f8f8f8"))
            }
            .navigationTitle("리더보드")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("닫기") {
                        dismiss()
                    }
                    .foregroundColor(.black)
                }
            }
            .onAppear {
                Task {
                    await loadLeaderboard()
                }
            }
        }
    }

    private func loadLeaderboard() async {
        await MainActor.run {
            isLoading = true
        }

        let minimumDelay = 0.5
        let startTime = Date()

        let result = await pointsService.fetchLeaderboard(period: selectedPeriod.apiValue, limit: 100)

        // 최소 표시 시간 보장
        let elapsed = Date().timeIntervalSince(startTime)
        if elapsed < minimumDelay {
            try? await Task.sleep(nanoseconds: UInt64((minimumDelay - elapsed) * 1_000_000_000))
        }

        await MainActor.run {
            withAnimation(.easeInOut(duration: 0.2)) {
                isLoading = false
            }

            switch result {
            case .success(let data):
                leaderboard = data.leaderboard
                currentUserRank = data.currentUser
            case .failure:
                leaderboard = []
                currentUserRank = nil
            }
        }
    }
}

struct LeaderboardItemView: View {
    let rank: Int
    let username: String
    let points: Int
    let level: Int?
    let levelName: String?
    let profileImage: String?
    let isCurrentUser: Bool

    private var rankColor: Color {
        switch rank {
        case 1: return Color(red: 1.0, green: 0.84, blue: 0.0) // 금색
        case 2: return Color(red: 0.75, green: 0.75, blue: 0.75) // 은색
        case 3: return Color(red: 0.80, green: 0.50, blue: 0.20) // 동색
        default: return .gray.opacity(0.6)
        }
    }

    private var rankIcon: String? {
        switch rank {
        case 1: return "crown.fill"
        case 2: return "medal.fill"
        case 3: return "medal.fill"
        default: return nil
        }
    }

    var body: some View {
        HStack(spacing: 12) {
            // Rank
            ZStack {
                if let icon = rankIcon {
                    Image(systemName: icon)
                        .font(.system(size: 18, weight: .bold))
                        .foregroundColor(rankColor)
                } else {
                    Text("\(rank)")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(rankColor)
                }
            }
            .frame(width: 40)

            // Profile Image
            if let profileImage = profileImage, let url = URL(string: profileImage) {
                AsyncImage(url: url) { image in
                    image.resizable().aspectRatio(contentMode: .fill)
                } placeholder: {
                    Circle().fill(Color.gray.opacity(0.3))
                }
                .frame(width: 40, height: 40)
                .clipShape(Circle())
            } else {
                Circle()
                    .fill(Color.gray.opacity(0.3))
                    .frame(width: 40, height: 40)
                    .overlay(
                        Text(String(username.prefix(1)))
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundColor(.white)
                    )
            }

            // Username and Level
            VStack(alignment: .leading, spacing: 2) {
                Text(username)
                    .font(.system(size: 15, weight: isCurrentUser ? .bold : .medium))
                    .foregroundColor(.black)

                if let level = level, let levelName = levelName {
                    Text("Lv.\(level) \(levelName)")
                        .font(.system(size: 11, weight: .regular))
                        .foregroundColor(.gray)
                }
            }

            Spacer()

            // Points
            HStack(spacing: 4) {
                Image(systemName: "star.fill")
                    .font(.system(size: 12))
                    .foregroundColor(.yellow)

                Text("\(points)")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(.black)
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .background(isCurrentUser ? Color.yellow.opacity(0.1) : Color.white)
    }
}

// MARK: - Skeleton Leaderboard Item

struct SkeletonLeaderboardItem: View {
    @State private var isAnimating = false

    var body: some View {
        HStack(spacing: 12) {
            // Rank
            Circle()
                .fill(Color.gray.opacity(0.2))
                .frame(width: 40, height: 20)

            // Profile Image
            Circle()
                .fill(Color.gray.opacity(0.2))
                .frame(width: 40, height: 40)

            // Username
            RoundedRectangle(cornerRadius: 4)
                .fill(Color.gray.opacity(0.2))
                .frame(width: 100, height: 16)

            Spacer()

            // Points
            RoundedRectangle(cornerRadius: 4)
                .fill(Color.gray.opacity(0.2))
                .frame(width: 60, height: 16)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .background(Color.white)
        .opacity(isAnimating ? 0.5 : 1.0)
        .onAppear {
            withAnimation(.easeInOut(duration: 0.8).repeatForever(autoreverses: true)) {
                isAnimating = true
            }
        }
    }
}

// MARK: - User Info Button (Points & Level)

struct UserInfoButton: View {
    @ObservedObject private var pointsService = PointsService.shared

    var body: some View {
        VStack(alignment: .trailing, spacing: 3) {
            // 첫 번째 줄: 포인트
            if let userPoints = pointsService.userPoints {
                Text("\(userPoints.totalPoints)P")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(.black)

                // 두 번째 줄: 레벨 + 게이지
                HStack(spacing: 4) {
                    Text("Lv.\(userPoints.currentLevel)")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundColor(.gray)

                    // 레벨 프로그레스 바
                    if let progress = userPoints.progress {
                        // progress 객체 사용 (가장 간단)
                        let progressValue = CGFloat(progress.percentage) / 100.0

                        GeometryReader { geometry in
                            ZStack(alignment: .leading) {
                                // 배경
                                RoundedRectangle(cornerRadius: 2)
                                    .fill(Color.gray.opacity(0.2))
                                    .frame(height: 3)

                                // 진행 바
                                RoundedRectangle(cornerRadius: 2)
                                    .fill(pointsService.levelColor(for: userPoints.currentLevel))
                                    .frame(width: geometry.size.width * progressValue, height: 3)
                            }
                        }
                        .frame(width: 30, height: 3)
                    } else {
                        // 최고 레벨 (progress가 null)
                        Text("MAX")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundColor(pointsService.levelColor(for: userPoints.currentLevel))
                    }
                }
            } else {
                Text("--P")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(.gray)

                Text("--")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundColor(.gray)
            }
        }
        .id("\(pointsService.userPoints?.totalPoints ?? 0)-\(pointsService.userPoints?.currentLevel ?? 0)-\(pointsService.userPoints?.progress?.percentage ?? 0)") // 포인트/레벨/진행률 변경 시 뷰 강제 업데이트
        .onAppear {
            // 포인트 정보 로드
            Task {
                await pointsService.fetchUserPoints()
            }
        }
    }
}

// MARK: - Checkin Button

struct CheckinButton: View {
    @ObservedObject private var pointsService = PointsService.shared
    @State private var isChecking = false
    @State private var showCheckinResult = false
    @State private var checkinData: CheckinData?
    @State private var buttonScale: CGFloat = 1.0

    // hasCheckedToday는 이제 pointsService.hasCheckedInToday로 대체

    var body: some View {
        let hasChecked = pointsService.hasCheckedInToday == true

        Button(action: {
            performCheckin()
        }) {
            HStack(spacing: 4) {
                Image(systemName: hasChecked ? "checkmark.circle.fill" : "calendar.badge.clock")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(hasChecked ? .green : .orange)

                if !hasChecked {
                    Text("체크인")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(.black)
                }
            }
            .padding(.horizontal, hasChecked ? 8 : 10)
            .padding(.vertical, 6)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(hasChecked ? Color.green.opacity(0.1) : Color.orange.opacity(0.1))
                    .overlay(
                        RoundedRectangle(cornerRadius: 8)
                            .stroke(hasChecked ? Color.green.opacity(0.3) : Color.orange.opacity(0.3), lineWidth: 1)
                    )
            )
            .scaleEffect(buttonScale)
        }
        .disabled(isChecking || hasChecked)
        .alert("출석 완료!", isPresented: $showCheckinResult) {
            Button("확인", role: .cancel) { }
        } message: {
            if let data = checkinData {
                Text("\(data.streakCount)일 연속 출석!\n포인트 +\(data.reward.points), 카드팩 +\(data.reward.tickets)")
            }
        }
        .onAppear {
            // 서버 상태와 동기화 (전역 상태 자동 업데이트)
            Task {
                _ = await pointsService.getCheckinStatus()
            }
        }
    }

    private func getCurrentDateString() -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.timeZone = TimeZone.current
        return formatter.string(from: Date())
    }

    private func performCheckin() {
        guard !isChecking else {
            return
        }

        isChecking = true

        // 버튼 애니메이션
        withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
            buttonScale = 0.9
        }

        Task {
            let result = await pointsService.dailyCheckin()

            await MainActor.run {
                if let data = result {
                    // 성공 (상태는 PointsService에서 자동 업데이트)
                    checkinData = data
                    showCheckinResult = true

                    // 햅틱 피드백
                    let generator = UINotificationFeedbackGenerator()
                    generator.notificationOccurred(.success)
                } else {
                    // 실패 (이미 출석했거나 에러)
                    if let errorMsg = pointsService.errorMessage {
                        if errorMsg.contains("이미 출석") {
                            // 이미 출석한 경우 토스트 표시
                            ToastManager.shared.showInfo("오늘은 이미 출석했습니다")
                        } else {
                            // 기타 에러 (서버 에러, 네트워크 에러 등)
                            ToastManager.shared.showError(errorMsg)
                        }
                    }

                    // 햅틱 피드백
                    let generator = UINotificationFeedbackGenerator()
                    generator.notificationOccurred(.error)
                }

                isChecking = false

                // 버튼 복원
                withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
                    buttonScale = 1.0
                }
            }
        }
    }
}

#Preview {
    MainTabView()
}
