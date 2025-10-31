import Foundation
import UIKit
import SwiftUI

// 캐싱을 위한 커스텀 이미지 로더
@MainActor
class CachedImageLoader: ObservableObject {
    @Published var image: UIImage?
    @Published var isLoading = false

    static let cache = NSCache<NSString, UIImage>()

    init() {
        Self.cache.countLimit = UIConstants.Cache.imageCacheLimit
        Self.cache.totalCostLimit = UIConstants.Cache.imageCacheSizeLimit
    }

    func load(from urlString: String) {
        // 캐시 확인
        if let cached = Self.cache.object(forKey: urlString as NSString) {
            self.image = cached
            return
        }

        guard let url = URL(string: urlString) else { return }

        isLoading = true

        // URLCache 활용
        var request = URLRequest(url: url)
        request.cachePolicy = .returnCacheDataElseLoad

        URLSession.shared.dataTask(with: request) { [weak self] data, response, error in
            guard let data = data, let loadedImage = UIImage(data: data) else {
                DispatchQueue.main.async {
                    self?.isLoading = false
                }
                return
            }

            // NSCache에 저장
            Self.cache.setObject(loadedImage, forKey: urlString as NSString)

            DispatchQueue.main.async {
                self?.image = loadedImage
                self?.isLoading = false
            }
        }.resume()
    }
}

struct CachedAsyncImage: View {
    let url: String
    @StateObject private var loader = CachedImageLoader()

    var body: some View {
        Group {
            if let image = loader.image {
                Image(uiImage: image)
                    .resizable()
            } else if loader.isLoading {
                Rectangle()
                    .fill(Color.gray.opacity(0.2))
                    .overlay(ProgressView().tint(.white))
            } else {
                Rectangle()
                    .fill(Color.gray.opacity(0.2))
            }
        }
        .onAppear {
            loader.load(from: url)
        }
    }
}

// API 응답 모델
struct C1VideoResponse: Codable {
    let success: Bool
    let count: Int
    let videos: [C1Video]
}

struct C1Video: Codable {
    let id: Int
    let videoId: String
    let title: String
    let thumbnailUrl: String?
    let videoUrl: String?
    let description: String?
    let duration: String?
    let views: Int
    let uploadDate: String
    let createdAt: String
    let updatedAt: String

    enum CodingKeys: String, CodingKey {
        case id
        case videoId = "video_id"
        case title
        case thumbnailUrl = "thumbnail_url"
        case videoUrl = "video_url"
        case description
        case duration
        case views
        case uploadDate = "upload_date"
        case createdAt = "created_at"
        case updatedAt = "updated_at"
    }

    // duration을 포맷팅 (초 → MM:SS 또는 HH:MM:SS)
    var formattedDuration: String {
        guard let durationString = duration,
              let seconds = Int(durationString) else {
            return "-"
        }

        let hours = seconds / 3600
        let minutes = (seconds % 3600) / 60
        let secs = seconds % 60

        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, secs)
        } else {
            return String(format: "%d:%02d", minutes, secs)
        }
    }

    // ISO 8601 날짜를 Date로 변환
    var uploadDateAsDate: Date? {
        let formatter = ISO8601DateFormatter()
        return formatter.date(from: uploadDate)
    }
}

struct VideoItem: Identifiable {
    let id: String
    let title: String
    let description: String
    let videoURL: String
    let thumbnailURL: String
    let duration: String
    let uploadDate: Date
    let views: Int

    init(id: String = UUID().uuidString,
         title: String,
         description: String,
         videoURL: String,
         thumbnailURL: String,
         duration: String,
         uploadDate: Date,
         views: Int) {
        self.id = id
        self.title = title
        self.description = description
        self.videoURL = videoURL
        self.thumbnailURL = thumbnailURL
        self.duration = duration
        self.uploadDate = uploadDate
        self.views = views
    }

    // C1Video에서 VideoItem으로 변환
    init(from c1Video: C1Video) {
        self.id = String(c1Video.id)
        self.title = c1Video.title
        self.description = c1Video.description ?? ""
        self.videoURL = c1Video.videoUrl ?? ""
        self.thumbnailURL = c1Video.thumbnailUrl ?? ""
        self.duration = c1Video.formattedDuration
        self.uploadDate = c1Video.uploadDateAsDate ?? Date()
        self.views = c1Video.views
    }

