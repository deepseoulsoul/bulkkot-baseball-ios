import SwiftUI
import AVKit
import Combine

// MARK: - Community Card Video Player (루핑 비디오 플레이어)
/// 커뮤니티 피드에서 카드 비디오를 루핑 재생하는 컴포넌트

// MARK: - AVPlayer Wrapper
struct CommunityCardVideoPlayer: UIViewControllerRepresentable {
    let player: AVPlayer

    func makeUIViewController(context: Context) -> AVPlayerViewController {
        let controller = AVPlayerViewController()
        controller.player = player
        controller.showsPlaybackControls = false  // 컨트롤 숨김
        controller.videoGravity = .resizeAspect
        controller.view.backgroundColor = .clear
        return controller
    }

    func updateUIViewController(_ uiViewController: AVPlayerViewController, context: Context) {}
}

// MARK: - Player ViewModel for Community Feed
class CommunityCardPlayerViewModel: ObservableObject {
    @Published var player: AVQueuePlayer?
    private var playerLooper: AVPlayerLooper?
    private var currentURL: String?

    deinit {
        cleanup()
    }

    func loadVideo(cardId: String?, fallbackUrl: String) {
        // 이미 로드된 URL이면 무시
        guard fallbackUrl != currentURL else { return }

        cleanup()

        // 1. 먼저 로컬 캐시 확인 (cardId가 있는 경우)
        var videoURL: URL?

        if let cardId = cardId {
            if let localURL = AssetManager.shared.getLocalCardVideoURL(cardId: cardId) {
                videoURL = localURL
                print("✅ [CommunityCardPlayer] 로컬 캐시 사용: \(cardId)")
            }
        }

        // 2. 로컬 캐시가 없으면 URL 스트리밍
        if videoURL == nil {
            guard let url = URL(string: fallbackUrl) else {
                print("🔴 [CommunityCardPlayer] Invalid URL: \(fallbackUrl)")
                return
            }
            videoURL = url
            print("📡 [CommunityCardPlayer] URL 스트리밍: \(fallbackUrl)")
        }

        guard let finalURL = videoURL else { return }
        currentURL = fallbackUrl

        Task {
            let asset = AVAsset(url: finalURL)
            let playerItem = AVPlayerItem(asset: asset)
            playerItem.preferredForwardBufferDuration = 2.0

            let queuePlayer = AVQueuePlayer(playerItem: playerItem)
            queuePlayer.automaticallyWaitsToMinimizeStalling = true
            queuePlayer.isMuted = true  // 피드에서는 음소거

            await MainActor.run {
                self.player = queuePlayer
            }

            // AVPlayerLooper를 사용하여 무한 루프 설정
            await setupLooper(queuePlayer: queuePlayer, playerItem: playerItem)
        }
    }

    private func setupLooper(queuePlayer: AVQueuePlayer, playerItem: AVPlayerItem) async {
        do {
            // asset의 지속 시간 가져오기
            guard let asset = playerItem.asset as? AVURLAsset else {
                await MainActor.run {
                    let looper = AVPlayerLooper(player: queuePlayer, templateItem: playerItem)
                    self.playerLooper = looper
                }
                return
            }

            let duration = try await asset.load(.duration)
            let timeRange = CMTimeRange(start: .zero, duration: duration)

            await MainActor.run {
                let looper = AVPlayerLooper(
                    player: queuePlayer,
                    templateItem: playerItem,
                    timeRange: timeRange
                )
                self.playerLooper = looper
            }
        } catch {
            print("⚠️ [CommunityCardPlayer] 루프 생성 실패: \(error.localizedDescription)")
            await MainActor.run {
                let looper = AVPlayerLooper(player: queuePlayer, templateItem: playerItem)
                self.playerLooper = looper
            }
        }
    }

    func cleanup() {
        player?.pause()
        player?.replaceCurrentItem(with: nil)
        playerLooper = nil
        player = nil
        currentURL = nil
    }
}

// MARK: - Community Card Video Player View
struct CommunityCardVideoPlayerView: View {
    let cardId: String?  // 카드 ID (로컬 캐시 확인용)
    let videoUrl: String
    @StateObject private var viewModel = CommunityCardPlayerViewModel()
    @State private var isPlaying = false

    var body: some View {
        GeometryReader { geometry in
            ZStack {
                Color.black

                if let player = viewModel.player {
                    CommunityCardVideoPlayer(player: player)
                        .onAppear {
                            // 플레이어가 준비되면 재생 시작
                            if !isPlaying {
                                player.play()
                                isPlaying = true
                            }
                        }
                } else {
                    // 로딩 중
                    ProgressView()
                        .tint(.white)
                        .scaleEffect(1.2)
                }
            }
            .frame(width: geometry.size.width, height: geometry.size.width * 4/3)  // 카드 비율 (3:4)
            .clipped()
        }
        .aspectRatio(3/4, contentMode: .fit)
        .onAppear {
            viewModel.loadVideo(cardId: cardId, fallbackUrl: videoUrl)
        }
        .onDisappear {
            viewModel.cleanup()
        }
    }
}

#Preview {
    CommunityCardVideoPlayerView(cardId: nil, videoUrl: "https://yadug.club/cards/1.mp4")
        .frame(width: 300)
}
