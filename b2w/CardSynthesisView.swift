import SwiftUI

struct CardSynthesisView: View {
    @ObservedObject private var synthesisService = CardSynthesisService.shared
    @ObservedObject private var cardPackService = CardPackService.shared
    @ObservedObject private var pointsService = PointsService.shared
    @Environment(\.presentationMode) var presentationMode

    @State private var selectedPlayer: String?
    @State private var selectedRarity: String = "BRONZE"  // 🔧 서버 형식에 맞춤
    @State private var synthesisCheckData: SynthesisCheckData?
    @State private var showSynthesisAnimation = false
    @State private var synthesisResult: SynthesisResult?
    @State private var showResultAlert = false
    @State private var showVideoAnimation = false
    @State private var selectedSynthesisType: String = "normal"  // "normal" or "random"
    @State private var showProbabilityView = false
    @State private var probabilityData: RandomProbabilityData?

    // 합성 결과 화면 표시용 상태 - 옵셔널 튜플로 관리
    @State private var synthesisResultData: (videoUrl: String, specialVideoUrl: String?, bonusPoints: Int?, cardId: String, rarity: String, starRating: Int?)?
    @StateObject private var synthesisPlayerViewModel = PlayerViewModel() // 합성 결과용 전용 PlayerViewModel

    let rarityOptions = ["BRONZE", "SILVER", "GOLD"]  // 🔧 서버 형식에 맞춤

    // 레어리티 형식 정규화 (BRONZE ↔ B, SILVER ↔ S, GOLD ↔ G, PLATINUM ↔ P)
    func normalizeRarity(_ rarity: String?) -> String {
        guard let rarity = rarity else { return "" }
        let upper = rarity.uppercased()
        switch upper {
        case "BRONZE", "B": return "BRONZE"
        case "SILVER", "S": return "SILVER"
        case "GOLD", "G": return "GOLD"
        case "PLATINUM", "P": return "PLATINUM"
        default: return upper
        }
    }

    // 선수별로 그룹핑 (레어리티별)
    var groupedCards: [String: [UserCard]] {
        var groups: [String: [UserCard]] = [:]

        guard let cards = cardPackService.userCollection?.cards else {
            return groups
        }

        for card in cards {
            // 🔧 cardId는 이미 레어리티가 제외된 순수 ID (예: "010101", "01012")
            let playerId = card.cardId

            if groups[playerId] == nil {
                groups[playerId] = []
            }
            groups[playerId]?.append(card)
        }

        return groups
    }

