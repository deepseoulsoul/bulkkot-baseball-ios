import SwiftUI
import AVFoundation
import UIKit

struct PlayerOverlay: View {
    @ObservedObject var core: PlayerCore
    @Binding var showChrome: Bool
    @Binding var isFullscreen: Bool
    @StateObject private var gestureHandler = GestureHandler()

    var onCancelAutoHide: (() -> Void)? = nil

    @State private var isScrubbing = false
    @State private var dragStart: CGPoint?
    @State private var verticalDragStarted = false
    @State private var scrubPreviewTime: Double = 0

    private let skipSeconds: Double = 10

    var body: some View {
        GeometryReader { geometry in
            ZStack {
                // Gesture layer
                gestureLayer(in: geometry.size)

                // YouTube-style double tap animations
                HStack(spacing: 0) {
                    if gestureHandler.showSeekAnimation && gestureHandler.seekAnimationDirection == .backward {
                        youtubeSkipAnimation(direction: .backward, count: gestureHandler.seekAnimationCount)
                            .frame(width: geometry.size.width * 0.4)
                    } else {
                        Color.clear.frame(width: geometry.size.width * 0.4)
                    }

                    Spacer()

                    if gestureHandler.showSeekAnimation && gestureHandler.seekAnimationDirection == .forward {
                        youtubeSkipAnimation(direction: .forward, count: gestureHandler.seekAnimationCount)
                            .frame(width: geometry.size.width * 0.4)
                    } else {
                        Color.clear.frame(width: geometry.size.width * 0.4)
                    }
                }


                // Scrub preview
                if gestureHandler.isScrubbingWithPreview {
                    scrubPreviewOverlay
                }

                // YouTube-style controls
                if showChrome {
                    youtubeStyleControls
                        .transition(.opacity)
                }
            }
            .onAppear {
                gestureHandler.playerCore = core
                setupGestureCallbacks()
            }
        }
    }

    // MARK: - Gesture Layer

