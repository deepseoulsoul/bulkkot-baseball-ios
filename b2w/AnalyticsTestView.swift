//
//  AnalyticsTestView.swift
//  b2w
//
//  Created by Jin Shin on 1/11/25.
//

import SwiftUI

/// Analytics 이벤트 테스트 및 조회용 뷰
struct AnalyticsTestView: View {
    @State private var recentEvents: [AnalyticsEvent] = []
    @State private var isLoading = false
    @State private var errorMessage: String?

    var body: some View {
        NavigationView {
            ZStack {
                Color.black.ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 20) {
                        // 새로고침 버튼
                        Button {
                            Task {
                                await fetchRecentEvents()
                            }
                        } label: {
                            HStack {
                                Image(systemName: "arrow.clockwise")
                                Text("최근 이벤트 조회")
                                    .font(.system(size: 16, weight: .semibold))
                            }
                            .foregroundColor(.black)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 16)
                            .background(Color.yellow)
                            .cornerRadius(12)
                        }
                        .disabled(isLoading)
                        .padding(.horizontal)

                        // 에러 메시지
                        if let error = errorMessage {
                            Text(error)
                                .font(.system(size: 13))
                                .foregroundColor(.red)
                                .padding()
                                .background(Color.red.opacity(0.1))
                                .cornerRadius(8)
                                .padding(.horizontal)
                        }

                        // 로딩 인디케이터
                        if isLoading {
                            ProgressView()
                                .progressViewStyle(CircularProgressViewStyle(tint: .yellow))
                                .scaleEffect(1.5)
                                .padding()
                        }

                        // 이벤트 목록
                        if !recentEvents.isEmpty {
                            VStack(spacing: 12) {
                                Text("최근 이벤트 (\(recentEvents.count)건)")
                                    .font(.system(size: 18, weight: .bold))
                                    .foregroundColor(.white)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(.horizontal)

                                ForEach(recentEvents, id: \.id) { event in
                                    EventCard(event: event)
                                        .padding(.horizontal)
                                }
                            }
                            .padding(.top)
                        }

                        Spacer()
                            .frame(height: 40)
                    }
                    .padding(.top)
                }
            }
            .navigationTitle("Analytics 테스트")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbarBackground(Color.black, for: .navigationBar)
        }
        .preferredColorScheme(.dark)
    }

    // MARK: - Fetch Recent Events

    func fetchRecentEvents() async {
        isLoading = true
        errorMessage = nil

        guard let url = URL(string: "https://yadug.club/api/analytics/events?limit=10") else {
            errorMessage = "Invalid URL"
            isLoading = false
            return
        }

        guard let token = KeychainManager.shared.getAccessToken() else {
            errorMessage = "No access token"
            isLoading = false
            return
        }

        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.timeoutInterval = 10

        do {
            let (data, response) = try await URLSession.shared.data(for: request)

            if let httpResponse = response as? HTTPURLResponse {
                if httpResponse.statusCode == 200 {
                    // 응답 데이터 출력 (디버깅용)
                    if let responseString = String(data: data, encoding: .utf8) {
                        print("📥 [Analytics] Response: \(responseString)")
                    }

                    let decoder = JSONDecoder()
                    decoder.dateDecodingStrategy = .iso8601

                    // 서버 응답 구조: {"success": true, "count": 3, "events": [...]}
                    let apiResponse = try decoder.decode(AnalyticsAPIResponse.self, from: data)

                    await MainActor.run {
                        self.recentEvents = apiResponse.events
                        print("✅ [Analytics] Fetched \(apiResponse.events.count) events")
                    }
                } else {
                    let responseString = String(data: data, encoding: .utf8) ?? "No response"
                    await MainActor.run {
                        self.errorMessage = "HTTP \(httpResponse.statusCode): \(responseString)"
                    }
                }
            }
        } catch {
            await MainActor.run {
                self.errorMessage = "파싱 에러: \(error.localizedDescription)"
                print("❌ [Analytics] Parse error: \(error)")
            }
        }

        await MainActor.run {
            isLoading = false
        }
    }
}

// MARK: - Event Card

struct EventCard: View {
    let event: AnalyticsEvent

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            // 헤더
            HStack {
                Text(event.eventType)
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(eventTypeColor(event.eventType))

                Spacer()

                Text(formatDate(event.timestamp))
                    .font(.system(size: 11))
                    .foregroundColor(.white.opacity(0.6))
            }

