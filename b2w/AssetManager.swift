import Foundation
import UIKit
import AVFoundation

// MARK: - Card Models
struct CardManifest: Codable {
    let version: String
    let cards: [String]
}

struct CardInfo: Codable, Equatable {
    let name: String
    let position: String
    let collectionId: String
    let collectionNameKo: String
    let collectionNameEn: String
    let totalQuantity: Int
    let remainingQuantity: Int

    // 모먼츠 (하이라이트 영상) 정보
    let momentVideoUrl: String?
    let momentInfo: MomentInfo?

    // 계산된 속성들 (서버에는 없지만 클라이언트에서 사용)
    var id: String = ""
    var imageUrl: String {
        "https://yadug.club/cards/\(id).png"
    }
    var videoUrl: String {
        "https://yadug.club/cards/\(id).mp4"
    }

    enum CodingKeys: String, CodingKey {
        case name, position, collectionId, collectionNameKo, collectionNameEn
        case totalQuantity, remainingQuantity
        case momentVideoUrl, momentInfo
    }

    // Equatable 구현 (id로 비교)
    static func == (lhs: CardInfo, rhs: CardInfo) -> Bool {
        return lhs.id == rhs.id &&
               lhs.name == rhs.name &&
               lhs.position == rhs.position &&
               lhs.collectionId == rhs.collectionId &&
               lhs.totalQuantity == rhs.totalQuantity &&
               lhs.remainingQuantity == rhs.remainingQuantity
    }
}

struct CardInfoDatabase: Codable {
    let cards: [String: CardInfo]
}

// MARK: - Default Card List (Fallback)
let defaultCardList = [
    "010101",
    "010102",
    "010201",
    "010202",
    "010301",
    "010302"
]

// MARK: - File Manager Helper
class LocalFileManager {
    static let shared = LocalFileManager()

    private let fileManager = FileManager.default

    var documentsDirectory: URL {
        fileManager.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }

    var cardsDirectory: URL {
        documentsDirectory.appendingPathComponent("Cards", isDirectory: true)
    }

    init() {
        createDirectoriesIfNeeded()
    }

    private func createDirectoriesIfNeeded() {
        if !fileManager.fileExists(atPath: cardsDirectory.path) {
            try? fileManager.createDirectory(at: cardsDirectory, withIntermediateDirectories: true)
        }
    }

    /// 번들에 파일이 있는지 확인 (Cards 폴더)
    func bundleFileExists(fileName: String) -> Bool {
        // Cards 폴더 내의 파일 체크 (folder reference이므로 subdirectory 파라미터 사용)
        let resourceName = fileName.replacingOccurrences(of: ".png", with: "").replacingOccurrences(of: ".mp4", with: "")
        let ext = fileName.hasSuffix(".png") ? "png" : "mp4"
        if let url = Bundle.main.url(forResource: resourceName, withExtension: ext, subdirectory: "Cards") {
            return true
        }
        return false
    }

    /// 번들에서 파일 URL 가져오기
    func getBundleFileURL(fileName: String) -> URL? {
        let resourceName = fileName.replacingOccurrences(of: ".png", with: "").replacingOccurrences(of: ".mp4", with: "")
        let ext = fileName.hasSuffix(".png") ? "png" : "mp4"
        return Bundle.main.url(forResource: resourceName, withExtension: ext, subdirectory: "Cards")
    }

    /// 번들에서 데이터 로드
    func loadBundleData(fileName: String) -> Data? {
        guard let url = getBundleFileURL(fileName: fileName) else {
            return nil
        }
        return try? Data(contentsOf: url)
    }

    /// 카드 이미지 로컬 URL 가져오기 (번들 → 로컬 캐시 순서)
    func getLocalCardImageURL(cardId: String) -> URL? {
        let fileName = "\(cardId).png"

        // 1. 번들 체크
        if let bundleURL = getBundleFileURL(fileName: fileName) {
            return bundleURL
        }

        // 2. 로컬 캐시 체크
        let localURL = cardsDirectory.appendingPathComponent(fileName)
        if FileManager.default.fileExists(atPath: localURL.path) {
            return localURL
        }

        return nil
    }

