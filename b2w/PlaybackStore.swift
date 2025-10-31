import Foundation

final class PlaybackStore {
    static let shared = PlaybackStore()
    private let defaults = UserDefaults.standard
    private let watchHistoryKey = "watchHistory"

    private func positionKey(for url: URL) -> String {
        "playback.position." + url.absoluteString.sha1()
    }

    private func rateKey(for url: URL) -> String {
        "playback.rate." + url.absoluteString.sha1()
    }

    private func videoKey(for url: URL) -> String {
        "video." + url.absoluteString.sha1()
    }

    // MARK: - Position & Rate

    func savePosition(for url: URL, position: Double) {
        let key = positionKey(for: url)
        defaults.set(position, forKey: key)
    }

    func loadPosition(for url: URL) -> Double? {
        let key = positionKey(for: url)
        let value = defaults.double(forKey: key)
        let hasValue = defaults.object(forKey: key) != nil
        return hasValue ? value : nil
    }

    func saveRate(for url: URL, rate: Float) {
        defaults.set(rate, forKey: rateKey(for: url))
    }

    func loadRate(for url: URL) -> Float? {
        let key = rateKey(for: url)
        let value = defaults.float(forKey: key)
        return defaults.object(forKey: key) == nil ? nil : value
    }

    // MARK: - Video Metadata

    func saveVideoMetadata(url: URL, title: String, position: Double, duration: Double) {
        var video = Video(
            id: url.absoluteString.sha1(),
            title: title,
            url: url,
            lastPlaybackPosition: position,
            duration: duration,
            lastPlayedDate: Date()
        )

        if let encoded = try? JSONEncoder().encode(video) {
            defaults.set(encoded, forKey: videoKey(for: url))
        }

        updateWatchHistory(video)
    }

    func loadVideoMetadata(for url: URL) -> Video? {
        guard let data = defaults.data(forKey: videoKey(for: url)),
              let video = try? JSONDecoder().decode(Video.self, from: data) else {
            return nil
        }
        return video
    }

    // MARK: - Watch History

    private func updateWatchHistory(_ video: Video) {
        var history = getWatchHistory()

        if let index = history.firstIndex(where: { $0.id == video.id }) {
            history.remove(at: index)
        }

        history.insert(video, at: 0)

        let limitedHistory = Array(history.prefix(20))

        if let encoded = try? JSONEncoder().encode(limitedHistory) {
            defaults.set(encoded, forKey: watchHistoryKey)
        }
    }

    func getWatchHistory() -> [Video] {
        guard let data = defaults.data(forKey: watchHistoryKey),
              let history = try? JSONDecoder().decode([Video].self, from: data) else {
            return []
        }
        return history
    }

    func clearWatchHistory() {
        defaults.removeObject(forKey: watchHistoryKey)
    }

    func removeFromHistory(videoId: String) {
        var history = getWatchHistory()
        history.removeAll { $0.id == videoId }

        if let encoded = try? JSONEncoder().encode(history) {
            defaults.set(encoded, forKey: watchHistoryKey)
        }
    }
}

private extension String {
    func sha1() -> String {
        // Lightweight, non-crypto hash adequate for keys
        var hash: UInt64 = 1469598103934665603 // FNV offset basis
        for b in self.utf8 { hash = (hash ^ UInt64(b)) &* 1099511628211 }
        return String(format: "%016llx", hash)
    }
}

