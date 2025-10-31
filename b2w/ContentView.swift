//
//  ContentView.swift
//  b2w
//
//  Created by Jin Shin on 10/4/25.
//

import SwiftUI

struct ContentView: View {
    @ObservedObject private var assetManager = AssetManager.shared
    @ObservedObject private var eventLogger = EventLogger.shared
    @Environment(\.scenePhase) private var scenePhase
    @State private var lastUpdateCheck: Date?
    @State private var updateTimer: Timer?
    @State private var hasPreloadedKeyboard = false
    @State private var isSplashFinished = false  // 스플래시 종료 여부

    var body: some View {
        ZStack {
            if !isSplashFinished {
                // 1단계: 스플래시 화면
                SplashView(isFinished: $isSplashFinished)
                    .transition(.opacity)
            } else if assetManager.isLoading {
                // 2단계: 로딩 화면
                LoadingView()
                    .transition(.opacity)
            } else {
                // 3단계: 메인 앱
                MainTabView()
                    .transition(.opacity)
            }
        }
        .onChange(of: isSplashFinished) { _, finished in
            if finished {
                // 스플래시가 끝나면 즉시 키보드 프리로드 시작 (백그라운드에서)
                preloadKeyboardSilently()

                // asset 로드 시작
                Task {
                    await assetManager.checkAndDownloadAssets()
                }
                // 1시간 간격 백그라운드 체크 타이머 시작
                startPeriodicUpdateCheck()

                // ✅ 세션 시작
                eventLogger.startNewSession()
                Task {
                    await eventLogger.logSessionStart()
                }
            }
        }
        .onChange(of: assetManager.isLoading) { _, isLoading in
            // 로딩이 완료되면 알림 개수 조회
            if !isLoading {
                Task {
                    await NotificationService.shared.fetchUnreadCount()
                }
            }
        }
        .onDisappear {
            // 타이머 정리
            stopPeriodicUpdateCheck()
        }
        .onChange(of: scenePhase) { oldPhase, newPhase in
            // 앱이 백그라운드에서 포그라운드로 전환될 때
            if oldPhase == .background && newPhase == .active {
                Task {
                    await checkForCardUpdates()
                }
                // 타이머 재시작
                startPeriodicUpdateCheck()

                // ✅ 새 세션 시작
                eventLogger.startNewSession()
                Task {
                    await eventLogger.logSessionStart()
                }
            } else if newPhase == .background {
                // 백그라운드로 전환 시 타이머 정지
                stopPeriodicUpdateCheck()

                // ✅ 세션 종료 로깅
                Task {
                    await eventLogger.endSession()
                    // 마지막 세션 종료 시간 저장
                    UserDefaults.standard.set(Date(), forKey: "last_session_end")
                }
            }
        }
    }

    // MARK: - Card Update Check

    private func checkForCardUpdates() async {
        // 너무 자주 체크하지 않도록 제한 (5분 간격)
        if let lastCheck = lastUpdateCheck,
           Date().timeIntervalSince(lastCheck) < 300 {
            return
        }

        lastUpdateCheck = Date()

        // 백그라운드 업데이트 (로딩 화면 없이)
        await assetManager.checkAndDownloadAssetsInBackground()
    }

    // MARK: - Periodic Update Check

    private func startPeriodicUpdateCheck() {
        // 기존 타이머 정리
        stopPeriodicUpdateCheck()

        // 1시간(3600초) 간격으로 업데이트 체크
        updateTimer = Timer.scheduledTimer(withTimeInterval: 3600, repeats: true) { _ in
            Task {
                await assetManager.checkAndDownloadAssetsInBackground()
            }
        }
    }

    private func stopPeriodicUpdateCheck() {
        updateTimer?.invalidate()
        updateTimer = nil
    }

    // MARK: - Keyboard Warm-up (Silent)

    /// 키보드를 화면에 보이지 않게 프리로드 (애니메이션 비활성화)
    private func preloadKeyboardSilently() {
        // 앱 실행당 한번만 실행
        guard !hasPreloadedKeyboard else {
            return
        }

        hasPreloadedKeyboard = true

        // 0.3초 딜레이 후 실행 (로딩 화면 표시 중 백그라운드에서 준비)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            guard let window = UIApplication.shared.connectedScenes
                .compactMap({ $0 as? UIWindowScene })
                .flatMap({ $0.windows })
                .first else {
                return
            }

            // ✅ 애니메이션 완전히 비활성화
            UIView.setAnimationsEnabled(false)

            // 화면 밖 위치에 숨겨진 TextField 생성
            let textField = UITextField()
            textField.frame = CGRect(x: -1000, y: -1000, width: 0, height: 0)
            textField.alpha = 0
            textField.isUserInteractionEnabled = false

            window.addSubview(textField)

            // 키보드 로드 (애니메이션 없이 시스템에 캐싱됨)
            textField.becomeFirstResponder()

            // 즉시 resign (키보드가 화면에 나타나기 전)
            DispatchQueue.main.async {
                textField.resignFirstResponder()
                textField.removeFromSuperview()

                // ✅ 애니메이션 복원
                UIView.setAnimationsEnabled(true)
            }
        }
    }
}

#Preview {
    ContentView()
}