    /// 카드 비디오 로컬 URL 가져오기 (번들 → 로컬 캐시 순서)
    func getLocalCardVideoURL(cardId: String) -> URL? {
        let fileName = "\(cardId).mp4"

        // 1. 번들 체크
        if let bundleURL = getBundleFileURL(fileName: fileName) {
            return bundleURL
        }

        // 2. 로컬 캐시 체크
        let localURL = cardsDirectory.appendingPathComponent(fileName)
        if FileManager.default.fileExists(atPath: localURL.path) {
            return localURL
        }

        return nil
    }

    func saveFile(data: Data, fileName: String) -> Bool {
        let fileURL = cardsDirectory.appendingPathComponent(fileName)
        do {
            try data.write(to: fileURL)
            return true
        } catch {
            print("Failed to save file: \(fileName), error: \(error)")
            return false
        }
    }

    /// 🧹 로컬 캐시 클리어 (테스트용 - 번들 파일은 제외)
    func clearCache() {
        do {
            let files = try fileManager.contentsOfDirectory(at: cardsDirectory, includingPropertiesForKeys: nil)
            var deletedCount = 0

            for fileURL in files {
                try fileManager.removeItem(at: fileURL)
                deletedCount += 1
            }

            print("🧹 [캐시] \(deletedCount)개 파일 삭제 완료")
            print("📁 [캐시] 경로: \(cardsDirectory.path)")
        } catch {
            print("❌ [캐시] 삭제 실패: \(error)")
        }
    }

    /// 파일이 존재하는지 확인 (번들 → 로컬 캐시 순서)
    func fileExists(fileName: String) -> Bool {
        // 1. 번들 체크
        if bundleFileExists(fileName: fileName) {
            return true
        }

        // 2. 로컬 캐시 체크
        let fileURL = cardsDirectory.appendingPathComponent(fileName)
        return fileManager.fileExists(atPath: fileURL.path)
    }

    /// 파일 URL 가져오기 (번들 → 로컬 캐시 순서)
    func getLocalFileURL(fileName: String) -> URL {
        // 1. 번들 체크
        if let bundleURL = getBundleFileURL(fileName: fileName) {
            return bundleURL
        }

        // 2. 로컬 캐시 경로 반환
        return cardsDirectory.appendingPathComponent(fileName)
    }

    /// 데이터 로드 (번들 → 로컬 캐시 순서)
    func loadData(fileName: String) -> Data? {
        // 1. 번들에서 시도
        if let bundleData = loadBundleData(fileName: fileName) {
            return bundleData
        }

        // 2. 로컬 캐시에서 시도
        let fileURL = cardsDirectory.appendingPathComponent(fileName)
        return try? Data(contentsOf: fileURL)
    }
}

// MARK: - Asset Manager
class AssetManager: ObservableObject {
    static let shared = AssetManager()

    @Published var isLoading = true
    @Published var loadingMessage = "선수 명단 확인 중..."
    @Published var progress: Double = 0.0
    @Published var currentItem: String = ""
    @Published var cards: [String] = defaultCardList
    @Published var cardInfoDB: [String: CardInfo] = [:]
    @Published var newCardIds: Set<String> = []

    private let userDefaults = UserDefaults.standard
    private let newCardsKey = "newCardIds"
    private let versionKey = "cardManifestVersion"
    private let manifestKey = "cardManifest"
    private let cardInfoKey = "cardInfoDB"
    private let fileManager = LocalFileManager.shared
    private var manifestURL: String {
        APIConfig.Endpoint.cardManifest.urlString
    }

    private var cardInfoURL: String {
        APIConfig.Endpoint.cardInfo.urlString
    }

    func checkAndDownloadAssets() async {
        await checkAndDownloadAssets(showLoading: true)
    }

    // 백그라운드 업데이트용 (로딩 화면 없이)
    func checkAndDownloadAssetsInBackground() async {
        await checkAndDownloadAssets(showLoading: false)
    }

