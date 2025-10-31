import SwiftUI
import AVKit
import AVFoundation
import Combine

// MARK: - Video Preload Manager
class VideoPreloadManager {
    static let shared = VideoPreloadManager()
    private var preloadedAssets: [String: AVAsset] = [:]
    private var preloadTasks: [String: Task<Void, Never>] = [:]

    func preloadVideo(url: String) {
        guard preloadedAssets[url] == nil,
              preloadTasks[url] == nil else { return }

        let task = Task {
            // 카드 ID 또는 파일명 추출 (카드 비디오와 모먼트 비디오 모두 지원)
            let cardId = url
                .replacingOccurrences(of: "https://yadug.club/cards/", with: "")
                .replacingOccurrences(of: "https://yadug.club/moments/", with: "")
                .replacingOccurrences(of: ".mp4", with: "")

            // 로컬 파일 먼저 확인
            let videoURL: URL
            if let localURL = AssetManager.shared.getLocalCardVideoURL(cardId: cardId),
               FileManager.default.fileExists(atPath: localURL.path) {
                videoURL = localURL
            } else if let remoteURL = URL(string: url) {
                videoURL = remoteURL
            } else {
                return
            }

            let asset = AVURLAsset(url: videoURL)

            // 🎯 적극적인 프리로딩: 모든 중요 속성을 미리 로드
            do {
                _ = try await asset.load(.duration)
                _ = try await asset.load(.tracks)
                _ = try await asset.load(.isPlayable)
                _ = try await asset.load(.commonMetadata)
                _ = try await asset.load(.preferredRate)

                await MainActor.run {
                    self.preloadedAssets[url] = asset
                    self.preloadTasks[url] = nil
                }
            } catch {
                // 실패 시에도 asset은 저장 (부분 로드라도 도움이 됨)
                await MainActor.run {
                    self.preloadedAssets[url] = asset
                    self.preloadTasks[url] = nil
                }
            }
        }

        preloadTasks[url] = task
    }

    func getPreloadedAsset(url: String) -> AVAsset? {
        return preloadedAssets[url]
    }

    func clearCache() {
        preloadTasks.values.forEach { $0.cancel() }
        preloadTasks.removeAll()
        preloadedAssets.removeAll()
    }
}

struct CardDetailView: View {
    let videoURL: String
    var specialVideoUrl: String? = nil // 플래티넘 카드 특별 영상
    var playSound: Bool = false // 게임에서 열 때만 true
    var cardInstances: [CardInstance] = [] // 카드 인스턴스 배열
    var bonusPoints: Int? = nil // 합성 결과 보너스 포인트
    var externalPlayerViewModel: PlayerViewModel? = nil // 외부에서 주입된 PlayerViewModel (옵셔널)
    @Environment(\.dismiss) var dismiss
    @StateObject private var internalPlayerViewModel = PlayerViewModel() // 내부 생성용
    @ObservedObject private var assetManager = AssetManager.shared // AssetManager 관찰

    // 실제 사용할 PlayerViewModel (외부 주입 우선, 없으면 내부 생성)
    private var playerViewModel: PlayerViewModel {
        externalPlayerViewModel ?? internalPlayerViewModel
    }
    @State private var dragOffset: CGFloat = 0
    @State private var currentCardIndex: Int = 0
    @State private var arrowOpacity: Double = 0.7
    @State private var counterScale: CGFloat = 1.0
    @State private var showMomentVideo = false

    // 카드 수량
    private var cardQuantity: Int {
        cardInstances.isEmpty ? 1 : cardInstances.count
    }

    // 현재 카드 인스턴스
    private var currentInstance: CardInstance? {
        guard !cardInstances.isEmpty, currentCardIndex < cardInstances.count else {
            return nil
        }
        return cardInstances[currentCardIndex]
    }

