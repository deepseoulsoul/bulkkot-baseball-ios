import Foundation

// MARK: - Community New Posts Models

/// 새 게시글 확인 응답
struct CommunityNewPostsResponse: Codable {
    let success: Bool
    let data: CommunityNewPostsData
}

/// 새 게시글 데이터
struct CommunityNewPostsData: Codable {
    let hasNewPosts: Bool
    let newPostCount: Int
    let latestPostTime: String?
    let lastCheckTime: String
}

/// 마지막 확인 시간 업데이트 응답
struct CommunityMarkCheckedResponse: Codable {
    let success: Bool
    let data: CommunityMarkCheckedData
}

/// 마지막 확인 시간 데이터
struct CommunityMarkCheckedData: Codable {
    let checkedAt: String
}
