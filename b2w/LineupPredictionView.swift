import SwiftUI

struct LineupPredictionView: View {
    @Environment(\.dismiss) var dismiss
    @StateObject private var service = LineupPredictionService.shared
    var onNavigateToPost: ((Int) -> Void)?

    @State private var selectedPitcher: Player?
    @State private var selectedBatters: [Player?] = Array(repeating: nil, count: 9)
    @State private var showPitcherPicker = false
    @State private var showBatterPicker = false
    @State private var selectedBatterIndex: Int = 0
    @State private var isSubmitting = false
    @State private var showSubmitAlert = false
    @State private var showErrorAlert = false
    @State private var errorMessage = ""
    @State private var showSuccessSheet = false
    @State private var submittedPostId: Int?
    @State private var countdownTimer: Timer?
    @State private var currentDeadlineText = ""

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                if service.todayGame?.hasGame == true {
                    // 경기 정보 헤더
                    gameInfoSection

                    // 이미 제출한 경우 안내 메시지
                    if service.myPrediction != nil {
                        submittedNoticeSection
                    }

                    // 선발 투수 선택
                    pitcherSection

                    // 타순 선택
                    battingOrderSection

                    // 제출 버튼
                    submitButton
                } else if service.isLoading {
                    VStack {
                        Spacer()
                        ProgressView()
                            .scaleEffect(1.5)
                            .tint(.white)
                        Spacer()
                    }
                    .frame(height: 400)
                } else {
                    noGameView
                        .frame(height: 400)
                }

