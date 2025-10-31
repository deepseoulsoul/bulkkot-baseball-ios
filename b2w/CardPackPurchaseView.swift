import SwiftUI
import AVKit

struct CardPackPurchaseView: View {
    let purchaseResult: CardPackPurchaseResponse

    @Environment(\.dismiss) var dismiss
    @StateObject private var viewModel = CardPackPurchaseViewModel()
    @ObservedObject private var cardPackShopService = CardPackShopService.shared
    @ObservedObject private var authManager = GoogleSignInManager.shared
    @State private var dragOffset: CGFloat = 0
    @State private var blinkOpacity: Double = 0.3
    @State private var showCardDetail = false
    @State private var packCounterScale: CGFloat = 1.0
    @State private var showNoPacksOverlay = false
    @State private var showLoginAlert = false
    @State private var delayedCardDetailTask: Task<Void, Never>? = nil
    @State private var specialCardToShow: (info: SpecialCardInfo, cardId: String)? = nil
    @State private var showSpecialCardEvent = false
    @State private var revealedCardURL: String? // 내부용
    @State private var isGameInProgress = false // 게임 진행 중 플래그

    // 남은 벨류팩 개수에 따른 색상
    private var counterColor: Color {
        switch cardPackShopService.valuePacks {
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

    init(purchaseResult: CardPackPurchaseResponse) {
        self.purchaseResult = purchaseResult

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
                Text("모든 벨류팩을 사용했습니다!")
                    .font(.system(size: 24, weight: .bold))
                    .foregroundColor(.white)

                Text("상점에서\n더 많은 벨류팩을 구매하세요")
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
            VStack(spacing: 16) {
                Image(systemName: "chevron.down")
                    .font(.system(size: 30, weight: .semibold))
                Text("아래로 드래그해서 포장을 뜯으세요")
                    .font(.system(size: 16, weight: .medium))
            }
            .foregroundColor(.white)
            .opacity(blinkOpacity)
            .onAppear {
                // 초기값으로 명시적 리셋 후 애니메이션 시작
                blinkOpacity = 0.3
                withAnimation(.easeInOut(duration: 1.0).repeatForever(autoreverses: true)) {
                    blinkOpacity = 0.8
                }
            }
            .offset(y: 80)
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
            // 벨류팩 카운터 (중앙)
            HStack(spacing: 6) {
                Image(systemName: "shippingbox.fill")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(counterColor)

                Text("벨류팩")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(.white.opacity(0.7))

                Text("\(cardPackShopService.valuePacks)")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(counterColor)
                    .animation(nil, value: cardPackShopService.valuePacks)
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
            .padding(.top, -60)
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

    // MARK: - Show Purchased Cards
    private func showPurchasedCards() {
        // 햅틱 피드백
        let generator = UIImpactFeedbackGenerator(style: .medium)
        generator.impactOccurred()

        // 게임 시작
        isGameInProgress = true

        Task {
            // CardInstance 배열 생성
            var cardInstances = purchaseResult.cards.map { result in
                CardInstance(
                    instanceId: result.instanceId,
                    cardId: result.cardId,
                    rarity: result.rarity,
                    obtainedAt: ISO8601DateFormatter().string(from: Date()),
                    starRating: result.starRating
                )
            }

            // 보장 카드가 있으면 추가
            if let guaranteedCard = purchaseResult.guaranteedCard {
                let guaranteedInstance = CardInstance(
                    instanceId: guaranteedCard.instanceId,
                    cardId: guaranteedCard.cardId,
                    rarity: guaranteedCard.rarity,
                    obtainedAt: ISO8601DateFormatter().string(from: Date()),
                    starRating: guaranteedCard.starRating
                )
                cardInstances.append(guaranteedInstance)
            }

            // 스페셜 카드 감지
            let specialCard = purchaseResult.cards.first(where: { $0.isSpecial == true })
            if let specialCard = specialCard, let specialInfo = specialCard.specialCard {
                await MainActor.run {
                    specialCardToShow = (info: specialInfo, cardId: specialCard.cardId)
                }
            }

            guard let firstCard = purchaseResult.cards.first else { return }

            // 첫 번째 카드로 게임 시작
            await MainActor.run {
                viewModel.startGame(
                    withCardId: firstCard.cardId,
                    cardInstance: cardInstances.first!,
                    specialVideoUrl: firstCard.specialVideoUrl,
                    skipCardAnimation: true,
                    onVideoComplete: {
                        Task { @MainActor in
                            // 카드 획득 토스트
                            ToastManager.shared.showCards(cardInstances.count)

                            // 벨류팩 카운터 감소 애니메이션
                            cardPackShopService.valuePacks -= 1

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
                revealedCardURL = "https://yadug.club/cards/\(firstCard.cardId).png"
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

                            // 🔒 게임 진행 중이면 무시 (중복 요청 방지)
                            guard !isGameInProgress else {
                                print("⚠️ [CardPackPurchase] 이미 게임 진행 중... 요청 무시")
                                dragOffset = 0
                                return
                            }

                            // 구매한 카드 표시
                            showPurchasedCards()
                        }
                        dragOffset = 0
                    }
            )
        }
        }
        .onAppear {
            packCounterScale = 1.0
            showNoPacksOverlay = false

            // 썸네일 로딩
            if viewModel.thumbnail == nil {
                viewModel.loadThumbnail()
            }
        }
        .onDisappear {
            // 탭을 벗어날 때 상태 초기화
            viewModel.reset()
        }
        .onChange(of: viewModel.showCard) { oldValue, newValue in
            if newValue && !showCardDetail {
                // 단일 뽑기: 카드가 나타나면 2초 후 CardDetailView 열기
                // 다중 뽑기는 onVideoComplete에서 바로 열리므로 이미 showCardDetail = true

                // 이전 Task가 있으면 취소
                delayedCardDetailTask?.cancel()

                delayedCardDetailTask = Task {
                    try? await Task.sleep(nanoseconds: 2_000_000_000)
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
                if specialCardToShow != nil {
                    // 스페셜 카드가 있으면 이벤트 뷰 즉시 표시
                    showSpecialCardEvent = true
                } else {
                    // 스페셜 카드가 없으면 바로 게임 종료 처리
                    isGameInProgress = false

                    // 벨류팩 오픈 완료 - 뷰 닫기
                    dismiss()
                }
            }
        }
        .navigationBarHidden(true)
        .interactiveDismissDisabled(true)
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
                // 스페셜 카드 이벤트 뷰가 닫힐 때
                specialCardToShow = nil
                isGameInProgress = false

                // 벨류팩 오픈 완료 - 뷰 닫기
                dismiss()
            }
        }
        .navigationViewStyle(StackNavigationViewStyle())
        .accentColor(.white)
    }
}

class CardPackPurchaseViewModel: ObservableObject {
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
            // package02.mp4 사용
            guard let url = Bundle.main.url(forResource: "package02", withExtension: "mp4") else {
                print("❌ [CardPackPurchase] package02.mp4 not found")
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

        // Setup video - package02.mp4 사용
        guard let url = Bundle.main.url(forResource: "package02", withExtension: "mp4") else {
            print("❌ [CardPackPurchase] package02.mp4 not found")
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

            // 60% 지점에서 처리
            if progress >= 0.6 && !self.showCard {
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