            // 세션 ID
            if let sessionId = event.sessionId {
                Text("Session: \(sessionId.prefix(8))...")
                    .font(.system(size: 10))
                    .foregroundColor(.white.opacity(0.5))
            }

            // Context 정보
            if let context = event.context {
                HStack(spacing: 12) {
                    if let level = context.userLevel {
                        Label("\(level)", systemImage: "star.fill")
                            .font(.system(size: 10))
                            .foregroundColor(.yellow)
                    }
                    if let points = context.totalPoints {
                        Label("\(points)P", systemImage: "p.circle.fill")
                            .font(.system(size: 10))
                            .foregroundColor(.cyan)
                    }
                    if let cards = context.totalCards {
                        Label("\(cards)", systemImage: "rectangle.stack.fill")
                            .font(.system(size: 10))
                            .foregroundColor(.green)
                    }
                }
            }

            // Data 요약
            if let data = event.data {
                Text(summarizeData(eventType: event.eventType, data: data))
                    .font(.system(size: 11))
                    .foregroundColor(.white.opacity(0.8))
                    .lineLimit(2)
            }
        }
        .padding()
        .background(Color.white.opacity(0.05))
        .cornerRadius(12)
    }

    func eventTypeColor(_ type: String) -> Color {
        switch type {
        case "session_start": return .green
        case "session_end": return .red
        case "card_pack_open": return .purple
        case "battle_start": return .orange
        case "battle_result": return .cyan
        default: return .white
        }
    }

    func formatDate(_ dateString: String) -> String {
        let formatter = ISO8601DateFormatter()
        guard let date = formatter.date(from: dateString) else {
            return dateString
        }

        let displayFormatter = DateFormatter()
        displayFormatter.dateFormat = "MM-dd HH:mm:ss"
        return displayFormatter.string(from: date)
    }

    func summarizeData(eventType: String, data: [String: Any]) -> String {
        switch eventType {
        case "card_pack_open":
            if let cardObtained = data["card_obtained"] as? [String: Any],
               let playerName = cardObtained["player_name"] as? String,
               let rarity = cardObtained["rarity"] as? String {
                return "획득: \(playerName) (\(rarity))"
            }
        case "battle_start":
            if let betAmount = data["bet_amount"] as? Int,
               let difficulty = data["difficulty"] as? String {
                return "베팅: \(betAmount)P (\(difficulty))"
            }
        case "battle_result":
            if let result = data["result"] as? String,
               let reward = data["reward"] as? Int {
                return "\(result == "win" ? "승리" : "패배"): \(result == "win" ? "+" : "-")\(reward)P"
            } else if let result = data["result"] as? String,
                      let lost = data["lost"] as? Int {
                return "\(result == "win" ? "승리" : "패배"): -\(lost)P"
            }
        case "session_end":
            if let duration = data["session_duration"] as? Int {
                return "세션 시간: \(duration)초"
            }
        default:
            break
        }
        return "자세한 정보는 서버에서 확인하세요"
    }
}

// MARK: - API Response Model

struct AnalyticsAPIResponse: Codable {
    let success: Bool
    let count: Int
    let events: [AnalyticsEvent]
}

// MARK: - Analytics Event Model

struct AnalyticsEvent: Codable {
    let eventId: String?
    let eventType: String
    let timestamp: String
    let platform: String?
    let appVersion: String?
    let sessionId: String?
    let screenName: String?
    let context: EventContext?
    let data: [String: Any]?

    var id: String? { eventId } // EventCard에서 사용하기 위한 computed property

    enum CodingKeys: String, CodingKey {
        case eventId = "event_id"
        case eventType = "event_type"
        case timestamp = "client_timestamp"
        case platform
        case appVersion = "app_version"
        case sessionId = "session_id"
        case screenName = "screen_name"
        case context = "context_data"
        case data = "event_data"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        eventId = try container.decodeIfPresent(String.self, forKey: .eventId)
        eventType = try container.decode(String.self, forKey: .eventType)
        timestamp = try container.decode(String.self, forKey: .timestamp)
        platform = try container.decodeIfPresent(String.self, forKey: .platform)
        appVersion = try container.decodeIfPresent(String.self, forKey: .appVersion)
        sessionId = try container.decodeIfPresent(String.self, forKey: .sessionId)
        screenName = try container.decodeIfPresent(String.self, forKey: .screenName)
        context = try container.decodeIfPresent(EventContext.self, forKey: .context)

