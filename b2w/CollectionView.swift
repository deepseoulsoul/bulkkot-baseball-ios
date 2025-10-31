import SwiftUI
import AVFoundation

class ImageCache {
    static let shared = ImageCache()
    private var cache = NSCache<NSString, UIImage>()

    func get(_ key: String) -> UIImage? {
        return cache.object(forKey: key as NSString)
    }

    func set(_ key: String, image: UIImage) {
        cache.setObject(image, forKey: key as NSString)
    }

    func clearAll() {
        cache.removeAllObjects()
    }
}

// MARK: - Position Category for Sorting

enum PositionCategory: Int, Comparable {
    case manager = 0         // 감독
    case pitcher = 1         // 투수
    case fielder = 2         // 야수
    case coach = 3           // 코치
    case trainer = 4         // 트레이너
    case generalManager = 5  // 단장
    case announcer = 6       // 중계진
    case mascot = 7          // 마스코트
    case special = 8         // 스페셜 에디션

    static func < (lhs: PositionCategory, rhs: PositionCategory) -> Bool {
        lhs.rawValue < rhs.rawValue
    }

    static func from(position: String) -> PositionCategory {
        let pos = position.uppercased().trimmingCharacters(in: .whitespaces)

        // Special Edition 체크 (포지션에 "SPECIAL EDITION BY" 포함)
        if pos.contains("SPECIAL EDITION BY") {
            return .special
        }

        switch pos {
        case "MGR", "감독", "매니저", "MANAGER":
            return .manager
        case "P", "SP", "RP", "CL", "투수", "PITCHER":
            return .pitcher
        case "C", "1B", "2B", "3B", "SS", "LF", "CF", "RF", "DH", "OF", "IF",
             "포수", "내야수", "외야수", "야수", "지명타자", "CATCHER", "INFIELDER", "OUTFIELDER", "FIELDER":
            return .fielder
        case "COACH", "코치", "수석코치", "HEAD COACH":
            return .coach
        case "TRAINER", "트레이너":
            return .trainer
        case "GM", "단장", "GENERAL MANAGER":
            return .generalManager
        case "ANN", "ANNOUNCER", "중계진", "해설위원", "아나운서":
            return .announcer
        case "MASCOT", "마스코트":
            return .mascot
        case "SPECIAL", "스페셜":
            return .special
        default:
            return .special
        }
    }
}

// MARK: - String Extension for Korean/English Sorting

extension String {
    /// 영문/한글 혼재 정렬: 영문 → 한글 (가나다)
    func compareKoreanEnglish(_ other: String) -> ComparisonResult {
        // 1. 영문으로 시작하는지 확인
        let selfIsEnglish = self.first?.isASCII == true && self.first?.isLetter == true
        let otherIsEnglish = other.first?.isASCII == true && other.first?.isLetter == true

        // 2. 영문이 먼저
        if selfIsEnglish && !otherIsEnglish {
            return .orderedAscending  // self가 앞
        } else if !selfIsEnglish && otherIsEnglish {
            return .orderedDescending  // other가 앞
        }

        // 3. 같은 종류면 일반 문자열 비교 (localized)
        return self.localizedStandardCompare(other)
    }
}

// MARK: - View Mode

enum CollectionViewMode: String, CaseIterable {
    case byCollection = "컬렉션별"
    case byRarity = "레어리티별"
}

struct CollectionView: View {
    @Binding var selectedTab: Int
    var highlightedCardURL: String? = nil
    @ObservedObject private var assetManager = AssetManager.shared
    @ObservedObject private var cardPackService = CardPackService.shared
    @ObservedObject private var authManager = GoogleSignInManager.shared
    @State private var showSynthesisView = false
    @State private var showLoginAlert = false
    @State private var viewMode: CollectionViewMode = .byCollection
    @State private var isViewActive = false // 뷰가 활성화되었는지 추적
    @State private var scrollToTopTrigger = false // 스크롤 최상단 이동 트리거

    let columns = [
        GridItem(.flexible()),
        GridItem(.flexible()),
        GridItem(.flexible())
    ]

    // 선수별로 그룹핑 (앞 4자리 + 선수번호로 그룹)
    var uniquePlayers: [String] {
        let currentCards = assetManager.cards // 로컬 변수로 캡처
        let ownedIds = userOwnedCardIds // 로컬 변수로 캡처

        var playerMap: [String: String] = [:] // playerKey -> 대표 cardId

        for cardId in currentCards {
            let playerKey = CardIDMapper.playerKey(from: cardId)

            if playerMap[playerKey] == nil {
                // 초기 대표 카드 설정
                playerMap[playerKey] = cardId
            }

            // 보유한 카드가 있으면 그 카드를 대표로 사용
            if ownedIds.contains(cardId) {
                // 보유한 카드 중 레어리티가 높은 순서로 우선순위 설정
                let currentRep = playerMap[playerKey] ?? ""
                if !ownedIds.contains(currentRep) || getRarityPriority(cardId) < getRarityPriority(currentRep) {
                    playerMap[playerKey] = cardId
                }
            } else if !ownedIds.contains(where: { ownedId in
                let ownedKey = CardIDMapper.playerKey(from: ownedId)
                return ownedKey == playerKey
            }) && cardId.contains("B") {
                // 보유하지 않은 선수는 BRONZE 버전을 대표로
                playerMap[playerKey] = cardId
            }
        }

        // ✅ Dictionary keys를 정렬하여 순서 보장
        return playerMap.keys.sorted().compactMap { playerMap[$0] }
    }