    // 카드 정보 추출 (서버에서 가져온 정보 사용)
    private var cardInfo: (name: String, position: String, cardNumber: String, rarity: String) {
        // 현재 인스턴스의 레어리티 사용
        if let instance = currentInstance {
            let cardId = instance.cardId
            if let info = assetManager.getCardInfo(cardId: cardId) {
                return (info.name, info.position, "#\(cardId)", instance.rarity)
            } else {
                return ("Unknown", "Unknown", "#\(cardId)", instance.rarity)
            }
        }

        // 폴백: videoURL에서 추출
        let cardId = videoURL
            .replacingOccurrences(of: "https://yadug.club/cards/", with: "")
            .replacingOccurrences(of: ".mp4", with: "")
            .replacingOccurrences(of: ".png", with: "")

        if let info = assetManager.getCardInfo(cardId: cardId) {
            // 레어리티 정보는 CardInfo에 없으므로 "BRONZE"를 기본값으로 사용
            return (info.name, info.position, "#\(cardId)", "BRONZE")
        } else {
            return ("Unknown", "Unknown", "#\(cardId)", "UNKNOWN")
        }
    }

    // 현재 카드의 모먼츠 정보
    private var momentInfo: (videoUrl: String, info: MomentInfo)? {
        // 현재 인스턴스의 카드 ID로 모먼츠 정보 조회
        let cardId: String
        if let instance = currentInstance {
            cardId = instance.cardId
        } else {
            cardId = videoURL
                .replacingOccurrences(of: "https://yadug.club/cards/", with: "")
                .replacingOccurrences(of: ".mp4", with: "")
                .replacingOccurrences(of: ".png", with: "")
        }

        guard let info = assetManager.getCardInfo(cardId: cardId),
              let momentVideoUrl = info.momentVideoUrl,
              let momentInfo = info.momentInfo else {
            return nil
        }

        return (momentVideoUrl, momentInfo)
    }

    // 현재 카드의 레어리티 (풀네임)
    private var currentRarity: String {
        // 인스턴스가 있으면 인스턴스의 레어리티 사용 (더 정확함)
        if let instance = currentInstance {
            return rarityFullName(instance.rarity)
        }
        return rarityFullName(cardInfo.rarity)
    }

    // 현재 카드의 starRating (PLATINUM 전용)
    private var currentStarRating: Int {
        return currentInstance?.starRating ?? 0
    }

    // 현재 카드가 PLATINUM인지 확인
    private var isPlatinum: Bool {
        if let instance = currentInstance {
            return rarityFullName(instance.rarity) == "PLATINUM"
        }
        return rarityFullName(cardInfo.rarity) == "PLATINUM"
    }

    // 레어리티 코드 -> 풀네임 변환
    private func rarityFullName(_ rarity: String) -> String {
        switch rarity.uppercased() {
        case "P": return "PLATINUM"
        case "G": return "GOLD"
        case "S": return "SILVER"
        case "B": return "BRONZE"
        case "PLATINUM", "GOLD", "SILVER", "BRONZE": return rarity.uppercased()
        default: return rarity.uppercased()
        }
    }

    // 레어리티별 색상
    private func rarityColor(for rarity: String) -> Color {
        let fullName = rarityFullName(rarity)
        switch fullName {
        case "PLATINUM":
            return Color(red: 0.7, green: 0.9, blue: 1.0)
        case "GOLD":
            return Color(red: 1.0, green: 0.84, blue: 0.0)
        case "SILVER":
            return Color(red: 0.75, green: 0.75, blue: 0.75)
        case "BRONZE":
            return Color(red: 0.8, green: 0.5, blue: 0.2)
        default:
            return Color.white
        }
    }

