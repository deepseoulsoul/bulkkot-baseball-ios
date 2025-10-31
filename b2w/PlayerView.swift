import SwiftUI
import AVFoundation

struct PlayerView: View {
    @StateObject private var core: PlayerCore
    @State private var showChrome: Bool = true
    @State private var isFullscreen: Bool = false
    @Binding var isPresented: Bool
    @State private var hasStartedPlaying = false
    @State private var autoHideTask: Task<Void, Never>?

    init(url: URL, isPresented: Binding<Bool>) {
        _core = StateObject(wrappedValue: PlayerCore(url: url))
        _isPresented = isPresented
        print("🎬 PlayerView init with URL: \(url)")
    }

    private func scheduleAutoHide() {
        autoHideTask?.cancel()
        autoHideTask = Task {
            try? await Task.sleep(nanoseconds: 2_000_000_000) // 2 seconds
            if !Task.isCancelled {
                await MainActor.run {
                    withAnimation {
                        showChrome = false
                    }
                }
            }
        }
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            VStack(spacing: 0) {
                // Top Bar with Back Button
                HStack {
                    Button(action: {
                        isPresented = false
                    }) {
                        HStack(spacing: 4) {
                            Image(systemName: "chevron.left")
                                .font(.system(size: 14, weight: .semibold))
                            Text("뒤로")
                                .font(.system(size: 16, weight: .medium))
                        }
                        .foregroundColor(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(.ultraThinMaterial, in: Capsule())
                    }
                    Spacer()
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .opacity(showChrome ? 1 : 0)
                .zIndex(10)

                Spacer()

                // Video Player
                ZStack {
                    VideoPlayerContainer(player: core.player)
                        .background(Color.black)
                        .onTapGesture {
                            withAnimation {
                                showChrome.toggle()
                                if showChrome {
                                    scheduleAutoHide()
                                }
                            }
                        }

                    PlayerOverlay(
                        core: core,
                        showChrome: $showChrome,
                        isFullscreen: $isFullscreen,
                        onCancelAutoHide: {
                            autoHideTask?.cancel()
                        }
                    )
                    .foregroundStyle(.white)
                }
                .aspectRatio(16/9, contentMode: .fit)
                .background(Color.black)

                Spacer()
            }
        }
        .statusBarHidden(true)
        .onAppear {
            print("🎬 [PlayerView] onAppear 실행 - URL: \(core.url)")
            guard !hasStartedPlaying else {
                print("⚠️ [PlayerView] hasStartedPlaying = true, 중복 실행 방지")
                return
            }
            hasStartedPlaying = true

            // Auto-hide controls after 2 seconds
            scheduleAutoHide()

            // PlayerCore가 자동으로 재생 시작함 (저장된 위치에서 또는 처음부터)
            print("✅ [PlayerView] PlayerCore의 자동 재생 대기 중...")
        }
        .onDisappear {
            print("👋 PlayerView disappeared")
            autoHideTask?.cancel()
            core.stop()
        }
        .onChange(of: showChrome) { newValue in
            if newValue {
                scheduleAutoHide()
            }
        }
        .fullScreenCover(isPresented: $isFullscreen) {
            FullscreenPlayer(core: core, isPresented: $isFullscreen, parentPresented: $isPresented)
        }
    }
}

private struct FullscreenPlayer: View {
    @ObservedObject var core: PlayerCore
    @Binding var isPresented: Bool
    @Binding var parentPresented: Bool
    @State private var showChrome: Bool = true
    @State private var autoHideTask: Task<Void, Never>?
    @State private var isFullscreen: Bool = true

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            VideoPlayerContainer(player: core.player)
                .ignoresSafeArea()

            // Back button - always visible when chrome is showing
            VStack {
                HStack {
                    Button(action: {
                        isPresented = false
                    }) {
                        HStack(spacing: 4) {
                            Image(systemName: "chevron.left")
                                .font(.system(size: 14, weight: .semibold))
                            Text("목록")
                                .font(.system(size: 16, weight: .medium))
                        }
                        .foregroundColor(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(.ultraThinMaterial, in: Capsule())
                    }
                    Spacer()
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                Spacer()
            }
            .opacity(showChrome ? 1 : 0)
            .zIndex(10)

            PlayerOverlay(
                core: core,
                showChrome: $showChrome,
                isFullscreen: $isFullscreen,
                onCancelAutoHide: {
                    autoHideTask?.cancel()
                }
            )
            .foregroundStyle(.white)
            .padding(.bottom, 12)
        }
        .statusBarHidden(true)
        .persistentSystemOverlays(.hidden)
        .onAppear {
            scheduleAutoHide()
            // Force landscape orientation
            forceOrientation(.landscape)
        }
        .onDisappear {
            // Return to portrait
            forceOrientation(.portrait)
        }
        .onChange(of: showChrome) { newValue in
            if newValue {
                scheduleAutoHide()
            }
        }
        .onChange(of: isFullscreen) { newValue in
            if !newValue {
                // Exit fullscreen
                forceOrientation(.portrait)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                    isPresented = false
                }
            }
        }
    }

    private func scheduleAutoHide() {
        autoHideTask?.cancel()
        autoHideTask = Task {
            try? await Task.sleep(nanoseconds: 3_000_000_000)
            if !Task.isCancelled {
                withAnimation {
                    showChrome = false
                }
            }
        }
    }

    private func forceOrientation(_ orientation: UIInterfaceOrientationMask) {
        // Update the global orientation lock
        AppDelegate.orientationLock = orientation

        // Force the interface to update
        guard let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene else { return }

        if #available(iOS 16.0, *) {
            windowScene.requestGeometryUpdate(.iOS(interfaceOrientations: orientation))

            // Force UI update
            DispatchQueue.main.async {
                windowScene.windows.first?.rootViewController?.setNeedsUpdateOfSupportedInterfaceOrientations()
            }
        }
    }
}
