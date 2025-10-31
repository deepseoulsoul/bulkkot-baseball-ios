import Foundation
import SwiftUI

// MARK: - Data Models

struct Post: Identifiable, Codable {
    let id: Int
    let category: String
    let title: String
    let content: String
    let user: PostUser
    let createdAt: String
    let updatedAt: String?
    let thumbnails: [String]?
    let commentCount: Int
    let likeCount: Int
    let viewCount: Int?
    let isHot: Bool?  // ← 서버에서 제거됨, 옵셔널로 변경
    var isLiked: Bool
    let hotScore: Double?  // ← 트렌딩 Hot Score (trending 정렬 시만 포함)
    let hashtags: [String]?  // ← GPT 자동 생성 해시태그 (최대 3개)
    let sharedCardId: String?  // ← 공유된 카드 ID (예: "0101P1")
    let sharedCardVideoUrl: String?  // ← 공유된 카드 비디오 URL
    let sharedCardImageUrl: String?  // ← 공유된 카드 썸네일 URL

    enum CodingKeys: String, CodingKey {
        case id, category, title, content, user, createdAt, updatedAt, thumbnails, images, commentCount, likeCount, viewCount, isHot, isLiked, hotScore, hashtags, sharedCardId, sharedCardVideoUrl, sharedCardImageUrl
    }

    init(id: Int, category: String, title: String, content: String, user: PostUser, createdAt: String, updatedAt: String?, thumbnails: [String]?, commentCount: Int, likeCount: Int, viewCount: Int?, isHot: Bool? = nil, isLiked: Bool, hotScore: Double? = nil, hashtags: [String]? = nil, sharedCardId: String? = nil, sharedCardVideoUrl: String? = nil, sharedCardImageUrl: String? = nil) {
        self.id = id
        self.category = category
        self.title = title
        self.content = content
        self.user = user
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.thumbnails = thumbnails
        self.commentCount = commentCount
        self.likeCount = likeCount
        self.viewCount = viewCount
        self.isHot = isHot
        self.isLiked = isLiked
        self.hotScore = hotScore
        self.hashtags = hashtags
        self.sharedCardId = sharedCardId
        self.sharedCardVideoUrl = sharedCardVideoUrl
        self.sharedCardImageUrl = sharedCardImageUrl
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(Int.self, forKey: .id)
        category = try container.decode(String.self, forKey: .category)
        title = try container.decode(String.self, forKey: .title)
        content = try container.decode(String.self, forKey: .content)
        user = try container.decode(PostUser.self, forKey: .user)
        createdAt = try container.decode(String.self, forKey: .createdAt)
        updatedAt = try container.decodeIfPresent(String.self, forKey: .updatedAt)

        // thumbnails 또는 images 필드를 시도
        if let thumbs = try? container.decodeIfPresent([String].self, forKey: .thumbnails) {
            thumbnails = thumbs
        } else if let imgs = try? container.decodeIfPresent([String].self, forKey: .images) {
            thumbnails = imgs
        } else {
            thumbnails = nil
        }

        commentCount = try container.decodeIfPresent(Int.self, forKey: .commentCount) ?? 0
        likeCount = try container.decode(Int.self, forKey: .likeCount)
        viewCount = try container.decodeIfPresent(Int.self, forKey: .viewCount)
        isHot = try container.decodeIfPresent(Bool.self, forKey: .isHot)  // 옵셔널로 파싱
        isLiked = try container.decode(Bool.self, forKey: .isLiked)

        // hotScore는 서버에서 String으로 올 수 있으므로 유연하게 처리
        if let hotScoreDouble = try? container.decodeIfPresent(Double.self, forKey: .hotScore) {
            hotScore = hotScoreDouble
        } else if let hotScoreString = try? container.decodeIfPresent(String.self, forKey: .hotScore) {
            hotScore = Double(hotScoreString)
        } else {
            hotScore = nil
        }

        // hashtags 파싱 (GPT 자동 생성)
        hashtags = try container.decodeIfPresent([String].self, forKey: .hashtags)

        // 카드 공유 정보 파싱
        sharedCardId = try container.decodeIfPresent(String.self, forKey: .sharedCardId)
        sharedCardVideoUrl = try container.decodeIfPresent(String.self, forKey: .sharedCardVideoUrl)
        sharedCardImageUrl = try container.decodeIfPresent(String.self, forKey: .sharedCardImageUrl)

        // 디버깅: 카드 공유 정보 로깅
        if let cardId = sharedCardId {
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(category, forKey: .category)
        try container.encode(title, forKey: .title)
        try container.encode(content, forKey: .content)
        try container.encode(user, forKey: .user)
        try container.encode(createdAt, forKey: .createdAt)
        try container.encodeIfPresent(updatedAt, forKey: .updatedAt)
        try container.encodeIfPresent(thumbnails, forKey: .thumbnails)
        try container.encode(commentCount, forKey: .commentCount)
        try container.encode(likeCount, forKey: .likeCount)
        try container.encodeIfPresent(viewCount, forKey: .viewCount)
        try container.encodeIfPresent(isHot, forKey: .isHot)  // 옵셔널로 인코딩
        try container.encode(isLiked, forKey: .isLiked)
        try container.encodeIfPresent(hotScore, forKey: .hotScore)
        try container.encodeIfPresent(hashtags, forKey: .hashtags)
        try container.encodeIfPresent(sharedCardId, forKey: .sharedCardId)
        try container.encodeIfPresent(sharedCardVideoUrl, forKey: .sharedCardVideoUrl)
        try container.encodeIfPresent(sharedCardImageUrl, forKey: .sharedCardImageUrl)
    }
}

struct PostUser: Codable {
    let id: Int  // ✅ String → Int로 변경 (서버가 숫자로 전송)
    let name: String
    let nickname: String?
    let hasNickname: Bool?
    let profileImage: String?
    let level: Int?
    let levelName: String?