    private func checkAndDownloadAssets(showLoading: Bool) async {
        let startTime = Date()
        let minimumLoadingTime: TimeInterval = 1.5 // 최소 1.5초 로딩

        if showLoading {
            await MainActor.run {
                isLoading = true
                loadingMessage = "선수 명단 확인 중..."
                progress = 0.0
            }
        }

        // 1. 항상 최신 메타데이터 가져오기 (0% → 30%)
        await fetchManifest()
        if showLoading {
            await updateProgressSmooth(to: 0.3, message: "선수 프로필 불러오는 중...")
        }

        await fetchCardInfo()
        if showLoading {
            await updateProgressSmooth(to: 0.6, message: "덕아웃 준비 중...")
        }

        // 2. 미디어 파일은 누락된 것만 다운로드 (60% → 90%)
        await validateAndDownloadMissing(showLoading: showLoading)

        // 3. 최종 완료 (90% → 100%)
        if showLoading {
            await updateProgressSmooth(to: 1.0, message: "플레이볼! ⚾️")

            // 최소 로딩 시간 보장
            let elapsed = Date().timeIntervalSince(startTime)
            if elapsed < minimumLoadingTime {
                let remaining = minimumLoadingTime - elapsed
                try? await Task.sleep(nanoseconds: UInt64(remaining * 1_000_000_000))
            }

            await MainActor.run {
                isLoading = false
            }
        }
    }

    private func updateProgressSmooth(to targetProgress: Double, message: String) async {
        await MainActor.run {
            loadingMessage = message
        }

        let currentProgress = await MainActor.run { progress }
        let steps = 10
        let increment = (targetProgress - currentProgress) / Double(steps)

        for i in 1...steps {
            await MainActor.run {
                progress = currentProgress + (increment * Double(i))
            }
            try? await Task.sleep(nanoseconds: 30_000_000) // 30ms per step
        }

        // 최종적으로 정확히 targetProgress로 설정
        await MainActor.run {
            progress = targetProgress
        }
    }

    /// 앱이 foreground로 올 때마다 호출 - 메타데이터만 업데이트
    func refreshMetadata() async {
        // 현재 카드 목록 저장
        let oldCards = Set(cards)

        // 현재 버전 저장
        let oldVersion = getManifestVersion()

        // 백그라운드에서 조용히 메타데이터 업데이트 (경량, 빠름)
        await fetchManifest()
        await fetchCardInfo()

        // 새로운 카드 감지
        let newCards = Set(cards)
        let addedCards = newCards.subtracting(oldCards)

        if !addedCards.isEmpty {
            print("🎉 [업데이트] 새 카드 \(addedCards.count)장 추가")
            await MainActor.run {
                self.newCardIds = addedCards
                // 알림 매니저에 알림
                UpdateNotificationManager.shared.notifyNewCards(count: addedCards.count)
            }
            // 새 카드 ID 저장
            saveNewCardIds(addedCards)

            // ✨ 새 카드 이미지를 높은 우선순위로 즉시 다운로드
            print("⚡ [업데이트] 새 카드 이미지 우선 다운로드 시작")
            await downloadNewCardImagesWithPriority(addedCards)
        }

        // 버전이 변경되었거나 새로운 카드가 추가되었다면 미디어를 백그라운드에서 다운로드
        let newVersion = getManifestVersion()
        if oldVersion != newVersion {
            Task.detached(priority: .background) {
                await self.downloadMissingMediaInBackground()
            }
        } else {
            // 버전이 같아도 누락된 파일이 있을 수 있으니 확인
            Task.detached(priority: .background) {
                await self.downloadMissingMediaInBackground()
            }
        }
    }

    private func saveNewCardIds(_ ids: Set<String>) {
        if let data = try? JSONEncoder().encode(Array(ids)) {
            userDefaults.set(data, forKey: newCardsKey)
        }
    }

    func loadNewCardIds() {
        if let data = userDefaults.data(forKey: newCardsKey),
           let ids = try? JSONDecoder().decode([String].self, from: data) {
            newCardIds = Set(ids)
        }
    }

    func clearNewCardBadge(for cardId: String) {
        newCardIds.remove(cardId)
        saveNewCardIds(newCardIds)
    }

    func clearAllNewCardBadges() {
        newCardIds.removeAll()
        userDefaults.removeObject(forKey: newCardsKey)
        UpdateNotificationManager.shared.markAsViewed()
    }