    // 레어리티 우선순위 (낮을수록 높은 등급)
    private func getRarityPriority(_ cardId: String) -> Int {
        guard let components = CardIDMapper.parseCardID(cardId),
              let rarityCode = components.rarityCode else {
            return 4
        }
        return UIConstants.Rarity(from: rarityCode).priority
    }

    // ✅ 정렬된 선수 목록 (포지션 → 이름)
    var sortedPlayers: [String] {
        return uniquePlayers.sorted { cardId1, cardId2 in
            guard let info1 = assetManager.getCardInfo(cardId: cardId1),
                  let info2 = assetManager.getCardInfo(cardId: cardId2) else {
                return cardId1 < cardId2
            }

            // 1. 포지션 카테고리 비교 (감독 → 투수 → 야수 → 중계진 → 스페셜)
            let pos1 = PositionCategory.from(position: info1.position)
            let pos2 = PositionCategory.from(position: info2.position)

            if pos1 != pos2 {
                return pos1 < pos2
            }

            // 2. 같은 포지션이면 이름 비교 (영문 → 한글 가나다)
            return info1.name.compareKoreanEnglish(info2.name) == .orderedAscending
        }
    }

    // ✅ 레어리티별 그룹핑 (도감 형식: 소유한 카드만, 선수당 1장, 해당 레어리티만)
    var cardsByRarity: [(rarity: String, cards: [String])] {
        let rarityOrder = ["PLATINUM", "GOLD", "SILVER", "BRONZE"]
        var grouped: [String: Set<String>] = [:]  // Set으로 중복 제거

        guard let userCards = cardPackService.userCollection?.cards else {
            return []
        }

        // ✅ User Collection API 응답을 레어리티별로 그룹핑 (선수 키로 중복 제거)
        for userCard in userCards {
            let playerKey = CardIDMapper.playerKey(from: userCard.cardId)
            let rarity = userCard.rarity ?? "BRONZE"  // fallback

            // 각 레어리티별로 선수 키 저장
            if grouped[rarity] == nil {
                grouped[rarity] = Set()
            }

            // 이미 같은 선수가 있는지 확인
            let alreadyExists = grouped[rarity]!.contains { existingCardId in
                let existingKey = CardIDMapper.playerKey(from: existingCardId)
                return existingKey == playerKey
            }

            if !alreadyExists {
                grouped[rarity]!.insert(userCard.cardId)
            }
        }

        // 각 레어리티 그룹 내에서 포지션 → 이름 순으로 정렬
        return rarityOrder.compactMap { rarity in
            guard let cardsSet = grouped[rarity], !cardsSet.isEmpty else { return nil }

            // ✅ Set을 먼저 cardId로 정렬한 후 포지션/이름으로 정렬하여 순서 보장
            let sortedCards = cardsSet.sorted().sorted { cardId1, cardId2 in
                guard let info1 = assetManager.getCardInfo(cardId: cardId1),
                      let info2 = assetManager.getCardInfo(cardId: cardId2) else {
                    return cardId1 < cardId2
                }

                // 1. 포지션 카테고리 비교
                let pos1 = PositionCategory.from(position: info1.position)
                let pos2 = PositionCategory.from(position: info2.position)

                if pos1 != pos2 {
                    return pos1 < pos2
                }

                // 2. 같은 포지션이면 이름 비교
                return info1.name.compareKoreanEnglish(info2.name) == .orderedAscending
            }

            return (rarity: rarity, cards: sortedCards)
        }
    }

    // ✅ 컬렉션별 그룹핑 (도감 형식: 전체 카드, 선수당 1장, 보유/미보유 구분)
    var cardsByCollection: [(collection: CardCollection, cards: [String])] {
        let ownedIds = userOwnedCardIds
        var grouped: [String: [String: String]] = [:]  // collectionId -> [playerKey: representativeCardId]

        // 전체 카드를 순회하며 컬렉션별로 그룹핑
        for cardId in assetManager.cards {
            guard let info = assetManager.getCardInfo(cardId: cardId) else { continue }
            let collectionId = info.collectionId
            let playerKey = CardIDMapper.playerKey(from: cardId)

            if grouped[collectionId] == nil {
                grouped[collectionId] = [:]
            }

            // 해당 선수의 대표 카드 결정
            if let existingCardId = grouped[collectionId]![playerKey] {
                // 이미 대표 카드가 있음 - 우선순위 비교
                let existingIsOwned = ownedIds.contains(existingCardId)
                let currentIsOwned = ownedIds.contains(cardId)

                if currentIsOwned && !existingIsOwned {
                    // 현재 카드를 보유하고 기존은 미보유 -> 현재 카드로 교체
                    grouped[collectionId]![playerKey] = cardId
                } else if currentIsOwned && existingIsOwned {
                    // 둘 다 보유 -> 레어리티가 높은 것 선택
                    if getRarityPriority(cardId) < getRarityPriority(existingCardId) {
                        grouped[collectionId]![playerKey] = cardId
                    }
                } else if !currentIsOwned && !existingIsOwned {
                    // 둘 다 미보유 -> BRONZE 우선
                    if cardId.contains("B") && !existingCardId.contains("B") {
                        grouped[collectionId]![playerKey] = cardId
                    }
                }
            } else {
                // 첫 카드 등록
                grouped[collectionId]![playerKey] = cardId
            }
        }

        // 컬렉션 목록 순서대로 정렬
        return cardPackService.collections.compactMap { collection in
            guard let playerMap = grouped[collection.id], !playerMap.isEmpty else { return nil }

            // ✅ Dictionary keys를 정렬하여 순서 보장
            let sortedCards = playerMap.keys.sorted().compactMap { playerMap[$0] }.sorted { cardId1, cardId2 in
                guard let info1 = assetManager.getCardInfo(cardId: cardId1),
                      let info2 = assetManager.getCardInfo(cardId: cardId2) else {
                    return cardId1 < cardId2
                }

                // 1. 포지션 카테고리 비교
                let pos1 = PositionCategory.from(position: info1.position)
                let pos2 = PositionCategory.from(position: info2.position)

                if pos1 != pos2 {
                    return pos1 < pos2
                }

                // 2. 같은 포지션이면 이름 비교
                return info1.name.compareKoreanEnglish(info2.name) == .orderedAscending
            }

            return (collection: collection, cards: sortedCards)
        }
    }