        // data는 [String: Any]로 디코딩
        if let dataDict = try? container.decodeIfPresent([String: Any].self, forKey: .data) {
            data = dataDict
        } else {
            data = nil
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encodeIfPresent(eventId, forKey: .eventId)
        try container.encode(eventType, forKey: .eventType)
        try container.encode(timestamp, forKey: .timestamp)
        try container.encodeIfPresent(platform, forKey: .platform)
        try container.encodeIfPresent(appVersion, forKey: .appVersion)
        try container.encodeIfPresent(sessionId, forKey: .sessionId)
        try container.encodeIfPresent(screenName, forKey: .screenName)
        try container.encodeIfPresent(context, forKey: .context)
    }
}

struct EventContext: Codable {
    let userLevel: Int?
    let totalPoints: Int?
    let totalTickets: Int?
    let totalCards: Int?
    let daysSinceInstall: Int?
    let sessionDuration: Int?

    enum CodingKeys: String, CodingKey {
        case userLevel = "user_level"
        case totalPoints = "total_points"
        case totalTickets = "total_tickets"
        case totalCards = "total_cards"
        case daysSinceInstall = "days_since_install"
        case sessionDuration = "session_duration"
    }
}

// MARK: - [String: Any] Codable Extension

extension KeyedDecodingContainer {
    func decode(_ type: [String: Any].Type, forKey key: Key) throws -> [String: Any] {
        let container = try nestedContainer(keyedBy: JSONCodingKeys.self, forKey: key)
        return try container.decode(type)
    }

    func decodeIfPresent(_ type: [String: Any].Type, forKey key: Key) throws -> [String: Any]? {
        guard contains(key) else { return nil }
        return try decode(type, forKey: key)
    }

    func decode(_ type: [String: Any].Type) throws -> [String: Any] {
        var dictionary = [String: Any]()

        for key in allKeys {
            if let boolValue = try? decode(Bool.self, forKey: key) {
                dictionary[key.stringValue] = boolValue
            } else if let intValue = try? decode(Int.self, forKey: key) {
                dictionary[key.stringValue] = intValue
            } else if let doubleValue = try? decode(Double.self, forKey: key) {
                dictionary[key.stringValue] = doubleValue
            } else if let stringValue = try? decode(String.self, forKey: key) {
                dictionary[key.stringValue] = stringValue
            } else if let nestedDict = try? decode([String: Any].self, forKey: key) {
                dictionary[key.stringValue] = nestedDict
            } else if let nestedArray = try? decode([Any].self, forKey: key) {
                dictionary[key.stringValue] = nestedArray
            }
        }

        return dictionary
    }
}

extension KeyedDecodingContainer {
    func decode(_ type: [Any].Type, forKey key: Key) throws -> [Any] {
        var container = try nestedUnkeyedContainer(forKey: key)
        return try container.decode(type)
    }

    func decodeIfPresent(_ type: [Any].Type, forKey key: Key) throws -> [Any]? {
        guard contains(key) else { return nil }
        return try decode(type, forKey: key)
    }
}

extension UnkeyedDecodingContainer {
    mutating func decode(_ type: [Any].Type) throws -> [Any] {
        var array: [Any] = []

        while !isAtEnd {
            if let value = try? decode(Bool.self) {
                array.append(value)
            } else if let value = try? decode(Int.self) {
                array.append(value)
            } else if let value = try? decode(Double.self) {
                array.append(value)
            } else if let value = try? decode(String.self) {
                array.append(value)
            } else if let nestedDict = try? decode([String: Any].self) {
                array.append(nestedDict)
            } else if let nestedArray = try? decode([Any].self) {
                array.append(nestedArray)
            }
        }

        return array
    }

    mutating func decode(_ type: [String: Any].Type) throws -> [String: Any] {
        let container = try nestedContainer(keyedBy: JSONCodingKeys.self)
        return try container.decode(type)
    }
}

struct JSONCodingKeys: CodingKey {
    var stringValue: String
    var intValue: Int?

    init?(stringValue: String) {
        self.stringValue = stringValue
    }

    init?(intValue: Int) {
        self.intValue = intValue
        self.stringValue = "\(intValue)"
    }
}

#Preview {
    AnalyticsTestView()
}