    enum CodingKeys: String, CodingKey {
        case id, name, nickname, hasNickname, profileImage, level, levelName
    }

    // 표시할 이름 (닉네임이 있으면 닉네임, 없으면 이름)
    var displayName: String {
        if let hasNickname = hasNickname, hasNickname, let nickname = nickname {
            return nickname
        }
        return name
    }
}

// MARK: - Shared Card Info

struct SharedCardInfo {
    let cardId: String  // 카드 ID (예: "0101P1")
    let videoUrl: String
    let imageUrl: String  // 썸네일
    let playerName: String?
    let tier: String?
    let packName: String?  // 카드팩 이름
}

struct Comment: Identifiable, Codable {
    let id: Int
    let postId: Int
    let parentId: Int?
    let user: PostUser
    let content: String
    let image: String?
    let createdAt: String
    let likeCount: Int
    var isLiked: Bool
    let replies: [Comment]?

    enum CodingKeys: String, CodingKey {
        case id, postId, parentId, user, content, image, createdAt, likeCount, isLiked, replies
    }
}

struct PostsResponse: Codable {
    let success: Bool
    let data: PostsData
}

struct PostsData: Codable {
    let posts: [Post]
    let pagination: Pagination
}

struct Pagination: Codable {
    let currentPage: Int
    let totalPages: Int
    let hasNext: Bool

    enum CodingKeys: String, CodingKey {
        case currentPage, totalPages, hasNext
    }
}

struct PostDetailResponse: Codable {
    let success: Bool
    let data: Post
}

struct CommentsResponse: Codable {
    let success: Bool
    let data: CommentsData
}

struct CommentsData: Codable {
    let comments: [Comment]
}

struct CreatePostResponse: Codable {
    let success: Bool
    let data: CreatePostData
}

struct CreatePostData: Codable {
    let postId: Int
    let message: String
    let uploadedImages: Int?
    let reward: RewardData?
    let levelUp: LevelUpInfo?

    enum CodingKeys: String, CodingKey {
        case postId, message, uploadedImages, reward, levelUp
    }
}

struct RewardData: Codable {
    let points: Int
    let tickets: Int
    let message: String

    enum CodingKeys: String, CodingKey {
        case points, tickets, message
    }
}

struct LevelUpInfo: Codable {
    let newLevel: Int
    let levelName: String
    let bonus: LevelUpBonus?

    enum CodingKeys: String, CodingKey {
        case newLevel, levelName, bonus
    }

    // 한글 레벨 이름 매핑
    var koreanName: String {
        switch levelName {
        case "Bronze Collector": return "브론즈 컬렉터"
        case "Silver Collector": return "실버 컬렉터"
        case "Gold Collector": return "골드 컬렉터"
        case "Platinum Collector": return "플래티넘 컬렉터"
        case "Legend Collector": return "레전드 컬렉터"
        default: return levelName
        }
    }
}

struct LevelUpBonus: Codable {
    let tickets: Int

    enum CodingKeys: String, CodingKey {
        case tickets
    }
}

struct CreateCommentResponse: Codable {
    let success: Bool
    let data: CreateCommentData
}

struct CreateCommentData: Codable {
    let commentId: Int
    let hasImage: Bool?
    let reward: RewardData?
    let levelUp: LevelUpInfo?

    enum CodingKeys: String, CodingKey {
        case commentId, hasImage, reward, levelUp
    }
}

struct LikeResponse: Codable {
    let success: Bool
    let data: LikeData
}

struct LikeData: Codable {
    let isLiked: Bool
    let likeCount: Int

    enum CodingKeys: String, CodingKey {
        case isLiked, likeCount
    }
}

struct CommunityStatsResponse: Codable {
    let success: Bool
    let stats: CommunityStats
}

struct CommunityStats: Codable {
    let totalPosts: Int
    let totalComments: Int
    let totalLikesReceived: Int
}

struct Category: Codable, Identifiable, Hashable {
    let id: String
    let name: String
    let displayOrder: Int
    let isAdminOnly: Bool

    enum CodingKeys: String, CodingKey {
        case id, name, displayOrder, isAdminOnly
    }
}

struct CategoriesResponse: Codable {
    let success: Bool
    let data: CategoriesData
}

struct CategoriesData: Codable {
    let categories: [Category]
}

// MARK: - Error Response Models

struct APIErrorResponse: Codable {
    let success: Bool
    let error: APIError
}

struct APIError: Codable {
    let code: String
    let message: String
}

// MARK: - Search Models

enum SearchType: String, CaseIterable {
    case content = "content"  // 제목+내용
    case author = "author"    // 작성자
    case all = "all"          // 전체

    var displayName: String {
        switch self {
        case .content: return "내용"
        case .author: return "글쓴이"
        case .all: return "전체"
        }
    }

    var placeholder: String {
        switch self {
        case .content: return "제목 또는 본문 내용 검색"
        case .author: return "작성자 이름 검색"
        case .all: return "전체 검색"
        }
    }
}

enum SearchSort: String {
    case recent = "recent"      // 최신순
    case relevant = "relevant"  // 관련도순
    case popular = "popular"    // 인기순
}

struct SearchPostsResponse: Codable {
    let success: Bool
    let data: SearchPostsData
}

struct SearchPostsData: Codable {
    let posts: [Post]
    let pagination: Pagination
    let searchQuery: String
    let searchType: String
    let sort: String
}

// MARK: - Community Service

@MainActor
class CommunityService: ObservableObject {
    static let shared = CommunityService()

