import Foundation

/// API 엔드포인트 및 URL 중앙 관리
enum APIConfig {
    // MARK: - Base URLs
    static let baseURL = "https://yadug.club"
    static let apiBaseURL = "\(baseURL)/api"
    static let cardsBaseURL = "\(baseURL)/cards"

    // MARK: - API Endpoints
    enum Endpoint {
        // Auth
        case googleLogin
        case authMe
        case deleteAccount

        // User
        case userCardPacks
        case userCollection
        case userCollectionStats
        case userCollectionRarity

        // Game
        case gamePlay

        // Cards
        case cardOpen
        case cardDetail(String)
        case cardCollections

        // Videos
        case c1Videos

        // Card Assets
        case cardManifest
        case cardInfo
        case cardImage(String)
        case cardVideo(String)
        case packageVideo

        // Community
        case communityCategories
        case communityPosts(category: String?, page: Int, limit: Int, sort: String?)
        case communityPostDetail(postId: Int)
        case createPost
        case updatePost(postId: Int)
        case deletePost(postId: Int)
        case postComments(postId: Int, page: Int)
        case createComment(postId: Int)
        case deleteComment(commentId: Int)
        case likePost(postId: Int)
        case likeComment(commentId: Int)
        case searchPosts(query: String, category: String?, page: Int)
        case communityHasNewPosts
        case communityMarkAsChecked

        // Points
        case userPoints
        case pointsHistory(page: Int, limit: Int)
        case dailyCheckin
        case checkinStatus
        case leaderboard(period: String, limit: Int)
        case userCommunityStats

        // Nickname
        case checkNickname(nickname: String)
        case setNickname

        // Profile Image
        case uploadProfileImage
        case deleteProfileImage

        // Notifications
        case registerFCMToken
        case deleteFCMToken
        case notificationUnreadCount
        case notifications(page: Int, limit: Int)
        case notificationMarkAsRead(notificationId: Int)
        case notificationMarkAllAsRead
        case notificationDelete(notificationId: Int)
        case notificationDeleteAll

        // Card Synthesis
        case synthesisRules
        case cardSynthesisCheck(playerId: String, rarity: String)
        case cardSynthesis
        case cardSynthesisHistory(page: Int, limit: Int)

        // Battle
        case battleStart
        case battlePredict
        case battleHistory
        case battleFreeGames
        case battleStreak
        case battleDailyLimit

        // Lineup Prediction
        case lineupPlayers
        case lineupPitchers
        case lineupBatters
        case lineupTodayGame
        case lineupUpcomingGames(limit: Int)
        case lineupSubmit
        case lineupMyPrediction(gameDate: String)
        case lineupMyStats
        case lineupMyHistory(limit: Int)
        case lineupLeaderboard(limit: Int, minPredictions: Int)

        // MVP Vote
        case mvpTodayGame
        case mvpUpcomingGames(limit: Int)
        case mvpRecentGames(limit: Int)
        case mvpResults(gameId: Int)
        case mvpVote
        case mvpMyVote(gameId: Int)
        case mvpMyHistory(limit: Int)
        case mvpLeaderboard(limit: Int)

