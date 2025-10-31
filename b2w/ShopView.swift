//
//  ShopView.swift
//  b2w
//
//  크레딧 상점 뷰
//

import SwiftUI

// MARK: - 임시 카드팩 모델 (API 준비 중)
struct CardPackProduct: Identifiable {
    let id: String
    let name: String
    let credits: Int
    let imageName: String
}

struct ShopView: View {
    @ObservedObject private var creditService = CreditService.shared
    @ObservedObject private var pointsService = PointsService.shared
    @ObservedObject private var cardPackService = CardPackService.shared
    @ObservedObject private var cardPackShopService = CardPackShopService.shared

    @State private var selectedTab = 0
    @State private var showAlert = false
    @State private var alertTitle = ""
    @State private var alertMessage = ""
    @State private var isPurchasing = false


    var body: some View {
        VStack(spacing: 0) {
            // 탭 선택
            VStack(spacing: 0) {
                Picker("상점 타입", selection: $selectedTab) {
                    Text("크레딧 구매").tag(0)
                    Text("티켓 구매").tag(1)
                    Text("벨류팩 구매").tag(2)
                }
                .pickerStyle(.segmented)
                .colorScheme(.light)
                .padding(.horizontal, 16)
                .padding(.top, 16)
                .padding(.bottom, 12)
            }
            .background(Color.white)

            ScrollView {
                VStack(spacing: 20) {
                    // 잔액 표시
                    balanceView

                    // 선택된 탭에 따른 콘텐츠
                    if selectedTab == 0 {
                        creditPackagesView
                    } else if selectedTab == 1 {
                        ticketPackagesView
                    } else {
                        cardPacksView
                    }
                }
                .padding(16)
                .padding(.bottom, 80)
            }
            .background(Color(hex: "f8f8f8"))
        }
        .navigationTitle("상점")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbarBackground(Color.white, for: .navigationBar)
        .toolbarColorScheme(.light, for: .navigationBar)
        .task {
            // 뷰가 나타날 때마다 데이터 새로고침
            await refreshData()
        }
        .alert(alertTitle, isPresented: $showAlert) {
            Button("확인", role: .cancel) {}
        } message: {
            Text(alertMessage)
        }
        .onChange(of: selectedTab) { oldValue, newValue in
            if newValue == 2 {
                Task {
                    do {
                        try await cardPackShopService.fetchPackages()
                    } catch {
                        print("❌ [Shop] Failed to fetch packages: \(error)")
                        await MainActor.run {
                            alertTitle = "패키지 로딩 실패"
                            alertMessage = "벨류팩 패키지를 불러올 수 없습니다. 잠시 후 다시 시도해주세요."
                            showAlert = true
                        }
                    }
                }
            }
        }
        .fullScreenCover(item: $cardPackShopService.pendingPurchaseResult) { result in
            CardPackPurchaseView(purchaseResult: result)
                .onDisappear {
                    print("✅ [Shop] CardPackPurchaseView 닫힘")
                    // pendingPurchaseResult 초기화
                    cardPackShopService.pendingPurchaseResult = nil
                }
        }
    }

    // MARK: - 데이터 새로고침

    private func refreshData() async {
        await creditService.fetchCredits()
        await pointsService.fetchUserPoints()
        await cardPackService.refreshAll()
        await cardPackShopService.fetchValuePackCount()

        // 벨류팩 패키지 목록 로드
        if selectedTab == 2 {
            do {
                try await cardPackShopService.fetchPackages()
            } catch {
                print("❌ [Shop] Failed to fetch packages: \(error)")
                await MainActor.run {
                    alertTitle = "패키지 로딩 실패"
                    alertMessage = "벨류팩 패키지를 불러올 수 없습니다. 잠시 후 다시 시도해주세요."
                    showAlert = true
                }
            }
        }
    }

    // MARK: - 잔액 표시