    @Published var posts: [Post] = []
    @Published var isLoading = false
    @Published var errorMessage: String?
    @Published var hasNextPage = true
    @Published var communityStats: CommunityStats?
    @Published var currentSortMode: String = "trending"  // "trending" or "recent"
    @Published var categories: [Category] = []

    private var currentPage = 1
    private var currentCategory: String?

    private init() {
        // 앱 시작 시 카테고리 로드
        Task {
            await fetchCategories()
        }
    }

    // MARK: - Admin Check

    var isAdmin: Bool {
        guard let userProfile = GoogleSignInManager.shared.userProfile else {
            return false
        }
        return userProfile.email == "djdeevy@gmail.com"
    }

    // MARK: - Posts

    func fetchPosts(category: String?, page: Int = 1, sort: String? = nil, forceRefresh: Bool = false) async {
        // forceRefresh일 때도 이미 로딩 중이면 중복 요청 방지
        guard !isLoading else {
            return
        }

        if page == 1 {
            currentPage = 1
            currentCategory = category
            if let sort = sort {
                currentSortMode = sort
            }
        }

        isLoading = true
        errorMessage = nil

        guard let url = APIConfig.Endpoint.communityPosts(
            category: category,
            page: page,
            limit: 20,
            sort: sort ?? currentSortMode
        ).url else {
            errorMessage = "Invalid URL"
            isLoading = false
            return
        }

        do {
            var request = URLRequest(url: url)
            request.httpMethod = "GET"

            // JWT 토큰 추가
            if let token = KeychainManager.shared.getAccessToken() {
                request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
                print("📤 [커뮤니티] 게시글 조회 요청")
                print("📤 [커뮤니티] URL: \(url.absoluteString)")
                print("📤 [커뮤니티] Token: \(token.prefix(20))...")
            } else {
                print("❌ [커뮤니티] No access token found")
            }

            let (data, response) = try await URLSession.shared.data(for: request)

            guard let httpResponse = response as? HTTPURLResponse else {
                errorMessage = "Invalid response"
                isLoading = false
                return
            }

            print("📥 [커뮤니티] Response status: \(httpResponse.statusCode)")

            if httpResponse.statusCode == 200 {
                // 디버깅: 원시 JSON 응답 로깅 (첫 게시글만)
                if let jsonString = String(data: data, encoding: .utf8) {
                    let preview = jsonString.prefix(500)
                }

                let postsResponse = try JSONDecoder().decode(PostsResponse.self, from: data)

                print("✅ [커뮤니티] 게시글 \(postsResponse.data.posts.count)개 로드됨")
                print("✅ [커뮤니티] 페이지: \(postsResponse.data.pagination.currentPage)/\(postsResponse.data.pagination.totalPages)")

                // 로그: API 응답 받은 posts의 ID들 확인
                let receivedIds = postsResponse.data.posts.map { $0.id }

                if page == 1 {
                    // ✅ 순서를 유지하면서 중복 제거
                    var seen = Set<Int>()
                    self.posts = postsResponse.data.posts.filter { post in
                        if seen.contains(post.id) {
                            return false
                        } else {
                            seen.insert(post.id)
                            return true
                        }
                    }
                } else {
                    // ✅ 기존 posts와 새로운 posts를 합쳐서 순서를 유지하며 중복 제거
                    let combined = self.posts + postsResponse.data.posts
                    var seen = Set<Int>()
                    self.posts = combined.filter { post in
                        if seen.contains(post.id) {
                            return false
                        } else {
                            seen.insert(post.id)
                            return true
                        }
                    }
                }

                // 로그: 중복 ID 확인
                let allIds = self.posts.map { $0.id }
                let uniqueIds = Set(allIds)
                if allIds.count != uniqueIds.count {
                } else {
                }

                self.hasNextPage = postsResponse.data.pagination.hasNext
                self.currentPage = page
            } else {
                if let errorString = String(data: data, encoding: .utf8) {
                    print("❌ [커뮤니티] 에러 응답: \(errorString)")
                }
                print("❌ [커뮤니티] Status: \(httpResponse.statusCode)")
                errorMessage = "Error: \(httpResponse.statusCode)"
            }
        } catch let decodingError as DecodingError {
            print("❌ [커뮤니티] JSON 파싱 에러: \(decodingError)")

            switch decodingError {
            case .keyNotFound(_, _):
                break
            case .typeMismatch(_, _):
                break
            case .valueNotFound(_, _):
                break
            case .dataCorrupted(_):
                break
            @unknown default:
                break
            }
            errorMessage = "JSON parsing error: \(decodingError.localizedDescription)"
        } catch {
            // -999는 취소된 요청이므로 로그 출력 안함 (화면 전환 시 정상 동작)
            let nsError = error as NSError
            if nsError.domain == NSURLErrorDomain && nsError.code == -999 {
                // 취소된 요청은 조용히 무시
            } else {
                print("❌ [커뮤니티] 네트워크 에러: \(error)")
                errorMessage = "Network error: \(error.localizedDescription)"
            }
        }

        isLoading = false
    }

    func loadMorePosts() async {
        guard hasNextPage && !isLoading else { return }
        await fetchPosts(category: currentCategory, page: currentPage + 1, sort: currentSortMode)
    }

