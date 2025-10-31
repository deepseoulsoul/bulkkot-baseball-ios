import SwiftUI

struct SpecialCardEventView: View {
    let specialCardInfo: SpecialCardInfo
    let cardId: String
    @Binding var isPresented: Bool

    @State private var appeared = true  // true로 초기화하여 즉시 표시
    @State private var confettiTrigger = false

    let assetManager = AssetManager.shared

    // cardId에서 이미지 ID 추출 (URL 형식일 경우 대비)
    private var extractedCardId: String {
        // https://yadug.club/cards/010202.png -> 010202
        if let url = URL(string: cardId),
           let filename = url.lastPathComponent.components(separatedBy: ".").first {
            return filename
        }
        // 이미 순수 cardId 형식이면 그대로 반환
        return cardId
    }

    private var sponsorColor: Color {
        // 카카오페이증권: 노란색 계열
        if specialCardInfo.sponsorName.contains("카카오페이") {
            return Color(red: 1.0, green: 0.9, blue: 0.0)
        }
        // 기타 스폰서: 기본 골드
        return Color(red: 1.0, green: 0.84, blue: 0.0)
    }

    private var gradientBackground: LinearGradient {
        LinearGradient(
            gradient: Gradient(colors: [
                Color.black,
                sponsorColor.opacity(0.1),
                Color.black
            ]),
            startPoint: .top,
            endPoint: .bottom
        )
    }

    var body: some View {
        ZStack {
            // 배경
            gradientBackground
                .ignoresSafeArea()

            // Confetti Effect
            if confettiTrigger {
                ConfettiView(color: sponsorColor)
            }

            VStack(spacing: 0) {
                Spacer()

                // 메인 컨텐츠
                VStack(spacing: 24) {
                    // 스폰서 로고/텍스트
                    VStack(spacing: 8) {
                        Text(specialCardInfo.sponsorName)
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundColor(sponsorColor)
                            .padding(.horizontal, 20)
                            .padding(.vertical, 8)
                            .background(
                                RoundedRectangle(cornerRadius: 20)
                                    .stroke(sponsorColor, lineWidth: 1.5)
                            )

                        Text("SPECIAL CARD EVENT")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundColor(.white.opacity(0.6))
                            .tracking(2)
                    }
                    .opacity(appeared ? 1 : 0)
                    .offset(y: appeared ? 0 : -20)

                    // 축하 메시지
                    VStack(spacing: 12) {
                        Text("축하합니다!")
                            .font(.system(size: 32, weight: .bold))
                            .foregroundColor(.white)

                        Text("한정판 스페셜 카드를 획득하셨습니다")
                            .font(.system(size: 16, weight: .medium))
                            .foregroundColor(.white.opacity(0.8))
                            .multilineTextAlignment(.center)
                    }
                    .opacity(appeared ? 1 : 0)
                    .offset(y: appeared ? 0 : 20)

                    // 시리얼 번호 카드
                    VStack(spacing: 16) {
                        // 카드 미리보기
                        Group {
                            if let localURL = assetManager.getLocalCardImageURL(cardId: extractedCardId),
                               let uiImage = UIImage(contentsOfFile: localURL.path) {
                                Image(uiImage: uiImage)
                                    .resizable()
                                    .aspectRatio(contentMode: .fit)
                                    .onAppear {
                                        print("✅ [SpecialCard] 로컬 이미지 로드 성공")
                                        print("   원본 cardId: \(cardId)")
                                        print("   추출된 cardId: \(extractedCardId)")
                                        print("   로컬 경로: \(localURL.path)")
                                    }
                            } else {
                                CachedAsyncImage(url: "https://yadug.club/cards/\(extractedCardId).png")
                                    .aspectRatio(contentMode: .fit)
                                    .onAppear {
                                        print("🌐 [SpecialCard] 네트워크에서 이미지 로드")
                                        print("   원본 cardId: \(cardId)")
                                        print("   추출된 cardId: \(extractedCardId)")
                                        print("   요청 URL: https://yadug.club/cards/\(extractedCardId).png")
                                    }
                            }
                        }
                        .frame(width: 200)
                        .cornerRadius(12)
                        .shadow(color: sponsorColor.opacity(0.5), radius: 20, x: 0, y: 10)

                        // 시리얼 번호
                        VStack(spacing: 8) {
                            Text("Limited Edition")
                                .font(.system(size: 12, weight: .medium))
                                .foregroundColor(.white.opacity(0.6))
                                .tracking(1.5)

                            HStack(spacing: 4) {
                                Text("No.")
                                    .font(.system(size: 16, weight: .semibold))
                                    .foregroundColor(.white.opacity(0.7))

                                Text("\(specialCardInfo.serialNumber)")
                                    .font(.system(size: 36, weight: .bold))
                                    .foregroundColor(sponsorColor)

                                Text("/ \(specialCardInfo.maxSupply)")
                                    .font(.system(size: 20, weight: .medium))
                                    .foregroundColor(.white.opacity(0.7))
                            }

                            // 남은 재고
                            Text("남은 수량: \(specialCardInfo.remainingSupply)개")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundColor(.white.opacity(0.5))
                        }
                        .padding(.vertical, 16)
                        .padding(.horizontal, 24)
                        .background(
                            RoundedRectangle(cornerRadius: 16)
                                .fill(Color.white.opacity(0.05))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 16)
                                        .stroke(sponsorColor.opacity(0.3), lineWidth: 1)
                                )
                        )
                    }
                    .scaleEffect(appeared ? 1 : 0.8)
                    .opacity(appeared ? 1 : 0)

                    // 메시지
                    if let message = specialCardInfo.message {
                        Text(message)
                            .font(.system(size: 14, weight: .medium))
                            .foregroundColor(.white.opacity(0.7))
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 32)
                            .opacity(appeared ? 1 : 0)
                    }
                }

