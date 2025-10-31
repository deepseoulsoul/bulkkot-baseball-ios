import Foundation

struct Video: Identifiable, Codable {
    let id: String
    let title: String
    let url: URL
    var lastPlaybackPosition: TimeInterval?
    var duration: TimeInterval?
    var lastPlayedDate: Date?

    init(id: String = UUID().uuidString,
         title: String,
         url: URL,
         lastPlaybackPosition: TimeInterval? = nil,
         duration: TimeInterval? = nil,
         lastPlayedDate: Date? = nil) {
        self.id = id
        self.title = title
        self.url = url
        self.lastPlaybackPosition = lastPlaybackPosition
        self.duration = duration
        self.lastPlayedDate = lastPlayedDate
    }

    var progressPercentage: Double {
        guard let position = lastPlaybackPosition,
              let duration = duration,
              duration > 0 else {
            return 0
        }
        return (position / duration) * 100
    }

    var shouldResumeFromBeginning: Bool {
        guard let position = lastPlaybackPosition,
              let duration = duration else {
            return true
        }
        return (position / duration) >= 0.9
    }
}