    private func gestureLayer(in size: CGSize) -> some View {
        Color.clear
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        if dragStart == nil {
                            dragStart = value.location
                        }

                        let translation = value.translation
                        let horizontalDistance = abs(translation.width)
                        let verticalDistance = abs(translation.height)

                        // Determine drag direction
                        if verticalDistance > 30 && verticalDistance > horizontalDistance * 1.5 {
                            // This is a vertical drag
                            if !verticalDragStarted {
                                verticalDragStarted = true
                            }
                            gestureHandler.handleVerticalDrag(
                                value,
                                at: value.startLocation,
                                in: size,
                                isFullscreen: isFullscreen
                            )
                        }
                    }
                    .onEnded { value in
                        let translation = value.translation
                        let horizontalDistance = abs(translation.width)
                        let verticalDistance = abs(translation.height)

                        // Check if it's a tap (minimal movement)
                        if let start = dragStart,
                           value.location.distance(to: start) < 10,
                           !verticalDragStarted {
                            gestureHandler.handleTap(at: value.location, in: size) {
                                withAnimation(.easeInOut(duration: 0.2)) {
                                    showChrome.toggle()
                                }
                            }
                        }

                        // Handle vertical swipe gestures for fullscreen
                        if verticalDragStarted && verticalDistance > horizontalDistance {
                            gestureHandler.handleVerticalDrag(
                                value,
                                at: value.startLocation,
                                in: size,
                                isFullscreen: isFullscreen
                            )
                        }

                        dragStart = nil
                        verticalDragStarted = false
                        gestureHandler.handleVerticalDragEnd()
                    }
            )
    }

    private func setupGestureCallbacks() {
        gestureHandler.onSwipeUpForFullscreen = {
            withAnimation(.spring(response: 0.3)) {
                isFullscreen = true
            }
        }

        gestureHandler.onSwipeDownToExitFullscreen = {
            withAnimation(.spring(response: 0.3)) {
                isFullscreen = false
            }
        }

        gestureHandler.onSwipeDownToMinimize = {
            // TODO: Implement minimize
        }
    }

    // MARK: - YouTube Style Controls

    private var youtubeStyleControls: some View {
        ZStack {
            // Center control
            if core.isBuffering {
                // 버퍼링 중: 스피너만 표시
                ProgressView()
                    .progressViewStyle(CircularProgressViewStyle(tint: .white))
                    .scaleEffect(1.5)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                // 재생/일시정지 버튼
                Button(action: { core.togglePlay() }) {
                    Image(systemName: core.isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 60))
                        .foregroundColor(.white)
                        .shadow(color: .black.opacity(0.5), radius: 10)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .transition(.scale.combined(with: .opacity))
            }

            // Bottom controls
            VStack(spacing: 0) {
                Spacer()

                VStack(spacing: 0) {
                    // Control buttons
                    HStack(spacing: 16) {
                        // Time display
                        HStack(spacing: 4) {
                            Text(timeString(core.currentTime))
                                .font(.system(size: 13, weight: .medium))
                                .monospacedDigit()
                            Text("/")
                                .font(.system(size: 13))
                                .foregroundColor(.white.opacity(0.7))
                            Text(timeString(core.duration))
                                .font(.system(size: 13, weight: .medium))
                                .monospacedDigit()
                                .foregroundColor(.white.opacity(0.7))
                        }
                        .foregroundColor(.white)
                        .fixedSize()

                        Spacer()

                        // Fullscreen
                        Button(action: {
                            withAnimation(.spring(response: 0.3)) {
                                isFullscreen.toggle()
                            }
                        }) {
                            Image(systemName: isFullscreen ?
                                  "arrow.down.right.and.arrow.up.left" :
                                  "arrow.up.left.and.arrow.down.right")
                                .font(.system(size: 22))
                                .foregroundColor(.white)
                                .frame(width: 44, height: 44)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 8)

                    // Progress bar - below controls
                    progressBar
                        .padding(.horizontal, 16)
                        .padding(.top, 8)
                }
                .padding(.top, 12)
                .background(
                    LinearGradient(
                        colors: [Color.clear, Color.black.opacity(0.8)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
            }
        }
    }

    // MARK: - Progress Bar

    private var progressBar: some View {
        GeometryReader { geo in
            // 드래그 중이면 미리보기 시간, 아니면 현재 재생 시간
            let displayTime = isScrubbing ? scrubPreviewTime : core.currentTime
            let progress = displayTime / max(core.duration, 1)
            let thumbPosition = geo.size.width * progress
            let barHeight: CGFloat = isScrubbing ? 5 : 4
            let thumbSize: CGFloat = isScrubbing ? 16 : 12

            ZStack(alignment: .leading) {
                progressTrack(width: geo.size.width, height: barHeight, progress: progress, thumbPosition: thumbPosition, thumbSize: thumbSize)

                if isScrubbing {
                    scrubTimeIndicator(time: scrubPreviewTime, at: thumbPosition, width: geo.size.width)
                }
            }
            .contentShape(Rectangle())
            .gesture(progressDragGesture(width: geo.size.width))
        }
        .frame(height: isScrubbing ? 40 : 20)
        .animation(.easeInOut(duration: 0.15), value: isScrubbing)
    }

    private func progressTrack(width: CGFloat, height: CGFloat, progress: Double, thumbPosition: CGFloat, thumbSize: CGFloat) -> some View {
        ZStack(alignment: .leading) {
            // Background
            RoundedRectangle(cornerRadius: 2)
                .fill(Color.white.opacity(0.3))
                .frame(width: width, height: height)

            // Buffered
            RoundedRectangle(cornerRadius: 2)
                .fill(Color.white.opacity(0.5))
                .frame(width: max(0, width * min(progress + 0.1, 1)), height: height)

            // Progress
            RoundedRectangle(cornerRadius: 2)
                .fill(Color.red)
                .frame(width: max(0, thumbPosition), height: height)

            // Thumb - offset으로 위치 조정
            Circle()
                .fill(Color.red)
                .frame(width: thumbSize, height: thumbSize)
                .shadow(color: .black.opacity(0.3), radius: 2, x: 0, y: 1)
                .offset(x: thumbPosition - thumbSize/2)
        }
        .frame(height: height)
    }

    private func scrubTimeIndicator(time: Double, at position: CGFloat, width: CGFloat) -> some View {
        Text(timeString(time))
            .font(.system(size: 12, weight: .semibold))
            .foregroundColor(.white)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(Capsule().fill(Color.black.opacity(0.8)))
            .offset(x: min(max(position - width/2, -width/2 + 30), width/2 - 30), y: -35)
            .frame(width: width)
    }

    private func progressDragGesture(width: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                if !isScrubbing {
                    withAnimation(.linear(duration: 0.1)) {
                        isScrubbing = true
                        showChrome = true // 컨트롤 UI 유지
                    }
                    // Cancel auto-hide while scrubbing
                    onCancelAutoHide?()
                }
                // 미리보기 시간만 업데이트 (실제 seek는 안 함)
                let percent = max(0, min(1, value.location.x / width))
                scrubPreviewTime = Double(percent) * core.duration
            }
            .onEnded { value in
                // 드래그 끝날 때 실제 seek 실행
                let percent = max(0, min(1, value.location.x / width))
                let seekTime = Double(percent) * core.duration
                core.seek(seconds: seekTime)

                withAnimation(.easeOut(duration: 0.2)) {
                    isScrubbing = false
                }
            }
    }

    // MARK: - Scrub Preview Overlay

    private var scrubPreviewOverlay: some View {
        VStack {
            Text(timeString(gestureHandler.scrubPreviewTime))
                .font(.system(size: 16, weight: .semibold))
                .foregroundColor(.white)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(Color.black.opacity(0.8))
                .cornerRadius(8)
        }
    }

    // MARK: - YouTube Skip Animation

    private func youtubeSkipAnimation(direction: SeekDirection, count: Int) -> some View {
        ZStack {
            Color.black.opacity(0.4)

            VStack(spacing: 16) {
                // Triple arc animation
                ZStack {
                    ForEach(0..<3, id: \.self) { index in
                        Circle()
                            .trim(from: 0, to: 0.5)
                            .stroke(Color.white, lineWidth: 3)
                            .frame(width: 50 + CGFloat(index * 12), height: 50 + CGFloat(index * 12))
                            .rotationEffect(.degrees(direction == .forward ? -90 : 90))
                            .opacity(0.8 - Double(index) * 0.2)
                    }

                    Image(systemName: direction == .forward ? "forward.fill" : "backward.fill")
                        .font(.system(size: 24, weight: .bold))
                        .foregroundColor(.white)
                }

                Text("\(count * 10) seconds")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(.white)
            }
        }
        .transition(.opacity)
    }

    // MARK: - Helpers

    private func timeString(_ seconds: Double) -> String {
        guard seconds.isFinite else { return "0:00" }
        let s = Int(seconds.rounded())
        let h = s / 3600
        let m = (s % 3600) / 60
        let sec = s % 60
        if h > 0 {
            return String(format: "%d:%02d:%02d", h, m, sec)
        }
        return String(format: "%d:%02d", m, sec)
    }
}