    var body: some View {
        GeometryReader { geometry in
            ZStack {
                Color.black.ignoresSafeArea()

                // Video Player (컨트롤 완전히 숨김)
                if let player = playerViewModel.player {
                    LoopingVideoPlayerView(player: player)
                        .ignoresSafeArea()
                        .scaleEffect(1.7)
                        .id(playerViewModel.playerID) // 플레이어 변경 시 뷰 갱신
                        .onAppear {
                            player.play()
                        }
                } else {
                    // 로딩 인디케이터
                    ProgressView()
                        .tint(.white)
                        .scaleEffect(1.5)
                }

                // Swipe Arrows
                if cardQuantity > 1 {
                    HStack {
                        // Left Arrow
                        if currentCardIndex > 0 {
                            Button(action: {
                                print("👆 Left arrow tapped")
                                previousCard()
                            }) {
                                Image(systemName: "chevron.left")
                                    .font(.system(size: 35, weight: .semibold))
                                    .foregroundColor(.white)
                                    .padding(12)
                                    .background(Circle().fill(Color.black.opacity(0.3)))
                            }
                            .buttonStyle(.plain)
                            .padding(.leading, 10)
                            .opacity(arrowOpacity)
                            .allowsHitTesting(true)
                        }

                        Spacer()

                        // Right Arrow
                        if currentCardIndex < cardQuantity - 1 {
                            Button(action: {
                                print("👆 Right arrow tapped")
                                nextCard()
                            }) {
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 35, weight: .semibold))
                                    .foregroundColor(.white)
                                    .padding(12)
                                    .background(Circle().fill(Color.black.opacity(0.3)))
                            }
                            .buttonStyle(.plain)
                            .padding(.trailing, 10)
                            .opacity(arrowOpacity)
                            .allowsHitTesting(true)
                        }
                    }
                    .allowsHitTesting(true)
                    .zIndex(100)
                }

                // Card Info at Bottom
                VStack {
                    Spacer()
                    HStack(spacing: 16) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(cardInfo.name)
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundColor(.white)
                            Text(cardInfo.position)
                                .font(.system(size: 11, weight: .regular))
                                .foregroundColor(.white.opacity(0.6))
                        }

                        Spacer()

                        VStack(alignment: .trailing, spacing: 4) {
                            HStack(spacing: 4) {
                                Text(currentRarity)
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundColor(rarityColor(for: currentRarity))

                                // PLATINUM 카드에 별 표시
                                if isPlatinum && currentStarRating > 0 {
                                    Text(String(repeating: "⭐", count: currentStarRating))
                                        .font(.system(size: 10))
                                }
                            }
                            Text(cardInfo.cardNumber)
                                .font(.system(size: 10, weight: .medium))
                                .foregroundColor(.white.opacity(0.5))
                        }
                    }
                    .frame(maxWidth: 300)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 16)
                    .background(
                        LinearGradient(
                            gradient: Gradient(colors: [Color.black.opacity(0), Color.black.opacity(0.8)]),
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                }
                .padding(.bottom, 30)
                .allowsHitTesting(false)
                .zIndex(1)

                // Moments Button (모먼츠가 있는 카드만 표시)
                if let moment = momentInfo {
                    VStack {
                        Spacer()
                        Button(action: {
                            AudioManager.shared.playSnapSound()
                            showMomentVideo = true
                        }) {
                            HStack(spacing: 6) {
                                Image(systemName: "play.circle.fill")
                                    .font(.system(size: 13, weight: .semibold))
                                Text("모먼츠 보기")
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
                        .overlay(alignment: .topTrailing) {
                            // NEW 배지 (버튼 밖 오른쪽 상단)
                            Text("NEW")
                                .font(.system(size: 8, weight: .bold))
                                .foregroundColor(.white)
                                .padding(.horizontal, 5)
                                .padding(.vertical, 2)
                                .background(
                                    LinearGradient(
                                        gradient: Gradient(colors: [
                                            Color.red,
                                            Color.red.opacity(0.8)
                                        ]),
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                )
                                .cornerRadius(3)
                                .shadow(color: Color.red.opacity(0.5), radius: 3, x: 0, y: 1)
                                .offset(x: 6, y: -6)
                        }
                        .padding(.bottom, 100)
                    }
                    .zIndex(2)
                }

                // Rarity Badge (우상단)
                VStack {
                    HStack {
                        Spacer()

                        if let badgeImageName = getBadgeImage(for: currentRarity),
                           let badgeURL = Bundle.main.url(forResource: badgeImageName, withExtension: "png"),
                           let imageData = try? Data(contentsOf: badgeURL),
                           let uiImage = UIImage(data: imageData) {
                            Image(uiImage: uiImage)
                                .resizable()
                                .scaledToFit()
                                .frame(width: 96, height: 96)
                                .padding(.top, 100)
                                .padding(.trailing, 20)
                        }
                    }
                    Spacer()
                }
                .animation(nil, value: currentRarity)
                .transaction { $0.animation = nil }
                .zIndex(3)

                // Top Bar (Counter/Bonus + Close Button)
                VStack {
                    ZStack {
                        // Card Counter 또는 Bonus Points (중앙)
                        if let bonus = bonusPoints, bonus > 0 {
                            // 합성 결과 보너스 포인트 표시
                            VStack(spacing: 4) {
                                Text("보너스 포인트")
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundColor(.white.opacity(0.8))

                                Text("+\(bonus)P")
                                    .font(.system(size: 16, weight: .bold))
                                    .foregroundColor(.yellow)
                            }
                            .padding(.horizontal, 20)
                            .padding(.vertical, 10)
                            .background(
                                Capsule()
                                    .fill(Color.black.opacity(0.5))
                                    .overlay(
                                        Capsule()
                                            .stroke(Color.white.opacity(0.2), lineWidth: 1)
                                    )
                            )
                        } else if cardQuantity > 1 {
                            // 카드 카운터 표시
                            VStack(spacing: 4) {
                                Text("보유 카드")
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundColor(.white.opacity(0.8))

                                Text("\(currentCardIndex + 1) / \(cardQuantity)")
                                    .font(.system(size: 16, weight: .bold))
                                    .foregroundColor(.white)
                            }
                            .padding(.horizontal, 20)
                            .padding(.vertical, 10)
                            .background(
                                Capsule()
                                    .fill(Color.black.opacity(0.5))
                                    .overlay(
                                        Capsule()
                                            .stroke(Color.white.opacity(0.2), lineWidth: 1)
                                    )
                            )
                            .scaleEffect(counterScale)
                        }

                        // Share Button (좌측) + Close Button (우측)
                        HStack {
                            // Share Button
                            Button(action: {
                                shareCardToCommunity()
                            }) {
                                Image(systemName: "square.and.arrow.up")
                                    .font(.system(size: 22))
                                    .foregroundColor(.white)
                                    .padding()
                            }

                            Spacer()

                            // Close Button
                            Button(action: { dismiss() }) {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.system(size: 30))
                                    .foregroundColor(.white)
                                    .padding()
                            }
                        }
                    }
                    .padding(.top, 10)
                    Spacer()
                }
            }
        }
        .offset(y: dragOffset)
        .gesture(
            DragGesture()
                .onChanged { value in
                    // 수직 드래그만 처리
                    if abs(value.translation.height) > abs(value.translation.width) {
                        if value.translation.height > 0 {
                            dragOffset = value.translation.height
                        }
                    }
                }
                .onEnded { value in
                    // 수직 드래그 - dismiss
                    if abs(value.translation.height) > abs(value.translation.width) {
                        if value.translation.height > 100 {
                            dismiss()
                        } else {
                            withAnimation(.spring()) {
                                dragOffset = 0
                            }
                        }
                    }
                    // 수평 드래그 - 카드 전환
                    else if cardQuantity > 1 {
                        if value.translation.width < -50 && currentCardIndex < cardQuantity - 1 {
                            nextCard()
                        } else if value.translation.width > 50 && currentCardIndex > 0 {
                            previousCard()
                        }
                    }
                }
        )
        .onAppear {
            // 비디오 URL 결정 로직
            let finalVideoUrl: String

            // 1. 서버에서 specialVideoUrl을 직접 받았으면 우선 사용 (팩 오픈, 합성)
            if let specialVideo = specialVideoUrl {
                finalVideoUrl = specialVideo
            }
            // 2. 다중 카드 모드 (2장 이상)
            else if cardInstances.count > 1, let instance = currentInstance {
                finalVideoUrl = getVideoUrl(for: instance)
            }
            // 3. 단일 카드 모드 (1장)
            else if cardInstances.count == 1, let instance = cardInstances.first {
                finalVideoUrl = getVideoUrl(for: instance)
            }
            // 4. 폴백: 전달받은 videoURL 사용
            else {
                finalVideoUrl = videoURL
            }

            // 외부 PlayerViewModel인 경우 강제 재로드 (합성 결과 화면)
            let shouldForceReload = (externalPlayerViewModel != nil)
            playerViewModel.setupPlayer(with: finalVideoUrl, forceReload: shouldForceReload)

            // 게임에서 열 때만 효과음 재생
            if playSound {
                AudioManager.shared.playSpellSound()
            }

            // 카드 정보 새로고침 (모먼츠 연결 확인)
            Task {
                await assetManager.refreshMetadata()
            }
            // 화살표 애니메이션 시작
            startArrowAnimation()
        }
        .onChange(of: currentCardIndex) { oldValue, newValue in
            // 카드가 전환될 때 비디오도 전환
            guard !cardInstances.isEmpty, newValue < cardInstances.count else {
                return
            }

            let instance = cardInstances[newValue]
            // 플래티넘 특별 영상이 있으면 사용 (하이픈 파일 체크)
            let videoUrl = getVideoUrl(for: instance)
            playerViewModel.setupPlayer(with: videoUrl, forceReload: true)
        }
        .fullScreenCover(isPresented: $showMomentVideo) {
            if let moment = momentInfo {
                MomentVideoPlayerView(
                    videoUrl: moment.videoUrl,
                    momentInfo: moment.info
                )
            }
        }
        .onDisappear {
            // 외부에서 주입된 PlayerViewModel은 cleanup하지 않음 (외부에서 관리)
            if externalPlayerViewModel == nil {
                playerViewModel.cleanup()
            }
        }
    }

    /// CardInstance로부터 적절한 비디오 URL 반환 (플래티넘 카드는 스페셜 영상 우선)
    private func getVideoUrl(for instance: CardInstance) -> String {
        let cardId = instance.cardId
        let rarity = instance.rarity.uppercased()

        // 플래티넘 카드인 경우 스페셜 영상 파일 확인
        if rarity == "P" || rarity == "PLATINUM" {
            let specialFileName = "\(cardId)-.mp4"

            // 로컬에 스페셜 영상이 있는지 확인 (번들 또는 캐시)
            if LocalFileManager.shared.fileExists(fileName: specialFileName) {
                return "https://yadug.club/cards/\(specialFileName)"
            }
        }

        // 일반 영상 반환
        return "https://yadug.club/cards/\(cardId).mp4"
    }

    private func nextCard() {
        // 효과음
        AudioManager.shared.playWhipSound()

        // 햅틱 피드백
        let generator = UIImpactFeedbackGenerator(style: .light)
        generator.impactOccurred()

        // 카운터 스케일 애니메이션
        withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
            counterScale = 1.2
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
                counterScale = 1.0
            }
        }

        // 카드 인덱스 변경
        currentCardIndex += 1

        // 애니메이션 재시작
        restartArrowAnimation()
    }

    private func previousCard() {
        // 효과음
        AudioManager.shared.playWhipSound()

        // 햅틱 피드백
        let generator = UIImpactFeedbackGenerator(style: .light)
        generator.impactOccurred()

        // 카운터 스케일 애니메이션
        withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
            counterScale = 1.2
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
                counterScale = 1.0
            }
        }

        // 카드 인덱스 변경
        currentCardIndex -= 1

        // 애니메이션 재시작
        restartArrowAnimation()
    }

    private func startArrowAnimation() {
        withAnimation(.easeInOut(duration: 1.5).repeatForever(autoreverses: true)) {
            arrowOpacity = 0.3
        }
    }

    private func restartArrowAnimation() {
        // 애니메이션 리셋
        arrowOpacity = 0.7
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            withAnimation(.easeInOut(duration: 1.5).repeatForever(autoreverses: true)) {
                arrowOpacity = 0.3
            }
        }
    }

    // MARK: - Badge Image Helper
    private func getBadgeImage(for rarity: String) -> String? {
        let fullName = rarityFullName(rarity)
        switch fullName {
        case "PLATINUM":
            return "badge_platinum"
        case "GOLD":
            return "badge_gold"
        case "SILVER":
            return "badge_silver"
        case "BRONZE":
            return "badge_bronze"
        default:
            return nil
        }
    }

    // MARK: - Share Card to Community
    private func shareCardToCommunity() {
        // 카드 ID 추출
        let cardId: String
        if let instance = currentInstance {
            cardId = instance.cardId
        } else {
            cardId = videoURL
                .replacingOccurrences(of: "https://yadug.club/cards/", with: "")
                .replacingOccurrences(of: ".mp4", with: "")
                .replacingOccurrences(of: ".png", with: "")
        }

        // 비디오 URL (특별 영상이 있으면 특별 영상, 없으면 일반 영상)
        let finalVideoUrl = specialVideoUrl ?? videoURL

        // 이미지 URL (썸네일) 구성
        let imageUrl = "https://yadug.club/cards/\(cardId).png"

        // 카드팩 이름 추출 (collectionId로부터)
        let collectionId = String(cardId.prefix(2))
        let packName = CardPackService.shared.collections.first { $0.id == collectionId }?.nameKo

        // 카드 정보 생성
        let sharedCard = SharedCardInfo(
            cardId: cardId,
            videoUrl: finalVideoUrl,
            imageUrl: imageUrl,
            playerName: cardInfo.name,
            tier: currentRarity,
            packName: packName
        )

        // NotificationCenter로 카드 공유 이벤트 전송
        NotificationCenter.default.post(
            name: NSNotification.Name("ShareCardToCommunity"),
            object: nil,
            userInfo: ["sharedCard": sharedCard]
        )

        print("📤 [카드 공유] cardId=\(cardId), player=\(cardInfo.name), tier=\(currentRarity), pack=\(packName ?? "unknown")")

        // 현재 뷰 닫기
        dismiss()
    }
}

