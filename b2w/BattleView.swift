import SwiftUI

struct BattleView: View {
    @Environment(\.dismiss) var dismiss
    @ObservedObject private var battleService = BattleService.shared
    @ObservedObject private var cardPackService = CardPackService.shared
    @ObservedObject private var pointsService = PointsService.shared

    @State private var selectedCard: UserCard?
    @State private var betAmount: Int = 300
    @State private var difficulty: String = "normal"
    @State private var showCardSelector = false
    @State private var showResult = false
    @State private var isGameActive = false
    @State private var showAICard = false
    @State private var isFlipping = false
    @State private var showErrorAlert = false

    // ✅ 배틀 타이밍 추적
    @State private var battleStartTime: Date?
    @State private var predictionStartTime: Date?

    let betOptions = [100, 300, 500, 700, 1000]
    let difficulties = [
        ("easy", "쉬움", "1.6배"),
        ("normal", "보통", "1.86배"),
        ("hard", "어려움", "1.90배")
    ]

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                // 헤더
                headerSection

                // 게임 상태에 따라 다른 화면 표시
                if let battle = battleService.currentBattle {
                    // 게임 진행 중
                    activeBattleSection(battle: battle)
                } else {
                    // 게임 시작 전
                    setupSection
                }

                // 하단 여백
                Spacer()
                    .frame(height: 80)
            }
            .padding()
        }
        .background(Color.black.ignoresSafeArea())
        .navigationTitle("하이 앤 로우")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbarBackground(Color.black, for: .navigationBar)
        .toolbarRole(.editor)
        .onAppear {
            Task {
                await pointsService.fetchUserPoints()
                await cardPackService.fetchCollection()
                await battleService.fetchHistory()
                await battleService.fetchDailyLimit()
            }
        }
        .sheet(isPresented: $showCardSelector) {
            CardSelectorView(selectedCard: $selectedCard)
        }
        .alert("배틀 결과", isPresented: $showResult) {
            Button("확인") {
                battleService.resetBattle()
                isGameActive = false
                showAICard = false
                isFlipping = false
            }
        } message: {
            if let result = battleService.battleResult {
                Text(buildResultMessage(result: result))
            }
        }
        .alert(isPresented: $showErrorAlert) {
            Alert(
                title: Text("알림"),
                message: Text(battleService.errorMessage ?? "알 수 없는 오류가 발생했습니다"),
                dismissButton: .default(Text("확인"))
            )
        }
    }

    // MARK: - Header Section

    var headerSection: some View {
        VStack(spacing: 16) {
            // 포인트 & 승률 & 손익 정보
            HStack(spacing: 16) {
                VStack(spacing: 4) {
                    Text("보유 포인트")
                        .font(.system(size: 11))
                        .foregroundColor(.white.opacity(0.6))
                    Text("\(pointsService.userPoints?.totalPoints ?? 0)P")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(.yellow)
                }
                .frame(maxWidth: .infinity)

                Divider()
                    .frame(height: 25)
                    .background(Color.white.opacity(0.3))

                VStack(spacing: 4) {
                    Text("승률")
                        .font(.system(size: 11))
                        .foregroundColor(.white.opacity(0.6))
                    Text(String(format: "%.1f%%", battleService.history?.winRate ?? 0))
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(.cyan)
                }
                .frame(maxWidth: .infinity)

                Divider()
                    .frame(height: 25)
                    .background(Color.white.opacity(0.3))

                VStack(spacing: 4) {
                    Text("순손익")
                        .font(.system(size: 11))
                        .foregroundColor(.white.opacity(0.6))
                    let netProfit = battleService.history?.netProfit ?? 0
                    Text("\(netProfit >= 0 ? "+" : "")\(netProfit)P")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(netProfit >= 0 ? .green : .red)
                }
                .frame(maxWidth: .infinity)
            }
            .padding()
            .background(Color.white.opacity(0.1))
            .cornerRadius(12)

            // 일일 배틀 한도 표시
            if let dailyLimit = battleService.dailyLimit {
                HStack {
                    Image(systemName: "clock.fill")
                        .font(.system(size: 12))
                        .foregroundColor(.orange)
                    Text("오늘 남은 배틀: \(dailyLimit.remaining)/\(dailyLimit.limit)")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(.white)
                    Spacer()
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(Color.orange.opacity(0.15))
                .cornerRadius(8)
            }
        }
    }

    // MARK: - Setup Section

    var setupSection: some View {
        VStack(spacing: 24) {
            // 활성 보너스 배지 (배틀 시작 전 - currentBattle이 없을 때는 표시 안됨)
            // 실제로는 배틀 시작 후에만 보너스 정보가 옴

            // 카드 선택
            VStack(alignment: .leading, spacing: 12) {
                Text("카드 선택")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(.white)

                Button {
                    showCardSelector = true
                } label: {
                    HStack {
                        if let card = selectedCard {
                            Spacer()

                            CachedCardImage(cardId: card.cardId)
                                .frame(width: 84, height: 118)
                                .cornerRadius(8)

                            VStack(alignment: .leading, spacing: 4) {
                                Text(card.name)
                                    .font(.system(size: 16, weight: .semibold))
                                    .foregroundColor(.white)
                                Text("\(card.position) · \(String(card.cardId.dropFirst(4).prefix(1)))")
                                    .font(.system(size: 13))
                                    .foregroundColor(.white.opacity(0.7))
                            }

                            Spacer()
                        } else {
                            Image(systemName: "plus.circle.fill")
                                .font(.system(size: 40))
                                .foregroundColor(.white.opacity(0.3))

                            Text("카드를 선택하세요")
                                .font(.system(size: 16))
                                .foregroundColor(.white.opacity(0.7))

                            Spacer()
                        }
                    }
                    .padding()
                    .frame(maxWidth: .infinity)
                    .background(Color.white.opacity(0.05))
                    .cornerRadius(12)
                }
            }

            // 베팅 금액 선택
            VStack(alignment: .leading, spacing: 12) {
                Text("베팅 금액")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(.white)

                HStack(spacing: 8) {
                    ForEach(betOptions, id: \.self) { amount in
                        Button {
                            betAmount = amount
                        } label: {
                            VStack(spacing: 4) {
                                Text("\(amount)P")
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundColor(betAmount == amount ? .black : .white)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(betAmount == amount ? Color.yellow : Color.white.opacity(0.1))
                            .cornerRadius(8)
                        }
                    }
                }
            }

            // 배당 선택
            VStack(alignment: .leading, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("배당 선택")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(.white)

                    Text("파워 차이를 잘 관찰하고 예측하세요")
                        .font(.system(size: 11))
                        .foregroundColor(.white.opacity(0.5))
                }

                HStack(spacing: 8) {
                    // Low (1.6배)
                    Button {
                        difficulty = "easy"
                    } label: {
                        VStack(spacing: 6) {
                            HStack(spacing: 4) {
                                Image(systemName: "shield.fill")
                                    .font(.system(size: 14))
                                Text("1.6배")
                                    .font(.system(size: 18, weight: .bold))
                            }
                            .foregroundColor(difficulty == "easy" ? .black : .green)
                            Text("LOW")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundColor(difficulty == "easy" ? .black.opacity(0.7) : .white.opacity(0.6))
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(difficulty == "easy" ? Color.yellow : Color.white.opacity(0.1))
                        .cornerRadius(12)
                    }

                    // Mid (1.86배)
                    Button {
                        difficulty = "normal"
                    } label: {
                        VStack(spacing: 6) {
                            HStack(spacing: 4) {
                                Image(systemName: "bolt.fill")
                                    .font(.system(size: 14))
                                Text("1.86배")
                                    .font(.system(size: 18, weight: .bold))
                            }
                            .foregroundColor(difficulty == "normal" ? .black : .orange)
                            Text("MID")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundColor(difficulty == "normal" ? .black.opacity(0.7) : .white.opacity(0.6))
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(difficulty == "normal" ? Color.yellow : Color.white.opacity(0.1))
                        .cornerRadius(12)
                    }

                    // High (1.90배)
                    Button {
                        difficulty = "hard"
                    } label: {
                        VStack(spacing: 6) {
                            HStack(spacing: 4) {
                                Image(systemName: "flame.fill")
                                    .font(.system(size: 14))
                                Text("1.90배")
                                    .font(.system(size: 18, weight: .bold))
                            }
                            .foregroundColor(difficulty == "hard" ? .black : .red)
                            Text("HIGH")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundColor(difficulty == "hard" ? .black.opacity(0.7) : .white.opacity(0.6))
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(difficulty == "hard" ? Color.yellow : Color.white.opacity(0.1))
                        .cornerRadius(12)
                    }
                }
            }

            // 시작 버튼
            Button {
                guard let card = selectedCard else { return }
                Task {
                    isGameActive = true
                    let result = await battleService.startBattle(
                        cardId: card.cardId,
                        betPoints: betAmount,
                        difficulty: difficulty,
                        isFreeGame: false
                    )
                    if let battle = result {
                        // ✅ 배틀 시작 타이밍 기록
                        battleStartTime = Date()
                        predictionStartTime = Date()

                        // ✅ 배틀 시작 이벤트 로깅
                        await EventLogger.shared.logBattleStart(
                            battleData: battle,
                            betAmount: betAmount,
                            difficulty: difficulty,
                            multiplier: getMultiplier(difficulty)
                        )

                        // 배틀 시작 성공 시 히스토리 및 일일 한도 새로고침
                        await battleService.fetchHistory()
                        await battleService.fetchDailyLimit()
                    } else {
                        // 배틀 시작 실패 시 (포인트 부족 등)
                        isGameActive = false
                        showErrorAlert = true
                    }
                }
            } label: {
                HStack {
                    Image(systemName: "play.fill")
                    Text("배틀 시작")
                        .font(.system(size: 16, weight: .bold))
                }
                .foregroundColor(.black)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
                .background(selectedCard != nil ? Color.yellow : Color.white.opacity(0.3))
                .cornerRadius(12)
            }
            .disabled(selectedCard == nil || isGameActive)
        }
    }

    // MARK: - Active Battle Section

    func activeBattleSection(battle: BattleStartData) -> some View {
        VStack(spacing: 24) {
            // 활성 보너스 배지
            if let bonuses = battle.activeBonuses, !bonuses.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("⭐ 활성 보너스")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(.yellow)

                    VStack(spacing: 6) {
                        ForEach(bonuses, id: \.self) { bonus in
                            HStack {
                                Text(bonus)
                                    .font(.system(size: 12))
                                    .foregroundColor(.white)
                                Spacer()
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(Color.yellow.opacity(0.15))
                            .cornerRadius(8)
                        }
                    }
                }
            }

            // 연승 진행 상황
            if let wins = battle.consecutiveWins, wins >= 2, let streakInfo = battle.streakBonusInfo {
                HStack {
                    Image(systemName: "flame.fill")
                        .foregroundColor(.orange)
                    Text("현재 \(wins)연승 진행 중!")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(.white)
                    Spacer()
                    Text("+\(streakInfo.percent)%")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(.orange)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(
                    LinearGradient(
                        colors: [Color.orange.opacity(0.3), Color.red.opacity(0.3)],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
                .cornerRadius(10)
            }

            // 카드 수평 배치
            HStack(spacing: 20) {
                // 플레이어 카드
                VStack(spacing: 8) {
                    Text("내 카드")
                        .font(.system(size: 12))
                        .foregroundColor(.white.opacity(0.7))

                    CachedCardImage(cardId: battle.playerCard.cardId)
                        .frame(width: 100, height: 140)
                        .cornerRadius(8)

                    Text("\(battle.playerCard.power)")
                        .font(.system(size: 20, weight: .bold))
                        .foregroundColor(.yellow)
                }
                .frame(maxWidth: .infinity)
                .padding()
                .background(Color.white.opacity(0.1))
                .cornerRadius(12)

                // VS 텍스트
                Text("VS")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundColor(.white.opacity(0.5))

                // AI 카드 (리빌 애니메이션)
                VStack(spacing: 8) {
                    Text("AI 카드")
                        .font(.system(size: 12))
                        .foregroundColor(.white.opacity(0.7))

                    ZStack {
                        // 뒷면
                        if !showAICard {
                            Rectangle()
                                .fill(
                                    LinearGradient(
                                        colors: [Color.purple, Color.blue],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    )
                                )
                                .frame(width: 100, height: 140)
                                .cornerRadius(8)
                                .overlay(
                                    Image(systemName: "questionmark")
                                        .font(.system(size: 30, weight: .bold))
                                        .foregroundColor(.white.opacity(0.5))
                                )
                                .rotation3DEffect(
                                    .degrees(isFlipping ? 90 : 0),
                                    axis: (x: 0, y: 1, z: 0)
                                )
                        }

                        // 앞면 (AI 카드)
                        if showAICard, let aiCard = battleService.battleResult?.aiCard {
                            CachedCardImage(cardId: aiCard.cardId)
                                .frame(width: 100, height: 140)
                                .cornerRadius(8)
                                .rotation3DEffect(
                                    .degrees(isFlipping ? -90 : 0),
                                    axis: (x: 0, y: 1, z: 0)
                                )
                        }
                    }

                    Text(showAICard && battleService.battleResult?.aiCard != nil ? "\(battleService.battleResult!.aiCard.power)" : "???")
                        .font(.system(size: 20, weight: .bold))
                        .foregroundColor(showAICard ? .cyan : .white.opacity(0.5))
                }
                .frame(maxWidth: .infinity)
                .padding()
                .background(Color.white.opacity(0.1))
                .cornerRadius(12)
            }

            // HIGH / LOW 버튼
            HStack(spacing: 16) {
                Button {
                    Task {
                        // ✅ 예측 시간 계산
                        let predictionTime = predictionStartTime.map { Date().timeIntervalSince($0) } ?? 0

                        // AI 카드 리빌 애니메이션
                        withAnimation(.easeInOut(duration: 0.3)) {
                            isFlipping = true
                        }

                        // API 호출
                        let result = await battleService.predict(battleId: battle.battleId, prediction: "higher")

                        if let battleResult = result {
                            // ✅ 배틀 결과 이벤트 로깅
                            await EventLogger.shared.logBattleResult(
                                battleId: battle.battleId,
                                prediction: "higher",
                                predictionTime: predictionTime,
                                playerPower: battle.playerCard.power,
                                result: battleResult
                            )

                            // 플립 중간 시점에서 카드 교체
                            try? await Task.sleep(nanoseconds: 150_000_000) // 0.15초
                            showAICard = true

                            // 플립 완료
                            withAnimation(.easeInOut(duration: 0.3)) {
                                isFlipping = false
                            }

                            // 카드 보여주고 2초 대기
                            try? await Task.sleep(nanoseconds: 2_000_000_000) // 2초

                            // 포인트 및 히스토리 업데이트
                            await pointsService.fetchUserPoints()
                            await battleService.fetchHistory()
                            showResult = true
                        }
                    }
                } label: {
                    VStack(spacing: 8) {
                        Image(systemName: "arrow.up.circle.fill")
                            .font(.system(size: 40))
                        Text("HIGH")
                            .font(.system(size: 18, weight: .bold))
                    }
                    .foregroundColor(.black)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 24)
                    .background(Color.green)
                    .cornerRadius(16)
                }
                .disabled(battleService.isLoading)

                Button {
                    Task {
                        // ✅ 예측 시간 계산
                        let predictionTime = predictionStartTime.map { Date().timeIntervalSince($0) } ?? 0

                        // AI 카드 리빌 애니메이션
                        withAnimation(.easeInOut(duration: 0.3)) {
                            isFlipping = true
                        }

                        // API 호출
                        let result = await battleService.predict(battleId: battle.battleId, prediction: "lower")

                        if let battleResult = result {
                            // ✅ 배틀 결과 이벤트 로깅
                            await EventLogger.shared.logBattleResult(
                                battleId: battle.battleId,
                                prediction: "lower",
                                predictionTime: predictionTime,
                                playerPower: battle.playerCard.power,
                                result: battleResult
                            )

                            // 플립 중간 시점에서 카드 교체
                            try? await Task.sleep(nanoseconds: 150_000_000) // 0.15초
                            showAICard = true

                            // 플립 완료
                            withAnimation(.easeInOut(duration: 0.3)) {
                                isFlipping = false
                            }

                            // 카드 보여주고 2초 대기
                            try? await Task.sleep(nanoseconds: 2_000_000_000) // 2초

                            // 포인트 및 히스토리 업데이트
                            await pointsService.fetchUserPoints()
                            await battleService.fetchHistory()
                            showResult = true
                        }
                    }
                } label: {
                    VStack(spacing: 8) {
                        Image(systemName: "arrow.down.circle.fill")
                            .font(.system(size: 40))
                        Text("LOW")
                            .font(.system(size: 18, weight: .bold))
                    }
                    .foregroundColor(.black)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 24)
                    .background(Color.red)
                    .cornerRadius(16)
                }
                .disabled(battleService.isLoading)
            }
        }
    }

    // MARK: - Helper Functions

    func getMultiplier(_ difficulty: String) -> Double {
        switch difficulty {
        case "easy": return 1.6
        case "normal": return 1.86
        case "hard": return 1.90
        default: return 1.0
        }
    }

    func buildResultMessage(result: BattleResult) -> String {
        if result.result == "win" {
            // 승리 시 보너스 정보 포함
            if let bonusDetails = result.bonusDetails {
                var messageText = "🎉 승리!\n\n총 보상: \(bonusDetails.totalReward)P"

                // 연승 메시지
                if let streakMsg = bonusDetails.streakMessage {
                    messageText += "\n\n\(streakMsg)"
                }

                // 활성 보너스
                if !bonusDetails.messages.isEmpty {
                    let bonusText = bonusDetails.messages.joined(separator: "\n")
                    messageText += "\n\n[\(bonusText)]"
                }

                return messageText
            } else {
                return "🎉 승리!\n\n보상: +\(result.reward ?? 0)P"
            }
        } else {
            return "😢 패배...\n\n손실: -\(result.lost ?? 0)P"
        }
    }
}

// MARK: - Card Selector View

struct CardSelectorView: View {
    @Environment(\.dismiss) var dismiss
    @ObservedObject private var cardPackService = CardPackService.shared
    @Binding var selectedCard: UserCard?

    // 카드를 종류별로 그룹화 (cardId 기준, 같은 선수의 다른 레어리티는 별도)
    var groupedCards: [(card: UserCard, count: Int)] {
        let cards = cardPackService.userCollection?.cards ?? []
        var cardGroups: [String: (card: UserCard, count: Int)] = [:]

        for card in cards {
            if let existing = cardGroups[card.cardId] {
                cardGroups[card.cardId] = (card: existing.card, count: existing.count + card.quantity)
            } else {
                cardGroups[card.cardId] = (card: card, count: card.quantity)
            }
        }

        return cardGroups.map { $0.value }.sorted(by: { first, second in
            if first.card.name == second.card.name {
                let rarity1 = getRarity(from: first.card.cardId)
                let rarity2 = getRarity(from: second.card.cardId)
                return rarityOrder(rarity1) < rarityOrder(rarity2)
            }
            return first.card.name < second.card.name
        })
    }

    // cardId에서 레어리티 추출 (cardId 형식: 0102S1 -> S)
    func getRarity(from cardId: String) -> String {
        let rarityChar = String(cardId.dropFirst(4).prefix(1))
        switch rarityChar {
        case "B": return "BRONZE"
        case "S": return "SILVER"
        case "G": return "GOLD"
        case "P": return "PLATINUM"
        default: return ""
        }
    }

    // 레어리티 순서 (PLATINUM > GOLD > SILVER > BRONZE)
    func rarityOrder(_ rarity: String) -> Int {
        switch rarity.uppercased() {
        case "PLATINUM": return 0
        case "GOLD": return 1
        case "SILVER": return 2
        case "BRONZE": return 3
        default: return 4
        }
    }

    var body: some View {
        NavigationView {
            ZStack {
                Color.black.ignoresSafeArea()

                if groupedCards.isEmpty {
                    // 카드가 없을 때
                    VStack(spacing: 24) {
                        Spacer()

                        Image(systemName: "sparkles")
                            .font(.system(size: 60))
                            .foregroundColor(.yellow.opacity(0.7))

                        VStack(spacing: 12) {
                            Text("보유한 카드가 없습니다")
                                .font(.system(size: 20, weight: .bold))
                                .foregroundColor(.white)

                            Text("카드팩을 획득하는 방법")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundColor(.white.opacity(0.8))
                                .padding(.top, 8)
                        }

                        VStack(alignment: .leading, spacing: 16) {
                            HStack(spacing: 12) {
                                Image(systemName: "calendar.badge.checkmark")
                                    .font(.system(size: 20))
                                    .foregroundColor(.cyan)
                                    .frame(width: 30)

                                VStack(alignment: .leading, spacing: 2) {
                                    Text("매일 출석 체크")
                                        .font(.system(size: 14, weight: .semibold))
                                        .foregroundColor(.white)
                                    Text("포인트와 티켓 획득")
                                        .font(.system(size: 12))
                                        .foregroundColor(.white.opacity(0.6))
                                }
                            }

                            HStack(spacing: 12) {
                                Image(systemName: "bubble.left.and.bubble.right")
                                    .font(.system(size: 20))
                                    .foregroundColor(.green)
                                    .frame(width: 30)

                                VStack(alignment: .leading, spacing: 2) {
                                    Text("커뮤니티 활동")
                                        .font(.system(size: 14, weight: .semibold))
                                        .foregroundColor(.white)
                                    Text("게시글 작성 및 댓글로 포인트 획득")
                                        .font(.system(size: 12))
                                        .foregroundColor(.white.opacity(0.6))
                                }
                            }

                            HStack(spacing: 12) {
                                Image(systemName: "ticket")
                                    .font(.system(size: 20))
                                    .foregroundColor(.orange)
                                    .frame(width: 30)

                                VStack(alignment: .leading, spacing: 2) {
                                    Text("티켓 사용")
                                        .font(.system(size: 14, weight: .semibold))
                                        .foregroundColor(.white)
                                    Text("무료 카드팩 오픈")
                                        .font(.system(size: 12))
                                        .foregroundColor(.white.opacity(0.6))
                                }
                            }
                        }
                        .padding(.horizontal, 24)
                        .padding(.vertical, 20)
                        .background(Color.white.opacity(0.05))
                        .cornerRadius(12)
                        .padding(.horizontal, 24)

                        Button {
                            dismiss()
                        } label: {
                            Text("확인")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundColor(.black)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 16)
                                .background(Color.yellow)
                                .cornerRadius(12)
                        }
                        .padding(.horizontal, 40)

                        Spacer()
                    }
                } else {
                    // 카드가 있을 때
                    ScrollView {
                        LazyVGrid(columns: [
                            GridItem(.flexible()),
                            GridItem(.flexible()),
                            GridItem(.flexible())
                        ], spacing: 16) {
                            ForEach(groupedCards, id: \.card.cardId) { item in
                                Button {
                                    selectedCard = item.card
                                    dismiss()
                                } label: {
                                    VStack(spacing: 8) {
                                        CachedCardImage(cardId: item.card.cardId)
                                            .frame(height: 140)
                                            .cornerRadius(8)

                                        VStack(spacing: 2) {
                                            Text(item.card.name)
                                                .font(.system(size: 12, weight: .medium))
                                                .foregroundColor(.white)
                                                .lineLimit(1)

                                            HStack(spacing: 4) {
                                                // 레어리티 풀네임 표시
                                                let rarity = getRarity(from: item.card.cardId)
                                                Text(rarity)
                                                    .font(.system(size: 9, weight: .bold))
                                                    .foregroundColor(rarityColor(rarity))

                                                // 갯수 표시
                                                Text("x\(item.count)")
                                                    .font(.system(size: 9))
                                                    .foregroundColor(.white.opacity(0.6))
                                            }
                                        }
                                    }
                                }
                            }
                        }
                        .padding()
                    }
                }
            }
            .navigationTitle("카드 선택")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("닫기") {
                        dismiss()
                    }
                    .foregroundColor(.white)
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    // 레어리티별 색상 (컬렉션과 동일)
    func rarityColor(_ rarity: String) -> Color {
        switch rarity.uppercased() {
        case "PLATINUM":
            return Color(red: 0.7, green: 0.9, blue: 1.0)
        case "GOLD":
            return Color(red: 1.0, green: 0.84, blue: 0.0)
        case "SILVER":
            return Color(red: 0.75, green: 0.75, blue: 0.75)
        case "BRONZE":
            return Color(red: 0.8, green: 0.5, blue: 0.2)
        default:
            return Color.white
        }
    }
}

// MARK: - Cached Card Image


#Preview {
    NavigationView {
        BattleView()
    }
}