    var relativeTimeString: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy.MM.dd"
        formatter.locale = Locale(identifier: "ko_KR")
        return formatter.string(from: uploadDate)
    }

    var viewCountString: String {
        if views >= 10000 {
            return String(format: "%.1f만", Double(views) / 10000)
        } else if views >= 1000 {
            return String(format: "%.1fk", Double(views) / 1000)
        } else {
            return "\(views)"
        }
    }
}

class VideoDataManager: ObservableObject {
    static let shared = VideoDataManager()

    @Published var videos: [VideoItem] = []
    @Published var isLoading = false
    @Published var errorMessage: String?

    private var lastFetchTime: Date?
    private let cacheValidDuration: TimeInterval = UIConstants.Cache.videoFetchInterval

    private init() {
        // 초기화 시 비디오 로드 및 썸네일 적극적 프리로드
        fetchVideos()
    }

    func fetchVideos(forceRefresh: Bool = false) {
        // 이미 로딩 중이면 중복 요청 방지
        guard !isLoading else { return }

        // 캐시가 유효하고 강제 새로고침이 아니면 건너뛰기
        if !forceRefresh,
           let lastFetch = lastFetchTime,
           Date().timeIntervalSince(lastFetch) < cacheValidDuration,
           !videos.isEmpty {
            return
        }

        isLoading = true
        errorMessage = nil

        guard let url = APIConfig.Endpoint.c1Videos.url else {
            DispatchQueue.main.async {
                self.errorMessage = "Invalid URL"
            }
            return
        }

        URLSession.shared.dataTask(with: url) { [weak self] data, response, error in
            guard let self = self else { return }

            DispatchQueue.main.async {
                self.isLoading = false

                if let error = error {
                    self.errorMessage = "네트워크 오류: \(error.localizedDescription)"
                    return
                }

                guard let data = data else {
                    self.errorMessage = "데이터를 받지 못했습니다"
                    return
                }

                do {
                    let response = try JSONDecoder().decode(C1VideoResponse.self, from: data)
                    self.videos = response.videos.map { VideoItem(from: $0) }
                    self.lastFetchTime = Date()

                    // 배너 이미지 사전 로드
                    self.preloadBannerImage()
                } catch {
                    self.errorMessage = "데이터 파싱 오류: \(error.localizedDescription)"
                }
            }
        }.resume()
    }

    // 백그라운드에서 조용히 업데이트 (UI에 영향 없음)
    func refreshInBackground() {
        // 이미 로딩 중이면 건너뛰기
        guard !isLoading else { return }

        guard let url = APIConfig.Endpoint.c1Videos.url else {
            return
        }

        URLSession.shared.dataTask(with: url) { [weak self] data, response, error in
            guard let self = self,
                  let data = data,
                  error == nil else {
                return
            }

            do {
                let response = try JSONDecoder().decode(C1VideoResponse.self, from: data)
                DispatchQueue.main.async {
                    self.videos = response.videos.map { VideoItem(from: $0) }
                    self.lastFetchTime = Date()
                }
            } catch {
            }
        }.resume()
    }

    var latestVideo: VideoItem? {
        videos.first
    }

    var recentVideos: [VideoItem] {
        // 첫 번째 비디오를 제외한 나머지 모든 비디오 반환
        Array(videos.dropFirst())
    }

    var allVideos: [VideoItem] {
        videos
    }

    // 배너 이미지 사전 로드
    private func preloadBannerImage() {
        let bannerURL = "https://yadug.club/banners/banner01.png"
        guard let url = URL(string: bannerURL) else { return }

        var request = URLRequest(url: url)
        request.cachePolicy = .returnCacheDataElseLoad

        URLSession.shared.dataTask(with: request) { data, response, error in
            guard let data = data, let image = UIImage(data: data) else { return }
            // NSCache에 저장
            CachedImageLoader.cache.setObject(image, forKey: bannerURL as NSString)
        }.resume()
    }
}