    var cards: [String] {
        sortedPlayers.map { APIConfig.cardImageURL(cardId: $0) }
    }

    var userOwnedCardIds: Set<String> {
        Set(cardPackService.userCollection?.cards.map { $0.cardId } ?? [])
    }

    // 특정 선수의 카드를 하나라도 보유했는지 확인
    func hasPlayerCard(_ cardId: String) -> Bool {
        let playerKey = CardIDMapper.playerKey(from: cardId)
        return userOwnedCardIds.contains { ownedId in
            let ownedKey = CardIDMapper.playerKey(from: ownedId)
            return ownedKey == playerKey
        }
    }

    // 선수별 총 수량 계산 (같은 선수의 모든 카드 합산)
    func getTotalQuantityForPlayer(_ cardId: String) -> Int {
        let playerKey = CardIDMapper.playerKey(from: cardId)
        var total = 0

        cardPackService.userCollection?.cards.forEach { card in
            let ownedKey = CardIDMapper.playerKey(from: card.cardId)
            if ownedKey == playerKey {
                total += card.quantity
            }
        }

        return total
    }

    // 특정 레어리티의 개수만 반환 (레어리티별 뷰용)
    func getQuantityForRarity(_ cardId: String, rarity: String) -> Int {
        let playerKey = CardIDMapper.playerKey(from: cardId)

        var total = 0
        cardPackService.userCollection?.cards.forEach { card in
            let ownedKey = CardIDMapper.playerKey(from: card.cardId)
            let cardRarity = card.rarity ?? "BRONZE"

            // 같은 선수이면서 같은 레어리티인 경우만
            if ownedKey == playerKey && cardRarity == rarity {
                total += card.quantity
            }
        }

        return total
    }

    // 실제 등록된 선수 수
    var totalCards: Int {
        return uniquePlayers.count
    }

    // 레어리티별 색상
    private func rarityColor(for rarity: String) -> Color {
        return Color.rarity(rarity)
    }

