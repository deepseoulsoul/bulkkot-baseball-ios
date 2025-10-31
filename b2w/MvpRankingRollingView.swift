import SwiftUI

/// MVP 투표 섹션 (커뮤니티 상단에 표시)
/// - 경기 시작 전: 카운트다운 표시
/// - 경기 시작 후: 투표 순위 롤링 표시
struct MvpRankingRollingView: View {
    @ObservedObject private var service = MvpService.shared
    @State private var currentTime = Date()
    @State private var lastCheckedGameStarted = false

    let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        Group {
            if service.shouldShowCountdown() {
                // 경기 시작 전: 카운트다운 표시
                MvpCountdownBannerView()
            } else if service.shouldShowRanking() {
                // 경기 시작 후: 투표 순위 표시
                MvpRankingContentView()
            }
        }
        .onReceive(timer) { _ in
            currentTime = Date()

            // 경기 시작 시간을 체크하여 자동으로 데이터 갱신
            if let game = service.todayGame?.game {
                let shouldRefetch = checkAndRefetchIfNeeded(game: game)
                if shouldRefetch {
                    Task {
                        await service.fetchTodayGame()
                        if let gameId = service.todayGame?.game?.id {
                            await service.fetchVoteResults(gameId: gameId)
                        }
                    }
                }
            }
        }
        .onAppear {
            // 뷰가 나타날 때 오늘 게임 정보와 투표 결과 가져오기
            Task {
                await service.fetchTodayGame()
                if let gameId = service.todayGame?.game?.id {
                    await service.fetchVoteResults(gameId: gameId)
                }

                // 초기 상태 저장
                lastCheckedGameStarted = service.todayGame?.game?.hasStarted ?? false
            }
        }
    }

    /// 경기 시작 시간이 되었는지 체크하고, 필요시 refetch해야 하는지 반환
    private func checkAndRefetchIfNeeded(game: MvpGame) -> Bool {
        // 이미 경기가 시작된 상태면 더 이상 체크하지 않음
        if lastCheckedGameStarted {
            return false
        }

        // 서버에서 받은 hasStarted가 아직 false인 경우,
        // 로컬에서 경기 시작 시간을 계산해서 확인
        if !game.hasStarted {
            let dateFormatter = DateFormatter()
            dateFormatter.dateFormat = "yyyy-MM-dd"
            dateFormatter.locale = Locale(identifier: "ko_KR")

            guard let gameDate = dateFormatter.date(from: game.date) else {
                return false
            }

            // 시간 파싱 (HH:mm:ss 형식)
            let timeComponents = game.gameTime.split(separator: ":")
            guard timeComponents.count >= 2,
                  let hour = Int(timeComponents[0]),
                  let minute = Int(timeComponents[1]) else {
                return false
            }

            // 경기 시작 시간 생성
            var calendar = Calendar.current
            calendar.timeZone = TimeZone(identifier: "Asia/Seoul") ?? TimeZone.current
            var dateComponents = calendar.dateComponents([.year, .month, .day], from: gameDate)
            dateComponents.hour = hour
            dateComponents.minute = minute
            dateComponents.second = 0

            guard let gameStartTime = calendar.date(from: dateComponents) else {
                return false
            }

            let now = Date()

            // 경기 시작 시간이 되었으면 데이터 갱신
            if now >= gameStartTime {
                lastCheckedGameStarted = true
                return true
            }
        } else {
            // 서버에서 hasStarted가 true로 변경되었으면 상태 업데이트
            lastCheckedGameStarted = true
        }

        return false
    }
}

// MARK: - Countdown Banner View (경기 시작 전)

struct MvpCountdownBannerView: View {
    @ObservedObject private var service = MvpService.shared
    @State private var countdown = "00:00:00"

