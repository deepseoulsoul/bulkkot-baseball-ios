import SwiftUI
import AVKit

// MARK: - Loading Video Player ViewModel
class LoadingVideoPlayerViewModel: ObservableObject {
    @Published var player: AVPlayer?

    deinit {
        cleanup()
    }

    func loadVideo() {
        guard let url = Bundle.main.url(forResource: "intro04", withExtension: "mp4") else {
            return
        }

        let player = AVPlayer(url: url)
        player.isMuted = false
        self.player = player

        // 비디오 종료 시 다시 재생 (루핑)
        NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime,
            object: player.currentItem,
            queue: .main
        ) { [weak self] _ in
            self?.player?.seek(to: .zero)
            self?.player?.play()
        }

        // 비디오 재생 시작
        player.play()
    }

    func cleanup() {
        NotificationCenter.default.removeObserver(self)
        player?.pause()
        player?.replaceCurrentItem(with: nil)
        player = nil
    }
}

// MARK: - Loading Video Player
struct LoadingVideoPlayer: UIViewControllerRepresentable {
    let player: AVPlayer

    func makeUIViewController(context: Context) -> AVPlayerViewController {
        let controller = AVPlayerViewController()
        controller.player = player
        controller.showsPlaybackControls = false
        controller.videoGravity = .resizeAspectFill
        controller.view.backgroundColor = .black
        return controller
    }

    func updateUIViewController(_ uiViewController: AVPlayerViewController, context: Context) {}
}

struct LoadingView: View {
    @ObservedObject var assetManager = AssetManager.shared
    @StateObject private var videoViewModel = LoadingVideoPlayerViewModel()

    @State private var waveScale: CGFloat = 1.0

    var body: some View {
        ZStack {
            // 배경 비디오
            if let player = videoViewModel.player {
                LoadingVideoPlayer(player: player)
                    .ignoresSafeArea()
            } else {
                Color.black.ignoresSafeArea()
            }

            VStack(spacing: 16) {
                Spacer()
                Spacer()

                VStack(spacing: 16) {
                    // Wave Circle Loader
                    ZStack {
                        // Animated wave circles
                        ForEach(0..<3) { index in
                            Circle()
                                .stroke(Color.white.opacity(0.3), lineWidth: 1)
                                .frame(width: 50 + CGFloat(index) * 15, height: 50 + CGFloat(index) * 15)
                                .scaleEffect(waveScale)
                                .opacity(1.0 - Double(index) * 0.3)
                                .animation(
                                    .easeInOut(duration: 1.5)
                                    .repeatForever(autoreverses: false)
                                    .delay(Double(index) * 0.3),
                                    value: waveScale
                                )
                        }

                        // Glassmorphic circle background
                        ZStack {
                            // Blur background layer
                            Circle()
                                .fill(Color.white.opacity(0.1))
                                .blur(radius: 8)

                            // Main glassmorphic layer
                            Circle()
                                .fill(Color.white.opacity(0.15))

                            // Border
                            Circle()
                                .stroke(Color.white.opacity(0.3), lineWidth: 1)
                        }
                        .frame(width: 50, height: 50)

                        // Progress ring
                        Circle()
                            .trim(from: 0, to: min(assetManager.progress, 1.0))
                            .stroke(
                                Color.white.opacity(0.9),
                                style: StrokeStyle(lineWidth: 2, lineCap: .round)
                            )
                            .frame(width: 50, height: 50)
                            .rotationEffect(.degrees(-90))
                            .animation(.easeOut(duration: 0.4), value: assetManager.progress)

                        // Percentage
                        Text("\(Int(assetManager.progress * 100))%")
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                            .foregroundColor(.white)
                            .monospacedDigit()
                    }
                    .frame(height: 100)

                    // Status message
                    Text(assetManager.loadingMessage)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(.white.opacity(0.7))
                        .multilineTextAlignment(.center)
                }

                Spacer()
            }
        }
        .onAppear {
            videoViewModel.loadVideo()
            startWaveAnimation()
        }
        .onDisappear {
            videoViewModel.cleanup()
        }
    }

    private func startWaveAnimation() {
        withAnimation(
            .easeInOut(duration: 1.5)
            .repeatForever(autoreverses: false)
        ) {
            waveScale = 1.8
        }
    }
}

// Breathing Pulse Circle Component
struct BreathingPulseCircle: View {
    let scale: CGFloat
    let opacity: Double
    let color: Color
    let size: CGFloat

    var body: some View {
        Circle()
            .stroke(
                color.opacity(opacity),
                lineWidth: 2
            )
            .frame(width: size, height: size)
            .scaleEffect(scale)
            .blur(radius: 1)
    }
}

// Alternative: Orbital Loader with Particles
struct LoadingViewOrbital: View {
    @ObservedObject var assetManager = AssetManager.shared