    // 합성 가능한 선수 필터링 (선택된 레어리티의 카드를 3장 이상 보유)
    var availablePlayers: [String] {
        let rules = synthesisService.getSynthesisRules(sourceRarity: selectedRarity)
        let minCount = rules?.requiredCount ?? 3

        let normalizedSelectedRarity = normalizeRarity(selectedRarity)

        let available = groupedCards.compactMap { playerId, cards in
            let totalCount = cards.filter { card in
                let cardRarityNormalized = normalizeRarity(card.rarity)
                // 🔧 레어리티 형식 정규화하여 비교 (BRONZE ↔ B 등)
                return cardRarityNormalized == normalizedSelectedRarity
            }.reduce(0) { $0 + $1.quantity }

            return totalCount >= minCount ? playerId : nil
        }.sorted()

        return available
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                // 헤더
                headerSection

                // 레어리티 선택
                raritySelectionSection

                // 합성 타입 선택
                synthesisTypeSelectionSection

                // 선수 카드 선택
                playerSelectionSection

                // 합성 정보 (선수 선택 후)
                if let checkData = synthesisCheckData {
                    synthesisInfoSection(checkData: checkData)
                }

                // 랜덤 합성 힌트
                if selectedSynthesisType == "random", selectedPlayer != nil {
                    randomSynthesisHintSection
                }

                // 합성 버튼
                synthesisButtonSection

                // 하단 여백 (탭바에 가려지지 않도록)
                Spacer()
                    .frame(height: 80)
            }
            .padding()
        }
        .background(Color.black.ignoresSafeArea())
        .navigationTitle("카드 합성")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbarBackground(Color.black, for: .navigationBar)
        .tint(.white)
        .fullScreenCover(isPresented: $showVideoAnimation) {
            if let playerId = selectedPlayer,
               let checkData = synthesisCheckData {
                // 🔧 cardId는 playerId를 그대로 사용 (이미 레어리티 제외된 순수 ID)
                let imageURL = APIConfig.cardImageURL(cardId: playerId)

                SynthesisAnimationVideoView(
                    cardImageURL: imageURL,
                    requiredCount: checkData.requiredCount
                ) {
                    // 비디오 재생 완료 후
                    showVideoAnimation = false

                    // 효과음 재생 및 토스트 표시
                    if let result = synthesisResult {
                        if result.synthesisSuccess {
                            // 잭팟 체크
                            if result.wasJackpot == true {
                                AudioManager.shared.playAchievementSound()
                                // 잭팟 특별 토스트
                                ToastManager.shared.showInfo("🎉 대박! 재료 선수가 나왔어요!")
                            } else {
                                AudioManager.shared.playAchievementSound()
                            }

                            // 합성 성공 시 카드 토스트 표시
                            ToastManager.shared.showCards(1)
                            // 보너스 포인트 토스트 표시
                            if let bonusPoints = result.bonusPoints, bonusPoints > 0 {
                                ToastManager.shared.showPoints(bonusPoints)
                            }

                            // 결과 데이터 저장 및 결과 화면 표시
                            if let resultCard = result.resultCard {
                                synthesisResultData = (
                                    videoUrl: resultCard.videoUrl,
                                    specialVideoUrl: resultCard.specialVideoUrl,
                                    bonusPoints: result.bonusPoints,
                                    cardId: resultCard.cardId,
                                    rarity: resultCard.rarity,
                                    starRating: resultCard.starRating
                                )
                            }
                        } else {
                            AudioManager.shared.playFailedSound()
                            // 위로 포인트 토스트 표시
                            if let consolationPoints = result.consolationPoints, consolationPoints > 0 {
                                ToastManager.shared.showPoints(consolationPoints)
                            }

                            // 실패 시 결과 알림 표시
                            showResultAlert = true
                        }
                    }
                }
            }
        }

        .fullScreenCover(isPresented: Binding(
            get: { synthesisResultData != nil },
            set: { if !$0 { synthesisResultData = nil } }
        ), onDismiss: {
            // 결과 화면 닫힌 후 상태 초기화 및 새로고침
            selectedPlayer = nil
            synthesisCheckData = nil
            synthesisResult = nil
            synthesisResultData = nil
            synthesisPlayerViewModel.cleanup()

            Task {
                await cardPackService.fetchCollection()
                await cardPackService.fetchRarityStats()
            }
        }) {
            if let data = synthesisResultData {
                // CardInstance 생성 (starRating 포함)
                let cardInstance = CardInstance(
                    instanceId: UUID().uuidString,
                    cardId: data.cardId,
                    rarity: data.rarity,
                    obtainedAt: ISO8601DateFormatter().string(from: Date()),
                    starRating: data.starRating ?? 0
                )

                CardDetailView(
                    videoURL: data.videoUrl,
                    specialVideoUrl: data.specialVideoUrl,
                    cardInstances: [cardInstance],
                    bonusPoints: data.bonusPoints,
                    externalPlayerViewModel: synthesisPlayerViewModel // PlayerViewModel 주입
                )
            }
        }
        .onAppear {
            // 페이지 진입 시 포인트 및 컬렉션 데이터 로드
            Task {
                await pointsService.fetchUserPoints()
                await cardPackService.fetchCollection()
                await cardPackService.fetchRarityStats()
            }
        }
        .alert("합성 실패", isPresented: $showResultAlert) {
            Button("확인") {
                selectedPlayer = nil
                synthesisCheckData = nil
                synthesisResult = nil

                // 컬렉션 새로고침
                Task {
                    await cardPackService.fetchCollection()
                    await cardPackService.fetchRarityStats()
                }
            }
        } message: {
            if let result = synthesisResult {
                Text("😢 합성 실패...\n\n재료 1장 반환\n위로 포인트: +\(result.consolationPoints ?? 0)P\n\n포기하지 마세요!")
            }
        }
    }

    // MARK: - Header Section

    var headerSection: some View {
        VStack(spacing: 12) {
            Text("높은 등급일수록 합성 성공 가능성이 높아집니다")
                .font(.system(size: 14))
                .foregroundColor(.white.opacity(0.7))
                .multilineTextAlignment(.center)

            HStack(spacing: 16) {
                VStack(spacing: 4) {
                    Text("보유 포인트")
                        .font(.system(size: 12))
                        .foregroundColor(.white.opacity(0.6))
                    Text("\(pointsService.userPoints?.totalPoints ?? 0)P")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundColor(.yellow)
                }

                Divider()
                    .frame(height: 30)
                    .background(Color.white.opacity(0.3))

                VStack(spacing: 4) {
                    Text("보유 카드")
                        .font(.system(size: 12))
                        .foregroundColor(.white.opacity(0.6))
                    Text("\(cardPackService.userCollection?.totalCards ?? 0)장")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundColor(.white)
                }
            }
            .padding()
            .background(Color.white.opacity(0.1))
            .cornerRadius(12)
        }
    }

    // MARK: - Synthesis Type Selection Section

    var synthesisTypeSelectionSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("합성 방식 선택")
                .font(.system(size: 16, weight: .semibold))
                .foregroundColor(.white)

            HStack(spacing: 12) {
                synthesisTypeButton(type: "normal", title: "일반 합성", subtitle: "동일 선수")
                synthesisTypeButton(type: "random", title: "랜덤 합성", subtitle: "할인 + 랜덤")
            }
        }
    }

    func synthesisTypeButton(type: String, title: String, subtitle: String) -> some View {
        let isSelected = selectedSynthesisType == type

        return Button {
            selectedSynthesisType = type
            selectedPlayer = nil
            synthesisCheckData = nil
            probabilityData = nil
        } label: {
            VStack(spacing: 8) {
                HStack {
                    Image(systemName: type == "normal" ? "arrow.up.circle.fill" : "shuffle.circle.fill")
                        .font(.system(size: 24))
                        .foregroundColor(isSelected ? .yellow : .white.opacity(0.6))

                    VStack(alignment: .leading, spacing: 2) {
                        Text(title)
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(isSelected ? .white : .white.opacity(0.7))

                        Text(subtitle)
                            .font(.system(size: 11))
                            .foregroundColor(isSelected ? .yellow.opacity(0.8) : .white.opacity(0.5))
                    }

                    Spacer()
                }
                .padding()
                .background(isSelected ? Color.yellow.opacity(0.15) : Color.white.opacity(0.05))
                .cornerRadius(12)
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(isSelected ? Color.yellow : Color.clear, lineWidth: 2)
                )

            }
        }
    }

    // MARK: - Rarity Selection Section

    var raritySelectionSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("합성할 카드 등급 선택")
                .font(.system(size: 16, weight: .semibold))
                .foregroundColor(.white)

            HStack(spacing: 12) {
                ForEach(rarityOptions, id: \.self) { rarity in
                    rarityButton(rarity: rarity)
                }
            }
        }
    }

    func rarityButton(rarity: String) -> some View {
        let isSelected = selectedRarity == rarity
        let color = Color.rarity(rarity)

        return Button {
            selectedRarity = rarity
            selectedPlayer = nil
            synthesisCheckData = nil
        } label: {
            VStack(spacing: 6) {
                Circle()
                    .fill(color)
                    .frame(width: 32, height: 32)
                    .overlay(
                        Circle()
                            .stroke(isSelected ? Color.white : Color.clear, lineWidth: 2)
                    )

                Text(synthesisService.rarityDisplayName(rarity))
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(isSelected ? .white : .white.opacity(0.6))
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .background(isSelected ? color.opacity(0.2) : Color.white.opacity(0.05))
            .cornerRadius(10)
        }
    }

    // MARK: - Player Selection Section

    var playerSelectionSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("선수 선택")
                .font(.system(size: 16, weight: .semibold))
                .foregroundColor(.white)

            if availablePlayers.isEmpty {
                Text("합성 가능한 카드가 없습니다")
                    .font(.system(size: 14))
                    .foregroundColor(.white.opacity(0.5))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 40)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 12) {
                        ForEach(availablePlayers, id: \.self) { playerId in
                            playerCardButton(playerId: playerId)
                        }
                    }
                    .padding(.leading, 16)
                    .padding(.trailing, 60)  // 마지막 카드가 일부만 보이도록
                }
            }
        }
    }

    func playerCardButton(playerId: String) -> some View {
        let isSelected = selectedPlayer == playerId
        // 🔧 cardId는 playerId를 그대로 사용 (이미 레어리티 제외된 순수 ID)
        let imageURL = APIConfig.cardImageURL(cardId: playerId)

        let cards = groupedCards[playerId] ?? []
        let totalCount = cards.filter { card in
            // 🔧 레어리티 형식 정규화하여 비교 (BRONZE ↔ B 등)
            return normalizeRarity(card.rarity) == normalizeRarity(selectedRarity)
        }.reduce(0) { $0 + $1.quantity }

        return Button {
            selectedPlayer = playerId
            synthesisCheckData = nil  // 이전 데이터 즉시 초기화 (렉 방지)

            // 합성 가능 여부 확인
            Task {
                synthesisCheckData = await synthesisService.checkSynthesis(playerId: playerId, rarity: selectedRarity, synthesisType: selectedSynthesisType)
            }
        } label: {
            VStack(spacing: 8) {
                // 캐시된 이미지 사용
                Group {
                    if let localURL = AssetManager.shared.getLocalCardImageURL(cardId: playerId),
                       let imageData = try? Data(contentsOf: localURL),
                       let uiImage = UIImage(data: imageData) {
                        Image(uiImage: uiImage)
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                    } else {
                        AsyncImage(url: URL(string: imageURL)) { image in
                            image
                                .resizable()
                                .aspectRatio(contentMode: .fit)
                        } placeholder: {
                            Rectangle()
                                .fill(Color.white.opacity(0.1))
                                .overlay(
                                    ProgressView()
                                        .tint(.white)
                                )
                        }
                    }
                }
                .frame(width: 100, height: 140)
                .cornerRadius(8)
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(isSelected ? Color.yellow : Color.clear, lineWidth: 3)
                )

                Text("\(totalCount)장")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(.white.opacity(0.8))
            }
            .padding(8)
            .background(isSelected ? Color.yellow.opacity(0.1) : Color.white.opacity(0.05))
            .cornerRadius(12)
        }
    }

    // MARK: - Synthesis Info Section

    func synthesisInfoSection(checkData: SynthesisCheckData) -> some View {
        // baseSuccessRate를 기준으로 난이도 계산 (보정 전 기본 성공률)
        let baseRate = checkData.baseSuccessRate
        let totalRate = checkData.successRate

        // 난이도는 기본 성공률로 계산
        let (rateDisplay, rateColor) = successRateDisplay(for: baseRate)
        let isRandom = selectedSynthesisType == "random"

        return VStack(spacing: 12) {
            Text("합성 정보")
                .font(.system(size: 16, weight: .semibold))
                .foregroundColor(.white)

            VStack(spacing: 8) {
                infoRow(label: "재료 카드", value: "\(checkData.currentCount)장 보유")
                infoRow(label: "필요 수량", value: "\(checkData.requiredCount)장")

                // 랜덤 합성 할인 표시
                if isRandom, let discount = checkData.costDiscount, discount > 0 {
                    infoRow(label: "할인 혜택", value: "재료 -1장, 포인트 -\(discount)%", valueColor: .green)
                }

                // 보정이 있으면 "기본 XX% + 보정 YY%" 형식으로 표시
                if checkData.failureCompensation > 0 {
                    infoRow(label: "성공 확률", value: rateDisplay, valueColor: rateColor)
                    infoRow(label: "실제 확률", value: "\(checkData.baseSuccessRate)% + 보정 \(checkData.failureCompensation)% = \(totalRate)%", valueColor: .green)
                } else {
                    infoRow(label: "성공 확률", value: rateDisplay, valueColor: rateColor)
                }
                infoRow(label: "소모 비용", value: "\(checkData.cost)P")
                infoRow(label: "목표 등급", value: synthesisService.rarityDisplayName(checkData.targetRarity), valueColor: Color.rarity(checkData.targetRarity))
            }
            .padding()
            .background(Color.white.opacity(0.1))
            .cornerRadius(12)

            if !checkData.canSynthesize {
                Text(checkData.currentPoints < checkData.cost ? "포인트가 부족합니다" : "카드가 부족합니다")
                    .font(.system(size: 13))
                    .foregroundColor(.red)
            }
        }
    }

    // 성공 확률을 증감률로 변환하는 헬퍼 함수
    func successRateDisplay(for rate: Int) -> (String, Color) {
        if rate >= 60 {
            return ("매우 높음 (+50%)", .green)
        } else if rate >= 40 {
            return ("보통 (±0%)", .yellow)
        } else if rate >= 25 {
            return ("낮음 (-30%)", .orange)
        } else {
            return ("매우 낮음 (-50%)", .red)
        }
    }

    func infoRow(label: String, value: String, valueColor: Color = .white) -> some View {
        HStack {
            Text(label)
                .font(.system(size: 14))
                .foregroundColor(.white.opacity(0.7))
            Spacer()
            Text(value)
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(valueColor)
        }
    }

    // MARK: - Random Synthesis Hint Section

    var randomSynthesisHintSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: "shuffle")
                    .font(.system(size: 16))
                    .foregroundColor(.yellow)
                Text("🎲 랜덤 합성")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(.white)
            }

            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 14))
                        .foregroundColor(.green)
                    Text("모든 포지션의 선수 중 랜덤 선택")
                        .font(.system(size: 13))
                        .foregroundColor(.white.opacity(0.8))
                }

                HStack(spacing: 8) {
                    Image(systemName: "star.fill")
                        .font(.system(size: 14))
                        .foregroundColor(.yellow)
                    Text("재료 선수가 나올 확률 UP!")
                        .font(.system(size: 13))
                        .foregroundColor(.white.opacity(0.8))
                }
            }
        }
        .padding()
        .background(Color.white.opacity(0.05))
        .cornerRadius(12)
    }

    // MARK: - Probability Display Section

    func probabilityDisplaySection(data: RandomProbabilityData) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("🎲 랜덤 합성 확률")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(.white)

                Spacer()

                Text("모든 포지션")
                    .font(.system(size: 12))
                    .foregroundColor(.yellow.opacity(0.8))
            }

            VStack(spacing: 8) {
                ForEach(data.players.prefix(3)) { player in
                    probabilityPlayerRow(player: player)
                }

                if data.players.count > 3 {
                    Button {
                        showProbabilityView = true
                    } label: {
                        HStack {
                            Text("전체 확률 보기 (\(data.totalPlayers)명)")
                                .font(.system(size: 13))
                                .foregroundColor(.yellow)

                            Spacer()

                            Image(systemName: "chevron.right")
                                .font(.system(size: 12))
                                .foregroundColor(.yellow)
                        }
                        .padding()
                        .background(Color.yellow.opacity(0.1))
                        .cornerRadius(10)
                    }
                }
            }
            .padding()
            .background(Color.white.opacity(0.05))
            .cornerRadius(12)

            // 힌트
            if !data.hints.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(data.hints, id: \.self) { hint in
                        HStack(spacing: 6) {
                            Image(systemName: "info.circle")
                                .font(.system(size: 12))
                                .foregroundColor(.blue)

                            Text(hint)
                                .font(.system(size: 12))
                                .foregroundColor(.white.opacity(0.7))
                        }
                    }
                }
            }
        }
        .sheet(isPresented: $showProbabilityView) {
            if let probability = probabilityData {
                ProbabilityDetailView(data: probability)
            }
        }
    }

    func probabilityPlayerRow(player: ProbabilityPlayer) -> some View {
        HStack(spacing: 12) {
            // 선수명 + 포지션
            HStack(spacing: 6) {
                if player.baseMaterial {
                    Image(systemName: "star.fill")
                        .font(.system(size: 12))
                        .foregroundColor(.yellow)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(player.playerName)
                        .font(.system(size: 13, weight: player.baseMaterial ? .semibold : .regular))
                        .foregroundColor(player.baseMaterial ? .yellow : .white)

                    Text(player.position)
                        .font(.system(size: 10))
                        .foregroundColor(.white.opacity(0.5))
                }

                if let count = player.playerCount {
                    Text("(\(count)명)")
                        .font(.system(size: 11))
                        .foregroundColor(.white.opacity(0.5))
                }
            }

            Spacer()

            // 확률 프로그레스 바
            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    Rectangle()
                        .fill(Color.white.opacity(0.1))

                    Rectangle()
                        .fill(tierColor(player.displayProbability.tier))
                        .frame(width: geometry.size.width * CGFloat(player.displayProbability.visualRatio))
                }
            }
            .frame(width: 60, height: 8)
            .cornerRadius(4)

            // 확률 범위
            VStack(alignment: .trailing, spacing: 2) {
                Text("\(player.displayProbability.min)~\(player.displayProbability.max)%")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(.white)

                Text(player.displayProbability.label)
                    .font(.system(size: 9))
                    .foregroundColor(tierColor(player.displayProbability.tier))
            }
        }
        .padding(.vertical, 6)
    }

    func tierColor(_ tier: String) -> Color {
        switch tier {
        case "S": return .orange
        case "A": return .blue
        case "B": return .gray
        case "C": return .gray.opacity(0.6)
        default: return .white
        }
    }

    // MARK: - Synthesis Button Section

    var synthesisButtonSection: some View {
        Button {
            guard let playerId = selectedPlayer,
                  let checkData = synthesisCheckData,
                  checkData.canSynthesize else {
                return
            }

            // 합성 실행
            Task {
                showSynthesisAnimation = true

                let result = await synthesisService.executeSynthesis(
                    playerId: playerId,
                    sourceRarity: selectedRarity,
                    count: checkData.requiredCount,
                    synthesisType: selectedSynthesisType
                )

                showSynthesisAnimation = false

                if let result = result {
                    synthesisResult = result

                    // 🎯 합성 성공 시 결과 카드의 영상을 미리 프리로드 (번개 애니메이션 3초 동안)
                    if result.synthesisSuccess, let resultCard = result.resultCard {
                        // 특별 영상이 있으면 특별 영상, 없으면 일반 영상
                        let videoUrlToPreload = resultCard.specialVideoUrl ?? resultCard.videoUrl
                        VideoPreloadManager.shared.preloadVideo(url: videoUrlToPreload)
                        print("🎬 [합성] 결과 카드 영상 프리로드 시작: \(videoUrlToPreload)")
                    }

                    // 비디오 애니메이션 표시
                    showVideoAnimation = true
                }
            }
        } label: {
            HStack {
                if showSynthesisAnimation {
                    ProgressView()
                        .progressViewStyle(CircularProgressViewStyle(tint: .black))
                } else {
                    Image(systemName: "sparkles")
                    Text("합성하기")
                        .font(.system(size: 16, weight: .bold))
                }
            }
            .foregroundColor(.black)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(
                synthesisCheckData?.canSynthesize == true && selectedPlayer != nil
                    ? Color.yellow
                    : Color.white.opacity(0.3)
            )
            .cornerRadius(12)
        }
        .disabled(synthesisCheckData?.canSynthesize != true || selectedPlayer == nil || showSynthesisAnimation)
    }
}