    // NEW 라벨 데이터 리셋 (테스트용)
    private func resetNewLabelData() {
        guard let userId = authManager.userProfile?.userId else { return }
        let viewedCardsKey = "viewedCardIds_\(userId)"
        UserDefaults.standard.removeObject(forKey: viewedCardsKey)
        UserDefaults.standard.removeObject(forKey: "hasInitializedViewedCards_v1")
        print("🔄 [리셋] NEW 라벨 데이터 초기화 완료")
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // ✅ 탭 선택기 (통계 하단)
                Picker("보기", selection: $viewMode) {
                    ForEach(CollectionViewMode.allCases, id: \.self) { mode in
                        Text(mode.rawValue).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .background(Color.black)

                // ✅ TabView로 스와이프 가능한 탭 구현
                TabView(selection: $viewMode) {
                    // 컬렉션별 모드
                    ScrollView {
                        ScrollViewReader { proxy in
                            LazyVStack(spacing: 16, pinnedViews: [.sectionHeaders]) {
                                ForEach(cardsByCollection, id: \.collection.id) { group in
                                    Section {
                                        LazyVGrid(columns: columns, spacing: 12) {
                                            ForEach(group.cards, id: \.self) { cardId in
                                                let cardURL = APIConfig.cardImageURL(cardId: cardId)
                                                let quantity = getTotalQuantityForPlayer(cardId)
                                                let isOwned = userOwnedCardIds.contains(cardId)

                                                CardItemView(
                                                    imageURL: cardURL,
                                                    isCollected: isOwned,  // ✅ 실제 소유 여부에 따라 흑백/컬러 표시
                                                    quantity: quantity
                                                )
                                                .id("\(group.collection.id)_\(cardURL)")  // ✅ 컬렉션 포함 고유 ID
                                            }
                                        }
                                        .padding(.horizontal)
                                    } header: {
                                        CollectionSectionHeader(
                                            collection: group.collection,
                                            count: group.cards.count
                                        )
                                    }
                                }
                            }
                            .padding(.bottom, 80)
                            .id("collectionTop")
                            .onAppear {
                                // 컬렉션별 모드로 진입 시 최상단으로 스크롤
                                DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                                    withAnimation {
                                        proxy.scrollTo("collectionTop", anchor: .top)
                                    }
                                }
                            }
                            .onChange(of: scrollToTopTrigger) { _, _ in
                                // 컬렉션 탭 버튼 재터치 시 최상단으로 스크롤
                                if viewMode == .byCollection {
                                    withAnimation {
                                        proxy.scrollTo("collectionTop", anchor: .top)
                                    }
                                }
                            }
                        }
                    }
                    .tag(CollectionViewMode.byCollection)

                    // 레어리티별 모드 (도감 형식)
                    ScrollView {
                        ScrollViewReader { proxy in
                            if cardsByRarity.isEmpty {
                                // 보유한 카드가 없을 때
                                VStack(spacing: 20) {
                                    Spacer()

                                    Image(systemName: "square.stack.3d.up.slash")
                                        .font(.system(size: 60))
                                        .foregroundColor(.white.opacity(0.3))

                                    VStack(spacing: 8) {
                                        Text("보유한 카드가 없습니다")
                                            .font(.system(size: 18, weight: .semibold))
                                            .foregroundColor(.white)

                                        Text("카드팩을 열어 선수 카드를 수집해보세요")
                                            .font(.system(size: 14))
                                            .foregroundColor(.white.opacity(0.6))
                                            .multilineTextAlignment(.center)
                                    }

                                    Spacer()
                                }
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                                .padding(.bottom, 100)
                            } else {
                                LazyVStack(spacing: 16, pinnedViews: [.sectionHeaders]) {
                                    ForEach(cardsByRarity, id: \.rarity) { group in
                                        Section {
                                            LazyVGrid(columns: columns, spacing: 12) {
                                                ForEach(group.cards, id: \.self) { cardId in
                                                    let cardURL = APIConfig.cardImageURL(cardId: cardId)
                                                    let quantity = getQuantityForRarity(cardId, rarity: group.rarity)

                                                    CardItemView(
                                                        imageURL: cardURL,
                                                        isCollected: true,  // ✅ 소유한 카드만 표시하므로 항상 true
                                                        quantity: quantity,
                                                        filterRarity: group.rarity  // ✅ 해당 레어리티로 필터링
                                                    )
                                                    .id("\(group.rarity)_\(cardURL)")  // ✅ 레어리티 포함 고유 ID
                                                }
                                            }
                                            .padding(.horizontal)
                                        } header: {
                                            RaritySectionHeader(
                                                rarity: group.rarity,
                                                count: group.cards.count
                                            )
                                        }
                                    }
                                }
                                .padding(.bottom, 80)
                                .id("rarityTop")
                                .onAppear {
                                    // 레어리티별 모드로 진입 시 최상단으로 스크롤
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                                        withAnimation {
                                            proxy.scrollTo("rarityTop", anchor: .top)
                                        }
                                    }
                                }
                                .onChange(of: scrollToTopTrigger) { _, _ in
                                    // 컬렉션 탭 버튼 재터치 시 최상단으로 스크롤
                                    if viewMode == .byRarity {
                                        withAnimation {
                                            proxy.scrollTo("rarityTop", anchor: .top)
                                        }
                                    }
                                }
                            }
                        }
                    }
                    .tag(CollectionViewMode.byRarity)
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
            }
            .navigationTitle("")
            .navigationBarHidden(false)
            .background(Color.black)
            .navigationDestination(isPresented: $showSynthesisView) {
                CardSynthesisView()
            }
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button(action: {
                        if !authManager.isSignedIn {
                            showLoginAlert = true
                        } else {
                            showSynthesisView = true
                        }
                    }) {
                        HStack(spacing: 4) {
                            Image(systemName: "sparkles")
                                .font(.system(size: 10))
                            Text("카드 합성")
                                .font(.system(size: 11, weight: .semibold))
                        }
                        .foregroundColor(.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Color.orange)
                        .cornerRadius(12)
                    }
                    .padding(.top, 8)
                }

