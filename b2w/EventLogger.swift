//
//  EventLogger.swift
//  b2w
//
//  Created by Jin Shin on 1/11/25.
//

import Foundation
import UIKit

/// 유저 행동 데이터 수집을 위한 이벤트 로거
/// 서버 API: POST https://yadug.club/api/analytics/events
@MainActor
class EventLogger: ObservableObject {
    static let shared = EventLogger()

    private var sessionId: String = UUID().uuidString
    private var sessionStartTime: Date = Date()
    private var installDate: Date?

    // 화면별 체류 시간 추적
    private var screenTimers: [String: Date] = [:]

    // 세션 동안의 액션 카운트
    private var sessionActions: [String: Int] = [:]

    private init() {
        loadInstallDate()
    }

    // MARK: - Install Date Management

    private func loadInstallDate() {
        if let saved = UserDefaults.standard.object(forKey: "app_first_install_date") as? Date {
            installDate = saved
        } else {
            let now = Date()
            UserDefaults.standard.set(now, forKey: "app_first_install_date")
            installDate = now
        }
    }

    private func daysSinceInstall() -> Int {
        guard let installDate = installDate else { return 0 }
        return Calendar.current.dateComponents([.day], from: installDate, to: Date()).day ?? 0
    }

    // MARK: - Session Management

    /// 새 세션 시작 (앱 실행 시 호출)
    func startNewSession() {
        sessionId = UUID().uuidString
        sessionStartTime = Date()
        sessionActions = [:]
    }

    /// 세션 종료 (앱 백그라운드 진입 시 호출)
    func endSession() async {
        let duration = Int(Date().timeIntervalSince(sessionStartTime))

        // 화면별 체류 시간 계산
        var screensVisited: [[String: Any]] = []
        for (screen, startTime) in screenTimers {
            let screenDuration = Int(Date().timeIntervalSince(startTime))
            screensVisited.append([
                "screen": screen,
                "duration": screenDuration
            ])
        }

        await logEvent(
            eventType: "session_end",
            data: [
                "session_duration": duration,
                "screens_visited": screensVisited,
                "actions_summary": sessionActions
            ]
        )

        // 초기화
        screenTimers = [:]
    }

    // MARK: - Screen Tracking

    /// 화면 진입 시 호출
    func enterScreen(_ screenName: String) {
        screenTimers[screenName] = Date()
    }

    /// 화면 이탈 시 호출
    func exitScreen(_ screenName: String) {
        screenTimers.removeValue(forKey: screenName)
    }

    // MARK: - Action Counting

    private func incrementAction(_ actionType: String) {
        sessionActions[actionType, default: 0] += 1
    }

    // MARK: - Event Logging

    /// 이벤트 전송 (공통 함수)
    func logEvent(eventType: String, data: [String: Any], screenName: String? = nil) async {
        incrementAction(eventType)

        let event = buildEvent(eventType: eventType, data: data, screenName: screenName)
        await sendToServer(event)
    }

    private func buildEvent(eventType: String, data: [String: Any], screenName: String?) -> [String: Any] {
        var event: [String: Any] = [
            "event_type": eventType,
            "timestamp": ISO8601DateFormatter().string(from: Date()),
            "platform": "ios",
            "app_version": Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0",
            "device_info": [
                "model": UIDevice.current.model,
                "os_version": "iOS \(UIDevice.current.systemVersion)"
            ],
            "session_id": sessionId,
            "context": buildContext(),
            "data": data
        ]

        // 선택적으로 화면 이름 추가
        if let screen = screenName {
            event["screen_name"] = screen
        }

        return event
    }

    private func buildContext() -> [String: Any] {
        // 데이터가 없으면 백그라운드에서 로드 (이벤트 전송은 블록하지 않음)
        if PointsService.shared.userPoints == nil {
            Task {
                await PointsService.shared.fetchUserPoints()
            }
        }
        if CardPackService.shared.userCollection == nil {
            Task {
                await CardPackService.shared.fetchCollection()
            }
        }

        return [
            "user_level": PointsService.shared.userPoints?.currentLevel ?? 0,
            "total_points": PointsService.shared.userPoints?.totalPoints ?? 0,
            "total_tickets": PointsService.shared.userPoints?.tickets ?? 0,
            "total_cards": CardPackService.shared.userCollection?.totalCards ?? 0,
            "days_since_install": daysSinceInstall(),
            "session_duration": Int(Date().timeIntervalSince(sessionStartTime))
        ]
    }