                Spacer()
                    .frame(height: 80)
            }
            .padding()
        }
        .background(Color.black.ignoresSafeArea())
        .navigationTitle("라인업 예측")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(true)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                Button(action: {
                    dismiss()
                }) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundColor(.white)
                }
            }
        }
        .toolbarColorScheme(.dark, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbarBackground(Color.black, for: .navigationBar)
        .background(SwipeBackGesture())
        .onAppear {
            Task {
                service.isLoading = true
                await service.fetchTodayGame()
                await service.fetchPitchers()
                await service.fetchBatters()

                if let gameDate = service.todayGame?.game?.date {
                    await service.fetchMyPrediction(gameDate: gameDate)

                    // 이미 제출한 예측이 있으면 UI에 표시
                    if let prediction = service.myPrediction {
                        loadSubmittedPrediction(prediction)
                    }
                }
                service.isLoading = false

                // 카운트다운 타이머 시작
                startCountdownTimer()
            }
        }
        .onDisappear {
            stopCountdownTimer()
        }
        .navigationDestination(isPresented: $showPitcherPicker) {
            pitcherPickerView
        }
        .navigationDestination(isPresented: $showBatterPicker) {
            batterPickerView
        }
        .alert("라인업 제출", isPresented: $showSubmitAlert) {
            Button("취소", role: .cancel) {}
            Button("제출하기") {
                Task {
                    await submitPrediction()
                }
            }
        } message: {
            Text("라인업을 제출하시겠습니까?\n제출 후에는 수정할 수 없습니다.")
        }
        .alert("오류", isPresented: $showErrorAlert) {
            Button("확인", role: .cancel) {}
        } message: {
            Text(errorMessage)
        }
        .fullScreenCover(isPresented: $showSuccessSheet) {
            successView
        }
    }

    // MARK: - 제출 완료 안내 섹션

    var submittedNoticeSection: some View {
        VStack(spacing: 12) {
            // 채점 완료 여부에 따라 다른 UI 표시
            if let prediction = service.myPrediction, prediction.isGraded {
                // 채점 완료 - 결과 표시
                resultSection(prediction: prediction)
            } else {
                // 채점 전 - 제출 완료 안내
                VStack(spacing: 12) {
                    HStack {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundColor(.gray)
                            .font(.system(size: 20))

                        Text("제출 완료")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundColor(.white)

                        Spacer()
                    }

                    HStack {
                        Text("아래는 제출하신 라인업입니다")
                            .font(.system(size: 14))
                            .foregroundColor(.white.opacity(0.6))
                        Spacer()
                    }
                }
                .padding()
                .background(Color.white.opacity(0.1))
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(Color.white.opacity(0.2), lineWidth: 1)
                )
                .cornerRadius(12)
            }
        }
    }

    // MARK: - 채점 결과 섹션

    @ViewBuilder
    private func resultSection(prediction: LineupPrediction) -> some View {
        VStack(spacing: 16) {
            // 등급 배지
            HStack {
                Spacer()

                VStack(spacing: 8) {
                    Text(rewardTierEmoji(prediction.rewardTier))
                        .font(.system(size: 48))

                    Text(rewardTierText(prediction.rewardTier))
                        .font(.system(size: 20, weight: .bold))
                        .foregroundColor(.white)
                }

                Spacer()
            }
            .padding(.vertical, 12)

            // 점수 & 정확도
            HStack(spacing: 24) {
                VStack(spacing: 4) {
                    Text("점수")
                        .font(.system(size: 13))
                        .foregroundColor(.white.opacity(0.6))
                    Text("\(prediction.score ?? 0)/20")
                        .font(.system(size: 24, weight: .bold))
                        .foregroundColor(.white)
                }

                Divider()
                    .background(Color.white.opacity(0.3))
                    .frame(height: 40)

                VStack(spacing: 4) {
                    Text("정확도")
                        .font(.system(size: 13))
                        .foregroundColor(.white.opacity(0.6))
                    Text(String(format: "%.0f%%", prediction.accuracy ?? 0))
                        .font(.system(size: 24, weight: .bold))
                        .foregroundColor(.white)
                }
            }

            // 보상
            if let points = prediction.pointsAwarded, let tickets = prediction.ticketsAwarded {
                VStack(spacing: 8) {
                    Divider()
                        .background(Color.white.opacity(0.2))

                    HStack(spacing: 20) {
                        Label {
                            Text("\(points)P")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundColor(.white)
                        } icon: {
                            Image(systemName: "star.fill")
                                .foregroundColor(.yellow)
                        }

                        Label {
                            Text("\(tickets)장")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundColor(.white)
                        } icon: {
                            Image(systemName: "ticket.fill")
                                .foregroundColor(.orange)
                        }
                    }
                }
            }

            // 제출한 라인업 안내
            HStack {
                Text("아래는 제출하신 라인업입니다")
                    .font(.system(size: 13))
                    .foregroundColor(.white.opacity(0.6))
                Spacer()
            }
        }
        .padding()
        .background(
            LinearGradient(
                gradient: Gradient(colors: [
                    rewardTierColor(prediction.rewardTier).opacity(0.3),
                    Color.white.opacity(0.1)
                ]),
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(rewardTierColor(prediction.rewardTier).opacity(0.5), lineWidth: 2)
        )
        .cornerRadius(12)
    }

    // MARK: - Helper Functions for Reward Tier

    private func rewardTierEmoji(_ tier: String?) -> String {
        guard let tier = tier else { return "⚾" }
        switch tier {
        case "완벽": return "🏆"
        case "신의 한 수": return "💎"
        case "전문가": return "⭐"
        case "준수": return "🎯"
        case "참가": return "✅"
        case "응원": return "📝"
        default: return "⚾"
        }
    }

    private func rewardTierText(_ tier: String?) -> String {
        guard let tier = tier else { return "라인업 예측 결과" }
        return tier
    }

    private func rewardTierColor(_ tier: String?) -> Color {
        guard let tier = tier else { return .gray }
        switch tier {
        case "완벽": return Color(red: 1.0, green: 0.84, blue: 0.0) // Gold
        case "신의 한 수": return Color(red: 0.5, green: 0.8, blue: 1.0) // Diamond Blue
        case "전문가": return Color(red: 1.0, green: 0.6, blue: 0.0) // Orange
        case "준수": return Color(red: 0.3, green: 0.8, blue: 0.3) // Green
        case "참가": return Color(red: 0.6, green: 0.8, blue: 1.0) // Light Blue
        case "응원": return Color.gray
        default: return Color.gray
        }
    }

    // MARK: - 경기 정보 섹션

    var gameInfoSection: some View {
        VStack(spacing: 12) {
            if let game = service.todayGame?.game {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("불꽃 파이터즈 vs \(game.opponent)")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundColor(.white)

                        HStack(spacing: 8) {
                            Label(game.formattedDate, systemImage: "calendar")
                            Label(game.formattedGameTime, systemImage: "clock")
                        }
                        .font(.system(size: 13))
                        .foregroundColor(.white.opacity(0.7))
                    }

                    Spacer()
                }

                // 마감 시간 카운트다운
                if game.canSubmit == true {
                    HStack {
                        Image(systemName: "timer")
                            .font(.system(size: 12))
                        Text("제출 마감")
                            .font(.system(size: 12))
                        Spacer()
                        Text(currentDeadlineText.isEmpty ? "계산 중..." : currentDeadlineText)
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(.red)
                            .monospacedDigit()
                    }
                    .foregroundColor(.white.opacity(0.9))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Color.red.opacity(0.2))
                    .cornerRadius(8)
                } else if game.canSubmit == false {
                    HStack {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundColor(.orange)
                        Text("제출 마감되었습니다")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(.white)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Color.orange.opacity(0.2))
                    .cornerRadius(8)
                }
            }
        }
        .padding()
        .background(Color.white.opacity(0.1))
        .cornerRadius(12)
    }

    // MARK: - 선발 투수 섹션

    var pitcherSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("선발 투수")
                .font(.system(size: 16, weight: .bold))
                .foregroundColor(.white)

            Button(action: {
                guard service.todayGame?.game?.canSubmit == true else { return }
                guard service.myPrediction == nil else { return }
                showPitcherPicker = true
            }) {
                HStack {
                    if let pitcher = selectedPitcher {
                        Text(pitcher.name)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(.white)
                    } else {
                        Text("투수 선택하기")
                            .font(.system(size: 15))
                            .foregroundColor(.white.opacity(0.5))
                    }

                    Spacer()

                    if service.myPrediction == nil {
                        Image(systemName: "chevron.right")
                            .font(.system(size: 14))
                            .foregroundColor(.white.opacity(0.5))
                    }
                }
                .padding()
                .background(service.myPrediction != nil ? Color.white.opacity(0.05) : Color.white.opacity(0.1))
                .overlay(
                    RoundedRectangle(cornerRadius: 10)
                        .stroke(service.myPrediction != nil ? Color.white.opacity(0.15) : Color.white.opacity(0.2), lineWidth: 1)
                )
                .cornerRadius(10)
            }
            .disabled(service.todayGame?.game?.canSubmit != true || service.myPrediction != nil)
        }
    }

    // MARK: - 타순 섹션

    var battingOrderSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("타순")
                .font(.system(size: 16, weight: .bold))
                .foregroundColor(.white)

            ForEach(0..<9, id: \.self) { index in
                Button(action: {
                    guard service.todayGame?.game?.canSubmit == true else { return }
                    guard service.myPrediction == nil else { return }
                    selectedBatterIndex = index
                    showBatterPicker = true
                }) {
                    HStack {
                        Text("\(index + 1)번")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(.black)
                            .frame(width: 36, height: 36)
                            .background(Color.white)
                            .clipShape(Circle())

                        if let batter = selectedBatters[index] {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(batter.name)
                                    .font(.system(size: 15, weight: .semibold))
                                    .foregroundColor(.white)
                                if let position = batter.position {
                                    Text(position.displayName)
                                        .font(.system(size: 12))
                                        .foregroundColor(.white.opacity(0.6))
                                }
                            }
                        } else {
                            Text("타자 선택하기")
                                .font(.system(size: 15))
                                .foregroundColor(.white.opacity(0.5))
                        }

                        Spacer()

                        if service.myPrediction == nil {
                            Image(systemName: "chevron.right")
                                .font(.system(size: 14))
                                .foregroundColor(.white.opacity(0.5))
                        }
                    }
                    .padding()
                    .background(service.myPrediction != nil ? Color.white.opacity(0.05) : Color.white.opacity(0.1))
                    .overlay(
                        RoundedRectangle(cornerRadius: 10)
                            .stroke(service.myPrediction != nil ? Color.white.opacity(0.15) : Color.white.opacity(0.2), lineWidth: 1)
                    )
                    .cornerRadius(10)
                }
                .disabled(service.todayGame?.game?.canSubmit != true || service.myPrediction != nil)
            }
        }
    }

    // MARK: - 제출 버튼

    var submitButton: some View {
        Group {
            if service.myPrediction != nil {
                Button(action: {
                    // 커뮤니티 포스트로 이동
                    if let postId = service.myPrediction?.communityPostId {
                        dismiss()
                        // 화면이 닫힌 후 커뮤니티 포스트 열기
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                            onNavigateToPost?(postId)
                        }
                    } else {
                        dismiss()
                    }
                }) {
                    Text("제출 완료 · 커뮤니티에서 확인하기")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(.black)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(Color.green)
                        .cornerRadius(12)
                }
            } else {
                Button(action: {
                    if isValidLineup {
                        showSubmitAlert = true
                    }
                }) {
                    Text(isSubmitting ? "제출 중..." : "라인업 제출하기")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(.black)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(isValidLineup && !isSubmitting ? Color.white : Color.white.opacity(0.3))
                        .cornerRadius(12)
                }
                .disabled(!isValidLineup || isSubmitting || service.todayGame?.game?.canSubmit != true)
            }
        }
    }

    // MARK: - 투수 선택 뷰

    var pitcherPickerView: some View {
        ScrollView {
            VStack(spacing: 8) {
                if service.pitchers.isEmpty {
                    VStack(spacing: 16) {
                        ProgressView()
                            .tint(.white)
                            .scaleEffect(1.5)
                        Text("투수 목록 불러오는 중...")
                            .foregroundColor(.white.opacity(0.7))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, 100)
                } else {
                    Text("투수 \(service.pitchers.count)명")
                        .foregroundColor(.white.opacity(0.6))
                        .font(.system(size: 14))
                        .frame(maxWidth: .infinity, alignment: .leading)

                    ForEach(service.pitchers) { pitcher in
                        Button(action: {
                            selectedPitcher = pitcher
                            showPitcherPicker = false
                        }) {
                            HStack {
                                Text(pitcher.name)
                                    .font(.system(size: 16, weight: .semibold))
                                    .foregroundColor(.white)

                                Spacer()

                                if selectedPitcher?.id == pitcher.id {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundColor(.green)
                                        .font(.system(size: 20))
                                }
                            }
                            .padding()
                            .background(Color.white.opacity(0.1))
                            .cornerRadius(10)
                        }
                        .buttonStyle(.plain)
                    }
                }

                Spacer()
                    .frame(height: 100)
            }
            .padding()
        }
        .background(Color.black.ignoresSafeArea())
        .navigationTitle("선발 투수 선택")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbarBackground(Color.black, for: .navigationBar)
    }

    // MARK: - 타자 선택 뷰

    var batterPickerView: some View {
        ScrollView {
            VStack(spacing: 8) {
                if service.batters.isEmpty {
                    VStack(spacing: 16) {
                        ProgressView()
                            .tint(.white)
                            .scaleEffect(1.5)
                        Text("타자 목록 불러오는 중...")
                            .foregroundColor(.white.opacity(0.7))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, 100)
                } else {
                    Text("타자 \(service.batters.count)명")
                        .foregroundColor(.white.opacity(0.6))
                        .font(.system(size: 14))
                        .frame(maxWidth: .infinity, alignment: .leading)

                    ForEach(service.batters) { batter in
                        Button(action: {
                            // 중복 체크
                            if !selectedBatters.compactMap({ $0 }).contains(where: { $0.id == batter.id }) {
                                selectedBatters[selectedBatterIndex] = batter
                                showBatterPicker = false
                            }
                        }) {
                            HStack {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(batter.name)
                                        .font(.system(size: 16, weight: .semibold))
                                        .foregroundColor(.white)
                                    if let position = batter.position {
                                        Text(position.displayName)
                                            .font(.system(size: 13))
                                            .foregroundColor(.white.opacity(0.6))
                                    }
                                }

                                Spacer()

                                if selectedBatters[selectedBatterIndex]?.id == batter.id {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundColor(.green)
                                        .font(.system(size: 20))
                                } else if selectedBatters.compactMap({ $0 }).contains(where: { $0.id == batter.id }) {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundColor(.white.opacity(0.3))
                                        .font(.system(size: 20))
                                }
                            }
                            .padding()
                            .background(Color.white.opacity(0.1))
                            .cornerRadius(10)
                        }
                        .buttonStyle(.plain)
                        .disabled(selectedBatters.compactMap({ $0 }).contains(where: { $0.id == batter.id }))
                        .opacity(selectedBatters.compactMap({ $0 }).contains(where: { $0.id == batter.id }) ? 0.5 : 1.0)
                    }
                }

                Spacer()
                    .frame(height: 100)
            }
            .padding()
        }
        .background(Color.black.ignoresSafeArea())
        .navigationTitle("\(selectedBatterIndex + 1)번 타자 선택")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbarBackground(Color.black, for: .navigationBar)
    }

    // MARK: - 경기 없음 뷰

    var noGameView: some View {
        VStack(spacing: 16) {
            Image(systemName: "calendar.badge.exclamationmark")
                .font(.system(size: 60))
                .foregroundColor(.white.opacity(0.5))

            Text("오늘은 경기가 없습니다")
                .font(.system(size: 18, weight: .bold))
                .foregroundColor(.white)

            Text("다음 경기를 기다려주세요!")
                .font(.system(size: 14))
                .foregroundColor(.white.opacity(0.6))
        }
    }

    // MARK: - 성공 뷰

    var successView: some View {
        ZStack {
            Color.black.opacity(0.9).ignoresSafeArea()

            VStack(spacing: 24) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 80))
                    .foregroundColor(.green)

                VStack(spacing: 8) {
                    Text("라인업 제출 완료!")
                        .font(.system(size: 24, weight: .bold))
                        .foregroundColor(.white)

                    Text("커뮤니티에 자동으로 공유되었습니다")
                        .font(.system(size: 15))
                        .foregroundColor(.white.opacity(0.8))
                }

                Button(action: {
                    showSuccessSheet = false
                    dismiss()
                }) {
                    Text("확인")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(.black)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(Color.white)
                        .cornerRadius(12)
                }
                .padding(.horizontal, 40)
                .padding(.top, 16)
            }
        }
    }

    // MARK: - Helper Methods

    var isValidLineup: Bool {
        guard selectedPitcher != nil else { return false }
        guard selectedBatters.compactMap({ $0 }).count == 9 else { return false }
        return true
    }

    func startCountdownTimer() {
        guard let deadline = service.todayGame?.game?.deadline else { return }

        // 즉시 업데이트
        updateCountdown(deadline: deadline)

        // 1초마다 업데이트
        countdownTimer?.invalidate()
        countdownTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { _ in
            updateCountdown(deadline: deadline)
        }
    }

    func stopCountdownTimer() {
        countdownTimer?.invalidate()
        countdownTimer = nil
    }

    func updateCountdown(deadline: String) {
        // ISO8601 파싱 (fractionalSeconds 포함/미포함 모두 지원)
        let isoFormatter = ISO8601DateFormatter()
        isoFormatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]

        var deadlineDate = isoFormatter.date(from: deadline)

        // fractionalSeconds 없는 경우도 시도
        if deadlineDate == nil {
            isoFormatter.formatOptions = [.withInternetDateTime]
            deadlineDate = isoFormatter.date(from: deadline)
        }

        guard let deadlineDate = deadlineDate else {
            currentDeadlineText = "계산 중..."
            return
        }

        let now = Date()
        let timeInterval = deadlineDate.timeIntervalSince(now)

        if timeInterval <= 0 {
            currentDeadlineText = "마감됨"
            stopCountdownTimer()
            return
        }

        let hours = Int(timeInterval) / 3600
        let minutes = (Int(timeInterval) % 3600) / 60
        let seconds = Int(timeInterval) % 60

        if hours > 0 {
            currentDeadlineText = String(format: "%02d:%02d:%02d 남음", hours, minutes, seconds)
        } else if minutes > 0 {
            currentDeadlineText = String(format: "%02d:%02d 남음", minutes, seconds)
        } else {
            currentDeadlineText = String(format: "%d초 남음", seconds)
        }
    }

    func submitPrediction() async {
        guard let gameDate = service.todayGame?.game?.date,
              let pitcher = selectedPitcher else {
            return
        }

        let batterIds = selectedBatters.compactMap { $0?.id }
        guard batterIds.count == 9 else {
            return
        }

        isSubmitting = true

        let result = await service.submitPrediction(
            gameDate: gameDate,
            pitcherId: pitcher.id,
            batters: batterIds
        )

        isSubmitting = false

        if result?.success == true {
            submittedPostId = result?.data?.communityPostId

            // 커뮤니티 포스트 포맷팅
            if let postId = result?.data?.communityPostId {
                await updateCommunityPost(postId: postId, gameDate: gameDate)
            } else {
            }

            showSuccessSheet = true
        } else if let error = result?.error {
            errorMessage = error.message
            showErrorAlert = true
        }
    }

    func loadSubmittedPrediction(_ prediction: LineupPrediction) {
        // 투수 설정
        let pitcherPlayer = Player(
            id: prediction.pitcher.id,
            name: prediction.pitcher.name,
            position: .pitcher
        )
        selectedPitcher = pitcherPlayer

        // 타자 설정 (타순대로)
        selectedBatters = Array(repeating: nil, count: 9)
        for batterInfo in prediction.lineup {
            if batterInfo.order >= 1 && batterInfo.order <= 9 {
                let batterPlayer = Player(
                    id: batterInfo.id,
                    name: batterInfo.name,
                    position: nil
                )
                selectedBatters[batterInfo.order - 1] = batterPlayer
            }
        }

    }

    func updateCommunityPost(postId: Int, gameDate: String) async {
        guard let game = service.todayGame?.game,
              let pitcher = selectedPitcher else {
            return
        }


        // 제목 생성 (날짜 제거, 해시태그 제거)
        let title = "⚾️ 라인업 예측"

        // 본문 생성 (멋진 포맷)
        var content = ""

        // 경기 정보
        content += "📅 경기 정보\n"
        content += "불꽃 파이터즈 vs \(game.opponent)\n"
        content += "\(game.formattedDate) \(game.formattedGameTime)\n\n"

        // 선발 투수
        content += "⚾️ 선발 투수\n"
        content += "\(pitcher.name)\n\n"

        // 타순
        content += "🏏 타순\n"
        for (index, batter) in selectedBatters.enumerated() {
            if let batter = batter {
                let orderEmoji: String
                switch index {
                case 0: orderEmoji = "1️⃣"
                case 1: orderEmoji = "2️⃣"
                case 2: orderEmoji = "3️⃣"
                case 3: orderEmoji = "4️⃣"
                case 4: orderEmoji = "5️⃣"
                case 5: orderEmoji = "6️⃣"
                case 6: orderEmoji = "7️⃣"
                case 7: orderEmoji = "8️⃣"
                case 8: orderEmoji = "9️⃣"
                default: orderEmoji = "\(index + 1)번"
                }

                var batterInfo = "\(orderEmoji) \(batter.name)"
                if let position = batter.position {
                    batterInfo += " (\(position.displayName))"
                }
                content += "\(batterInfo)\n"
            }
        }

        // 커뮤니티 서비스로 포스트 업데이트

        let success = await CommunityService.shared.updatePost(
            postId: postId,
            title: title,
            content: content
        )

        if success {
        } else {
        }
    }
}

#Preview {
    LineupPredictionView()
}