                ToolbarItem(placement: .navigationBarTrailing) {
                    HStack(spacing: 8) {
                        // Total cards (including duplicates)
                        HStack(spacing: 3) {
                            Image(systemName: "square.stack.3d.up.fill")
                                .font(.system(size: 11))
                                .foregroundColor(.white)
                            Text("\(cardPackService.userCollection?.totalCards ?? 0)")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundColor(.white)
                        }

                        Divider()
                            .frame(height: 12)
                            .background(Color.white.opacity(0.3))

                        // PLATINUM
                        if let platinumTotal = cardPackService.rarityStats?.byRarity["PLATINUM"]?.total, platinumTotal > 0 {
                            HStack(spacing: 2) {
                                Circle()
                                    .fill(rarityColor(for: "PLATINUM"))
                                    .frame(width: 6, height: 6)
                                Text("\(platinumTotal)")
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundColor(rarityColor(for: "PLATINUM"))
                            }
                        }

                        // GOLD
                        if let goldTotal = cardPackService.rarityStats?.byRarity["GOLD"]?.total, goldTotal > 0 {
                            HStack(spacing: 2) {
                                Circle()
                                    .fill(rarityColor(for: "GOLD"))
                                    .frame(width: 6, height: 6)
                                Text("\(goldTotal)")
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundColor(rarityColor(for: "GOLD"))
                            }
                        }

                        // SILVER
                        if let silverTotal = cardPackService.rarityStats?.byRarity["SILVER"]?.total, silverTotal > 0 {
                            HStack(spacing: 2) {
                                Circle()
                                    .fill(rarityColor(for: "SILVER"))
                                    .frame(width: 6, height: 6)
                                Text("\(silverTotal)")
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundColor(rarityColor(for: "SILVER"))
                            }
                        }

                        // BRONZE
                        if let bronzeTotal = cardPackService.rarityStats?.byRarity["BRONZE"]?.total, bronzeTotal > 0 {
                            HStack(spacing: 2) {
                                Circle()
                                    .fill(rarityColor(for: "BRONZE"))
                                    .frame(width: 6, height: 6)
                                Text("\(bronzeTotal)")
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundColor(rarityColor(for: "BRONZE"))
                            }
                        }
                    }
                    .padding(.top, 8)
                }
            }
            .onAppear {
                isViewActive = true

                // NavigationBar 색상 설정 (검은색 글래스모픽)
                let appearance = UINavigationBarAppearance()
                appearance.configureWithTransparentBackground()

                // 글래스모픽 효과
                let blurEffect = UIBlurEffect(style: .systemUltraThinMaterialDark)
                appearance.backgroundEffect = blurEffect
                appearance.backgroundColor = UIColor.black.withAlphaComponent(0.6)

                appearance.largeTitleTextAttributes = [.foregroundColor: UIColor.white]
                appearance.titleTextAttributes = [.foregroundColor: UIColor.white]

                UINavigationBar.appearance().standardAppearance = appearance
                UINavigationBar.appearance().scrollEdgeAppearance = appearance
                UINavigationBar.appearance().compactAppearance = appearance

                // 탭에 진입할 때마다 컬렉션 데이터 새로고침
                // Keychain 토큰 확인으로 더 정확한 로그인 상태 체크
                let hasToken = KeychainManager.shared.getAccessToken() != nil

                if hasToken {
                    Task {
                        // 신규 카드 체크를 위해 메타데이터 새로고침
                        await assetManager.refreshMetadata()

                        // 컬렉션 데이터 새로고침
                        await cardPackService.fetchCollection()
                        await cardPackService.fetchRarityStats()
                        await cardPackService.fetchCollections()

                        // 🖼️ 보유 카드 썸네일 프리로딩 (백그라운드에서 실행)
                        Task.detached(priority: .utility) {
                            let ownedIds = await MainActor.run {
                                self.userOwnedCardIds
                            }
                            await assetManager.preloadOwnedCardThumbnails(ownedCardIds: ownedIds)
                        }

                        // 🎬 보유 카드 비디오 프리로딩 (백그라운드에서 실행)
                        Task.detached(priority: .utility) {
                            let ownedIds = await MainActor.run {
                                self.userOwnedCardIds
                            }
                            await assetManager.preloadOwnedCardVideos(ownedCardIds: ownedIds)
                        }

                        // 🔄 테스트: NEW 라벨 리셋 (주석 해제하면 리셋됨)
                        // resetNewLabelData()
                    }
                }
            }
            .onDisappear {
                isViewActive = false
            }
            .onChange(of: selectedTab) { oldValue, newValue in
                // 컬렉션 탭(1)으로 진입할 때마다 카드 정보 새로고침
                if newValue == 1 && authManager.isSignedIn {
                    Task {
                        // 백그라운드에서 비동기 로드 (스크롤 랙 방지)
                        await cardPackService.fetchCollection()
                        await cardPackService.fetchRarityStats()
                        await cardPackService.fetchCollections()
                    }
                }
            }
            .alert("로그인이 필요합니다", isPresented: $showLoginAlert) {
                Button("로그인하러 가기") {
                    selectedTab = 4 // 프로필 탭으로 이동
                }
                Button("취소", role: .cancel) {}
            } message: {
                Text("카드 합성을 하려면 로그인이 필요합니다")
            }
            .onReceive(NotificationCenter.default.publisher(for: .scrollCollectionToTop)) { _ in
                // 컬렉션 탭 버튼 재터치 시 scrollToTopTrigger 토글
                scrollToTopTrigger.toggle()
            }
            .tint(.black)  // 네비게이션 링크 색상을 검정색으로 설정 (스와이프 시 파란색 방지)
        }
    }
}

struct CardItemView: View {
    let imageURL: String
    let isCollected: Bool
    let quantity: Int
    var filterRarity: String? = nil  // 레어리티별 탭에서 사용 (해당 레어리티만 필터링)
    @State private var image: UIImage?
    @State private var isLoading = false
    @State private var showDetail = false
    @State private var shouldShowImage = false
    @State private var loadStartTime: Date?
    @State private var hasBeenViewed = false  // 열어본 상태 추적
    @ObservedObject private var assetManager = AssetManager.shared
    @ObservedObject private var cardPackService = CardPackService.shared
    @ObservedObject private var authManager = GoogleSignInManager.shared