    /// 백그라운드에서 조용히 누락된 미디어 다운로드 (UI 블로킹 없음)
    /// 새로운 카드의 이미지를 높은 우선순위로 즉시 다운로드
    private func downloadNewCardImagesWithPriority(_ newCardIds: Set<String>) async {
        let startTime = Date()
        var downloadedCount = 0

        // 다운로드할 카드 필터링 (이미 있는 파일 제외)
        let cardsToDownload = newCardIds.filter { cardId in
            !fileManager.fileExists(fileName: "\(cardId).png")
        }

        guard !cardsToDownload.isEmpty else {
            print("ℹ️ [업데이트] 모든 새 카드 이미지가 이미 다운로드되어 있음")
            return
        }

        // 병렬 다운로드 (최대 4개씩 동시 다운로드)
        await withTaskGroup(of: Void.self) { group in
            var activeTaskCount = 0

            for cardId in cardsToDownload {
                group.addTask(priority: .userInitiated) {  // 높은 우선순위
                    await self.downloadImage(cardId: cardId)
                }
                activeTaskCount += 1

                // 동시 다운로드 수 제한 (4개)
                if activeTaskCount >= 4 {
                    await group.next()
                    activeTaskCount -= 1
                }
            }
        }

        downloadedCount = cardsToDownload.count
        let duration = Date().timeIntervalSince(startTime)
        print("✅ [업데이트] 새 카드 이미지 \(downloadedCount)장 다운로드 완료 (\(String(format: "%.1f", duration))초)")

        // 다운로드 완료 후 즉시 메모리 캐시에 로드
        await loadLocalFilesToCache()
    }

    private func downloadMissingMediaInBackground() async {
        var missingItems: [(String, Bool)] = []

        for card in cards {
            if !fileManager.fileExists(fileName: "\(card).png") {
                missingItems.append((card, true))
            }
            if !fileManager.fileExists(fileName: "\(card).mp4") {
                missingItems.append((card, false))
            }
        }

        // 패키지 영상도 확인
        if !fileManager.fileExists(fileName: "package.mp4") {
            await downloadPackageVideo()
        }

        // 조용히 다운로드 (진행률 표시 없음)
        for item in missingItems {
            let (card, isImage) = item
            if isImage {
                await downloadImage(cardId: card)
            } else {
                await downloadVideo(cardId: card)
            }
        }

        // 다운로드 완료 후 캐시에 로드
        await loadLocalFilesToCache()
    }

    private func fetchManifest(retryCount: Int = 0) async {
        await MainActor.run {
            loadingMessage = "선수단 명단 가져오는 중..."
        }

        do {
            guard let url = APIConfig.Endpoint.cardManifest.url else {
                print("⚠️ Invalid manifest URL")
                return
            }

            let (data, response) = try await URLSession.shared.data(from: url)

            // HTTP 응답 확인
            if let httpResponse = response as? HTTPURLResponse {
                if httpResponse.statusCode == 429 {
                    if retryCount < 3 {
                        try await Task.sleep(nanoseconds: 2_000_000_000)
                        await fetchManifest(retryCount: retryCount + 1)
                        return
                    } else {
                        throw URLError(.badServerResponse)
                    }
                }

                if httpResponse.statusCode != 200 {
                    throw URLError(.badServerResponse)
                }
            }

            // JSON 디코딩
            let manifest = try JSONDecoder().decode(CardManifest.self, from: data)

            // ✅ 카드 목록이 실제로 변경되었을 때만 업데이트
            await MainActor.run {
                if self.cards != manifest.cards {
                    self.cards = manifest.cards
                }
            }

            // manifest 저장
            saveManifest(manifest)

        } catch {
            // 저장된 manifest 로드 시도
            if let saved = loadSavedManifest() {
                await MainActor.run {
                    if self.cards != saved.cards {
                        self.cards = saved.cards
                    }
                }
            }
        }
    }

    private func saveManifest(_ manifest: CardManifest) {
        if let data = try? JSONEncoder().encode(manifest) {
            userDefaults.set(data, forKey: manifestKey)
            userDefaults.set(manifest.version, forKey: versionKey)
        }
    }

    private func loadSavedManifest() -> CardManifest? {
        guard let data = userDefaults.data(forKey: manifestKey),
              let manifest = try? JSONDecoder().decode(CardManifest.self, from: data) else {
            return nil
        }
        return manifest
    }

