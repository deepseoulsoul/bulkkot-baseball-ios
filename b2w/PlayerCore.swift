import Foundation
import AVFoundation
import Combine

final class PlayerCore: ObservableObject {
    let url: URL
    let player: AVPlayer

    @Published var isPlaying: Bool = false
    @Published var duration: Double = 0
    @Published var currentTime: Double = 0
    @Published var rate: Float = 1.0
    @Published var isBuffering: Bool = false

    private var timeObserver: Any?
    private var statusObserver: NSKeyValueObservation?
    private var itemStatusObserver: NSKeyValueObservation?
    private var timeControlStatusObserver: NSKeyValueObservation?
    private var cancellables = Set<AnyCancellable>()

    init(url: URL) {
        self.url = url
        let item = AVPlayerItem(url: url)
        self.player = AVPlayer(playerItem: item)
        self.player.automaticallyWaitsToMinimizeStalling = true
        self.player.preventsDisplaySleepDuringVideoPlayback = true

        // Initialize rate to 1.0
        self.rate = 1.0

        // 초기 상태는 버퍼링 중
        self.isBuffering = true

        // Observe player rate -> isPlaying
        statusObserver = player.observe(\.rate, options: [.new]) { [weak self] _, _ in
            guard let self else { return }
            DispatchQueue.main.async {
                self.isPlaying = self.player.rate > 0
                // Don't update rate from player observation to avoid feedback loop
            }
        }

        // Observe buffering state
        timeControlStatusObserver = player.observe(\.timeControlStatus, options: [.initial, .new]) { [weak self] player, _ in
            guard let self else { return }
            DispatchQueue.main.async {
                let status = player.timeControlStatus
                self.isBuffering = (status == .waitingToPlayAtSpecifiedRate || status == .paused && self.player.currentItem?.status == .unknown)
            }
        }

        // Observe item status to know when we can get duration and seek to last position
        itemStatusObserver = item.observe(\.status, options: [.initial, .new]) { [weak self] item, _ in
            guard let self else { return }
            if item.status == .readyToPlay {
                DispatchQueue.main.async { [weak self] in
                    guard let self else { return }
                    let dur = item.duration.seconds
                    if dur.isFinite { self.duration = dur }

                    // Load saved rate or default to 1.0
                    if let savedRate = PlaybackStore.shared.loadRate(for: self.url), savedRate > 0 {
                        self.rate = savedRate
                    } else {
                        self.rate = 1.0
                    }

                    // Restore last position if available, or start playing from beginning
                    if let last = PlaybackStore.shared.loadPosition(for: self.url), last > 0, last < (self.duration - 1) {
                        self.seek(seconds: last) { [weak self] in
                            self?.play()
                            self?.isBuffering = false // 재생 시작 시 버퍼링 해제
                        }
                    } else {
                        // No saved position - auto play from start
                        self.play()
                        self.isBuffering = false // 재생 시작 시 버퍼링 해제
                    }
                }
            }
        }

        // Periodic time observer for progress + persistence
        let interval = CMTime(seconds: 0.25, preferredTimescale: CMTimeScale(NSEC_PER_SEC))
        timeObserver = player.addPeriodicTimeObserver(forInterval: interval, queue: .main) { [weak self] time in
            guard let self else { return }
            let secs = time.seconds
            if secs.isFinite { self.currentTime = secs }

            // Save playback position every ~3 seconds
            self.debouncedSavePosition()
        }
    }

    deinit {
        if let timeObserver { player.removeTimeObserver(timeObserver) }
        statusObserver = nil
        itemStatusObserver = nil
        timeControlStatusObserver = nil
    }

    // MARK: - Controls
    func play() {
        player.play()
        if rate == 1.0 || rate == 0 {
            player.rate = 1.0
            rate = 1.0
        } else {
            player.rate = rate
        }
    }
    func pause() { player.pause() }
    func togglePlay() { isPlaying ? pause() : play() }

    func stop() {
        player.pause()
        player.replaceCurrentItem(with: nil)
    }

    func seek(seconds: Double, completion: (() -> Void)? = nil) {
        let time = CMTime(seconds: max(0, seconds), preferredTimescale: 600)
        player.seek(to: time, toleranceBefore: .zero, toleranceAfter: .zero) { _ in
            completion?()
        }
    }

    func skip(by delta: Double) {
        let target = currentTime + delta
        seek(seconds: target)
    }

    func setRate(_ newRate: Float) {
        rate = newRate
        if isPlaying { player.rate = newRate }
        PlaybackStore.shared.saveRate(for: url, rate: newRate)
    }

    // MARK: - Persistence (debounced)
    private var lastSave = Date(timeIntervalSince1970: 0)
    private func debouncedSavePosition() {
        let now = Date()
        if now.timeIntervalSince(lastSave) >= 3 {
            lastSave = now
            // 0초나 너무 짧은 시간은 저장하지 않음
            if currentTime > 1.0 {
                PlaybackStore.shared.savePosition(for: url, position: currentTime)
            }

            // Save video metadata to watch history
            if duration > 0 {
                let title = extractTitle(from: url)
                PlaybackStore.shared.saveVideoMetadata(
                    url: url,
                    title: title,
                    position: currentTime,
                    duration: duration
                )
            }
        }
    }

    private func extractTitle(from url: URL) -> String {
        let filename = url.deletingPathExtension().lastPathComponent
        return filename.isEmpty ? "HLS Video" : filename
    }
}
