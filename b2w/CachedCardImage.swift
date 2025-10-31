import SwiftUI

/// 캐시를 우선 사용하는 카드 이미지 뷰 (cardId 기반)
struct CachedCardImage: View {
    let cardId: String
    @State private var image: UIImage?
    @State private var isLoading = false
    @ObservedObject private var assetManager = AssetManager.shared

    var body: some View {
        ZStack {
            if let image = image {
                Image(uiImage: image)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
            } else {
                Rectangle()
                    .fill(Color.white.opacity(0.1))
            }
        }
        .onAppear {
            loadImage()
        }
    }

    private func loadImage() {
        let imageURL = APIConfig.cardImageURL(cardId: cardId)

        // 1. 캐시 확인
        if let cachedImage = ImageCache.shared.get(imageURL) {
            self.image = cachedImage
            return
        }

        isLoading = true

        Task {
            // 2. 로컬 파일 시도
            if let localURL = AssetManager.shared.getLocalCardImageURL(cardId: cardId),
               let data = try? Data(contentsOf: localURL),
               let loadedImage = UIImage(data: data) {
                await MainActor.run {
                    ImageCache.shared.set(imageURL, image: loadedImage)
                    self.image = loadedImage
                    self.isLoading = false
                }
                return
            }

            // 3. 네트워크에서 다운로드
            guard let url = URL(string: imageURL) else {
                await MainActor.run {
                    self.isLoading = false
                }
                return
            }

            do {
                let (data, _) = try await URLSession.shared.data(from: url)
                if let loadedImage = UIImage(data: data) {
                    await MainActor.run {
                        ImageCache.shared.set(imageURL, image: loadedImage)
                        self.image = loadedImage
                        self.isLoading = false
                    }
                }
            } catch {
                await MainActor.run {
                    self.isLoading = false
                }
            }
        }
    }
}

/// URL 기반 캐시 이미지 뷰 (cardImageUrl을 직접 받는 경우)
struct CachedCardImageURL: View {
    let imageURL: String
    @State private var image: UIImage?
    @State private var isLoading = false
    @ObservedObject private var assetManager = AssetManager.shared

    var body: some View {
        ZStack {
            if let image = image {
                Image(uiImage: image)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
            } else {
                Rectangle()
                    .fill(Color.white.opacity(0.1))
            }
        }
        .onAppear {
            loadImage()
        }
    }

    private func loadImage() {
        // 1. 캐시 확인
        if let cachedImage = ImageCache.shared.get(imageURL) {
            self.image = cachedImage
            return
        }

        isLoading = true

        Task {
            // URL에서 cardId 추출
            let cardId = imageURL
                .replacingOccurrences(of: "https://yadug.club/cards/", with: "")
                .replacingOccurrences(of: ".png", with: "")

            // 2. 로컬 파일 시도
            if let localURL = AssetManager.shared.getLocalCardImageURL(cardId: cardId),
               let data = try? Data(contentsOf: localURL),
               let loadedImage = UIImage(data: data) {
                await MainActor.run {
                    ImageCache.shared.set(imageURL, image: loadedImage)
                    self.image = loadedImage
                    self.isLoading = false
                }
                return
            }

            // 3. 네트워크에서 다운로드
            guard let url = URL(string: imageURL) else {
                await MainActor.run {
                    self.isLoading = false
                }
                return
            }

            do {
                let (data, _) = try await URLSession.shared.data(from: url)
                if let loadedImage = UIImage(data: data) {
                    await MainActor.run {
                        ImageCache.shared.set(imageURL, image: loadedImage)
                        self.image = loadedImage
                        self.isLoading = false
                    }
                }
            } catch {
                await MainActor.run {
                    self.isLoading = false
                }
            }
        }
    }
}