    private func sendToServer(_ event: [String: Any]) async {
        guard let url = URL(string: "https://yadug.club/api/analytics/events") else {
            print("❌ [Analytics] Invalid URL")
            return
        }

        guard let token = KeychainManager.shared.getAccessToken() else {
            // 토큰 없음 - 조용히 스킵
            return
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.timeoutInterval = 10

        do {
            request.httpBody = try JSONSerialization.data(withJSONObject: event)
            let (data, response) = try await URLSession.shared.data(for: request)

            if let httpResponse = response as? HTTPURLResponse {
                // 에러만 로깅
                if httpResponse.statusCode != 200 {
                    print("❌ [Analytics] Failed: \(httpResponse.statusCode)")
                    if let responseString = String(data: data, encoding: .utf8) {
                        print("   Response: \(responseString)")
                    }
                }
            }
        } catch {
            // 네트워크 에러만 로깅
            print("❌ [Analytics] Network error: \(error.localizedDescription)")
        }
    }

    // MARK: - Specific Event Helpers

    /// 세션 시작 이벤트
    func logSessionStart() async {
        // 이전 세션 종료 시간 가져오기
        let lastSessionEnd = UserDefaults.standard.object(forKey: "last_session_end") as? Date

        var data: [String: Any] = [:]
        if let lastEnd = lastSessionEnd {
            data["previous_session_end"] = ISO8601DateFormatter().string(from: lastEnd)
            let daysSince = Calendar.current.dateComponents([.day], from: lastEnd, to: Date()).day ?? 0
            data["days_since_last_session"] = daysSince
        }

        await logEvent(eventType: "session_start", data: data)
    }

    /// 카드팩 오픈 이벤트
    func logCardPackOpen(
        source: String,  // "home" or "play"
        result: GameResult,
        collectionProgress: [String: Any]
    ) async {
        let data: [String: Any] = [
            "source": source,
            "cost": [
                "points": 0,
                "tickets": 1
            ],
            "card_obtained": [
                "card_id": result.cardId,
                "instance_id": result.instanceId,
                "rarity": result.rarity,
                "player_name": extractPlayerName(from: result.cardId),
                "is_new": result.isNew,
                "quantity": result.quantity,
                "special_video_url": result.specialVideoUrl as Any
            ],
            "collection_progress": collectionProgress
        ]

        await logEvent(eventType: "card_pack_open", data: data, screenName: source == "home" ? "HomeView" : "GameView")
    }

    /// 배틀 시작 이벤트
    func logBattleStart(
        battleData: BattleStartData,
        betAmount: Int,
        difficulty: String,
        multiplier: Double
    ) async {
        var battleContext: [String: Any] = [:]

        if let streak = battleData.streak {
            battleContext["current_streak"] = streak
        }
        if let consecutiveWins = battleData.consecutiveWins {
            battleContext["consecutive_wins"] = consecutiveWins
        }

        let data: [String: Any] = [
            "battle_id": battleData.battleId,
            "bet_amount": betAmount,
            "difficulty": difficulty,
            "multiplier": multiplier,
            "is_free_game": false,
            "player_card": [
                "card_id": battleData.playerCard.cardId,
                "player_name": extractPlayerName(from: battleData.playerCard.cardId),
                "rarity": extractRarity(from: battleData.playerCard.cardId),
                "power": battleData.playerCard.power
            ],
            "ai_card_hidden": battleData.aiCardHidden,
            "battle_context": battleContext
        ]

        await logEvent(eventType: "battle_start", data: data, screenName: "BattleView")
    }

    /// 배틀 결과 이벤트
    func logBattleResult(
        battleId: String,
        prediction: String,  // "higher" or "lower"
        predictionTime: TimeInterval,
        playerPower: Int,
        result: BattleResult
    ) async {
        var data: [String: Any] = [
            "battle_id": battleId,
            "prediction": prediction,
            "prediction_time": predictionTime,
            "result": result.result,
            "player_card_power": playerPower,
            "ai_card_power": result.aiCard.power,
            "power_difference": abs(playerPower - result.aiCard.power),
            "new_points": result.newPoints
        ]

        if let reward = result.reward {
            data["reward"] = reward
        }
        if let lost = result.lost {
            data["lost"] = lost
        }
        if let streak = result.streak {
            data["streak"] = streak
        }

        // 보너스 상세 정보
        if let bonusDetails = result.bonusDetails {
            data["bonus_details"] = [
                "base_reward": bonusDetails.baseReward,
                "level_penalty": bonusDetails.levelPenalty,
                "streak_bonus": bonusDetails.streakBonus,
                "total_reward": bonusDetails.totalReward,
                "final_multiplier": bonusDetails.finalMultiplier
            ]
        }

        await logEvent(eventType: "battle_result", data: data, screenName: "BattleView")
    }

    /// 카드 합성 이벤트
    func logCardSynthesis(
        playerId: String,
        playerName: String,
        sourceRarity: String,
        targetRarity: String,
        requiredCount: Int,
        cost: Int,
        successRate: Int,
        failureCompensation: Int,
        result: SynthesisResult
    ) async {
        let data: [String: Any] = [
            "player_id": playerId,
            "player_name": playerName,
            "source_rarity": sourceRarity,
            "target_rarity": targetRarity,
            "required_count": requiredCount,
            "cost": ["points": cost],
            "success_rate": successRate,
            "failure_compensation": failureCompensation,
            "total_success_rate": successRate + failureCompensation,
            "synthesis_success": result.synthesisSuccess,
            "result_card_id": result.resultCard?.cardId as Any,
            "bonus_points": result.bonusPoints as Any,
            "consolation_points": result.consolationPoints as Any
        ]

        await logEvent(eventType: "card_synthesis", data: data, screenName: "CardSynthesisView")
    }

    /// 출석 체크 이벤트
    func logCheckin(checkinData: CheckinData) async {
        var data: [String: Any] = [
            "streak_count": checkinData.streakCount,
            "reward": [
                "points": checkinData.reward.points,
                "tickets": checkinData.reward.tickets
            ]
        ]

        if let bonusReward = checkinData.bonusReward {
            data["bonus_reward"] = [
                "points": bonusReward.points,
                "tickets": bonusReward.tickets,
                "message": bonusReward.message
            ]
        }

        await logEvent(eventType: "checkin", data: data, screenName: "HomeView")
    }

    /// 커뮤니티 게시글 작성 이벤트
    func logCommunityPostCreate(
        postId: Int,
        category: String,
        titleLength: Int,
        contentLength: Int,
        imageCount: Int,
        writingTime: TimeInterval,
        reward: RewardData?
    ) async {
        var data: [String: Any] = [
            "post_id": postId,
            "category": category,
            "title_length": titleLength,
            "content_length": contentLength,
            "image_count": imageCount,
            "writing_time": Int(writingTime)
        ]

        if let reward = reward {
            data["reward"] = [
                "points": reward.points,
                "tickets": reward.tickets,
                "message": reward.message
            ]
        }

        await logEvent(eventType: "community_post_create", data: data, screenName: "WritePostView")
    }

    /// 커뮤니티 댓글 작성 이벤트
    func logCommunityCommentCreate(
        commentId: Int,
        postId: Int,
        parentCommentId: Int?,
        contentLength: Int,
        hasImage: Bool,
        reward: RewardData?
    ) async {
        var data: [String: Any] = [
            "comment_id": commentId,
            "post_id": postId,
            "content_length": contentLength,
            "has_image": hasImage
        ]

        if let parentId = parentCommentId {
            data["parent_comment_id"] = parentId
        }

        if let reward = reward {
            data["reward"] = [
                "points": reward.points,
                "tickets": reward.tickets,
                "message": reward.message
            ]
        }

        await logEvent(eventType: "community_comment_create", data: data)
    }

    /// 커뮤니티 좋아요 이벤트
    func logCommunityLike(
        targetType: String,  // "post" or "comment"
        targetId: Int,
        isLiked: Bool,
        newLikeCount: Int
    ) async {
        let data: [String: Any] = [
            "target_type": targetType,
            "target_id": targetId,
            "is_liked": isLiked,
            "new_like_count": newLikeCount
        ]

        await logEvent(eventType: "community_like", data: data)
    }

    /// 커뮤니티 게시글 조회 이벤트
    func logCommunityPostView(
        postId: Int,
        category: String,
        authorId: String,
        viewDuration: TimeInterval?,
        scrollDepth: Double?,
        hasImages: Bool,
        hasVideos: Bool,
        commentCount: Int,
        likeCount: Int
    ) async {
        var data: [String: Any] = [
            "post_id": postId,
            "category": category,
            "author_id": authorId,
            "has_images": hasImages,
            "has_videos": hasVideos,
            "comment_count": commentCount,
            "like_count": likeCount
        ]

        if let duration = viewDuration {
            data["view_duration"] = Int(duration)
        }

        if let depth = scrollDepth {
            data["scroll_depth"] = depth
        }

        await logEvent(eventType: "community_post_view", data: data, screenName: "PostDetailView")
    }

    /// 커뮤니티 피드 조회 이벤트 (목록 스크롤)
    func logCommunityFeedView(
        category: String,
        postsViewed: [Int],
        sessionDuration: TimeInterval,
        scrollDistance: Double?
    ) async {
        var data: [String: Any] = [
            "category": category,
            "posts_viewed": postsViewed,
            "posts_count": postsViewed.count,
            "session_duration": Int(sessionDuration)
        ]

        if let distance = scrollDistance {
            data["scroll_distance"] = distance
        }

        await logEvent(eventType: "community_feed_view", data: data, screenName: "CommunityView")
    }

    // MARK: - Helper Functions

    private func extractPlayerName(from cardId: String) -> String {
        // AssetManager에서 카드 정보 가져오기
        if let cardInfo = AssetManager.shared.getCardInfo(cardId: cardId) {
            return cardInfo.name
        }
        return "Unknown"
    }

    private func extractRarity(from cardId: String) -> String {
        // cardId 형식: 0101S1 -> S (5번째 문자)
        guard cardId.count >= 5 else { return "UNKNOWN" }
        let rarityChar = String(cardId.dropFirst(4).prefix(1))
        switch rarityChar {
        case "B": return "BRONZE"
        case "S": return "SILVER"
        case "G": return "GOLD"
        case "P": return "PLATINUM"
        default: return "UNKNOWN"
        }
    }
}