    @ViewBuilder
    private var balanceView: some View {
        VStack(spacing: 12) {
            HStack(spacing: 20) {
                // 포인트
                VStack(spacing: 6) {
                    HStack(spacing: 4) {
                        Text("\(pointsService.userPoints?.totalPoints ?? 0)")
                            .font(.system(size: 22, weight: .bold))
                            .foregroundColor(.black)
                        Text("P")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundColor(.gray)
                    }
                    Text("포인트")
                        .font(.system(size: 12))
                        .foregroundColor(.gray)
                }
                .frame(maxWidth: .infinity)

                Divider()
                    .frame(height: 40)

                // 크레딧
                VStack(spacing: 6) {
                    HStack(spacing: 4) {
                        Text("\(creditService.creditInfo?.credits ?? 0)")
                            .font(.system(size: 22, weight: .bold))
                            .foregroundColor(.black)
                        Text("C")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundColor(.gray)
                    }
                    Text("크레딧")
                        .font(.system(size: 12))
                        .foregroundColor(.gray)
                }
                .frame(maxWidth: .infinity)

                Divider()
                    .frame(height: 40)

                // 벨류팩
                VStack(spacing: 6) {
                    Text("\(cardPackShopService.valuePacks)")
                        .font(.system(size: 22, weight: .bold))
                        .foregroundColor(.black)
                    Text("벨류팩")
                        .font(.system(size: 12))
                        .foregroundColor(.gray)
                }
                .frame(maxWidth: .infinity)
            }
        }
        .padding(.vertical, 20)
        .background(Color.white)
        .cornerRadius(12)
    }

    // MARK: - 크레딧 패키지

    @ViewBuilder
    private var creditPackagesView: some View {
        VStack(spacing: 12) {
            Text("포인트로 크레딧 구매")
                .font(.system(size: 17, weight: .semibold))
                .foregroundColor(.black)
                .frame(maxWidth: .infinity, alignment: .leading)

            // credits_1
            CreditPackageCard(
                credits: 1,
                bonusCredits: 0,
                points: 1200,
                isPurchasing: isPurchasing
            ) {
                purchaseCredits(packageId: "credits_1", points: 1200)
            }

            // credits_10
            CreditPackageCard(
                credits: 10,
                bonusCredits: 0,
                points: 12000,
                isPurchasing: isPurchasing
            ) {
                purchaseCredits(packageId: "credits_10", points: 12000)
            }

            // credits_50 (10% 보너스)
            CreditPackageCard(
                credits: 50,
                bonusCredits: 5,
                points: 50000,
                isPurchasing: isPurchasing
            ) {
                purchaseCredits(packageId: "credits_50", points: 50000)
            }
        }
    }

    // MARK: - 티켓 패키지

    @ViewBuilder
    private var ticketPackagesView: some View {
        VStack(spacing: 12) {
            Text("크레딧으로 티켓 구매")
                .font(.system(size: 17, weight: .semibold))
                .foregroundColor(.black)
                .frame(maxWidth: .infinity, alignment: .leading)

            // 1장
            TicketPackageCard(
                quantity: 1,
                credits: 1,
                isPurchasing: isPurchasing
            ) {
                buyTickets(quantity: 1, credits: 1)
            }

            // 5장
            TicketPackageCard(
                quantity: 5,
                credits: 5,
                isPurchasing: isPurchasing
            ) {
                buyTickets(quantity: 5, credits: 5)
            }

            // 10장 (10% 할인)
            TicketPackageCard(
                quantity: 10,
                credits: 9,
                discount: 10,
                isPurchasing: isPurchasing
            ) {
                buyTickets(quantity: 10, credits: 9)
            }
        }
    }

    // MARK: - 벨류팩 패키지