        var url: URL? {
            switch self {
            // Auth
            case .googleLogin:
                return URL(string: "\(apiBaseURL)/auth/google/login")
            case .authMe:
                return URL(string: "\(apiBaseURL)/auth/me")
            case .deleteAccount:
                return URL(string: "\(apiBaseURL)/auth/delete-account")

            // User
            case .userCardPacks:
                return URL(string: "\(apiBaseURL)/user/tickets")
            case .userCollection:
                return URL(string: "\(apiBaseURL)/user/collection")
            case .userCollectionStats:
                return URL(string: "\(apiBaseURL)/user/collection/stats")
            case .userCollectionRarity:
                return URL(string: "\(apiBaseURL)/user/collection/rarity")

            // Game
            case .gamePlay:
                return URL(string: "\(apiBaseURL)/game/play")

            // Cards
            case .cardOpen:
                return URL(string: "\(cardsBaseURL)/open")
            case .cardDetail(let cardId):
                return URL(string: "\(cardsBaseURL)/\(cardId)")
            case .cardCollections:
                return URL(string: "\(cardsBaseURL)/collections")

            // Videos
            case .c1Videos:
                return URL(string: "\(apiBaseURL)/c1-videos")

            // Card Assets
            case .cardManifest:
                return URL(string: "\(cardsBaseURL)/manifest.json")
            case .cardInfo:
                return URL(string: "\(cardsBaseURL)/card_info.json")
            case .cardImage(let cardId):
                return URL(string: "\(cardsBaseURL)/\(cardId).png")
            case .cardVideo(let cardId):
                return URL(string: "\(cardsBaseURL)/\(cardId).mp4")
            case .packageVideo:
                return URL(string: "\(cardsBaseURL)/package.mp4")

            // Community
            case .communityCategories:
                return URL(string: "\(apiBaseURL)/community/categories")
            case .communityPosts(let category, let page, let limit, let sort):
                var components = URLComponents(string: "\(apiBaseURL)/community/posts")
                var queryItems: [URLQueryItem] = [
                    URLQueryItem(name: "page", value: "\(page)"),
                    URLQueryItem(name: "limit", value: "\(limit)")
                ]
                if let category = category, category != "전체" {
                    queryItems.append(URLQueryItem(name: "category", value: category))
                }
                if let sort = sort {
                    queryItems.append(URLQueryItem(name: "sort", value: sort))
                }
                components?.queryItems = queryItems
                return components?.url
            case .communityPostDetail(let postId):
                return URL(string: "\(apiBaseURL)/community/posts/\(postId)")
            case .createPost:
                return URL(string: "\(apiBaseURL)/community/posts")
            case .updatePost(let postId):
                return URL(string: "\(apiBaseURL)/community/posts/\(postId)")
            case .deletePost(let postId):
                return URL(string: "\(apiBaseURL)/community/posts/\(postId)")
            case .postComments(let postId, let page):
                var components = URLComponents(string: "\(apiBaseURL)/community/posts/\(postId)/comments")
                components?.queryItems = [URLQueryItem(name: "page", value: "\(page)"), URLQueryItem(name: "limit", value: "50")]
                return components?.url
            case .createComment(let postId):
                return URL(string: "\(apiBaseURL)/community/posts/\(postId)/comments")
            case .deleteComment(let commentId):
                return URL(string: "\(apiBaseURL)/community/comments/\(commentId)")
            case .likePost(let postId):
                return URL(string: "\(apiBaseURL)/community/posts/\(postId)/like")
            case .likeComment(let commentId):
                return URL(string: "\(apiBaseURL)/community/comments/\(commentId)/like")
            case .searchPosts(let query, let category, let page):
                var components = URLComponents(string: "\(apiBaseURL)/community/posts/search")
                var queryItems: [URLQueryItem] = [
                    URLQueryItem(name: "q", value: query),
                    URLQueryItem(name: "page", value: "\(page)"),
                    URLQueryItem(name: "limit", value: "20")
                ]
                if let category = category, category != "전체" {
                    queryItems.append(URLQueryItem(name: "category", value: category))
                }
                components?.queryItems = queryItems
                return components?.url
            case .communityHasNewPosts:
                return URL(string: "\(apiBaseURL)/community/posts/has-new")
            case .communityMarkAsChecked:
                return URL(string: "\(apiBaseURL)/community/posts/mark-as-checked")

            // Points
            case .userPoints:
                return URL(string: "\(apiBaseURL)/users/points")
            case .pointsHistory(let page, let limit):
                var components = URLComponents(string: "\(apiBaseURL)/users/points/history")
                components?.queryItems = [
                    URLQueryItem(name: "page", value: "\(page)"),
                    URLQueryItem(name: "limit", value: "\(limit)")
                ]
                return components?.url
            case .dailyCheckin:
                return URL(string: "\(apiBaseURL)/users/checkin")
            case .checkinStatus:
                return URL(string: "\(apiBaseURL)/users/checkin/status")
            case .leaderboard(let period, let limit):
                var components = URLComponents(string: "\(apiBaseURL)/users/leaderboard")
                components?.queryItems = [
                    URLQueryItem(name: "period", value: period),
                    URLQueryItem(name: "limit", value: "\(limit)")
                ]
                return components?.url
            case .userCommunityStats:
                return URL(string: "\(apiBaseURL)/users/stats/community")

            // Nickname
            case .checkNickname(let nickname):
                guard let encoded = nickname.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) else {
                    return nil
                }
                return URL(string: "\(apiBaseURL)/users/nickname/check?nickname=\(encoded)")
            case .setNickname:
                return URL(string: "\(apiBaseURL)/users/nickname")

            // Profile Image
            case .uploadProfileImage:
                return URL(string: "\(apiBaseURL)/users/profile-image")
            case .deleteProfileImage:
                return URL(string: "\(apiBaseURL)/users/profile-image")

            // Notifications
            case .registerFCMToken:
                return URL(string: "\(apiBaseURL)/users/fcm-token")
            case .deleteFCMToken:
                return URL(string: "\(apiBaseURL)/users/fcm-token")
            case .notificationUnreadCount:
                return URL(string: "\(apiBaseURL)/notifications/unread-count")
            case .notifications(let page, let limit):
                var components = URLComponents(string: "\(apiBaseURL)/notifications")
                components?.queryItems = [
                    URLQueryItem(name: "page", value: "\(page)"),
                    URLQueryItem(name: "limit", value: "\(limit)")
                ]
                return components?.url
            case .notificationMarkAsRead(let notificationId):
                return URL(string: "\(apiBaseURL)/notifications/\(notificationId)/read")
            case .notificationMarkAllAsRead:
                return URL(string: "\(apiBaseURL)/notifications/read-all")
            case .notificationDelete(let notificationId):
                return URL(string: "\(apiBaseURL)/notifications/\(notificationId)")
            case .notificationDeleteAll:
                return URL(string: "\(apiBaseURL)/notifications")

            // Card Synthesis
            case .synthesisRules:
                return URL(string: "\(apiBaseURL)/cards/synthesis/rules")
            case .cardSynthesisCheck(let playerId, let rarity):
                var components = URLComponents(string: "\(apiBaseURL)/cards/synthesis/check")
                components?.queryItems = [
                    URLQueryItem(name: "player_id", value: playerId),
                    URLQueryItem(name: "rarity", value: rarity)
                ]
                return components?.url
            case .cardSynthesis:
                return URL(string: "\(apiBaseURL)/cards/synthesis")
            case .cardSynthesisHistory(let page, let limit):
                var components = URLComponents(string: "\(apiBaseURL)/cards/synthesis/history")
                components?.queryItems = [
                    URLQueryItem(name: "page", value: "\(page)"),
                    URLQueryItem(name: "limit", value: "\(limit)")
                ]
                return components?.url

            // Battle
            case .battleStart:
                return URL(string: "\(apiBaseURL)/battle/start")
            case .battlePredict:
                return URL(string: "\(apiBaseURL)/battle/predict")
            case .battleHistory:
                return URL(string: "\(apiBaseURL)/battle/history")
            case .battleFreeGames:
                return URL(string: "\(apiBaseURL)/battle/free-games")
            case .battleStreak:
                return URL(string: "\(apiBaseURL)/battle/streak")
            case .battleDailyLimit:
                return URL(string: "\(apiBaseURL)/battle/daily-limit")

            // Lineup Prediction
            case .lineupPlayers:
                return URL(string: "\(apiBaseURL)/lineup-prediction/players")
            case .lineupPitchers:
                return URL(string: "\(apiBaseURL)/lineup-prediction/players/pitchers")
            case .lineupBatters:
                return URL(string: "\(apiBaseURL)/lineup-prediction/players/batters")
            case .lineupTodayGame:
                return URL(string: "\(apiBaseURL)/lineup-prediction/games/today")
            case .lineupUpcomingGames(let limit):
                var components = URLComponents(string: "\(apiBaseURL)/lineup-prediction/games/upcoming")
                components?.queryItems = [
                    URLQueryItem(name: "limit", value: "\(limit)")
                ]
                return components?.url
            case .lineupSubmit:
                return URL(string: "\(apiBaseURL)/lineup-prediction/submit")
            case .lineupMyPrediction(let gameDate):
                return URL(string: "\(apiBaseURL)/lineup-prediction/my-prediction/\(gameDate)")
            case .lineupMyStats:
                return URL(string: "\(apiBaseURL)/lineup-prediction/my-stats")
            case .lineupMyHistory(let limit):
                var components = URLComponents(string: "\(apiBaseURL)/lineup-prediction/my-history")
                components?.queryItems = [
                    URLQueryItem(name: "limit", value: "\(limit)")
                ]
                return components?.url
            case .lineupLeaderboard(let limit, let minPredictions):
                var components = URLComponents(string: "\(apiBaseURL)/lineup-prediction/leaderboard")
                components?.queryItems = [
                    URLQueryItem(name: "limit", value: "\(limit)"),
                    URLQueryItem(name: "minPredictions", value: "\(minPredictions)")
                ]
                return components?.url

            // MVP Vote
            case .mvpTodayGame:
                return URL(string: "\(apiBaseURL)/mvp/games/today")
            case .mvpUpcomingGames(let limit):
                var components = URLComponents(string: "\(apiBaseURL)/mvp/games/upcoming")
                components?.queryItems = [
                    URLQueryItem(name: "limit", value: "\(limit)")
                ]
                return components?.url
            case .mvpRecentGames(let limit):
                var components = URLComponents(string: "\(apiBaseURL)/mvp/games/recent")
                components?.queryItems = [
                    URLQueryItem(name: "limit", value: "\(limit)")
                ]
                return components?.url
            case .mvpResults(let gameId):
                return URL(string: "\(apiBaseURL)/mvp/games/\(gameId)/results")
            case .mvpVote:
                return URL(string: "\(apiBaseURL)/mvp/vote")
            case .mvpMyVote(let gameId):
                return URL(string: "\(apiBaseURL)/mvp/my-vote/\(gameId)")
            case .mvpMyHistory(let limit):
                var components = URLComponents(string: "\(apiBaseURL)/mvp/my-history")
                components?.queryItems = [
                    URLQueryItem(name: "limit", value: "\(limit)")
                ]
                return components?.url
            case .mvpLeaderboard(let limit):
                var components = URLComponents(string: "\(apiBaseURL)/mvp/leaderboard")
                components?.queryItems = [
                    URLQueryItem(name: "limit", value: "\(limit)")
                ]
                return components?.url
            }
        }

        var urlString: String {
            return url?.absoluteString ?? ""
        }
    }

    // MARK: - Helper Methods
    static func cardImageURL(cardId: String) -> String {
        return Endpoint.cardImage(cardId).urlString
    }

    static func cardVideoURL(cardId: String) -> String {
        return Endpoint.cardVideo(cardId).urlString
    }
}