    private var cardId: String {
        imageURL.replacingOccurrences(of: "https://yadug.club/cards/", with: "")
               .replacingOccurrences(of: ".png", with: "")
    }

    // 사용자가 실제 보유한 카드 정보 찾기 (같은 선수의 카드 중)
    private var ownedCard: UserCard? {
        let playerKey = CardIDMapper.playerKey(from: cardId)

        // filterRarity가 있으면 해당 레어리티의 카드만 찾기
        if let targetRarity = filterRarity {
            return cardPackService.userCollection?.cards.first { card in
                let ownedKey = CardIDMapper.playerKey(from: card.cardId)
                let cardRarity = card.rarity ?? "BRONZE"
                return ownedKey == playerKey && cardRarity == targetRarity
            }
        } else {
            // filterRarity가 없으면 첫 번째 카드
            return cardPackService.userCollection?.cards.first { card in
                let ownedKey = CardIDMapper.playerKey(from: card.cardId)
                return ownedKey == playerKey
            }
        }
    }

    // 레어리티 우선순위 (낮을수록 높은 등급)
    private func getRarityPriority(_ cardId: String) -> Int {
        guard let components = CardIDMapper.parseCardID(cardId),
              let rarityCode = components.rarityCode else {
            return 4
        }
        return UIConstants.Rarity(from: rarityCode).priority
    }

    // 같은 선수의 카드 인스턴스 (filterRarity가 있으면 해당 레어리티만)
    private var allCardInstances: [CardInstance] {
        let playerKey = CardIDMapper.playerKey(from: cardId)
        var instances: [CardInstance] = []

        // 같은 선수의 카드 찾기
        cardPackService.userCollection?.cards.forEach { card in
            let ownedKey = CardIDMapper.playerKey(from: card.cardId)

            // 같은 선수인지 확인
            if ownedKey == playerKey {
                // filterRarity가 있으면 해당 레어리티만 필터링
                if let targetRarity = filterRarity {
                    let cardRarity = card.rarity ?? "BRONZE"
                    // 레어리티가 일치하지 않으면 스킵
                    if cardRarity != targetRarity {
                        return
                    }
                }

                // quantity만큼 인스턴스 생성
                for i in 0..<card.quantity {
                    let instance = CardInstance(
                        instanceId: "\(card.cardId)_\(i)",
                        cardId: card.cardId,
                        rarity: card.rarity ?? "BRONZE",
                        obtainedAt: card.firstObtainedAt,
                        starRating: card.starRating
                    )
                    instances.append(instance)
                }
            }
        }

        // 레어리티별로 정렬 (P > G > S > B)
        return instances.sorted { instance1, instance2 in
            let priority1 = getRarityPriority(instance1.cardId)
            let priority2 = getRarityPriority(instance2.cardId)
            return priority1 < priority2
        }
    }

    private var ownedCardId: String? {
        return ownedCard?.cardId
    }

    private var isNewCard: Bool {
        // 이미 열어봤으면 false
        if hasBeenViewed {
            return false
        }

        // 48시간 이내에 획득한 카드 중 한번도 열어보지 않은 것만 NEW
        guard let collection = cardPackService.userCollection else { return false }
        guard let userCard = collection.cards.first(where: { $0.cardId == cardId }) else { return false }

        // 1. 48시간 이내에 획득했는지 확인
        let formatter = ISO8601DateFormatter()
        guard let obtainedDate = formatter.date(from: userCard.lastObtainedAt) else { return false }

        let hoursSinceObtained = Date().timeIntervalSince(obtainedDate) / 3600
        guard hoursSinceObtained <= 48 else {
            return false  // 48시간 경과 -> NEW 아님
        }

        // 2. 열어보지 않았는지 확인
        let viewedCardsKey = "viewedCardIds_\(authManager.userProfile?.userId ?? "unknown")"
        let viewedCards = UserDefaults.standard.stringArray(forKey: viewedCardsKey) ?? []

        return !viewedCards.contains(cardId)
    }

    private var cardInfo: (name: String, rarity: String) {
        if let info = assetManager.getCardInfo(cardId: cardId) {
            // rarity는 filterRarity 또는 ownedCard에서 가져옴
            let rarity = filterRarity ?? ownedCard?.rarity ?? "BRONZE"
            return (info.name, rarity)
        }
        return ("Unknown", "UNKNOWN")
    }

    // PLATINUM 카드의 starRating
    private var starRating: Int {
        return ownedCard?.starRating ?? 0
    }