    private func getManifestVersion() -> String? {
        return userDefaults.string(forKey: versionKey)
    }

    private func fetchCardInfo(retryCount: Int = 0) async {
        await MainActor.run {
            loadingMessage = "선수 데이터 동기화 중..."
        }

        do {
            guard let url = APIConfig.Endpoint.cardInfo.url else {
                print("⚠️ Invalid card info URL")
                return
            }

            let (data, response) = try await URLSession.shared.data(from: url)

            // HTTP 응답 확인
            if let httpResponse = response as? HTTPURLResponse {
                if httpResponse.statusCode == 429 {
                    if retryCount < 3 {
                        try await Task.sleep(nanoseconds: 2_000_000_000)
                        await fetchCardInfo(retryCount: retryCount + 1)
                        return
                    } else {
                        throw URLError(.badServerResponse)
                    }
                }

                if httpResponse.statusCode != 200 {
                    throw URLError(.badServerResponse)
                }
            }

            let database = try JSONDecoder().decode(CardInfoDatabase.self, from: data)

            // 카드 ID를 각 CardInfo에 설정
            var updatedCards: [String: CardInfo] = [:]
            for (cardId, var cardInfo) in database.cards {
                cardInfo.id = cardId
                updatedCards[cardId] = cardInfo
            }

            await MainActor.run {
                if self.cardInfoDB != updatedCards {
                    self.cardInfoDB = updatedCards
                }
            }

            // 카드 정보 저장
            let updatedDatabase = CardInfoDatabase(cards: updatedCards)
            saveCardInfo(updatedDatabase)

        } catch {
            // 저장된 카드 정보 로드 시도
            if let saved = loadSavedCardInfo() {
                await MainActor.run {
                    if self.cardInfoDB != saved.cards {
                        self.cardInfoDB = saved.cards
                    }
                }
            }
        }
    }

    private func saveCardInfo(_ database: CardInfoDatabase) {
        if let data = try? JSONEncoder().encode(database) {
            userDefaults.set(data, forKey: cardInfoKey)
        }
    }

    private func loadSavedCardInfo() -> CardInfoDatabase? {
        guard let data = userDefaults.data(forKey: cardInfoKey),
              let database = try? JSONDecoder().decode(CardInfoDatabase.self, from: data) else {
            return nil
        }
        return database
    }

    func getCardInfo(cardId: String) -> CardInfo? {
        return cardInfoDB[cardId]
    }

    private func downloadAssets() async {
        await MainActor.run {
            loadingMessage = "신인 선수 영입 중..."
        }

        let totalItems = cards.count * 2 // 이미지 + 영상
        var downloaded = 0

        for card in cards {
            // 이미지 다운로드
            await MainActor.run {
                currentItem = "카드 이미지: #\(card)"
            }
            await downloadImage(cardId: card)
            downloaded += 1
            await updateProgress(current: downloaded, total: totalItems)

            // 영상 다운로드
            await MainActor.run {
                currentItem = "카드 영상: #\(card)"
            }
            await downloadVideo(cardId: card)
            downloaded += 1
            await updateProgress(current: downloaded, total: totalItems)
        }

        // 패키지 영상 다운로드
        await MainActor.run {
            currentItem = "패키지 영상"
        }
        await downloadPackageVideo()

        // 버전은 manifest에서 이미 저장됨 (saveManifest에서 처리)

        await MainActor.run {
            loadingMessage = "플레이볼! ⚾️"
            progress = 1.0
        }

        try? await Task.sleep(nanoseconds: 500_000_000)
    }