    func refreshPosts(category: String?) async {
        await fetchPosts(category: category, page: 1, sort: currentSortMode, forceRefresh: true)
    }

    func setSortMode(_ sortMode: String) {
        currentSortMode = sortMode
    }

    // MARK: - Post Detail

    func fetchPostDetail(postId: Int) async -> Post? {
        guard let url = APIConfig.Endpoint.communityPostDetail(postId: postId).url else {
            return nil
        }

        do {
            var request = URLRequest(url: url)
            request.httpMethod = "GET"

            if let token = KeychainManager.shared.getAccessToken() {
                request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
            }

            let (data, _) = try await URLSession.shared.data(for: request)

            // 디버깅: 게시글 상세 JSON 로깅
            if let jsonString = String(data: data, encoding: .utf8) {
            }

            let response = try JSONDecoder().decode(PostDetailResponse.self, from: data)

            return response.data
        } catch {
            return nil
        }
    }

    // MARK: - Create Post

    func createPost(category: String, title: String, content: String, images: [UIImage] = [], sharedCard: SharedCardInfo? = nil) async -> Int? {
        // 🔍 디버그 로그

        guard let url = APIConfig.Endpoint.createPost.url else {
            errorMessage = "Invalid URL"
            return nil
        }

        guard let token = KeychainManager.shared.getAccessToken() else {
            errorMessage = "로그인이 필요합니다"
            return nil
        }

        do {
            var request = URLRequest(url: url)
            request.httpMethod = "POST"
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")

            // 이미지가 있으면 multipart/form-data, 없으면 JSON
            if images.isEmpty {
                request.setValue("application/json", forHTTPHeaderField: "Content-Type")
                var body: [String: Any] = [
                    "category": category,
                    "title": title,
                    "content": content
                ]
                // 공지글은 해시태그 생성 건너뛰기
                if category == "notice" {
                    body["skipHashtags"] = true
                }
                // 카드 공유 정보 추가
                if let card = sharedCard {
                    body["sharedCardId"] = card.cardId

                    // 카드 기반 해시태그 생성: #선수명, #레어리티, #카드팩
                    var hashtags: [String] = []
                    if let playerName = card.playerName, !playerName.isEmpty {
                        hashtags.append("#\(playerName)")
                    }
                    if let tier = card.tier, !tier.isEmpty {
                        hashtags.append("#\(tier)")
                    }
                    if let packName = card.packName, !packName.isEmpty {
                        hashtags.append("#\(packName)")
                    }

                    // 해시태그가 있으면 전송하고 AI 생성 건너뛰기
                    if !hashtags.isEmpty {
                        body["hashtags"] = hashtags
                        body["skipHashtags"] = true
                    }
                }
                request.httpBody = try JSONSerialization.data(withJSONObject: body)

                // 🔍 Request body 로깅
                if let bodyData = request.httpBody, let bodyString = String(data: bodyData, encoding: .utf8) {
                }
            } else {
                let boundary = "Boundary-\(UUID().uuidString)"
                request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
                var parameters: [String: String] = [
                    "category": category,
                    "title": title,
                    "content": content
                ]
                // 공지글은 해시태그 생성 건너뛰기
                if category == "notice" {
                    parameters["skipHashtags"] = "true"
                }
                // 카드 공유 정보 추가
                if let card = sharedCard {
                    parameters["sharedCardId"] = card.cardId

                    // 카드 기반 해시태그 생성: #선수명, #레어리티, #카드팩
                    var hashtags: [String] = []
                    if let playerName = card.playerName, !playerName.isEmpty {
                        hashtags.append("#\(playerName)")
                    }
                    if let tier = card.tier, !tier.isEmpty {
                        hashtags.append("#\(tier)")
                    }
                    if let packName = card.packName, !packName.isEmpty {
                        hashtags.append("#\(packName)")
                    }

                    // 해시태그가 있으면 전송하고 AI 생성 건너뛰기
                    if !hashtags.isEmpty {
                        parameters["hashtags"] = hashtags.joined(separator: ",")
                        parameters["skipHashtags"] = "true"
                    }
                }
                request.httpBody = createMultipartBody(
                    boundary: boundary,
                    parameters: parameters,
                    images: images,
                    imageFieldName: "images"
                )
            }

            let (data, response) = try await URLSession.shared.data(for: request)

            guard let httpResponse = response as? HTTPURLResponse else {
                errorMessage = "Invalid response"
                return nil
            }

            if httpResponse.statusCode == 201 {
                let createResponse = try JSONDecoder().decode(CreatePostResponse.self, from: data)

                // 보상이 있는 경우에만 처리
                if let reward = createResponse.data.reward {
                    // 레벨업이 있으면 우선 표시
                    if let levelUp = createResponse.data.levelUp {
                        ToastManager.shared.showLevelUp(levelUp.newLevel, levelUp.koreanName)

                        // 레벨업 보너스 카드팩도 표시
                        if let bonus = levelUp.bonus, bonus.tickets > 0 {
                            ToastManager.shared.showTickets(bonus.tickets)
                        }

                        // ✅ 중복 토스트 방지: PointsService의 previousLevel 업데이트
                        await PointsService.shared.updatePreviousLevel(levelUp.newLevel)
                    }

                    // 포인트 표시
                    if reward.points > 0 {
                        ToastManager.shared.showPoints(reward.points)
                    }

                    // 카드팩 표시
                    if reward.tickets > 0 {
                        ToastManager.shared.showTickets(reward.tickets)
                    }

                    // 카드팩 정보 업데이트
                    await CardPackService.shared.fetchCardPacks()
                    await PointsService.shared.fetchUserPoints()
                } else {
                    // 일일 한도 초과 안내 토스트
                    ToastManager.shared.showInfo("오늘 게시글 작성 보상을 모두 받았어요")
                }

                return createResponse.data.postId
            } else {
                // 에러 응답 파싱 - AI 모더레이션 포함
                if let errorResponse = try? JSONDecoder().decode(APIErrorResponse.self, from: data) {
                    errorMessage = errorResponse.error.message
                } else if let errorJson = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
                    if let message = errorJson["message"] as? String {
                        errorMessage = message
                    } else if let errorObj = errorJson["error"] as? [String: Any],
                              let message = errorObj["message"] as? String {
                        errorMessage = message
                    } else {
                        errorMessage = "Error: \(httpResponse.statusCode)"
                    }
                } else {
                    errorMessage = "Error: \(httpResponse.statusCode)"
                }
                return nil
            }
        } catch {
            errorMessage = "Network error: \(error.localizedDescription)"
            return nil
        }
    }

