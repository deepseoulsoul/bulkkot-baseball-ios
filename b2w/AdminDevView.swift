import SwiftUI

struct AdminDevView: View {
    @StateObject private var viewModel = AdminDevViewModel()
    @Environment(\.dismiss) var dismiss

    var body: some View {
        List {
            // 현재 상태
            Section {
                if let status = viewModel.devStatus {
                    StatusRow(icon: "square.stack.3d.up.fill", title: "보유 카드", value: "\(status.ownedCards)/\(status.totalCards)장 (\(status.completion))")
                    StatusRow(icon: "dollarsign.circle.fill", title: "포인트", value: "\(status.points.formatted())P")
                    StatusRow(icon: "arrow.up.circle.fill", title: "경험치", value: "\(status.experiencePoints.formatted())XP")
                    StatusRow(icon: "star.fill", title: "레벨", value: "LV \(status.level)")
                    StatusRow(icon: "ticket.fill", title: "티켓", value: "\(status.tickets)장")
                    StatusRow(icon: "gift.fill", title: "미스터리박스", value: "\(status.mysteryBoxes)개")
                } else if viewModel.isLoading {
                    HStack {
                        Spacer()
                        ProgressView()
                        Spacer()
                    }
                } else {
                    Text("상태 정보를 불러올 수 없습니다")
                        .foregroundColor(.gray)
                }
            } header: {
                Text("현재 상태")
            }

            // 개발 도구
            Section {
                Button(action: {
                    viewModel.showResetConfirmation = true
                }) {
                    HStack {
                        Image(systemName: "arrow.counterclockwise.circle.fill")
                            .foregroundColor(.red)
                        Text("개발 리셋")
                            .foregroundColor(.red)
                        Spacer()
                        if viewModel.isResetting {
                            ProgressView()
                        }
                    }
                }
                .disabled(viewModel.isLoading || viewModel.isResetting || viewModel.isGranting)

                Button(action: {
                    viewModel.showGrantConfirmation = true
                }) {
                    HStack {
                        Image(systemName: "square.stack.3d.up.fill")
                            .foregroundColor(.blue)
                        Text("전체 카드 받기")
                            .foregroundColor(.blue)
                        Spacer()
                        if viewModel.isGranting {
                            ProgressView()
                        }
                    }
                }
                .disabled(viewModel.isLoading || viewModel.isResetting || viewModel.isGranting)
            } header: {
                Text("개발 도구")
            } footer: {
                Text("⚠️ 개발/테스트 전용 기능입니다. 신중하게 사용하세요.")
                    .foregroundColor(.orange)
            }

            // 새로고침
            Section {
                Button(action: {
                    Task {
                        await viewModel.fetchStatus()
                    }
                }) {
                    HStack {
                        Image(systemName: "arrow.clockwise")
                        Text("새로고침")
                        Spacer()
                        if viewModel.isLoading {
                            ProgressView()
                        }
                    }
                }
                .disabled(viewModel.isLoading || viewModel.isResetting || viewModel.isGranting)
            }
        }
        .navigationTitle("개발자 도구")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await viewModel.fetchStatus()
        }
        .confirmationDialog(
            "개발 리셋",
            isPresented: $viewModel.showResetConfirmation,
            titleVisibility: .visible
        ) {
            Button("리셋 실행", role: .destructive) {
                Task {
                    await viewModel.resetAndGrant()
                }
            }
            Button("취소", role: .cancel) {}
        } message: {
            Text("모든 카드가 삭제되고\n티켓 100개 + 미스터리박스 10개 + 포인트 10,000P가 지급됩니다.")
        }
        .confirmationDialog(
            "전체 카드 지급",
            isPresented: $viewModel.showGrantConfirmation,
            titleVisibility: .visible
        ) {
            Button("지급 실행") {
                Task {
                    await viewModel.grantAllCards()
                }
            }
            Button("취소", role: .cancel) {}
        } message: {
            Text("등록된 모든 카드(현재 124장)를 즉시 받습니다.")
        }
        .alert("완료", isPresented: $viewModel.showSuccessAlert) {
            Button("확인", role: .cancel) {}
        } message: {
            Text(viewModel.successMessage)
        }
        .alert("오류", isPresented: $viewModel.showErrorAlert) {
            Button("확인", role: .cancel) {}
        } message: {
            Text(viewModel.errorMessage)
        }
    }
}

// MARK: - Status Row

struct StatusRow: View {
    let icon: String
    let title: String
    let value: String

    var body: some View {
        HStack {
            Image(systemName: icon)
                .foregroundColor(.blue)
                .frame(width: 24)
            Text(title)
            Spacer()
            Text(value)
                .foregroundColor(.gray)
        }
    }
}

// MARK: - View Model

@MainActor
class AdminDevViewModel: ObservableObject {
    @Published var devStatus: DevStatus?
    @Published var isLoading = false
    @Published var isResetting = false
    @Published var isGranting = false

    @Published var showResetConfirmation = false
    @Published var showGrantConfirmation = false
    @Published var showSuccessAlert = false
    @Published var showErrorAlert = false

    @Published var successMessage = ""
    @Published var errorMessage = ""

    private let apiService = AdminDevService.shared

    func fetchStatus() async {
        isLoading = true
        defer { isLoading = false }

        do {
            devStatus = try await apiService.fetchDevStatus()
        } catch {
            errorMessage = error.localizedDescription
            showErrorAlert = true
        }
    }

    func resetAndGrant() async {
        isResetting = true
        defer { isResetting = false }

        do {
            let result = try await apiService.resetAndGrant()
            successMessage = """
            리셋 완료!

            티켓: \(result.tickets)장
            미스터리박스: \(result.mysteryBoxes)개
            포인트: \(result.points.formatted())P
            """
            showSuccessAlert = true

            // 상태 새로고침
            await fetchStatus()

            // 다른 서비스들도 새로고침
            await refreshAllServices()
        } catch {
            errorMessage = error.localizedDescription
            showErrorAlert = true
        }
    }

    func grantAllCards() async {
        isGranting = true
        defer { isGranting = false }

        do {
            let result = try await apiService.grantAllCards()
            successMessage = "전체 카드 \(result.totalCards)장 지급 완료!"
            showSuccessAlert = true

            // 상태 새로고침
            await fetchStatus()

            // 다른 서비스들도 새로고침
            await refreshAllServices()
        } catch {
            errorMessage = error.localizedDescription
            showErrorAlert = true
        }
    }

    private func refreshAllServices() async {
        // 카드팩 서비스 새로고침
        await CardPackService.shared.refreshAll()

        // 포인트 서비스 새로고침
        await PointsService.shared.fetchUserPoints()

        // 미스터리박스 서비스 새로고침
        await MysteryBoxService.shared.fetchBoxStatus()

        // 게임 티켓 서비스 새로고침 (만약 있다면)
        // await GameTicketService.shared.fetchTickets()
    }
}

#Preview {
    NavigationView {
        AdminDevView()
    }
}