    var body: some View {
        ZStack {
            VStack(alignment: .leading, spacing: 0) {
                ZStack {
                    // Placeholder to maintain layout
                    Rectangle()
                        .fill(Color.clear)
                        .aspectRatio(1/1.4, contentMode: .fit)

                    // Image with fade transition
                    if let image = image, shouldShowImage {
                        Image(uiImage: image)
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .grayscale(isCollected ? 0 : 1)
                            .transition(.opacity)
                    }
                }
                .aspectRatio(1/1.4, contentMode: .fit)
                .cornerRadius(8)
                .overlay(alignment: .topTrailing) {
                    VStack(alignment: .trailing, spacing: 2) {
                        // Star Rating Badge (top-right, above NEW badge)
                        // 레어리티별 탭에서만 표시 (filterRarity가 있을 때)
                        if let filterRarity = filterRarity, filterRarity == "PLATINUM",
                           isCollected && cardInfo.rarity == "PLATINUM" && starRating > 0 {
                            HStack(spacing: 2) {
                                Text(String(repeating: "⭐", count: starRating))
                                    .font(.system(size: 8))
                            }
                            .padding(.horizontal, 4)
                            .padding(.vertical, 2)
                            .background(Color.black.opacity(0.6))
                            .cornerRadius(4)
                        }

                        // NEW Badge (top-right, below stars if both present)
                        if isCollected && isNewCard {
                            NewCardBadge()
                        }
                    }
                    .padding(6)
                }

                // Card Info
                HStack(spacing: 4) {
                    Text(cardInfo.name)
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(isCollected ? .white : .white.opacity(0.5))
                        .lineLimit(1)

                    if isCollected {
                        if quantity > 1 {
                            Text("x\(quantity)")
                                .font(.system(size: 9, weight: .medium))
                                .foregroundColor(.white.opacity(0.6))
                        }
                    }
                }
                .padding(.horizontal, 4)
                .padding(.top, 6)
            }
        }
        .onTapGesture {
            if isCollected {
                // 효과음 재생
                AudioManager.shared.playSnapSound()

                showDetail = true

                // 카드를 열어봤음을 UserDefaults에 저장
                if isNewCard {
                    markCardAsViewed(cardId: cardId)
                    hasBeenViewed = true  // 즉시 UI 업데이트
                }
            }
        }
        .fullScreenCover(isPresented: $showDetail) {
            if let card = ownedCard {
                let videoURL = "https://yadug.club/cards/\(card.cardId).mp4"
                CardDetailView(
                    videoURL: videoURL,
                    cardInstances: allCardInstances
                )
            } else {
                // Fallback: 대표 카드 사용
                let videoURL = imageURL.replacingOccurrences(of: ".png", with: ".mp4")
                CardDetailView(
                    videoURL: videoURL,
                    cardInstances: []
                )
            }
        }
        .onAppear {
            loadImage()
            // 보유한 카드의 비디오 프리로드
            if isCollected {
                preloadVideo()
            }

            // UserDefaults에서 이미 열어본 카드인지 확인
            let viewedCardsKey = "viewedCardIds_\(authManager.userProfile?.userId ?? "unknown")"
            let viewedCards = UserDefaults.standard.stringArray(forKey: viewedCardsKey) ?? []
            hasBeenViewed = viewedCards.contains(cardId)
        }
        .onChange(of: imageURL) { oldValue, newValue in
            // imageURL이 변경되면 이미지 재로드
            if oldValue != newValue {
                image = nil
                shouldShowImage = false
                loadImage()
            }
        }
        .onChange(of: cardId) { oldValue, newValue in
            // cardId가 변경되면 비디오 프리로드
            if oldValue != newValue && isCollected {
                preloadVideo()
            }
        }
    }

    private func rarityColor(for rarity: String) -> Color {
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

    private func preloadVideo() {
        // 실제 보유한 카드의 비디오를 프리로드
        guard let ownedId = ownedCardId else { return }
        let videoURL = "https://yadug.club/cards/\(ownedId).mp4"

        // ✅ VideoPreloadManager를 통해 프리로드 (CardDetailView와 동일한 매니저 사용)
        VideoPreloadManager.shared.preloadVideo(url: videoURL)
    }

    private func markCardAsViewed(cardId: String) {
        let viewedCardsKey = "viewedCardIds_\(authManager.userProfile?.userId ?? "unknown")"
        var viewedCards = UserDefaults.standard.stringArray(forKey: viewedCardsKey) ?? []

        if !viewedCards.contains(cardId) {
            viewedCards.append(cardId)
            UserDefaults.standard.set(viewedCards, forKey: viewedCardsKey)
        }
    }

    // 다운샘플링 유틸리티 (메모리 효율적인 썸네일 로딩)
    private func downsampleImage(data: Data, to pointSize: CGSize, scale: CGFloat = UIScreen.main.scale) -> UIImage? {
        let imageSourceOptions = [kCGImageSourceShouldCache: false] as CFDictionary
        guard let imageSource = CGImageSourceCreateWithData(data as CFData, imageSourceOptions) else {
            return nil
        }

        let maxDimensionInPixels = max(pointSize.width, pointSize.height) * scale
        let downsampleOptions = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxDimensionInPixels
        ] as CFDictionary

        guard let downsampledImage = CGImageSourceCreateThumbnailAtIndex(imageSource, 0, downsampleOptions) else {
            return nil
        }

        return UIImage(cgImage: downsampledImage)
    }

