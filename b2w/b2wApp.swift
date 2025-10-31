//
//  b2wApp.swift
//  b2w
//
//  Created by Jin Shin on 10/4/25.
//

import SwiftUI
import UIKit

@main
struct b2wApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    init() {
        // 🧹 테스트: 로컬 캐시 클리어 (번들 파일만 사용)
        LocalFileManager.shared.clearCache()

        // 이미지 캐싱 설정 - 탭 전환 시 이미지 즉시 표시
        configureImageCache()
    }

    private func configureImageCache() {
        // URLCache 설정: 메모리 100MB, 디스크 500MB
        let memoryCapacity = 100 * 1024 * 1024 // 100MB
        let diskCapacity = 500 * 1024 * 1024 // 500MB
        let cache = URLCache(memoryCapacity: memoryCapacity, diskCapacity: diskCapacity)
        URLCache.shared = cache

        // URLSession 기본 설정에 캐시 정책 추가
        let configuration = URLSessionConfiguration.default
        configuration.urlCache = cache
        configuration.requestCachePolicy = .returnCacheDataElseLoad
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}