    @ViewBuilder
    private var cardPacksView: some View {
        VStack(spacing: 12) {
            Text("크레딧으로 벨류팩 구매")
                .font(.system(size: 17, weight: .semibold))
                .foregroundColor(.black)
                .frame(maxWidth: .infinity, alignment: .leading)

            if cardPackShopService.isLoading {
                VStack(spacing: 12) {
                    ProgressView()
                    Text("패키지를 불러오는 중...")
                        .font(.system(size: 14))
                        .foregroundColor(.gray)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 40)
            } else if cardPackShopService.packages.isEmpty {
                VStack(spacing: 16) {
                    Image(systemName: "exclamationmark.triangle")
                        .font(.system(size: 40))
                        .foregroundColor(.orange)

                    Text("패키지를 불러올 수 없습니다")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(.black)

                    Text("네트워크 연결을 확인하고\n다시 시도해주세요")
                        .font(.system(size: 14))
                        .foregroundColor(.gray)
                        .multilineTextAlignment(.center)

                    Button("다시 시도") {
                        Task {
                            do {
                                try await cardPackShopService.fetchPackages()
                            } catch {
                                print("❌ [Shop] Retry failed: \(error)")
                            }
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.vertical, 10)
                    .background(Color.blue)
                    .foregroundColor(.white)
                    .cornerRadius(8)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 40)
            } else {
                // 기본 벨류팩
                let valuePackages = cardPackShopService.packages.filter { $0.type == "VALUE" }
                if !valuePackages.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("기본 벨류팩")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(.gray)

                        LazyVGrid(columns: [
                            GridItem(.flexible(), spacing: 12),
                            GridItem(.flexible(), spacing: 12)
                        ], spacing: 12) {
                            ForEach(valuePackages) { pack in
                                NavigationLink(destination: ValuePackDetailView(pack: pack)) {
                                    ValuePackGridItem(pack: pack, isPurchasing: isPurchasing)
                                }
                            }
                        }
                    }
                }

                // 프리미엄 패키지
                let premiumPackages = cardPackShopService.packages.filter { $0.type == "PREMIUM" }
                if !premiumPackages.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("프리미엄 벨류팩")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(.gray)
                            .padding(.top, 8)

                        LazyVGrid(columns: [
                            GridItem(.flexible(), spacing: 12),
                            GridItem(.flexible(), spacing: 12)
                        ], spacing: 12) {
                            ForEach(premiumPackages) { pack in
                                NavigationLink(destination: ValuePackDetailView(pack: pack)) {
                                    ValuePackGridItem(pack: pack, isPurchasing: isPurchasing)
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // MARK: - 구매 함수

    private func purchaseCredits(packageId: String, points: Int) {
        guard let currentPoints = pointsService.userPoints?.totalPoints else { return }

        if currentPoints < points {
            alertTitle = "포인트 부족"
            alertMessage = "포인트가 부족합니다. 필요: \(points)P, 보유: \(currentPoints)P"
            showAlert = true
            return
        }

        isPurchasing = true

        Task {
            let result = await creditService.purchaseCredits(packageId: packageId, pointsToSpend: points)

            switch result {
            case .success(let response):
                alertTitle = "구매 완료"
                alertMessage = "\(response.transaction.creditsReceived)C를 획득했습니다!"
                showAlert = true
                // 구매 후 모든 데이터 새로고침
                await refreshData()

            case .failure(let error):
                alertTitle = "구매 실패"
                alertMessage = error.localizedDescription
                showAlert = true
            }

            isPurchasing = false
        }
    }

    private func buyTickets(quantity: Int, credits: Int) {
        guard let currentCredits = creditService.creditInfo?.credits else { return }

        if currentCredits < credits {
            alertTitle = "크레딧 부족"
            alertMessage = "크레딧이 부족합니다. 필요: \(credits)C, 보유: \(currentCredits)C"
            showAlert = true
            return
        }

        isPurchasing = true

        Task {
            let result = await creditService.buyTickets(quantity: quantity, creditsToSpend: credits)

            switch result {
            case .success(let response):
                alertTitle = "구매 완료"
                alertMessage = "티켓 \(response.transaction.ticketsReceived)장을 획득했습니다!"
                showAlert = true
                // 구매 후 모든 데이터 새로고침
                await refreshData()

            case .failure(let error):
                alertTitle = "구매 실패"
                alertMessage = error.localizedDescription
                showAlert = true
            }

            isPurchasing = false
        }
    }

}

// MARK: - 크레딧 패키지 카드

struct CreditPackageCard: View {
    let credits: Int
    let bonusCredits: Int
    let points: Int
    let isPurchasing: Bool
    let onPurchase: () -> Void

    var body: some View {
        Button(action: onPurchase) {
            HStack {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 6) {
                        Text("\(credits)C")
                            .font(.system(size: 22, weight: .bold))
                            .foregroundColor(.black)

                        if bonusCredits > 0 {
                            Text("+\(bonusCredits)C 보너스")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundColor(.orange)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(Color.orange.opacity(0.1))
                                .cornerRadius(4)
                        }
                    }

                    Text("\(points.formatted())P")
                        .font(.system(size: 15))
                        .foregroundColor(.gray)
                }

                Spacer()

                if isPurchasing {
                    ProgressView()
                        .tint(.black)
                } else {
                    Image(systemName: "arrow.right.circle.fill")
                        .font(.system(size: 28))
                        .foregroundColor(.black)
                }
            }
            .padding(20)
            .background(Color.white)
            .cornerRadius(12)
        }
        .disabled(isPurchasing)
    }
}

// MARK: - 티켓 패키지 카드

struct TicketPackageCard: View {
    let quantity: Int
    let credits: Int
    let discount: Int?
    let isPurchasing: Bool
    let onPurchase: () -> Void

    init(quantity: Int, credits: Int, discount: Int? = nil, isPurchasing: Bool, onPurchase: @escaping () -> Void) {
        self.quantity = quantity
        self.credits = credits
        self.discount = discount
        self.isPurchasing = isPurchasing
        self.onPurchase = onPurchase
    }

    var body: some View {
        Button(action: onPurchase) {
            HStack {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 6) {
                        Image(systemName: "ticket.fill")
                            .font(.system(size: 18))
                            .foregroundColor(.orange)

                        Text("티켓 \(quantity)장")
                            .font(.system(size: 18, weight: .bold))
                            .foregroundColor(.black)

                        if let discount = discount {
                            Text("\(discount)% 할인")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundColor(.green)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(Color.green.opacity(0.1))
                                .cornerRadius(4)
                        }
                    }

                    Text("\(credits)C")
                        .font(.system(size: 15))
                        .foregroundColor(.gray)
                }

                Spacer()

                if isPurchasing {
                    ProgressView()
                        .tint(.black)
                } else {
                    Image(systemName: "arrow.right.circle.fill")
                        .font(.system(size: 28))
                        .foregroundColor(.orange)
                }
            }
            .padding(20)
            .background(Color.white)
            .cornerRadius(12)
        }
        .disabled(isPurchasing)
    }
}

// MARK: - 벨류팩 그리드 아이템

struct ValuePackGridItem: View {
    let pack: CardPackPackage
    let isPurchasing: Bool