    let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        Button {
            // 투표뷰로 이동 (NavigationLink를 trigger하는 방식으로 구현 필요)
            NotificationCenter.default.post(name: NSNotification.Name("NavigateToMvpVote"), object: nil)
        } label: {
            VStack(spacing: 0) {
                // 헤더
                HStack {
                    Image(systemName: "clock.fill")
                        .font(.system(size: 12))
                        .foregroundColor(.black.opacity(0.6))

                    Text("오늘의 경기")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(.black)

                    Spacer()

                    Image(systemName: "chevron.right")
                        .font(.system(size: 10))
                        .foregroundColor(.black.opacity(0.4))
                }
                .padding(.horizontal, 12)
                .padding(.top, 8)
                .padding(.bottom, 6)

                // 카운트다운 컨텐츠
                if let game = service.todayGame?.game {
                    VStack(spacing: 0) {
                        // 경기 정보
                        VStack(spacing: 8) {
                            HStack(spacing: 12) {
                                Text("불꽃파이터즈")
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundColor(.black)

                                Text("vs")
                                    .font(.system(size: 12))
                                    .foregroundColor(.black.opacity(0.6))

                                Text(game.cleanOpponent)
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundColor(.black)
                            }

                            HStack(spacing: 4) {
                                Text("경기 시작까지")
                                    .font(.system(size: 11))
                                    .foregroundColor(.black.opacity(0.6))

                                Text(countdown)
                                    .font(.system(size: 16, weight: .bold))
                                    .foregroundColor(.black.opacity(0.6))
                                    .monospacedDigit()
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .padding(.horizontal, 12)

                        // 투표 시작 전 안내 (경기 정보 박스 내부 하단)
                        HStack(spacing: 8) {
                            Image(systemName: "info.circle.fill")
                                .font(.system(size: 12))
                                .foregroundColor(.orange)

                            Text("투표 시작 전")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(.black)

                            Spacer()

                            Text("경기 시작 후 투표가 가능합니다")
                                .font(.system(size: 11))
                                .foregroundColor(.black.opacity(0.6))
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(Color.orange.opacity(0.1))
                    }
                    .background(Color.white)
                    .cornerRadius(8)
                    .padding(.horizontal, 12)
                    .padding(.bottom, 8)
                }
            }
            .background(Color.black.opacity(0.03))
            .cornerRadius(10)
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
        }
        .buttonStyle(.plain)
        .onReceive(timer) { _ in
            countdown = service.gameStartCountdownText()
        }
        .onAppear {
            countdown = service.gameStartCountdownText()
        }
    }
}

// MARK: - Ranking Content View (경기 시작 후)

struct MvpRankingContentView: View {
    @ObservedObject private var service = MvpService.shared
    @State private var currentPage = 0  // 0: 1-3위, 1: 4-6위, 2: 7-9위
    @State private var offset: CGFloat = 0

    let timer = Timer.publish(every: 3, on: .main, in: .common).autoconnect()

    // 순위를 3개씩 나누기 (데이터가 있는 만큼만)
    private var rankedPages: [[VoteResult]] {
        guard let results = service.voteResults?.results, !results.isEmpty else {
            return []
        }

        var pages: [[VoteResult]] = []

        // 1-3위 (최소 1명 이상)
        if results.count >= 1 {
            pages.append(Array(results.prefix(3)))
        }

        // 4-6위 (최소 4명 이상일 때)
        if results.count >= 4 {
            pages.append(Array(results.dropFirst(3).prefix(3)))
        }

        // 7-9위 (최소 7명 이상일 때)
        if results.count >= 7 {
            pages.append(Array(results.dropFirst(6).prefix(3)))
        }

        return pages
    }

    var body: some View {
        Button {
            // 투표뷰로 이동
            NotificationCenter.default.post(name: NSNotification.Name("NavigateToMvpVote"), object: nil)
        } label: {
            VStack(spacing: 0) {
                // 헤더
                HStack {
                    Image(systemName: "star.fill")
                        .font(.system(size: 12))
                        .foregroundColor(.black.opacity(0.6))

                    Text("오늘의 MVP 투표 순위")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(.black)

                    Spacer()

                    // 페이지 인디케이터 (투표 결과가 있을 때만)
                    if !rankedPages.isEmpty {
                        HStack(spacing: 3) {
                            ForEach(0..<rankedPages.count, id: \.self) { index in
                                Circle()
                                    .fill(currentPage == index ? Color.black : Color.gray.opacity(0.3))
                                    .frame(width: 5, height: 5)
                            }
                        }
                    }

                    Image(systemName: "chevron.right")
                        .font(.system(size: 10))
                        .foregroundColor(.black.opacity(0.4))
                        .padding(.leading, 8)
                }
                .padding(.horizontal, 12)
                .padding(.top, 8)
                .padding(.bottom, 6)

                // 컨텐츠: 투표 결과가 있으면 롤링, 없으면 빈 상태 표시
                if !rankedPages.isEmpty {
                    // 롤링 컨텐츠
                    GeometryReader { geometry in
                        HStack(spacing: 0) {
                            ForEach(0..<rankedPages.count, id: \.self) { pageIndex in
                                VStack(spacing: 4) {
                                    ForEach(Array(rankedPages[pageIndex].enumerated()), id: \.element.id) { index, result in
                                        rankRow(
                                            rank: pageIndex * 3 + index + 1,
                                            result: result,
                                            width: geometry.size.width
                                        )
                                    }
                                }
                                .frame(width: geometry.size.width)
                            }
                        }
                        .offset(x: -CGFloat(currentPage) * geometry.size.width + offset)
                        .animation(.spring(response: 0.6, dampingFraction: 0.8), value: currentPage)
                        .animation(.spring(response: 0.6, dampingFraction: 0.8), value: offset)
                    }
                    .frame(height: 105)  // 3줄 높이
                    .clipped()
                    .padding(.horizontal, 12)
                    .padding(.bottom, 6)
                } else {
                    // 투표 결과가 없을 때 빈 상태 표시
                    VStack(spacing: 8) {
                        Image(systemName: "chart.bar.fill")
                            .font(.system(size: 24))
                            .foregroundColor(.black.opacity(0.3))

                        Text("아직 투표가 없습니다")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundColor(.black.opacity(0.6))

                        Text("첫 번째 투표의 주인공이 되어보세요!")
                            .font(.system(size: 11))
                            .foregroundColor(.black.opacity(0.4))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 24)
                    .padding(.horizontal, 12)
                    .padding(.bottom, 6)
                }
            }
            .background(Color.black.opacity(0.03))
            .cornerRadius(10)
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
        }
        .buttonStyle(.plain)
        .onReceive(timer) { _ in
            guard !rankedPages.isEmpty else { return }
            withAnimation {
                currentPage = (currentPage + 1) % rankedPages.count
            }
        }
    }

    // MARK: - Rank Row
    @ViewBuilder
    private func rankRow(rank: Int, result: VoteResult, width: CGFloat) -> some View {
        HStack(spacing: 8) {
            // 순위 배지
            ZStack {
                Circle()
                    .fill(rankColor(rank))
                    .frame(width: 22, height: 22)

                Text("\(rank)")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(.white)
            }

            // 선수 정보
            Text(result.playerName)
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(.black)

            Spacer()

            // 투표 수 & 퍼센트
            HStack(spacing: 4) {
                Text("\(result.voteCount)표")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(.black)

                Text(String(format: "%.1f%%", result.votePercentage))
                    .font(.system(size: 11))
                    .foregroundColor(.gray)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(Color.white)
        .cornerRadius(6)
    }

    // MARK: - Helpers
    private func rankColor(_ rank: Int) -> Color {
        switch rank {
        case 1: return Color.black
        case 2: return Color.gray.opacity(0.8)
        case 3: return Color.gray.opacity(0.6)
        default: return Color.gray.opacity(0.4)
        }
    }
}

#Preview {
    MvpRankingRollingView()
}
