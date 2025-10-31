//
//  SearchHistoryManager.swift
//  b2w
//
//  Created for community search history management
//

import Foundation

class SearchHistoryManager {
    static let shared = SearchHistoryManager()

    private let key = "community_search_history"
    private let maxCount = 10

    private init() {}

    // 검색어 추가
    func addQuery(_ query: String) {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        var history = getHistory()

        // 중복 제거
        history.removeAll { $0 == trimmed }

        // 맨 앞에 추가
        history.insert(trimmed, at: 0)

        // 최대 개수 유지
        if history.count > maxCount {
            history = Array(history.prefix(maxCount))
        }

        UserDefaults.standard.set(history, forKey: key)
    }

    // 검색 히스토리 가져오기
    func getHistory() -> [String] {
        return UserDefaults.standard.stringArray(forKey: key) ?? []
    }

    // 특정 검색어 삭제
    func removeQuery(_ query: String) {
        var history = getHistory()
        history.removeAll { $0 == query }
        UserDefaults.standard.set(history, forKey: key)
    }

    // 전체 삭제
    func clearAll() {
        UserDefaults.standard.removeObject(forKey: key)
    }
}
