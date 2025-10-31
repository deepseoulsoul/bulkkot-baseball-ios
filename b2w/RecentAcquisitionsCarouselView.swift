import SwiftUI

struct RecentAcquisitionsCarouselView: View {
    @StateObject private var viewModel = RecentAcquisitionsViewModel()
    @State private var currentIndex = 0
    @State private var timer: Timer?
    @State private var offset: CGFloat = 0

    // 무한 루프를 위해 카드를 3배로 복제
    private var infiniteCards: [(id: String, card: RecentCardAcquisition)] {
        let cards = viewModel.recentCards
        guard !cards.isEmpty else { return [] }

        // 카드를 3번 반복 (이전, 현재, 다음)
        let tripled = cards + cards + cards
        return tripled.enumerated().map { (index, card) in
            (id: "\(card.cardId)_\(index)", card: card)
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            // 헤더
            HStack {
                Image(systemName: "flame.fill")
                    .foregroundColor(.orange)
                    .font(.system(size: 16))

                Text("방금 획득된 레어 카드")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(.white)

                Spacer()

                if viewModel.isLoading {
                    ProgressView()
                        .tint(.white)
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 16)
            .padding(.bottom, 12)

            // 카드 캐러셀
            if viewModel.recentCards.isEmpty {
                emptyStateView
            } else {
                carouselView
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(
            ZStack {
                // 글래스모픽 그라데이션 배경
                RoundedRectangle(cornerRadius: 16)
                    .fill(
                        LinearGradient(
                            gradient: Gradient(colors: [
                                Color(hex: "#0375ff").opacity(0.15),
                                Color(hex: "#024eaa").opacity(0.1),
                                Color(hex: "#003473").opacity(0.08)
                            ]),
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )

                // 글래스 효과 오버레이
                RoundedRectangle(cornerRadius: 16)
                    .fill(Color.white.opacity(0.03))
                    .blur(radius: 0.5)

                // 테두리
                RoundedRectangle(cornerRadius: 16)
                    .stroke(
                        LinearGradient(
                            gradient: Gradient(colors: [
                                Color(hex: "#81baff").opacity(0.3),
                                Color(hex: "#0375ff").opacity(0.2),
                                Color(hex: "#024eaa").opacity(0.1)
                            ]),
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1
                    )
            }
        )
        .onAppear {
            viewModel.loadRecentCards()
            // 중간 섹션부터 시작
            if !viewModel.recentCards.isEmpty {
                currentIndex = viewModel.recentCards.count
                offset = -CGFloat(currentIndex) * 120
            }
            startAutoScroll()
        }
        .onDisappear {
            stopAutoScroll()
        }
        .onChange(of: viewModel.recentCards) { newCards in
            if !newCards.isEmpty && currentIndex == 0 {
                currentIndex = newCards.count
                offset = -CGFloat(currentIndex) * 120
            }
        }
    }

    // MARK: - Carousel (Vertical Ticker Style)
    private var carouselView: some View {
        GeometryReader { geometry in
            VStack(spacing: 0) {
                ForEach(infiniteCards, id: \.id) { item in
                    TickerCardView(card: item.card)
                        .frame(height: 120)
                }
            }
            .offset(y: offset)
        }
        .frame(height: 120)
        .clipped()
        .padding(.vertical, 12)
    }

    // MARK: - Ticker Card View
    struct TickerCardView: View {
        let card: RecentCardAcquisition

        var body: some View {
            HStack(spacing: 12) {
                // 왼쪽: 작은 카드 이미지
                CachedCardImageURL(imageURL: card.cardImageUrl)
                    .frame(width: 60, height: 84)
                    .clipShape(RoundedRectangle(cornerRadius: 6))
                    .shadow(color: Color.black.opacity(0.3), radius: 3)

                // 오른쪽: 텍스트 정보
                VStack(alignment: .leading, spacing: 6) {
                    // 카드 이름
                    Text(card.cardName)
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(.white)
                        .lineLimit(1)

                    // 레어리티 + 소유 상태
                    HStack(spacing: 6) {
                        // 레어리티 뱃지
                        HStack(spacing: 3) {
                            Text(card.rarityEnum.emoji)
                                .font(.system(size: 11))
                            Text(card.rarityEnum.displayName)
                                .font(.system(size: 11, weight: .bold))
                        }
                        .foregroundColor(.white)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background(
                            Capsule()
                                .fill(rarityBackgroundColor(card.rarityEnum))
                        )

                        // 소유 상태 뱃지
                        HStack(spacing: 3) {
                            Image(systemName: card.isOwnedByCurrentUser ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
                                .font(.system(size: 9))
                            Text(card.isOwnedByCurrentUser ? "보유" : "미보유")
                                .font(.system(size: 10, weight: .bold))
                        }
                        .foregroundColor(.white)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background(
                            Capsule()
                                .fill(card.isOwnedByCurrentUser ? Color.blue.opacity(0.8) : Color.red.opacity(0.8))
                        )
                    }

                    // 획득자 정보
                    HStack(spacing: 4) {
                        Text(card.acquiredBy.displayName)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(.white.opacity(0.85))

                        Text("•")
                            .font(.system(size: 11))
                            .foregroundColor(.gray)

                        Text(card.timeAgo)
                            .font(.system(size: 11))
                            .foregroundColor(.gray)
                    }
                }

                Spacer()
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
        }

        private func rarityBackgroundColor(_ rarity: CardRarity) -> Color {
            switch rarity {
            case .bronze:
                return Color(hex: "#CD7F32").opacity(0.9)
            case .silver:
                return Color(hex: "#C0C0C0").opacity(0.9)
            case .gold:
                return Color(hex: "#FFD700").opacity(0.9)
            case .platinum:
                return Color(hex: "#E5E4E2").opacity(0.9)
            }
        }
    }

    // MARK: - Card Item (Old - Can be removed)
    struct CardItemView: View {
        let card: RecentCardAcquisition
        let isCenter: Bool

        var body: some View {
            VStack(spacing: 12) {
                // 카드 이미지
                CachedCardImageURL(imageURL: card.cardImageUrl)
                    .frame(height: 260)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .overlay(alignment: .topTrailing) {
                    // 레어리티 뱃지
                    HStack(spacing: 4) {
                        Text(card.rarityEnum.emoji)
                        Text(card.rarityEnum.displayName)
                            .font(.system(size: 11, weight: .bold))
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(
                        Capsule()
                            .fill(rarityBackgroundColor(card.rarityEnum))
                    )
                    .padding(8)
                }

                // 획득 정보
                VStack(spacing: 6) {
                    Text(card.acquiredBy.displayName)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(.white)

                    HStack(spacing: 4) {
                        Text("획득함")
                            .foregroundColor(.gray)
                        Text("•")
                            .foregroundColor(.gray)
                        Text(card.timeAgo)
                            .foregroundColor(.gray)
                    }
                    .font(.system(size: 11))

                    // 소유 상태 뱃지
                    if card.isOwnedByCurrentUser {
                        HStack(spacing: 4) {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 10))
                            Text("보유 중")
                                .font(.system(size: 11, weight: .bold))
                        }
                        .foregroundColor(.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(
                            Capsule()
                                .fill(Color.blue.opacity(0.8))
                        )
                    } else {
                        HStack(spacing: 4) {
                            Image(systemName: "exclamationmark.circle.fill")
                                .font(.system(size: 10))
                            Text("미보유!")
                                .font(.system(size: 11, weight: .bold))
                        }
                        .foregroundColor(.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(
                            Capsule()
                                .fill(Color.red.opacity(0.8))
                        )
                    }
                }
            }
            .scaleEffect(isCenter ? 1.05 : 0.9)
            .opacity(isCenter ? 1.0 : 0.6)
            .blur(radius: isCenter ? 0 : 3)
            .shadow(color: isCenter ? Color.white.opacity(0.3) : Color.clear, radius: 10)
            .animation(.easeInOut(duration: 0.3), value: isCenter)
        }

        private func rarityBackgroundColor(_ rarity: CardRarity) -> Color {
            switch rarity {
            case .bronze:
                return Color(hex: "#CD7F32").opacity(0.9)
            case .silver:
                return Color(hex: "#C0C0C0").opacity(0.9)
            case .gold:
                return Color(hex: "#FFD700").opacity(0.9)
            case .platinum:
                return Color(hex: "#E5E4E2").opacity(0.9)
            }
        }
    }

    // MARK: - Page Indicator
    private var pageIndicator: some View {
        HStack(spacing: 6) {
            ForEach(0..<min(viewModel.recentCards.count, 5), id: \.self) { index in
                Circle()
                    .fill(index == currentIndex ? Color.white : Color.white.opacity(0.3))
                    .frame(width: 6, height: 6)
                    .animation(.easeInOut, value: currentIndex)
            }
        }
        .padding(.bottom, 12)
    }

    // MARK: - Empty State
    private var emptyStateView: some View {
        VStack(spacing: 12) {
            Image(systemName: "sparkles")
                .font(.system(size: 40))
                .foregroundColor(.gray)

            Text("최근 획득된 레어 카드가 없습니다")
                .font(.system(size: 14))
                .foregroundColor(.gray)
        }
        .frame(height: 140)
        .padding(.vertical, 12)
    }

    // MARK: - Auto Scroll
    private func startAutoScroll() {
        timer = Timer.scheduledTimer(withTimeInterval: 3.0, repeats: true) { _ in
            guard !viewModel.recentCards.isEmpty else { return }

            let cardCount = viewModel.recentCards.count

            // 다음 카드로 이동
            currentIndex += 1

            withAnimation(.easeInOut(duration: 0.5)) {
                offset = -CGFloat(currentIndex) * 120
            }

            // 마지막 섹션에 도달하면 애니메이션 없이 중간 섹션으로 리셋
            if currentIndex >= cardCount * 2 {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                    currentIndex = cardCount
                    offset = -CGFloat(currentIndex) * 120
                }
            }
        }
    }

    private func stopAutoScroll() {
        timer?.invalidate()
        timer = nil
    }
}