    var body: some View {
        VStack(spacing: 12) {
                // 벨류팩 아이콘
                ZStack {
                    RoundedRectangle(cornerRadius: 12)
                        .fill(pack.type == "PREMIUM" ?
                              LinearGradient(colors: [Color.purple.opacity(0.3), Color.blue.opacity(0.3)],
                                           startPoint: .topLeading, endPoint: .bottomTrailing) :
                              LinearGradient(colors: [Color.blue.opacity(0.2), Color.cyan.opacity(0.2)],
                                           startPoint: .topLeading, endPoint: .bottomTrailing))
                        .frame(height: 100)

                    VStack(spacing: 4) {
                        Image(systemName: pack.type == "PREMIUM" ? "sparkles" : "shippingbox.fill")
                            .font(.system(size: 40))
                            .foregroundColor(pack.type == "PREMIUM" ? .purple : .blue)

                        Text("\(pack.cards)장")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(.black.opacity(0.7))
                    }
                }

                // 벨류팩 정보
                VStack(spacing: 6) {
                    Text(pack.name)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(.black)
                        .lineLimit(2)
                        .multilineTextAlignment(.center)
                        .frame(height: 36)

                    // 보장 카드 (프리미엄만)
                    if let guaranteed = pack.guaranteedCard {
                        HStack(spacing: 4) {
                            Image(systemName: "checkmark.seal.fill")
                                .font(.system(size: 10))
                                .foregroundColor(.yellow)
                            Text("\(guaranteed.rarity) 보장")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundColor(.orange)
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Color.orange.opacity(0.1))
                        .cornerRadius(4)
                    }

                    // 가격
                    HStack(spacing: 4) {
                        Text("\(pack.credits)")
                            .font(.system(size: 18, weight: .bold))
                            .foregroundColor(.blue)
                        Text("C")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundColor(.gray)
                    }
                }
        }
        .padding(12)
        .background(Color.white)
        .cornerRadius(12)
        .shadow(color: .black.opacity(0.05), radius: 4, y: 2)
        .opacity(isPurchasing ? 0.6 : 1.0)
    }
}

#Preview {
    NavigationView {
        ShopView()
    }
}