    // MARK: - Update/Delete Post

    func updatePost(postId: Int, title: String, content: String, category: String? = nil, newImages: [UIImage] = [], deletedImageUrls: [String] = []) async -> Bool {
        guard let url = APIConfig.Endpoint.updatePost(postId: postId).url else {
            errorMessage = "Invalid URL"
            return false
        }

        guard let token = KeychainManager.shared.getAccessToken() else {
            errorMessage = "로그인이 필요합니다"
            return false
        }


        do {
            var request = URLRequest(url: url)
            request.httpMethod = "PUT"
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")

            // 이미지 변경사항이 있으면 multipart/form-data, 없으면 JSON
            if newImages.isEmpty && deletedImageUrls.isEmpty {
                request.setValue("application/json", forHTTPHeaderField: "Content-Type")
                var body: [String: Any] = [
                    "title": title,
                    "content": content
                ]
                if let category = category {
                    body["category"] = category
                }
                request.httpBody = try JSONSerialization.data(withJSONObject: body)

                if let bodyString = String(data: request.httpBody!, encoding: .utf8) {
                }
            } else {
                let boundary = "Boundary-\(UUID().uuidString)"
                request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")

                var parameters: [String: String] = [
                    "title": title,
                    "content": content
                ]

                if let category = category {
                    parameters["category"] = category
                }

                // deletedImages를 JSON 배열 문자열로 추가
                if !deletedImageUrls.isEmpty {
                    if let jsonData = try? JSONSerialization.data(withJSONObject: deletedImageUrls),
                       let jsonString = String(data: jsonData, encoding: .utf8) {
                        parameters["deletedImages"] = jsonString
                    }
                }

                request.httpBody = createMultipartBody(
                    boundary: boundary,
                    parameters: parameters,
                    images: newImages,
                    imageFieldName: "images"
                )
            }

            let (_, response) = try await URLSession.shared.data(for: request)

            guard let httpResponse = response as? HTTPURLResponse else {
                errorMessage = "Invalid response"
                return false
            }

            if httpResponse.statusCode == 200 {
                return true
            } else {
                errorMessage = "Error: \(httpResponse.statusCode)"
                return false
            }
        } catch {
            errorMessage = "Network error: \(error.localizedDescription)"
            return false
        }
    }

    func deletePost(postId: Int) async -> Bool {
        guard let url = APIConfig.Endpoint.deletePost(postId: postId).url else {
            errorMessage = "Invalid URL"
            return false
        }

        guard let token = KeychainManager.shared.getAccessToken() else {
            errorMessage = "로그인이 필요합니다"
            return false
        }

        do {
            var request = URLRequest(url: url)
            request.httpMethod = "DELETE"
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")

            let (_, response) = try await URLSession.shared.data(for: request)

            guard let httpResponse = response as? HTTPURLResponse else {
                errorMessage = "Invalid response"
                return false
            }

            if httpResponse.statusCode == 200 {
                // ✅ 메인 스레드에서 목록 업데이트
                await MainActor.run {
                    posts.removeAll { $0.id == postId }
                }
                return true
            } else {
                errorMessage = "Error: \(httpResponse.statusCode)"
                return false
            }
        } catch {
            errorMessage = "Network error: \(error.localizedDescription)"
            return false
        }
    }

    // MARK: - Admin Delete Post

    func adminDeletePost(postId: Int) async -> Bool {
        guard isAdmin else {
            errorMessage = "관리자 권한이 필요합니다"
            return false
        }

        guard let url = APIConfig.Endpoint.deletePost(postId: postId).url else {
            errorMessage = "Invalid URL"
            return false
        }

        guard let token = KeychainManager.shared.getAccessToken() else {
            errorMessage = "로그인이 필요합니다"
            return false
        }

        do {
            var request = URLRequest(url: url)
            request.httpMethod = "DELETE"
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")

            let (_, response) = try await URLSession.shared.data(for: request)

            guard let httpResponse = response as? HTTPURLResponse else {
                errorMessage = "Invalid response"
                return false
            }

            if httpResponse.statusCode == 200 {
                // ✅ 메인 스레드에서 목록 업데이트
                await MainActor.run {
                    posts.removeAll { $0.id == postId }
                }
                return true
            } else if httpResponse.statusCode == 403 {
                errorMessage = "권한이 없습니다"
                return false
            } else {
                errorMessage = "Error: \(httpResponse.statusCode)"
                return false
            }
        } catch {
            errorMessage = "Network error: \(error.localizedDescription)"
            return false
        }
    }

