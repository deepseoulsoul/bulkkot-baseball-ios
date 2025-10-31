import SwiftUI
import AVKit

// MARK: - Moment Video Player (컨트롤 없는 플레이어)

struct MomentVideoPlayer: UIViewControllerRepresentable {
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

// MARK: - Moment Video Player View

struct MomentVideoPlayerView: View {
    let videoUrl: String
    let momentInfo: MomentInfo

    @Environment(\.dismiss) var dismiss
    @StateObject private var playerViewModel = PlayerViewModel()
    @State private var showInfo = true
    @State private var dragOffset: CGFloat = 0
    @State private var isVideoReady = false

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            // Video Player (컨트롤 없이)
            if let player = playerViewModel.player {
                ZStack {
                    MomentVideoPlayer(player: player)
                        .ignoresSafeArea()
                        .onAppear {
                            player.play()
                            // 비디오가 재생 시작되면 로딩 숨김
                            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                                withAnimation(.easeOut(duration: 0.3)) {
                                    isVideoReady = true
                                }
                            }
                        }

                    // 비디오 로딩 중 표시
                    if !isVideoReady {
                        ZStack {
                            Color.black.opacity(0.7)
                            VStack(spacing: 12) {
                                ProgressView()
                                    .tint(.white)
                                    .scaleEffect(1.5)
                                Text("영상을 불러오는 중...")
                                    .font(.system(size: 14, weight: .medium))
                                    .foregroundColor(.white.opacity(0.8))
                            }
                        }
                        .ignoresSafeArea()
                    }
                }
            } else {
                ProgressView()
                    .tint(.white)
                    .scaleEffect(1.5)
            }

            // Close Button (Top Right)
            VStack {
                HStack {
                    Spacer()
                    Button(action: { dismiss() }) {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 30))
                            .foregroundColor(.white)
                            .padding()
                    }
                }
                Spacer()
            }
            .zIndex(10)

            // Moment Info (Bottom)
            if showInfo {
                VStack {
                    Spacer()

                    VStack(alignment: .leading, spacing: 8) {
                        // Type Badge
                        HStack(spacing: 6) {
                            Image(systemName: "sparkles")
                                .font(.system(size: 12, weight: .semibold))
                            Text(momentInfo.type)
                                .font(.system(size: 13, weight: .bold))
                        }
                        .foregroundColor(.yellow)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(
                            Capsule()
                                .fill(Color.black.opacity(0.6))
                        )

                        // Description
                        Text(momentInfo.description)
                            .font(.system(size: 16, weight: .bold))
                            .foregroundColor(.white)

                        // Game Info
                        HStack(spacing: 12) {
                            HStack(spacing: 4) {
                                Image(systemName: "calendar")
                                    .font(.system(size: 11))
                                Text(formatDate(momentInfo.gameDate))
                                    .font(.system(size: 12, weight: .medium))
                            }

                            Text("Fighters \(momentInfo.opponent)")
                                .font(.system(size: 12, weight: .medium))
                        }
                        .foregroundColor(.white.opacity(0.8))
                    }
                    .padding(.horizontal, 24)
                    .padding(.vertical, 20)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        LinearGradient(
                            gradient: Gradient(colors: [
                                Color.black.opacity(0),
                                Color.black.opacity(0.8),
                                Color.black
                            ]),
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                }
                .transition(.opacity)
                .zIndex(5)
            }
        }
        .offset(y: dragOffset)
        .gesture(
            DragGesture()
                .onChanged { value in
                    // 아래로 드래그만 허용
                    if value.translation.height > 0 {
                        dragOffset = value.translation.height
                    }
                }
                .onEnded { value in
                    // 100pt 이상 드래그하면 닫기
                    if value.translation.height > 100 {
                        dismiss()
                    } else {
                        withAnimation(.spring()) {
                            dragOffset = 0
                        }
                    }
                }
        )
        .onAppear {
            playerViewModel.setupPlayer(with: videoUrl, forceReload: true)
        }
        .onDisappear {
            playerViewModel.cleanup()
        }
        .onTapGesture {
            // 탭하면 정보 표시/숨김 토글
            withAnimation {
                showInfo.toggle()
            }
        }
    }

    // 날짜 포맷팅 (ISO 8601 타임스탬프 -> 2015.09.05)
    private func formatDate(_ dateString: String) -> String {
        // ISO 8601 형식 (2015-09-04T15:00:00.000Z) 파싱
        let iso8601Formatter = ISO8601DateFormatter()
        iso8601Formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]

        if let date = iso8601Formatter.date(from: dateString) {
            let outputFormatter = DateFormatter()
            outputFormatter.dateFormat = "yyyy.MM.dd"
            outputFormatter.locale = Locale(identifier: "ko_KR")
            outputFormatter.timeZone = TimeZone(identifier: "Asia/Seoul")
            return outputFormatter.string(from: date)
        }

        // 단순 날짜 형식 (YYYY-MM-DD) 시도
        let simpleDateFormatter = DateFormatter()
        simpleDateFormatter.dateFormat = "yyyy-MM-dd"
        simpleDateFormatter.locale = Locale(identifier: "ko_KR")

        if let date = simpleDateFormatter.date(from: dateString) {
            let outputFormatter = DateFormatter()
            outputFormatter.dateFormat = "yyyy.MM.dd"
            outputFormatter.locale = Locale(identifier: "ko_KR")
            return outputFormatter.string(from: date)
        }

        // 파싱 실패 시 원본 반환
        return dateString
    }
}

#Preview {
    MomentVideoPlayerView(
        videoUrl: "https://yadug.club/moments/0102P8_moment.mp4",
        momentInfo: MomentInfo(
            type: "홈런",
            description: "시즌 통산 2000안타 달성 기념 홈런",
            gameDate: "2015-09-04T15:00:00.000Z",
            opponent: "vs 롯데 자이언츠"
        )
    )
}