    private func validateAndDownloadMissing(showLoading: Bool) async {
        // 디스크에 없는 파일만 다운로드
        var missingItems: [(String, Bool)] = [] // (cardId, isImage)

        for card in cards {
            if !fileManager.fileExists(fileName: "\(card).png") {
                missingItems.append((card, true))
            }
            if !fileManager.fileExists(fileName: "\(card).mp4") {
                missingItems.append((card, false))
            }
        }

        // 패키지 영상도 확인
        if !fileManager.fileExists(fileName: "package.mp4") {
            await downloadPackageVideo()
        }

        if !missingItems.isEmpty {
            if showLoading {
                await MainActor.run {
                    loadingMessage = "신인 선수 영입 중..."
                }
            }

            let startProgress = 0.6
            let endProgress = 0.9
            let progressRange = endProgress - startProgress

            // 백그라운드에서 점진적으로 다운로드
            for (index, item) in missingItems.enumerated() {
                let (card, isImage) = item

                if showLoading {
                    await MainActor.run {
                        currentItem = isImage ? "카드 이미지: #\(card)" : "카드 영상: #\(card)"
                    }
                }

                if isImage {
                    await downloadImage(cardId: card)
                } else {
                    await downloadVideo(cardId: card)
                }

                // 60% ~ 90% 범위에서 진행
                if showLoading {
                    let itemProgress = Double(index + 1) / Double(missingItems.count)
                    await MainActor.run {
                        progress = startProgress + (progressRange * itemProgress)
                    }
                }
            }
        } else {
            // 다운로드할 파일이 없으면 90%로 부드럽게 이동
            if showLoading {
                await updateProgressSmooth(to: 0.9, message: "모든 선수 대기 완료!")
            }
        }

        // 로컬 파일을 메모리 캐시에 로드
        await loadLocalFilesToCache()
    }

    private func loadLocalFilesToCache() async {
        // 히어로 이미지 로드
        if let heroImage = UIImage(named: "hero01") {
            await MainActor.run {
                ImageCache.shared.set("hero01", image: heroImage)
            }
        }
        if let heroImage2 = UIImage(named: "hero02") {
            await MainActor.run {
                ImageCache.shared.set("hero02", image: heroImage2)
            }
        }
        if let heroImage3 = UIImage(named: "hero03") {
            await MainActor.run {
                ImageCache.shared.set("hero03", image: heroImage3)
            }
        }

        // ⚠️ 카드 이미지는 여기서 전체 로드하지 않음 (메모리 절약)
        // 대신 preloadOwnedCardThumbnails()로 보유 카드만 썸네일로 프리로드

        // ⚠️ 비디오는 여기서 전체 프리로드하지 않음 (메모리 절약)
        // 대신 preloadOwnedCardVideos()로 보유 카드만 프리로드
    }

    /// 사용자가 보유한 카드의 비디오만 우선적으로 프리로드
    func preloadOwnedCardVideos(ownedCardIds: Set<String>) async {

        // 레어리티 우선순위 정의 (높은 레어리티부터 프리로드)
        let rarityPriority: [String: Int] = ["P": 0, "G": 1, "S": 2, "B": 3]

        // 보유 카드를 레어리티별로 정렬
        let sortedCards = ownedCardIds.sorted { cardId1, cardId2 in
            let rarity1 = String(cardId1.dropFirst(4).prefix(1))
            let rarity2 = String(cardId2.dropFirst(4).prefix(1))
            let priority1 = rarityPriority[rarity1] ?? 4
            let priority2 = rarityPriority[rarity2] ?? 4
            return priority1 < priority2
        }

        var preloadedCount = 0

        // 우선순위 순서대로 프리로드 (백그라운드에서 점진적으로)
        for cardId in sortedCards {
            let fileName = "\(cardId).mp4"

            // 로컬 파일이 있는 경우만 프리로드
            if fileManager.fileExists(fileName: fileName) {
                let videoURL = APIConfig.cardVideoURL(cardId: cardId)

                // 백그라운드에서 프리로드
                await Task.detached(priority: .utility) {
                    await MainActor.run {
                        VideoPreloadManager.shared.preloadVideo(url: videoURL)
                    }
                }.value

                preloadedCount += 1

                // CPU 과부하 방지를 위한 딜레이
                try? await Task.sleep(nanoseconds: 50_000_000) // 50ms
            }
        }
    }

    /// 이미지 다운샘플링 유틸리티 (메모리 효율적인 썸네일 생성)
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