    // MARK: - Like Post

    func toggleLike(postId: Int) async -> LikeData? {
        guard let url = APIConfig.Endpoint.likePost(postId: postId).url else {
            print("❌ [Community] toggleLike - Invalid URL for postId: \(postId)")
            return nil
        }

        guard let token = KeychainManager.shared.getAccessToken() else {
            print("❌ [Community] toggleLike - No access token")
            errorMessage = "로그인이 필요합니다"
            return nil
        }

        print("📤 [Community] toggleLike - Sending request for postId: \(postId)")

        do {
            var request = URLRequest(url: url)
            request.httpMethod = "POST"
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")

            let (data, response) = try await URLSession.shared.data(for: request)

            // HTTP 상태 코드 확인
            if let httpResponse = response as? HTTPURLResponse {
                print("📥 [Community] toggleLike - HTTP Status: \(httpResponse.statusCode)")

                if httpResponse.statusCode != 200 && httpResponse.statusCode != 201 {
                    if let errorString = String(data: data, encoding: .utf8) {
                        print("❌ [Community] toggleLike - Server error: \(errorString)")
                    }
                    return nil
                }
            }

            let likeResponse = try JSONDecoder().decode(LikeResponse.self, from: data)

            print("✅ [Community] toggleLike success - isLiked: \(likeResponse.data.isLiked), likeCount: \(likeResponse.data.likeCount)")

            // 로컬 데이터 업데이트
            if let index = posts.firstIndex(where: { $0.id == postId }) {
                posts[index].isLiked = likeResponse.data.isLiked
                posts[index] = Post(
                    id: posts[index].id,
                    category: posts[index].category,
                    title: posts[index].title,
                    content: posts[index].content,
                    user: posts[index].user,
                    createdAt: posts[index].createdAt,
                    updatedAt: posts[index].updatedAt,
                    thumbnails: posts[index].thumbnails,
                    commentCount: posts[index].commentCount,
                    likeCount: likeResponse.data.likeCount,
                    viewCount: posts[index].viewCount,
                    isHot: posts[index].isHot,
                    isLiked: likeResponse.data.isLiked,
                    hotScore: posts[index].hotScore,
                    hashtags: posts[index].hashtags
                )
            }

            // 첫 좋아요 시 포인트 획득하므로 포인트 정보 새로고침
            await PointsService.shared.fetchUserPoints()

            return likeResponse.data
        } catch {
            print("❌ [Community] toggleLike error: \(error.localizedDescription)")
            return nil
        }
    }

    // MARK: - Comments

    func fetchComments(postId: Int, page: Int = 1) async -> [Comment] {
        guard let url = APIConfig.Endpoint.postComments(postId: postId, page: page).url else {
            return []
        }

        do {
            var request = URLRequest(url: url)
            request.httpMethod = "GET"

            if let token = KeychainManager.shared.getAccessToken() {
                request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
            }

            let (data, _) = try await URLSession.shared.data(for: request)
            let response = try JSONDecoder().decode(CommentsResponse.self, from: data)

            return response.data.comments
        } catch {
            return []
        }
    }