// MARK: - Probability Detail View

struct ProbabilityDetailView: View {
    let data: RandomProbabilityData
    @Environment(\.dismiss) var dismiss

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 16) {
                    // 헤더
                    VStack(spacing: 8) {
                        Text("랜덤 합성 확률")
                            .font(.system(size: 20, weight: .bold))
                            .foregroundColor(.white)

                        HStack(spacing: 16) {
                            Label(data.rarity, systemImage: "square.stack.3d.up.fill")
                            Label("모든 포지션", systemImage: "shuffle")
                            Label("\(data.totalPlayers)명", systemImage: "person.3.fill")
                        }
                        .font(.system(size: 13))
                        .foregroundColor(.white.opacity(0.7))
                    }
                    .padding()

                    // 선수 목록
                    VStack(spacing: 8) {
                        ForEach(data.players) { player in
                            probabilityDetailRow(player: player)
                        }
                    }
                    .padding()

                    // 힌트
                    if !data.hints.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("안내")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundColor(.white)

                            ForEach(data.hints, id: \.self) { hint in
                                HStack(spacing: 8) {
                                    Image(systemName: "info.circle.fill")
                                        .font(.system(size: 14))
                                        .foregroundColor(.blue)

                                    Text(hint)
                                        .font(.system(size: 13))
                                        .foregroundColor(.white.opacity(0.8))
                                }
                            }
                        }
                        .padding()
                        .background(Color.white.opacity(0.05))
                        .cornerRadius(12)
                        .padding(.horizontal)
                    }
                }
                .padding(.vertical)
            }
            .background(Color.black.ignoresSafeArea())
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("닫기") {
                        dismiss()
                    }
                    .foregroundColor(.yellow)
                }
            }
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbarBackground(Color.black, for: .navigationBar)
            .toolbarColorScheme(.dark, for: .navigationBar)
        }
    }

    func probabilityDetailRow(player: ProbabilityPlayer) -> some View {
        HStack(spacing: 12) {
            // 선수 정보
            HStack(spacing: 8) {
                if player.baseMaterial {
                    Image(systemName: "star.fill")
                        .font(.system(size: 14))
                        .foregroundColor(.yellow)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(player.playerName)
                        .font(.system(size: 14, weight: player.baseMaterial ? .semibold : .regular))
                        .foregroundColor(player.baseMaterial ? .yellow : .white)

                    HStack(spacing: 8) {
                        Text(player.position)
                            .font(.system(size: 11))
                            .foregroundColor(.white.opacity(0.5))

                        if let count = player.playerCount {
                            Text("(\(count)명 포함)")
                                .font(.system(size: 11))
                                .foregroundColor(.white.opacity(0.5))
                        }
                    }
                }
            }

            Spacer()

            // 확률 정보
            VStack(alignment: .trailing, spacing: 4) {
                Text("\(player.displayProbability.min)~\(player.displayProbability.max)%")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(.white)

                HStack(spacing: 4) {
                    Circle()
                        .fill(tierColor(player.displayProbability.tier))
                        .frame(width: 8, height: 8)

                    Text(player.displayProbability.label)
                        .font(.system(size: 11))
                        .foregroundColor(tierColor(player.displayProbability.tier))
                }
            }
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 12)
        .background(player.baseMaterial ? Color.yellow.opacity(0.1) : Color.white.opacity(0.03))
        .cornerRadius(10)
    }

    func tierColor(_ tier: String) -> Color {
        switch tier {
        case "S": return .orange
        case "A": return .blue
        case "B": return .gray
        case "C": return .gray.opacity(0.6)
        default: return .white
        }
    }
}

#Preview {
    NavigationView {
        CardSynthesisView()
            .preferredColorScheme(.dark)
    }
}
