import SwiftUI
import UIKit

enum SeekDirection {
    case forward
    case backward
}

class GestureHandler: ObservableObject {
    @Published var showSeekAnimation = false
    @Published var seekAnimationDirection: SeekDirection = .forward
    @Published var seekAnimationCount = 0
    @Published var isScrubbingWithPreview = false
    @Published var scrubPreviewTime: Double = 0

    private var lastTapTime: Date?
    private var lastTapLocation: CGPoint?
    private var consecutiveTapCount = 0
    private let doubleTapThreshold: TimeInterval = 0.3
    private let seekSeconds: Double = 10.0

    weak var playerCore: PlayerCore?

    // Callbacks
    var onSwipeUpForFullscreen: (() -> Void)?
    var onSwipeDownToMinimize: (() -> Void)?
    var onSwipeDownToExitFullscreen: (() -> Void)?

    // MARK: - Tap Gestures

    func handleTap(at location: CGPoint, in size: CGSize, onSingleTap: @escaping () -> Void) {
        let now = Date()
        let isDoubleTap = lastTapTime.map { now.timeIntervalSince($0) < doubleTapThreshold } ?? false

        if isDoubleTap, let lastLocation = lastTapLocation,
           abs(location.x - lastLocation.x) < 50 {
            handleDoubleTap(at: location, in: size)
            lastTapTime = nil
            lastTapLocation = nil
            consecutiveTapCount = 0
        } else {
            lastTapTime = now
            lastTapLocation = location
            consecutiveTapCount = 1

            DispatchQueue.main.asyncAfter(deadline: .now() + doubleTapThreshold) { [weak self] in
                guard let self = self else { return }
                if self.consecutiveTapCount == 1 {
                    onSingleTap()
                }
            }
        }
    }

    private func handleDoubleTap(at location: CGPoint, in size: CGSize) {
        let screenWidth = size.width
        let leftThreshold = screenWidth * 0.4
        let rightThreshold = screenWidth * 0.6

        if location.x < leftThreshold {
            handleDoubleTapSeek(.backward)
        } else if location.x > rightThreshold {
            handleDoubleTapSeek(.forward)
        }
    }

    private func handleDoubleTapSeek(_ direction: SeekDirection) {
        seekAnimationCount += 1
        seekAnimationDirection = direction

        let seekAmount = direction == .forward ? seekSeconds : -seekSeconds
        playerCore?.skip(by: seekAmount)

        showSeekAnimation = true
        triggerHaptic(.medium)

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { [weak self] in
            self?.showSeekAnimation = false
            self?.seekAnimationCount = 0
        }
    }

    // MARK: - Swipe Gestures (YouTube Style)

    func handleVerticalDrag(_ value: DragGesture.Value, at location: CGPoint, in size: CGSize, isFullscreen: Bool) {
        let dragAmount = value.translation.height

        // Only handle fullscreen swipe gestures
        if isFullscreen {
            // In fullscreen: swipe down to exit
            if dragAmount > 80 {
                onSwipeDownToExitFullscreen?()
            }
        } else {
            // Not fullscreen: swipe up to enter, down to minimize
            if dragAmount < -80 {
                onSwipeUpForFullscreen?()
            } else if dragAmount > 80 {
                onSwipeDownToMinimize?()
            }
        }
    }

    func handleVerticalDragEnd() {
        // Nothing to do
    }

    // MARK: - Long Press Scrubbing (YouTube Style)

    func handleLongPressScrubbing(at location: CGPoint, in size: CGSize, dragTranslation: CGFloat) {
        guard let core = playerCore else { return }

        isScrubbingWithPreview = true

        // Calculate new time based on horizontal drag
        let sensitivity: Double = 0.1
        let timeChange = Double(dragTranslation) * sensitivity
        let currentTime = core.currentTime
        let newTime = max(0, min(currentTime + timeChange, core.duration))

        scrubPreviewTime = newTime
        triggerHaptic(.light)
    }

    func endLongPressScrubbing() {
        if isScrubbingWithPreview {
            playerCore?.seek(seconds: scrubPreviewTime)
        }
        isScrubbingWithPreview = false
    }

    // MARK: - Haptic Feedback

    private func triggerHaptic(_ style: UIImpactFeedbackGenerator.FeedbackStyle) {
        let generator = UIImpactFeedbackGenerator(style: style)
        generator.impactOccurred()
    }
}
