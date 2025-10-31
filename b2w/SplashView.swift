//
//  SplashView.swift
//  b2w
//
//  Created by Jin Shin on 10/4/25.
//

import SwiftUI
import AVKit

// MARK: - Splash Video Player ViewModel
class SplashVideoPlayerViewModel: ObservableObject {
    @Published var player: AVPlayer?
    @Published var isVideoFinished = false
    private var savedTime: CMTime?

    deinit {
        cleanup()
    }

    func loadVideo() {
        // sflash02.mp4만 재생
        guard let url = Bundle.main.url(forResource: "sflash02", withExtension: "mp4") else {
            // 비디오가 없으면 바로 종료 처리
            DispatchQueue.main.async {
                self.isVideoFinished = true
            }
            return
        }

        let player = AVPlayer(url: url)
        player.isMuted = false
        self.player = player

        // 비디오 종료 감지
        NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime,
            object: player.currentItem,
            queue: .main
        ) { [weak self] _ in
            self?.isVideoFinished = true
        }

        // 비디오 재생 시작
        player.play()
    }

    func pauseVideo() {
        if let currentTime = player?.currentTime() {
            savedTime = currentTime
        }
        player?.pause()
    }

    func resumeVideo() {
        guard let player = player else {
            loadVideo()
            return
        }

        if let currentItem = player.currentItem {
            if currentItem.status == .failed {
                DispatchQueue.main.async {
                    self.isVideoFinished = true
                }
                return
            }
        }

        if let savedTime = savedTime {
            player.seek(to: savedTime, toleranceBefore: .zero, toleranceAfter: .zero) { [weak self] finished in
                guard let self = self else { return }

                if finished {
                    self.player?.play()
                } else {
                    self.player?.seek(to: .zero)
                    self.player?.play()
                }
            }
            self.savedTime = nil
        } else {
            player.play()
        }
    }

    func cleanup() {
        NotificationCenter.default.removeObserver(self)
        player?.pause()
        player?.replaceCurrentItem(with: nil)
        player = nil
        savedTime = nil
    }
}

// MARK: - AVPlayer UIViewControllerRepresentable
struct SplashVideoPlayer: UIViewControllerRepresentable {
    let player: AVPlayer

    func makeUIViewController(context: Context) -> AVPlayerViewController {
        let controller = AVPlayerViewController()
        controller.player = player
        controller.showsPlaybackControls = false
        controller.videoGravity = .resizeAspectFill  // 세로 화면 가득 채우기
        controller.view.backgroundColor = .black
        return controller
    }

    func updateUIViewController(_ uiViewController: AVPlayerViewController, context: Context) {}
}

// MARK: - Splash View
struct SplashView: View {
    @StateObject private var viewModel = SplashVideoPlayerViewModel()
    @Environment(\.scenePhase) private var scenePhase
    @Binding var isFinished: Bool

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            if let player = viewModel.player {
                SplashVideoPlayer(player: player)
                    .ignoresSafeArea()
            }
        }
        .onAppear {
            viewModel.loadVideo()
        }
        .onDisappear {
            viewModel.cleanup()
        }
        .onChange(of: viewModel.isVideoFinished) { _, finished in
            if finished {
                isFinished = true
            }
        }
        .onChange(of: scenePhase) { oldPhase, newPhase in
            // 백그라운드 또는 비활성 상태로 전환 시 비디오 일시정지
            if newPhase == .background || newPhase == .inactive {
                viewModel.pauseVideo()
            }
            // 포그라운드로 복귀 시 비디오 재개
            else if newPhase == .active && (oldPhase == .background || oldPhase == .inactive) {
                viewModel.resumeVideo()
            }
        }
    }
}

#Preview {
    SplashView(isFinished: .constant(false))
}