                Spacer()

                // 확인 버튼
                Button(action: {
                    // 햅틱 피드백
                    let generator = UIImpactFeedbackGenerator(style: .medium)
                    generator.impactOccurred()

                    withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                        isPresented = false
                    }
                }) {
                    Text("확인")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundColor(.black)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(
                            RoundedRectangle(cornerRadius: 16)
                                .fill(sponsorColor)
                        )
                        .padding(.horizontal, 32)
                }
                .opacity(appeared ? 1 : 0)
                .padding(.bottom, 40)
            }
        }
        .onAppear {
            // Confetti 트리거
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                confettiTrigger = true
            }

            // 햅틱 피드백
            let generator = UINotificationFeedbackGenerator()
            generator.notificationOccurred(.success)
        }
    }
}

// MARK: - Confetti View
struct ConfettiView: View {
    let color: Color
    @State private var confettiPieces: [ConfettiPiece] = []

    var body: some View {
        GeometryReader { geometry in
            ZStack {
                ForEach(confettiPieces) { piece in
                    ConfettiShape()
                        .fill(piece.color)
                        .frame(width: piece.size, height: piece.size)
                        .position(piece.position)
                        .rotationEffect(piece.rotation)
                        .opacity(piece.opacity)
                }
            }
            .onAppear {
                generateConfetti(in: geometry.size)
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }

    private func generateConfetti(in size: CGSize) {
        let colors = [color, color.opacity(0.7), .white, .white.opacity(0.7)]

        for _ in 0..<50 {
            let piece = ConfettiPiece(
                color: colors.randomElement()!,
                position: CGPoint(
                    x: CGFloat.random(in: 0...size.width),
                    y: -20
                ),
                size: CGFloat.random(in: 6...12),
                rotation: .degrees(Double.random(in: 0...360)),
                opacity: 1.0
            )
            confettiPieces.append(piece)

            animateConfetti(piece: piece, in: size)
        }
    }

    private func animateConfetti(piece: ConfettiPiece, in size: CGSize) {
        guard let index = confettiPieces.firstIndex(where: { $0.id == piece.id }) else { return }

        let duration = Double.random(in: 2.0...4.0)
        let endY = size.height + 50
        let endX = piece.position.x + CGFloat.random(in: -100...100)

        withAnimation(.easeIn(duration: duration)) {
            confettiPieces[index].position = CGPoint(x: endX, y: endY)
            confettiPieces[index].rotation = .degrees(Double.random(in: 360...720))
            confettiPieces[index].opacity = 0
        }

        // 애니메이션 완료 후 제거
        DispatchQueue.main.asyncAfter(deadline: .now() + duration) {
            if let removeIndex = confettiPieces.firstIndex(where: { $0.id == piece.id }) {
                confettiPieces.remove(at: removeIndex)
            }
        }
    }
}

struct ConfettiPiece: Identifiable {
    let id = UUID()
    let color: Color
    var position: CGPoint
    let size: CGFloat
    var rotation: Angle
    var opacity: Double
}

struct ConfettiShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.addRect(rect)
        return path
    }
}

#Preview {
    SpecialCardEventView(
        specialCardInfo: SpecialCardInfo(
            serialNumber: 42,
            maxSupply: 1000,
            remainingSupply: 958,
            sponsorName: "카카오페이증권",
            message: "한정판 스페셜 카드를 소중히 간직해주세요!",
            eventForm: nil
        ),
        cardId: "0105P1",
        isPresented: .constant(true)
    )
}
