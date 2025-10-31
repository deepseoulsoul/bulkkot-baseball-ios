//
//  ValuePackDetailView.swift
//  b2w
//
//  벨류팩 상세 화면
//

import SwiftUI

struct ValuePackDetailView: View {
    let pack: CardPackPackage
    @Environment(\.dismiss) var dismiss
    @ObservedObject private var creditService = CreditService.shared
    @ObservedObject private var cardPackShopService = CardPackShopService.shared

    @State private var isPurchasing = false
    @State private var showAlert = false
    @State private var alertTitle = ""
    @State private var alertMessage = ""

    private var currentCredits: Int {
        creditService.creditInfo?.credits ?? 0
    }

    private var canPurchase: Bool {
        currentCredits >= pack.credits
    }

    var body: some View {
        ZStack {
            Color(hex: "f8f8f8").ignoresSafeArea()

            VStack(spacing: 0) {
                ScrollView {
                    VStack(spacing: 0) {
                        // 상단 패키지 이미지
                        packageImageView

                        // 패키지 정보
                        VStack(spacing: 24) {
                            // 패키지 이름 및 타입
                            packageHeaderView

                            // 패키지 내용
                            packageContentsView

                            // 패키지 설명
                            packageDescriptionView

                            // 보장 카드 (프리미엄만)
                            if let guaranteed = pack.guaranteedCard {
                                guaranteedCardView(guaranteed: guaranteed)
                            }

                            // 특징
                            packageFeaturesView
                        }
                        .padding(20)
                    }
                }

                // 하단 구매 버튼
                purchaseBottomBar
            }
        }
        .navigationTitle("벨류팩 상세")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbarBackground(Color.white, for: .navigationBar)
        .toolbarColorScheme(.light, for: .navigationBar)
        .alert(alertTitle, isPresented: $showAlert) {
            Button("확인", role: .cancel) {}
        } message: {
            Text(alertMessage)
        }
    }

    // MARK: - Package Image View

    @ViewBuilder
    private var packageImageView: some View {
        ZStack {
            // 배경 그라데이션
            LinearGradient(
                colors: pack.type == "PREMIUM"
                    ? [Color.purple.opacity(0.3), Color.blue.opacity(0.4)]
                    : [Color.blue.opacity(0.2), Color.cyan.opacity(0.3)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            // 패키지 이미지
            if let image = UIImage(named: "0005") {
                Image(uiImage: image)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(height: 280)
            } else {
                // 폴백 아이콘
                VStack(spacing: 16) {
                    Image(systemName: pack.type == "PREMIUM" ? "sparkles" : "shippingbox.fill")
                        .font(.system(size: 80))
                        .foregroundColor(pack.type == "PREMIUM" ? .purple : .blue)

                    Text("\(pack.cards)장")
                        .font(.system(size: 24, weight: .bold))
                        .foregroundColor(.black.opacity(0.7))
                }
                .frame(height: 280)
            }

            // 타입 배지
            VStack {
                HStack {
                    Spacer()
                    Text(pack.type == "PREMIUM" ? "PREMIUM" : "VALUE")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(
                            pack.type == "PREMIUM"
                                ? Color.purple
                                : Color.blue
                        )
                        .cornerRadius(8)
                        .padding(16)
                }
                Spacer()
            }
        }
        .frame(height: 280)
    }

    // MARK: - Package Header View

    @ViewBuilder
    private var packageHeaderView: some View {
        VStack(spacing: 12) {
            Text(pack.name)
                .font(.system(size: 26, weight: .bold))
                .foregroundColor(.black)
                .multilineTextAlignment(.center)

            HStack(spacing: 8) {
                Text("\(pack.credits)")
                    .font(.system(size: 32, weight: .bold))
                    .foregroundColor(.blue)
                Text("C")
                    .font(.system(size: 20, weight: .medium))
                    .foregroundColor(.gray)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 20)
        .background(Color.white)
        .cornerRadius(12)
    }

    // MARK: - Package Contents View

    @ViewBuilder
    private var packageContentsView: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("패키지 내용")
                .font(.system(size: 18, weight: .semibold))
                .foregroundColor(.black)

            HStack {
                Image(systemName: "photo.stack.fill")
                    .font(.system(size: 20))
                    .foregroundColor(.blue)
                    .frame(width: 30)

                Text("카드 \(pack.cards)장")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundColor(.black)

                Spacer()

                Text("즉시 오픈")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(.green)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(Color.green.opacity(0.1))
                    .cornerRadius(6)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .background(Color.blue.opacity(0.05))
            .cornerRadius(10)
        }
        .padding(16)
        .background(Color.white)
        .cornerRadius(12)
    }

    // MARK: - Package Description View

    @ViewBuilder
    private var packageDescriptionView: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("패키지 소개")
                .font(.system(size: 18, weight: .semibold))
                .foregroundColor(.black)

            Text(pack.description)
                .font(.system(size: 15))
                .foregroundColor(.black.opacity(0.7))
                .lineSpacing(6)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(Color.white)
        .cornerRadius(12)
    }

    // MARK: - Guaranteed Card View

    @ViewBuilder
    private func guaranteedCardView(guaranteed: GuaranteedCard) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: "checkmark.seal.fill")
                    .font(.system(size: 20))
                    .foregroundColor(.yellow)