    /// 사용자가 보유한 카드의 썸네일 이미지만 우선적으로 프리로드 (다운샘플링 적용)
    func preloadOwnedCardThumbnails(ownedCardIds: Set<String>) async {

        // 썸네일 크기 정의 (컬렉션 뷰 그리드 아이템 크기)
        let screenWidth = await MainActor.run { UIScreen.main.bounds.width }
        let thumbnailWidth = (screenWidth - 48) / 3 // 3열 그리드, 패딩 고려
        let thumbnailSize = CGSize(width: thumbnailWidth, height: thumbnailWidth * 1.4) // 1:1.4 비율

        // 레어리티 우선순위 정의 (높은 레어리티부터 프리로드)
        let rarityPriority: [String: Int] = ["P": 0, "G": 1, "S": 2, "B": 3]

        // 보유 카드를 레어리티별로 정렬
        let sortedCards = ownedCardIds.sorted { cardId1, cardId2 in
            let rarity1 = String(cardId1.dropFirst(4).prefix(1))
            let rarity2 = String(cardId2.dropFirst(4).prefix(1))
            let priority1 = rarityPriority[rarity1] ?? 4
            let priority2 = rarityPriority[rarity2] ?? 4
            return priority1 < priority2
        }

        var preloadedCount = 0

        // 우선순위 순서대로 썸네일 프리로드
        for cardId in sortedCards {
            let fileName = "\(cardId).png"

            // 로컬 파일이 있는 경우만 프리로드
            if let data = fileManager.loadData(fileName: fileName) {
                // 다운샘플링하여 썸네일 생성
                if let thumbnail = downsampleImage(data: data, to: thumbnailSize) {
                    let imageURL = APIConfig.cardImageURL(cardId: cardId)

                    await MainActor.run {
                        ImageCache.shared.set(imageURL, image: thumbnail)
                    }

                    preloadedCount += 1
                }
            }

            // CPU 과부하 방지를 위한 딜레이 (이미지는 비디오보다 빠르므로 짧게)
            if preloadedCount % 10 == 0 {
                try? await Task.sleep(nanoseconds: 10_000_000) // 10ms
            }
        }
    }

    private func downloadImage(cardId: String) async {
        guard let url = APIConfig.Endpoint.cardImage(cardId).url else { return }
        let urlString = APIConfig.cardImageURL(cardId: cardId)

        do {
            let (data, _) = try await URLSession.shared.data(from: url)

            // 디스크에 저장 (원본 크기로 저장)
            let fileName = "\(cardId).png"
            _ = fileManager.saveFile(data: data, fileName: fileName)

            // 메모리 캐시에는 다운샘플링된 썸네일로 저장 (메모리 효율)
            let screenWidth = await MainActor.run { UIScreen.main.bounds.width }
            let thumbnailWidth = (screenWidth - 48) / 3
            let thumbnailSize = CGSize(width: thumbnailWidth, height: thumbnailWidth * 1.4)

            if let thumbnail = downsampleImage(data: data, to: thumbnailSize) {
                await MainActor.run {
                    ImageCache.shared.set(urlString, image: thumbnail)
                }
            }
        } catch {
            print("Failed to download image: \(cardId)")
        }
    }

    private func downloadVideo(cardId: String) async {
        guard let url = APIConfig.Endpoint.cardVideo(cardId).url else { return }

        do {
            let (data, _) = try await URLSession.shared.data(from: url)

            // 디스크에 저장
            let fileName = "\(cardId).mp4"
            let saved = fileManager.saveFile(data: data, fileName: fileName)

            // 저장 성공 시 비디오 프리로드
            if saved {
                let videoURL = APIConfig.cardVideoURL(cardId: cardId)
                await MainActor.run {
                    VideoPreloadManager.shared.preloadVideo(url: videoURL)
                }
            }
        } catch {
            print("Failed to download video: \(cardId)")
        }
    }

    // Public 함수: 외부에서 호출 가능 (CardDetailView, CardReveal에서 사용)
    func downloadAndSaveImage(cardId: String) async {
        await downloadImage(cardId: cardId)
    }

    func downloadAndSaveVideo(cardId: String) async {
        await downloadVideo(cardId: cardId)
    }

    private func downloadPackageVideo() async {
        guard let url = APIConfig.Endpoint.packageVideo.url else { return }

        do {
            let (data, _) = try await URLSession.shared.data(from: url)

            // 디스크에 저장
            _ = fileManager.saveFile(data: data, fileName: "package.mp4")
        } catch {
            print("Failed to download package video")
        }
    }

