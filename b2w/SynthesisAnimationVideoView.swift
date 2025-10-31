import SwiftUI
import AVKit
import AVFoundation

struct SynthesisAnimationVideoView: View {
    let cardImageURL: String
    let requiredCount: Int
    let onComplete: () -> Void

    @State private var player: AVPlayer?
    @State private var audioPlayer: AVAudioPlayer?
    @State private var isVideoEnded = false
    @State private var preloadedImage: UIImage?
    @State private var hapticTimer: Timer?

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            // 비디오 레이어
            if let player = player {
                AVPlayerControllerRepresented(player: player)
                    .ignoresSafeArea()
            }

            // 카드 오버레이 - 화면 중앙
            if let preloadedImage = preloadedImage {
                ZStack {
                    ForEach(0..<requiredCount, id: \.self) { index in
                        Image(uiImage: preloadedImage)
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(width: 150, height: 210)
                            .cornerRadius(12)
                            .shadow(color: .black.opacity(0.3), radius: 10)
                            .offset(x: CGFloat(index) * 20 - CGFloat(requiredCount - 1) * 10) // 전체 묶음을 중앙에 배치
                    }
                }
            }
        }
        .onAppear {
            preloadCardImage()
            setupPlayer()
            setupAudio()
            playVideo()
            playAudio()
            startRandomHaptics()
        }
        .onDisappear {
            cleanupPlayer()
            cleanupAudio()
            stopHaptics()
        }
    }

    private func preloadCardImage() {
        // cardImageURL에서 cardId 추출
        let cardId = cardImageURL
            .replacingOccurrences(of: "https://yadug.club/cards/", with: "")
            .replacingOccurrences(of: ".png", with: "")

        // 캐시된 이미지 먼저 확인
        if let localURL = AssetManager.shared.getLocalCardImageURL(cardId: cardId),
           let imageData = try? Data(contentsOf: localURL),
           let image = UIImage(data: imageData) {
            self.preloadedImage = image
            return
        }

        // 캐시에 없으면 네트워크에서 로드
        guard let url = URL(string: cardImageURL) else {
            return
        }

        Task {
            do {
                let (data, _) = try await URLSession.shared.data(from: url)
                if let image = UIImage(data: data) {
                    await MainActor.run {
                        self.preloadedImage = image
                    }
                }
            } catch {
                // 이미지 로드 실패 시 무시
            }
        }
    }

    private func setupPlayer() {
        guard let videoURL = Bundle.main.url(forResource: "lightning-2025-08-29-10-17-23-utc", withExtension: "mp4") else {
            DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) {
                onComplete()
            }
            return
        }

        let playerItem = AVPlayerItem(url: videoURL)
        player = AVPlayer(playerItem: playerItem)
        player?.rate = 1.0
    }

    private func playVideo() {
        player?.play()

        DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) {
            if !isVideoEnded {
                isVideoEnded = true
                onComplete()
            }
        }
    }

    private func setupAudio() {
        guard let audioURL = Bundle.main.url(forResource: "SynthVarious EC05_88_1", withExtension: "wav") else {
            return
        }

        do {
            audioPlayer = try AVAudioPlayer(contentsOf: audioURL)
            audioPlayer?.prepareToPlay()
        } catch {
            // 오디오 설정 실패 시 무시
        }
    }

    private func playAudio() {
        audioPlayer?.play()
    }

    private func cleanupPlayer() {
        player?.pause()
        player?.replaceCurrentItem(with: nil)
        NotificationCenter.default.removeObserver(self)
    }

    private func cleanupAudio() {
        audioPlayer?.stop()
        audioPlayer = nil
    }

    private func startRandomHaptics() {
        let generator = UIImpactFeedbackGenerator(style: .light)
        generator.prepare()

        // 매우 빠르고 촘촘한 간격으로 햅틱 발생 (0.05~0.15초 간격)
        hapticTimer = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { _ in
            // 랜덤하게 햅틱 발생 (약 60% 확률)
            if Double.random(in: 0...1) < 0.6 {
                generator.impactOccurred(intensity: Double.random(in: 0.3...0.8))
            }
        }

        // 3초 후 자동으로 햅틱 중지
        DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) {
            stopHaptics()
        }
    }

    private func stopHaptics() {
        hapticTimer?.invalidate()
        hapticTimer = nil
    }
}

// MARK: - AVPlayer UIViewControllerRepresentable

struct AVPlayerControllerRepresented: UIViewControllerRepresentable {
    let player: AVPlayer

    func makeUIViewController(context: Context) -> AVPlayerViewController {
        let controller = AVPlayerViewController()
        controller.player = player
        controller.showsPlaybackControls = false
        controller.videoGravity = .resizeAspectFill // 세로 꽉 채우기, 가로 크롭
        return controller
    }

    func updateUIViewController(_ uiViewController: AVPlayerViewController, context: Context) {
        // 업데이트 필요 없음
    }
}

#Preview {
    SynthesisAnimationVideoView(
        cardImageURL: APIConfig.cardImageURL(cardId: "0001B1"),
        requiredCount: 5
    ) {
        print("Animation completed")
    }
}