    @State private var logoOpacity: Double = 0
    @State private var logoScale: CGFloat = 0.8
    @State private var rotation1: Double = 0
    @State private var rotation2: Double = 0
    @State private var rotation3: Double = 0
    @State private var particleScale: CGFloat = 1.0

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            VStack(spacing: 60) {
                // Logo
                Image("app-logo")
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(maxWidth: 220)
                    .opacity(logoOpacity)
                    .scaleEffect(logoScale)

                // Orbital Loader
                ZStack {
                    // Orbiting particles
                    ForEach(0..<3) { index in
                        Circle()
                            .fill(Color.white.opacity(0.8))
                            .frame(width: 8, height: 8)
                            .offset(y: -50)
                            .rotationEffect(.degrees(index == 0 ? rotation1 : (index == 1 ? rotation2 : rotation3)))
                            .blur(radius: 0.5)
                    }

                    // Central ring
                    Circle()
                        .stroke(
                            LinearGradient(
                                gradient: Gradient(colors: [
                                    Color.white.opacity(0.6),
                                    Color.white.opacity(0.1)
                                ]),
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 2
                        )
                        .frame(width: 100, height: 100)

                    // Progress arc
                    Circle()
                        .trim(from: 0, to: min(assetManager.progress, 1.0))
                        .stroke(
                            Color.white.opacity(0.9),
                            style: StrokeStyle(lineWidth: 3, lineCap: .round)
                        )
                        .frame(width: 100, height: 100)
                        .rotationEffect(.degrees(-90))
                        .animation(.easeOut(duration: 0.4), value: assetManager.progress)

                    // Percentage
                    VStack(spacing: 4) {
                        Text("\(Int(assetManager.progress * 100))%")
                            .font(.system(size: 28, weight: .bold, design: .rounded))
                            .foregroundColor(.white)
                            .monospacedDigit()
                    }
                }
                .frame(height: 120)

                // Status message
                Text(assetManager.loadingMessage)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(.white.opacity(0.7))
                    .multilineTextAlignment(.center)
            }
        }
        .onAppear {
            startAnimations()
            startOrbitalAnimation()
        }
    }

    private func startAnimations() {
        withAnimation(.easeOut(duration: 0.8)) {
            logoOpacity = 1.0
            logoScale = 1.0
        }
    }

    private func startOrbitalAnimation() {
        withAnimation(.linear(duration: 1.5).repeatForever(autoreverses: false)) {
            rotation1 = 360
        }

        withAnimation(.linear(duration: 2.0).repeatForever(autoreverses: false)) {
            rotation2 = 360
        }

        withAnimation(.linear(duration: 2.5).repeatForever(autoreverses: false)) {
            rotation3 = 360
        }

        withAnimation(.easeInOut(duration: 1.0).repeatForever(autoreverses: true)) {
            particleScale = 1.3
        }
    }
}

// Alternative: Wave Loader
struct LoadingViewWave: View {
    @ObservedObject var assetManager = AssetManager.shared

    @State private var logoOpacity: Double = 0
    @State private var logoScale: CGFloat = 0.8
    @State private var waveOffset: CGFloat = 0
    @State private var waveScale: CGFloat = 1.0

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            VStack(spacing: 80) {
                // Logo
                Image("app-logo")
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(maxWidth: 240)
                    .opacity(logoOpacity)
                    .scaleEffect(logoScale)

                // Wave Circle Loader
                ZStack {
                    // Animated wave circles
                    ForEach(0..<3) { index in
                        Circle()
                            .stroke(Color.white.opacity(0.3), lineWidth: 2)
                            .frame(width: 100 + CGFloat(index) * 30, height: 100 + CGFloat(index) * 30)
                            .scaleEffect(waveScale)
                            .opacity(1.0 - Double(index) * 0.3)
                            .animation(
                                .easeInOut(duration: 1.5)
                                .repeatForever(autoreverses: false)
                                .delay(Double(index) * 0.3),
                                value: waveScale
                            )
                    }

                    // Solid circle background
                    Circle()
                        .fill(Color.black)
                        .frame(width: 100, height: 100)

                    // Progress ring
                    Circle()
                        .trim(from: 0, to: min(assetManager.progress, 1.0))
                        .stroke(
                            Color.white.opacity(0.9),
                            style: StrokeStyle(lineWidth: 4, lineCap: .round)
                        )
                        .frame(width: 100, height: 100)
                        .rotationEffect(.degrees(-90))
                        .animation(.easeOut(duration: 0.4), value: assetManager.progress)

                    // Percentage
                    Text("\(Int(assetManager.progress * 100))%")
                        .font(.system(size: 32, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                        .monospacedDigit()
                }
                .frame(height: 200)

                // Status message
                Text(assetManager.loadingMessage)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(.white.opacity(0.7))
                    .multilineTextAlignment(.center)
            }
        }
        .onAppear {
            startAnimations()
            startWaveAnimation()
        }
    }

    private func startAnimations() {
        withAnimation(.easeOut(duration: 0.8)) {
            logoOpacity = 1.0
            logoScale = 1.0
        }
    }

    private func startWaveAnimation() {
        withAnimation(
            .easeInOut(duration: 1.5)
            .repeatForever(autoreverses: false)
        ) {
            waveScale = 1.8
        }
    }
}

#Preview {
    LoadingView()
}