    // 로컬 파일 URL 가져오기 (외부에서 사용)
    func getLocalCardImageURL(cardId: String) -> URL? {
        let fileName = "\(cardId).png"
        if fileManager.fileExists(fileName: fileName) {
            return fileManager.getLocalFileURL(fileName: fileName)
        }
        return nil
    }

    func getLocalCardVideoURL(cardId: String) -> URL? {
        let fileName = "\(cardId).mp4"
        if fileManager.fileExists(fileName: fileName) {
            return fileManager.getLocalFileURL(fileName: fileName)
        }
        return nil
    }

    func getLocalPackageVideoURL() -> URL? {
        if fileManager.fileExists(fileName: "package.mp4") {
            return fileManager.getLocalFileURL(fileName: "package.mp4")
        }
        return nil
    }

    private func updateProgress(current: Int, total: Int) async {
        await MainActor.run {
            progress = Double(current) / Double(total)
        }

        // 다운로드 시뮬레이션 딜레이
        try? await Task.sleep(nanoseconds: 300_000_000)
    }

    // MARK: - Debug Functions

    /// 특정 카드 이미지의 캐시와 로컬 파일 상태를 확인
    func debugCardImage(cardId: String) {
        let imageURL = APIConfig.cardImageURL(cardId: cardId)
        let localFileName = "\(cardId).png"

        print("🔍 [DEBUG] 카드 이미지 상태 확인: \(cardId)")
        print("  - 서버 URL: \(imageURL)")
        print("  - 로컬 파일명: \(localFileName)")

        // 1. 메모리 캐시 확인
        if let cachedImage = ImageCache.shared.get(imageURL) {
            print("  ✅ 메모리 캐시에 존재 (크기: \(cachedImage.size))")
        } else {
            print("  ❌ 메모리 캐시에 없음")
        }

        // 2. 로컬 파일 확인
        if fileManager.fileExists(fileName: localFileName) {
            let localURL = fileManager.getLocalFileURL(fileName: localFileName)
            if let data = fileManager.loadData(fileName: localFileName) {
                print("  ✅ 로컬 파일 존재 (크기: \(data.count) bytes)")
                print("  - 경로: \(localURL)")

                // 이미지 로드 테스트
                if let image = UIImage(data: data) {
                    print("  ✅ 이미지 디코딩 성공 (크기: \(image.size))")
                } else {
                    print("  ❌ 이미지 디코딩 실패 - 파일이 손상되었을 수 있음")
                }
            }
        } else {
            print("  ❌ 로컬 파일 없음")
        }

        // 3. 카드 정보 확인
        if let cardInfo = cardInfoDB[cardId] {
            print("  ✅ 카드 정보 존재:")
            print("     - 이름: \(cardInfo.name)")
            print("     - 포지션: \(cardInfo.position)")
            print("     - 컬렉션: \(cardInfo.collectionId) - \(cardInfo.collectionNameKo)")
        } else {
            print("  ❌ 카드 정보 없음")
        }
    }

    /// 모든 캐시와 로컬 파일 삭제 (디버깅용)
    func clearAllCache() {
        print("🗑️ [DEBUG] 모든 캐시 삭제 중...")

        // 메모리 캐시 클리어
        ImageCache.shared.clearAll()
        print("  ✅ 메모리 캐시 삭제 완료")

        // 로컬 파일 삭제
        let cardsDir = fileManager.cardsDirectory
        if let files = try? FileManager.default.contentsOfDirectory(at: cardsDir, includingPropertiesForKeys: nil) {
            for file in files {
                try? FileManager.default.removeItem(at: file)
            }
            print("  ✅ 로컬 파일 \(files.count)개 삭제 완료")
        }

        // UserDefaults 클리어
        userDefaults.removeObject(forKey: manifestKey)
        userDefaults.removeObject(forKey: versionKey)
        userDefaults.removeObject(forKey: cardInfoKey)
        print("  ✅ UserDefaults 캐시 삭제 완료")

        print("🎉 [DEBUG] 모든 캐시 삭제 완료 - 앱 재시작 후 새로 다운로드됩니다")
    }
}