    private func loadImage() {
        guard !isLoading else { return }

        loadStartTime = Date()

        // 메모리 캐시 확인
        if let cachedImage = ImageCache.shared.get(imageURL) {
            self.image = cachedImage
            self.shouldShowImage = true
            return
        }

        isLoading = true

        Task {
            let cardId = imageURL.components(separatedBy: "/").last?.replacingOccurrences(of: ".png", with: "") ?? ""

            // ⚠️ 카드 ID 검증: 최소 6자리 이상이어야 함 (서버 데이터 방어)
            guard cardId.count >= 6 else {
                print("❌ [CollectionView] 유효하지 않은 카드 ID (5자리 이하): \(cardId)")
                await MainActor.run {
                    self.isLoading = false
                }
                return
            }

            // 썸네일 크기 계산
            let screenWidth = UIScreen.main.bounds.width
            let thumbnailWidth = (screenWidth - 48) / 3 // 3열 그리드
            let thumbnailSize = CGSize(width: thumbnailWidth, height: thumbnailWidth * 1.4)

            // 1. 로컬 파일 시도 (다운샘플링 적용)
            if let localURL = AssetManager.shared.getLocalCardImageURL(cardId: cardId),
               let data = try? Data(contentsOf: localURL) {

                // 다운샘플링 시도, 실패 시 원본 이미지 사용
                let finalImage: UIImage?
                if let thumbnail = downsampleImage(data: data, to: thumbnailSize) {
                    finalImage = thumbnail
                } else if let originalImage = UIImage(data: data) {
                    finalImage = originalImage
                    print("⚠️ [CollectionView] 다운샘플링 실패, 원본 이미지 사용: \(cardId)")
                } else {
                    finalImage = nil
                }

                if let finalImage = finalImage {
                    await MainActor.run {
                        ImageCache.shared.set(imageURL, image: finalImage)
                        self.image = finalImage
                        self.isLoading = false
                        self.shouldShowImage = true
                    }
                    return
                }
            }

            // 2. 원격 다운로드 (다운샘플링 적용)
            guard let url = URL(string: imageURL) else {
                await MainActor.run {
                    self.isLoading = false
                }
                return
            }

            do {
                let (data, _) = try await URLSession.shared.data(from: url)

                // ✅ 로컬 디스크에 원본 이미지 저장 (다음에 다시 다운로드 안 하도록)
                let fileName = "\(cardId).png"
                _ = LocalFileManager.shared.saveFile(data: data, fileName: fileName)

                // 다운샘플링 시도, 실패 시 원본 이미지 사용
                let finalImage: UIImage?
                if let thumbnail = downsampleImage(data: data, to: thumbnailSize) {
                    finalImage = thumbnail
                } else if let originalImage = UIImage(data: data) {
                    finalImage = originalImage
                    print("⚠️ [CollectionView] 서버 다운로드 후 다운샘플링 실패, 원본 이미지 사용: \(cardId)")
                } else {
                    print("❌ [CollectionView] 이미지 디코딩 실패: \(cardId), 데이터 크기: \(data.count)")
                    finalImage = nil
                }

                if let finalImage = finalImage {
                    await MainActor.run {
                        ImageCache.shared.set(imageURL, image: finalImage)
                        self.image = finalImage
                        self.isLoading = false
                        self.shouldShowImage = true
                    }
                } else {
                    await MainActor.run {
                        self.isLoading = false
                    }
                }
            } catch {
                print("❌ [CollectionView] 서버 다운로드 실패: \(cardId), 에러: \(error)")
                await MainActor.run {
                    self.isLoading = false
                }
            }
        }
    }
}

// Skeleton loading view for cards
struct SkeletonCardView: View {
    @State private var isAnimating = false

    var body: some View {
        Rectangle()
            .fill(
                LinearGradient(
                    gradient: Gradient(colors: [
                        Color.gray.opacity(0.3),
                        Color.gray.opacity(0.5),
                        Color.gray.opacity(0.3)
                    ]),
                    startPoint: isAnimating ? .leading : .trailing,
                    endPoint: isAnimating ? .trailing : .leading
                )
            )
            .onAppear {
                withAnimation(.easeInOut(duration: 1.5).repeatForever(autoreverses: true)) {
                    isAnimating = true
                }
            }
    }
}

// MARK: - Collection Section Header

struct CollectionSectionHeader: View {
    let collection: CardCollection
    let count: Int

    var body: some View {
        HStack(spacing: 8) {
            // 컬렉션 이름
            Text(collection.nameKo)
                .font(.system(size: 15, weight: .bold))
                .foregroundColor(.white)

            // 카운트
            Text("(\(count)종)")
                .font(.system(size: 13, weight: .medium))
                .foregroundColor(.white.opacity(0.7))

            Spacer()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(
            Color.black.opacity(0.8)
                .overlay(
                    Rectangle()
                        .fill(Color.orange.opacity(0.1))
                )
        )
    }
}

// MARK: - Rarity Section Header

struct RaritySectionHeader: View {
    let rarity: String
    let count: Int

    private var rarityColor: Color {
        return Color.rarity(rarity)
    }

    private var rarityName: String {
        switch rarity {
        case "PLATINUM": return "PLATINUM"
        case "GOLD": return "GOLD"
        case "SILVER": return "SILVER"
        case "BRONZE": return "BRONZE"
        default: return rarity
        }
    }

    var body: some View {
        HStack(spacing: 8) {
            // 레어리티 이름
            Text(rarityName)
                .font(.system(size: 15, weight: .bold))
                .foregroundColor(rarityColor)

            // 카운트
            Text("(\(count)종)")
                .font(.system(size: 13, weight: .medium))
                .foregroundColor(.white.opacity(0.7))

            Spacer()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(
            Color.black.opacity(0.8)
                .overlay(
                    Rectangle()
                        .fill(rarityColor.opacity(0.1))
                )
        )
    }
}

#Preview {
    CollectionView(selectedTab: .constant(1))
}