struct LoopingVideoPlayerView: UIViewControllerRepresentable {
    let player: AVPlayer

    func makeUIViewController(context: Context) -> AVPlayerViewController {
        let controller = AVPlayerViewController()
        controller.player = player
        controller.showsPlaybackControls = false
        controller.videoGravity = .resizeAspect
        controller.view.backgroundColor = .clear
        return controller
    }

    func updateUIViewController(_ uiViewController: AVPlayerViewController, context: Context) {}
}

class PlayerViewModel: ObservableObject {
    @Published var player: AVQueuePlayer?
    @Published var playerID = UUID() // 플레이어 변경 시 뷰 갱신용
    private var playerLooper: AVPlayerLooper?
    private var timeObserver: Any?
    private var statusObserver: AnyCancellable?
    private var currentURL: String? // 현재 로드된 URL 추적
    private var isLoading = false // 로딩 중인지 추적


    func setupPlayer(with urlString: String, forceReload: Bool = false) {
        // forceReload가 true면 로딩 중이더라도 강제로 재로드
        if isLoading && !forceReload {
            return
        }

        // 강제 재로드가 아니고, 이미 같은 URL이 로드되어 있으면 재로드하지 않음
        if !forceReload, currentURL == urlString, player != nil {
            return
        }

        isLoading = true
        currentURL = urlString

        // 이전 플레이어 리소스만 정리 (observer는 유지)
        statusObserver?.cancel()
        player?.pause()
        playerLooper = nil
        // NotificationCenter observer는 cleanup()에서만 제거

        // 카드 ID 또는 파일명 추출 (카드 비디오와 모먼트 비디오 모두 지원)
        var cardId = urlString
            .replacingOccurrences(of: "https://yadug.club/cards/", with: "")
            .replacingOccurrences(of: "https://yadug.club/moments/", with: "")
            .replacingOccurrences(of: ".mp4", with: "")

        let url: URL
        var useLocalFile = false

        // 1. 로컬 파일 확인 (파일 크기도 확인)
        if let localURL = AssetManager.shared.getLocalCardVideoURL(cardId: cardId),
           FileManager.default.fileExists(atPath: localURL.path),
           let fileSize = try? FileManager.default.attributesOfItem(atPath: localURL.path)[.size] as? Int,
           fileSize > 1024 { // 최소 1KB 이상
            url = localURL
            useLocalFile = true

        }
        // 2. 원격 URL 사용
        else if let remoteURL = URL(string: urlString) {

            // 백그라운드에서 다운로드하여 다음번엔 로컬에서 재생되도록
            Task.detached(priority: .utility) {
                await AssetManager.shared.downloadAndSaveVideo(cardId: cardId)
            }

            url = remoteURL
            useLocalFile = false
        } else {
            print("❌ [비디오] 유효하지 않은 URL: \(urlString)")
            return
        }

        // 🎯 로딩 시간 측정
        let loadStartTime = Date()

        // 🎯 AVAsset 생성 - 기본 설정 사용 (서버 CORS 정상)
        let asset = AVURLAsset(url: url)

        // ⚠️ PlayerItem은 매번 새로 생성 (재사용 불가)
        let playerItem = AVPlayerItem(asset: asset)

        // 🚀 로컬 파일은 버퍼링 최소화, 원격은 충분한 버퍼링
        playerItem.preferredForwardBufferDuration = useLocalFile ? 0.5 : 2.0

        let queuePlayer = AVQueuePlayer(playerItem: playerItem)
        queuePlayer.automaticallyWaitsToMinimizeStalling = !useLocalFile // 로컬 파일은 즉시 재생
        queuePlayer.isMuted = false

        // 플레이어 상태 모니터링
        NotificationCenter.default.addObserver(
            forName: .AVPlayerItemFailedToPlayToEndTime,
            object: playerItem,
            queue: .main
        ) { notification in
            print("❌ [비디오] 재생 실패: \(notification)")
        }

        // 즉시 player를 publish하여 UI가 보이도록
        self.player = queuePlayer
        self.playerID = UUID() // 플레이어 변경 시 뷰 갱신

        // PlayerItem 상태 관찰 - 준비되면 즉시 재생
        statusObserver = playerItem.publisher(for: \.status)
            .sink { [weak self, weak queuePlayer] status in
                if status == .readyToPlay {
                    queuePlayer?.play()
                    self?.isLoading = false  // 로딩 완료
                } else if status == .failed {
                    print("❌ [비디오] PlayerItem 실패: \(playerItem.error?.localizedDescription ?? "unknown")")
                    self?.isLoading = false  // 실패 시에도 로딩 완료 처리
                }
            }

        // 이미 준비된 상태라면 즉시 재생 (observer가 동작하지 않을 수 있음)
        if playerItem.status == .readyToPlay {
            queuePlayer.play()
            isLoading = false  // 로딩 완료
        }

        // duration 불일치 문제 해결: 실제 트랙 duration 사용
        Task {
            do {
                // playerItem에서 asset 추출
                guard let itemAsset = playerItem.asset as? AVURLAsset else {
                    // asset을 추출할 수 없으면 기본 루퍼 생성
                    await MainActor.run {
                        let looper = AVPlayerLooper(player: queuePlayer, templateItem: playerItem)
                        self.playerLooper = looper
                    }
                    return
                }

                let duration = try await itemAsset.load(.duration)
                let timeRange = CMTimeRange(start: .zero, duration: duration)

                await MainActor.run {
                    let looper = AVPlayerLooper(player: queuePlayer,
                                               templateItem: playerItem,
                                               timeRange: timeRange)
                    self.playerLooper = looper
                }
            } catch {
                await MainActor.run {
                    print("⚠️ [비디오] 루프 생성 실패: \(error.localizedDescription)")
                    let looper = AVPlayerLooper(player: queuePlayer, templateItem: playerItem)
                    self.playerLooper = looper
                }
            }
        }
    }

    func cleanup() {
        if let observer = timeObserver {
            player?.removeTimeObserver(observer)
        }
        statusObserver?.cancel()
        player?.pause()
        playerLooper = nil
        player = nil
        timeObserver = nil
        statusObserver = nil
        currentURL = nil
        isLoading = false

        // NotificationCenter 옵저버 제거
        NotificationCenter.default.removeObserver(self)
    }
}

#Preview {
    CardDetailView(videoURL: "https://yadug.club/cards/010101.mp4")
}