                Text("보장 카드")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundColor(.black)
            }

            HStack {
                VStack(alignment: .leading, spacing: 6) {
                    Text(rarityFullName(guaranteed.rarity))
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(rarityColor(for: guaranteed.rarity))

                    if guaranteed.starRating > 0 {
                        HStack(spacing: 2) {
                            ForEach(0..<guaranteed.starRating, id: \.self) { _ in
                                Image(systemName: "star.fill")
                                    .font(.system(size: 12))
                                    .foregroundColor(.yellow)
                            }
                        }
                    }
                }

                Spacer()

                Text("1장 이상 보장")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(.orange)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .background(
                LinearGradient(
                    colors: [Color.yellow.opacity(0.1), Color.orange.opacity(0.1)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .cornerRadius(10)
        }
        .padding(16)
        .background(Color.white)
        .cornerRadius(12)
    }

    // MARK: - Package Features View

    @ViewBuilder
    private var packageFeaturesView: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("특징")
                .font(.system(size: 18, weight: .semibold))
                .foregroundColor(.black)

            VStack(spacing: 10) {
                FeatureRow(
                    icon: "bolt.fill",
                    iconColor: .orange,
                    title: "즉시 오픈",
                    description: "구매 즉시 카드를 오픈할 수 있습니다"
                )

                FeatureRow(
                    icon: "gift.fill",
                    iconColor: .purple,
                    title: "다양한 레어리티",
                    description: "브론즈부터 플래티넘까지 다양한 카드 획득 가능"
                )

                if pack.type == "PREMIUM" {
                    FeatureRow(
                        icon: "star.fill",
                        iconColor: .yellow,
                        title: "프리미엄 혜택",
                        description: "높은 등급 카드 확률 상승 및 보장 카드 제공"
                    )
                }

                FeatureRow(
                    icon: "photo.stack.fill",
                    iconColor: .green,
                    title: "카드 컬렉션",
                    description: "다양한 레어리티의 카드를 수집하세요"
                )
            }
        }
        .padding(16)
        .background(Color.white)
        .cornerRadius(12)
    }

    // MARK: - Purchase Bottom Bar

    @ViewBuilder
    private var purchaseBottomBar: some View {
        VStack(spacing: 12) {
            // 잔액 표시
            HStack {
                Text("보유 크레딧")
                    .font(.system(size: 14))
                    .foregroundColor(.gray)

                Spacer()

                HStack(spacing: 4) {
                    Text("\(currentCredits)")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(canPurchase ? .black : .red)
                    Text("C")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(.gray)
                }
            }
            .padding(.horizontal, 20)

            // 구매 버튼
            Button(action: {
                if canPurchase {
                    purchasePack()
                } else {
                    alertTitle = "크레딧 부족"
                    alertMessage = "크레딧이 부족합니다. 필요: \(pack.credits)C, 보유: \(currentCredits)C"
                    showAlert = true
                }
            }) {
                HStack(spacing: 8) {
                    if isPurchasing {
                        ProgressView()
                            .tint(.white)
                    } else {
                        Image(systemName: canPurchase ? "cart.fill" : "exclamationmark.triangle.fill")
                            .font(.system(size: 18, weight: .semibold))

                        Text(canPurchase ? "구매하기 (\(pack.credits)C)" : "크레딧 부족")
                            .font(.system(size: 17, weight: .semibold))
                    }
                }
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 54)
                .background(
                    canPurchase && !isPurchasing
                        ? (pack.type == "PREMIUM" ? Color.purple : Color.blue)
                        : Color.gray
                )
                .cornerRadius(12)
            }
            .disabled(isPurchasing)
            .padding(.horizontal, 20)
        }
        .padding(.top, 16)
        .padding(.bottom, 100)
        .background(
            Color.white
                .shadow(color: .black.opacity(0.1), radius: 10, y: -5)
        )
    }

    // MARK: - Purchase Function

    private func purchasePack() {
        isPurchasing = true

        Task {
            do {
                let result = try await cardPackShopService.buyCardPack(
                    packageId: pack.id,
                    creditsToSpend: pack.credits
                )

                await MainActor.run {
                    print("✅ [벨류팩] 구매 성공!")
                    isPurchasing = false

                    // 크레딧 새로고침
                    Task {
                        await creditService.fetchCredits()
                    }

                    // ShopView에서 처리할 수 있도록 결과 저장
                    print("✅ [벨류팩] pendingPurchaseResult 설정: \(result.transaction.transactionId)")
                    cardPackShopService.pendingPurchaseResult = result

                    // 상세 화면 닫기
                    dismiss()
                }

            } catch let error as CardPackShopError {
                await MainActor.run {
                    alertTitle = "구매 실패"
                    alertMessage = error.localizedDescription
                    showAlert = true
                    isPurchasing = false
                }
            } catch {
                await MainActor.run {
                    alertTitle = "구매 실패"
                    alertMessage = "벨류팩 구매 중 오류가 발생했습니다"
                    showAlert = true
                    isPurchasing = false
                }
            }
        }
    }

    // MARK: - Helper Functions

    private func rarityFullName(_ rarity: String) -> String {
        switch rarity.uppercased() {
        case "P": return "PLATINUM"
        case "G": return "GOLD"
        case "S": return "SILVER"
        case "B": return "BRONZE"
        case "PLATINUM", "GOLD", "SILVER", "BRONZE": return rarity.uppercased()
        default: return rarity.uppercased()
        }
    }

    private func rarityColor(for rarity: String) -> Color {
        let fullName = rarityFullName(rarity)
        switch fullName {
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

// MARK: - Feature Row

struct FeatureRow: View {
    let icon: String
    let iconColor: Color
    let title: String
    let description: String

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 18))
                .foregroundColor(iconColor)
                .frame(width: 24)

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(.black)

                Text(description)
                    .font(.system(size: 13))
                    .foregroundColor(.gray)
                    .lineSpacing(4)
            }

            Spacer()
        }
    }
}

#Preview {
    NavigationView {
        ValuePackDetailView(
            pack: CardPackPackage(
                id: "value_3",
                name: "스타터 벨류팩",
                type: "VALUE",
                credits: 300,
                cards: 3,
                guaranteedCard: nil,
                description: "카드 수집을 시작하기에 완벽한 패키지입니다. 3장의 다양한 레어리티 카드를 획득할 수 있습니다."
            )
        )
    }
}