    func createComment(postId: Int, content: String, parentId: Int? = nil, image: UIImage? = nil) async -> Bool {
        guard let url = APIConfig.Endpoint.createComment(postId: postId).url else {
            errorMessage = "Invalid URL"
            return false
        }

        guard let token = KeychainManager.shared.getAccessToken() else {
            errorMessage = "로그인이 필요합니다"
            return false
        }

        do {
            var request = URLRequest(url: url)
            request.httpMethod = "POST"
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")

            // 이미지가 있으면 multipart/form-data, 없으면 JSON
            if let image = image {
                let boundary = "Boundary-\(UUID().uuidString)"
                request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")

                var parameters: [String: String] = ["content": content]
                if let parentId = parentId {
                    parameters["parentId"] = "\(parentId)"
                }

                request.httpBody = createMultipartBody(
                    boundary: boundary,
                    parameters: parameters,
                    images: [image],
                    imageFieldName: "image"
                )
            } else {
                request.setValue("application/json", forHTTPHeaderField: "Content-Type")
                var body: [String: Any] = ["content": content]
                if let parentId = parentId {
                    body["parentId"] = parentId
                }
                request.httpBody = try JSONSerialization.data(withJSONObject: body)
            }

            let (data, response) = try await URLSession.shared.data(for: request)

            guard let httpResponse = response as? HTTPURLResponse else {
                errorMessage = "Invalid response"
                return false
            }

            if httpResponse.statusCode == 201 {
                // 댓글 작성 응답 파싱 시도
                if let commentResponse = try? JSONDecoder().decode(CreateCommentResponse.self, from: data) {
                    // 보상이 있는 경우에만 처리
                    if let reward = commentResponse.data.reward {
                        // 레벨업이 있으면 우선 표시
                        if let levelUp = commentResponse.data.levelUp {
                            ToastManager.shared.showLevelUp(levelUp.newLevel, levelUp.koreanName)

                            // 레벨업 보너스 카드팩도 표시
                            if let bonus = levelUp.bonus, bonus.tickets > 0 {
                                ToastManager.shared.showTickets(bonus.tickets)
                            }
                        }

                        // 포인트 표시
                        if reward.points > 0 {
                            ToastManager.shared.showPoints(reward.points)
                        }

                        // 카드팩 표시
                        if reward.tickets > 0 {
                            ToastManager.shared.showTickets(reward.tickets)
                        }

                        // 카드팩/포인트 정보 업데이트
                        await CardPackService.shared.fetchCardPacks()
                        await PointsService.shared.fetchUserPoints()
                    }
                    // 보상 없음 = 자기 게시글 댓글 또는 일일 한도 초과
                    // 두 경우 모두 토스트 표시 안 함
                }

                return true
            } else {
                // 에러 응답 파싱 - AI 모더레이션 포함
                if let errorResponse = try? JSONDecoder().decode(APIErrorResponse.self, from: data) {
                    errorMessage = errorResponse.error.message
                } else if let errorJson = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
                    if let message = errorJson["message"] as? String {
                        errorMessage = message
                    } else if let errorObj = errorJson["error"] as? [String: Any],
                              let message = errorObj["message"] as? String {
                        errorMessage = message
                    } else {
                        errorMessage = "Error: \(httpResponse.statusCode)"
                    }
                } else {
                    errorMessage = "Error: \(httpResponse.statusCode)"
                }
                return false
            }
        } catch {
            errorMessage = "Network error: \(error.localizedDescription)"
            return false
        }
    }

    func toggleCommentLike(commentId: Int) async -> Bool {
        guard let url = APIConfig.Endpoint.likeComment(commentId: commentId).url else {
            return false
        }

        guard let token = KeychainManager.shared.getAccessToken() else {
            return false
        }

        do {
            var request = URLRequest(url: url)
            request.httpMethod = "POST"
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")

            let (_, _) = try await URLSession.shared.data(for: request)

            // 첫 좋아요 시 포인트 획득하므로 포인트 정보 새로고침
            await PointsService.shared.fetchUserPoints()

            return true
        } catch {
            return false
        }
    }

    func deleteComment(commentId: Int) async -> Bool {
        guard let url = APIConfig.Endpoint.deleteComment(commentId: commentId).url else {
            errorMessage = "Invalid URL"
            return false
        }

        guard let token = KeychainManager.shared.getAccessToken() else {
            errorMessage = "로그인이 필요합니다"
            return false
        }

        do {
            var request = URLRequest(url: url)
            request.httpMethod = "DELETE"
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")

            let (_, response) = try await URLSession.shared.data(for: request)

            guard let httpResponse = response as? HTTPURLResponse else {
                errorMessage = "Invalid response"
                return false
            }

            if httpResponse.statusCode == 200 {
                return true
            } else {
                errorMessage = "Error: \(httpResponse.statusCode)"
                return false
            }
        } catch {
            errorMessage = "Network error: \(error.localizedDescription)"
            return false
        }
    }

    // MARK: - Community Stats

    func fetchCommunityStats() async {
        guard let token = KeychainManager.shared.getAccessToken() else {
            return
        }

        guard let url = APIConfig.Endpoint.userCommunityStats.url else {
            return
        }

        do {
            var request = URLRequest(url: url)
            request.httpMethod = "GET"
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")

            let (data, response) = try await URLSession.shared.data(for: request)

            guard let httpResponse = response as? HTTPURLResponse else {
                return
            }

            if (200...299).contains(httpResponse.statusCode) {
                let statsResponse = try JSONDecoder().decode(CommunityStatsResponse.self, from: data)
                self.communityStats = statsResponse.stats
            }
        } catch {
        }
    }

    // MARK: - Categories

    func fetchCategories() async {
        guard let url = APIConfig.Endpoint.communityCategories.url else {
            return
        }

        do {
            var request = URLRequest(url: url)
            request.httpMethod = "GET"

            // 토큰이 있으면 전송 (관리자 전용 카테고리 포함 여부 결정)
            if let token = KeychainManager.shared.getAccessToken() {
                request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
            }

            let (data, response) = try await URLSession.shared.data(for: request)

            guard let httpResponse = response as? HTTPURLResponse else {
                return
            }

            if httpResponse.statusCode == 200 {
                let categoriesResponse = try JSONDecoder().decode(CategoriesResponse.self, from: data)
                self.categories = categoriesResponse.data.categories.sorted { $0.displayOrder < $1.displayOrder }
            } else {
            }
        } catch {
        }
    }

    // MARK: - Search

    func searchPosts(
        query: String,
        searchType: SearchType = .content,
        sort: SearchSort = .recent,
        category: String? = nil,
        page: Int = 1,
        limit: Int = 20
    ) async throws -> SearchPostsData {
        // URL 구성 (apiBaseURL 사용 - /api 포함)
        var components = URLComponents(string: "\(APIConfig.apiBaseURL)/community/posts/search")!
        components.queryItems = [
            URLQueryItem(name: "q", value: query),
            URLQueryItem(name: "searchType", value: searchType.rawValue),
            URLQueryItem(name: "sort", value: sort.rawValue),
            URLQueryItem(name: "page", value: String(page)),
            URLQueryItem(name: "limit", value: String(limit))
        ]

        if let category = category {
            components.queryItems?.append(URLQueryItem(name: "category", value: category))
        }

        guard let url = components.url else {
            throw URLError(.badURL)
        }


        var request = URLRequest(url: url)
        request.httpMethod = "GET"

        // JWT 토큰 추가 (선택사항)
        if let token = KeychainManager.shared.getAccessToken() {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }

        let (data, response) = try await URLSession.shared.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw URLError(.badServerResponse)
        }


        guard httpResponse.statusCode == 200 else {
            if let errorString = String(data: data, encoding: .utf8) {
            }
            throw URLError(.badServerResponse)
        }

        let searchResponse = try JSONDecoder().decode(SearchPostsResponse.self, from: data)
        return searchResponse.data
    }

    // MARK: - Report & Block Functions

    /// 게시글 신고
    func reportPost(postId: Int, reason: String) async throws {
        guard let url = URL(string: "\(APIConfig.apiBaseURL)/community/posts/\(postId)/report") else {
            throw URLError(.badURL)
        }

        guard let token = KeychainManager.shared.getAccessToken() else {
            throw URLError(.userAuthenticationRequired)
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let body = ["reason": reason]
        request.httpBody = try JSONEncoder().encode(body)

        print("📤 [신고] 게시글 신고 요청: Post ID \(postId), 사유: \(reason)")

        let (data, response) = try await URLSession.shared.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw URLError(.badServerResponse)
        }

        print("📥 [신고] Response status: \(httpResponse.statusCode)")

        if httpResponse.statusCode == 200 || httpResponse.statusCode == 201 {
            print("✅ [신고] 게시글 신고 완료")
        } else {
            if let errorString = String(data: data, encoding: .utf8) {
                print("❌ [신고] 실패: \(errorString)")
            }
            throw URLError(.badServerResponse)
        }
    }

    /// 댓글 신고
    func reportComment(commentId: Int, reason: String) async throws {
        guard let url = URL(string: "\(APIConfig.apiBaseURL)/community/comments/\(commentId)/report") else {
            throw URLError(.badURL)
        }

        guard let token = KeychainManager.shared.getAccessToken() else {
            throw URLError(.userAuthenticationRequired)
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let body = ["reason": reason]
        request.httpBody = try JSONEncoder().encode(body)

        print("📤 [신고] 댓글 신고 요청: Comment ID \(commentId), 사유: \(reason)")

        let (data, response) = try await URLSession.shared.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw URLError(.badServerResponse)
        }

        print("📥 [신고] Response status: \(httpResponse.statusCode)")

        if httpResponse.statusCode == 200 || httpResponse.statusCode == 201 {
            print("✅ [신고] 댓글 신고 완료")
        } else {
            if let errorString = String(data: data, encoding: .utf8) {
                print("❌ [신고] 실패: \(errorString)")
            }
            throw URLError(.badServerResponse)
        }
    }

    /// 사용자 차단
    func blockUser(userId: Int) async throws {
        guard let url = URL(string: "\(APIConfig.apiBaseURL)/users/block") else {
            throw URLError(.badURL)
        }

        guard let token = KeychainManager.shared.getAccessToken() else {
            throw URLError(.userAuthenticationRequired)
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let body = ["blockedUserId": userId]
        request.httpBody = try JSONEncoder().encode(body)

        print("📤 [차단] 사용자 차단 요청: User ID \(userId)")

        let (data, response) = try await URLSession.shared.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw URLError(.badServerResponse)
        }

        print("📥 [차단] Response status: \(httpResponse.statusCode)")

        if httpResponse.statusCode == 200 || httpResponse.statusCode == 201 {
            print("✅ [차단] 사용자 차단 완료")
        } else {
            if let errorString = String(data: data, encoding: .utf8) {
                print("❌ [차단] 실패: \(errorString)")
            }
            throw URLError(.badServerResponse)
        }
    }

    /// 사용자 차단 해제
    func unblockUser(userId: Int) async throws {
        guard let url = URL(string: "\(APIConfig.apiBaseURL)/users/unblock") else {
            throw URLError(.badURL)
        }

        guard let token = KeychainManager.shared.getAccessToken() else {
            throw URLError(.userAuthenticationRequired)
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let body = ["blockedUserId": userId]
        request.httpBody = try JSONEncoder().encode(body)

        print("📤 [차단 해제] 사용자 차단 해제 요청: User ID \(userId)")

        let (data, response) = try await URLSession.shared.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw URLError(.badServerResponse)
        }

        print("📥 [차단 해제] Response status: \(httpResponse.statusCode)")

        if httpResponse.statusCode == 200 {
            print("✅ [차단 해제] 사용자 차단 해제 완료")
        } else {
            if let errorString = String(data: data, encoding: .utf8) {
                print("❌ [차단 해제] 실패: \(errorString)")
            }
            throw URLError(.badServerResponse)
        }
    }

    // MARK: - 데이터 초기화

    func clearAllData() {
        posts = []
        isLoading = false
        errorMessage = nil
        hasNextPage = true
        communityStats = nil
        currentSortMode = "trending"
        categories = []
        currentPage = 1
        currentCategory = nil
    }

    // MARK: - Multipart Helper

    private func createMultipartBody(boundary: String, parameters: [String: String], images: [UIImage], imageFieldName: String) -> Data {
        var body = Data()
        let lineBreak = "\r\n"

        // 텍스트 파라미터 추가
        for (key, value) in parameters {
            body.append("--\(boundary)\(lineBreak)")
            body.append("Content-Disposition: form-data; name=\"\(key)\"\(lineBreak)\(lineBreak)")
            body.append("\(value)\(lineBreak)")
        }

        // 이미지 추가
        for (index, image) in images.enumerated() {
            guard let imageData = image.jpegData(compressionQuality: 0.8) else { continue }

            body.append("--\(boundary)\(lineBreak)")
            body.append("Content-Disposition: form-data; name=\"\(imageFieldName)\"; filename=\"image\(index).jpg\"\(lineBreak)")
            body.append("Content-Type: image/jpeg\(lineBreak)\(lineBreak)")
            body.append(imageData)
            body.append(lineBreak)
        }

        body.append("--\(boundary)--\(lineBreak)")
        return body
    }
}

extension Data {
    mutating func append(_ string: String) {
        if let data = string.data(using: .utf8) {
            append(data)
        }
    }
}
