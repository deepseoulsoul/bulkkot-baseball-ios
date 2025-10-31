import SwiftUI
import AVKit

struct FullscreenVideoPlayerView: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var isMysteryBoxOpening: Bool
    @State private var player: AVPlayer?
    @State private var rewardType: RewardType = .cards
    @State private var showRewards = false
    @State private var rewardCards: [MysteryBoxCard] = []
    @State private var rewardPoints: Int = 0
    @State private var isLoading = true
    @State private var visibleCardIndices: Set<Int> = []
    @State private var videoEnded = false
    @State private var animationTask: Task<Void, Never>?
    @State private var apiTask: Task<Void, Never>?
    @State private var showError = false
    @State private var errorMessage = ""
    @State private var isAnimating = false
    @State private var hasAppeared = false
    @State private var canDismiss = false

    let videoURL: URL
    let onVideoEnd: ((RewardType) -> Void)?
    let onSpecialCard: ((_ info: SpecialCardInfo, _ cardId: String) -> Void)?  // 스페셜 카드 전달 클로저
    let assetManager = AssetManager.shared
    let mysteryBoxService = MysteryBoxService.shared
    let audioManager = AudioManager.shared

    enum RewardType {
        case cards
        case coins
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            if let player = player {
                VideoPlayerContainer(player: player, videoGravity: .resizeAspectFill)
                    .ignoresSafeArea()
            }

            // 로딩 인디케이터
            if isLoading && !showRewards {
                VStack(spacing: 16) {
                    ProgressView()
                        .scaleEffect(1.5)
                        .progressViewStyle(CircularProgressViewStyle(tint: .white))

                    Text("미스터리 박스를 여는 중...")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundColor(.white)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color.black.opacity(0.3))
            }

            // 보상 오버레이
            if showRewards {
                rewardOverlay
                    .transition(.scale.combined(with: .opacity))
            }

            // 에러 오버레이
            if showError {
                VStack(spacing: 16) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 48))
                        .foregroundColor(.yellow)

                    Text(errorMessage)
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundColor(.white)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 32)

                    Button(action: {
                        dismiss()
                    }) {
                        Text("확인")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundColor(.white)
                            .padding(.horizontal, 32)
                            .padding(.vertical, 12)
                            .background(Color.blue)
                            .cornerRadius(8)
                    }
                }
                .padding(32)
                .background(Color.black.opacity(0.8))
                .cornerRadius(16)
            }

        }
        .navigationBarHidden(true)
        .statusBarHidden(true)
        .interactiveDismissDisabled(!canDismiss)
        .onDisappear {
            print("🟢 [DEBUG] 미스터리박스 화면 완전히 사라짐 - 탭 잠금 해제")
            isMysteryBoxOpening = false
        }
        .onAppear {
            // 뷰가 실제로 표시될 때만 실행되도록 플래그 설정
            guard !hasAppeared else {
                print("⚠️ [MysteryBox] onAppear called but already appeared, ignoring")
                return
            }
            hasAppeared = true

            let playerItem = AVPlayerItem(url: videoURL)
            player = AVPlayer(playerItem: playerItem)
            player?.play()

            // 미스터리박스 리빌 사운드 재생
            AudioManager.shared.playMysteryRevealSound()

            // 영상 종료 감지
            NotificationCenter.default.addObserver(
                forName: .AVPlayerItemDidPlayToEndTime,
                object: playerItem,
                queue: .main
            ) { [rewardType] _ in
                // 영상 종료 시 페이지 이동 후 dismiss
                Task { @MainActor in
                    videoEnded = true

                    // API와 애니메이션이 모두 완료될 때까지 대기
                    while isLoading || isAnimating {
                        try? await Task.sleep(nanoseconds: 500_000_000) // 0.5초마다 체크
                    }

                    onVideoEnd?(rewardType)
                    try? await Task.sleep(nanoseconds: 100_000_000) // 0.1초 대기
                    dismiss()
                }
            }

            // 서버에서 미스터리박스 열기 (취소 가능)
            apiTask = Task {
                await self.fetchRewardFromServer()
            }

            // 애니메이션만 관리하는 Task
            animationTask = Task {
                await self.showRewardAnimation()
            }
        }
        .onDisappear {
            player?.pause()
            player = nil
            apiTask?.cancel()
            animationTask?.cancel()
            NotificationCenter.default.removeObserver(self, name: .AVPlayerItemDidPlayToEndTime, object: nil)
        }
    }

    @ViewBuilder
    private var rewardOverlay: some View {
        VStack {
            Spacer()

            if rewardType == .cards {
                // 카드 3장 피라미드 형태로 표시
                VStack(spacing: 16) {
                    // 첫 번째 줄: 1개
                    if rewardCards.count > 0 {
                        cardView(for: rewardCards[0], index: 0)
                    }

                    // 두 번째 줄: 2개
                    HStack(spacing: 16) {
                        if rewardCards.count > 1 {
                            cardView(for: rewardCards[1], index: 1)
                        }
                        if rewardCards.count > 2 {
                            cardView(for: rewardCards[2], index: 2)
                        }
                    }
                }
                .padding()
            } else {
                // 코인 이미지 표시
                VStack(spacing: 12) {
                    Image("coin")
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 200, height: 200)
                        .shadow(color: .yellow.opacity(0.5), radius: 20)
                        .onAppear {
                            // 코인이 나타날 때 효과음 재생
                            audioManager.playAchievementSound()
                        }

                    Text("+\(rewardPoints)P")
                        .font(.system(size: 48, weight: .bold))
                        .foregroundColor(.white)
                        .shadow(color: .black.opacity(0.5), radius: 10)
                }
            }

            Spacer()
        }
    }

    // MARK: - Helper
    private func extractImageId(from imageUrl: String) -> String {
        // https://yadug.club/cards/010202.png -> 010202
        if let url = URL(string: imageUrl),
           let filename = url.lastPathComponent.components(separatedBy: ".").first {
            return filename
        }
        return imageUrl
    }

    @ViewBuilder
    private func cardView(for card: MysteryBoxCard, index: Int) -> some View {
        VStack(spacing: 8) {
            let imageId = extractImageId(from: card.imageUrl)

            if let localURL = assetManager.getLocalCardImageURL(cardId: imageId),
               let uiImage = UIImage(contentsOfFile: localURL.path) {
                Image(uiImage: uiImage)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 140, height: 196)
                    .clipped()
                    .cornerRadius(12)
                    .shadow(color: .black.opacity(0.5), radius: 10)
            } else {
                CachedAsyncImage(url: card.imageUrl)
                    .scaledToFit()
                    .frame(width: 140, height: 196)
                    .clipped()
                    .cornerRadius(12)
                    .shadow(color: .black.opacity(0.5), radius: 10)
            }

            // 선수명 + 레어리티 인라인
            HStack(spacing: 6) {
                Text(card.name)
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(.white)

                Text(card.rarity)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(rarityColor(for: card.rarity))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(rarityColor(for: card.rarity).opacity(0.2))
                    .cornerRadius(6)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(Color.black.opacity(0.6))
            .cornerRadius(8)
            .shadow(color: .black.opacity(0.5), radius: 5)
        }
        .scaleEffect(visibleCardIndices.contains(index) ? 1.0 : 0.01)
        .opacity(visibleCardIndices.contains(index) ? 1.0 : 0.0)
        .animation(.spring(response: 0.6, dampingFraction: 0.7), value: visibleCardIndices)
    }

    private func rarityColor(for rarity: String) -> Color {
        switch rarity.uppercased() {
        case "PLATINUM":
            return Color(red: 0.7, green: 0.9, blue: 1.0) // 밝은 시안
        case "GOLD":
            return Color(red: 1.0, green: 0.84, blue: 0.0) // 골드
        case "SILVER":
            return Color(red: 0.75, green: 0.75, blue: 0.75) // 실버
        case "BRONZE":
            return Color(red: 0.8, green: 0.5, blue: 0.2) // 브론즈
        default:
            return .white
        }
    }

    // MARK: - API Integration

    // API 호출만 담당 (취소 가능)
    private func fetchRewardFromServer() async {
        await MainActor.run { isLoading = true }

        if Task.isCancelled {
            print("❌ [MysteryBox] API task cancelled before starting")
            await MainActor.run { isLoading = false }
            return
        }

        guard let reward = await mysteryBoxService.openBox(count: 1) else {
            print("❌ [MysteryBox] Failed to open box - no reward returned")
            if Task.isCancelled {
                print("❌ [MysteryBox] API task cancelled after failed request")
                await MainActor.run { isLoading = false }
                return
            }
            await MainActor.run {
                isLoading = false
                errorMessage = mysteryBoxService.errorMessage ?? "미스터리박스를 열 수 없습니다"
                withAnimation {
                    showError = true
                }
            }
            return
        }

        if Task.isCancelled {
            print("❌ [MysteryBox] API task cancelled after receiving reward")
            await MainActor.run { isLoading = false }
            return
        }

        // 보상 타입 결정
        await MainActor.run {
            if reward.rewardType == .CARDS, let cards = reward.cards {
                rewardType = .cards
                rewardCards = cards
            } else if reward.rewardType == .POINTS, let points = reward.points {
                rewardType = .coins
                rewardPoints = points
            } else {
                print("⚠️ [MysteryBox] Unknown reward type or missing data")
            }
            isLoading = false
        }
    }

    // 애니메이션만 담당 (취소 가능)
    private func showRewardAnimation() async {
        // 보상 데이터가 로드될 때까지 대기
        while isLoading {
            try? await Task.sleep(nanoseconds: 100_000_000) // 0.1초마다 체크
            if Task.isCancelled {
                print("❌ [MysteryBox] Animation cancelled while waiting for API")
                return
            }
        }

        // 에러가 있으면 종료
        if showError {
            print("⚠️ [MysteryBox] Error detected, stopping animation")
            return
        }

        // 리빌 타이밍 (카드: 1초, 포인트: 4초)
        let revealDelay: UInt64 = rewardType == .cards ? 1_000_000_000 : 4_000_000_000
        try? await Task.sleep(nanoseconds: revealDelay)

        if Task.isCancelled {
            print("❌ [MysteryBox] Animation cancelled during wait")
            return
        }

        await MainActor.run {
            withAnimation(.spring(response: 0.6, dampingFraction: 0.7)) {
                showRewards = true
            }
        }

        // 카드인 경우 순차적으로 카드 표시
        if rewardType == .cards {
            await MainActor.run {
                isAnimating = true
            }

            for (index, _) in rewardCards.enumerated() {
                if Task.isCancelled {
                    print("❌ [MysteryBox] Animation cancelled at card \(index)")
                    break
                }

                if index > 0 {
                    try? await Task.sleep(nanoseconds: 1_500_000_000)
                }

                if Task.isCancelled {
                    print("❌ [MysteryBox] Animation cancelled after sleep at card \(index)")
                    break
                }

                await MainActor.run {
                    withAnimation(.spring(response: 0.6, dampingFraction: 0.7)) {
                        visibleCardIndices.insert(index)
                    }
                    audioManager.playWhooshSound()
                }
            }

            await MainActor.run {
                isAnimating = false
            }

            // 카드 애니메이션 완료 후 1초 대기 후 토스트 표시
            try? await Task.sleep(nanoseconds: 1_000_000_000)

            if !Task.isCancelled {
                // 스페셜 카드 확인
                let specialCard = rewardCards.first(where: { $0.isSpecial == true })

                await MainActor.run {
                    ToastManager.shared.showCards(rewardCards.count)
                    canDismiss = true
                    print("🟢 [DEBUG] 카드 보상 - dismiss 가능")
                }

                // 스페셜 카드가 있으면 dismiss 직전에 부모에게 알림
                if let specialCard = specialCard, let specialInfo = specialCard.specialCard {
                    // 짧은 딜레이 후 dismiss와 동시에 이벤트 뷰가 뜨도록
                    try? await Task.sleep(nanoseconds: 100_000_000) // 0.1초
                    await MainActor.run {
                        onSpecialCard?(specialInfo, specialCard.cardId)
                    }
                    try? await Task.sleep(nanoseconds: 100_000_000) // 0.1초 더
                    await MainActor.run {
                        dismiss()
                    }
                }
            }
        } else {
            // 포인트의 경우 2초 대기 후 토스트 표시
            try? await Task.sleep(nanoseconds: 2_000_000_000)

            if !Task.isCancelled {
                await MainActor.run {
                    ToastManager.shared.showPoints(rewardPoints)
                    canDismiss = true
                    print("🟢 [DEBUG] 포인트 보상 - dismiss 가능")
                }
            }
        }
    }
}

// MARK: - Card Placeholder
struct CardPlaceholder: View {
    var body: some View {
        RoundedRectangle(cornerRadius: 12)
            .fill(
                LinearGradient(
                    gradient: Gradient(colors: [
                        Color.white.opacity(0.9),
                        Color.gray.opacity(0.7)
                    ]),
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .frame(width: 100, height: 140)
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(Color.white, lineWidth: 2)
            )
            .shadow(color: .black.opacity(0.3), radius: 10)
    }
}
