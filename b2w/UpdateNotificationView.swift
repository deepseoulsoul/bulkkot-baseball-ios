import SwiftUI

// MARK: - Update Notification Manager
class UpdateNotificationManager: ObservableObject {
    static let shared = UpdateNotificationManager()

    @Published var showUpdateToast = false
    @Published var newCardsCount = 0
    @Published var hasNewCards = false

    func notifyNewCards(count: Int) {
        guard count > 0 else { return }

        newCardsCount = count
        hasNewCards = true

        // 토스트 표시
        withAnimation {
            showUpdateToast = true
        }

        // 3초 후 자동 숨김
        Task {
            try? await Task.sleep(nanoseconds: 3_000_000_000)
            await MainActor.run {
                withAnimation {
                    showUpdateToast = false
                }
            }
        }
    }

    func markAsViewed() {
        hasNewCards = false
    }
}

// MARK: - Toast Notification View
struct UpdateToastView: View {
    let count: Int
    @Binding var isShowing: Bool

    var body: some View {
        VStack {
            HStack(spacing: 12) {
                Text("🎉")
                    .font(.system(size: 24))

                VStack(alignment: .leading, spacing: 2) {
                    Text("새로운 카드 추가!")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(.white)

                    Text("\(count)장의 카드가 컬렉션에 추가되었습니다")
                        .font(.system(size: 13))
                        .foregroundColor(.white.opacity(0.9))
                }

                Spacer()

                Button(action: {
                    withAnimation {
                        isShowing = false
                    }
                }) {
                    Image(systemName: "xmark")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(.white.opacity(0.7))
                }
            }
            .padding(16)
            .background(
                LinearGradient(
                    colors: [Color.blue, Color.purple],
                    startPoint: .leading,
                    endPoint: .trailing
                )
            )
            .cornerRadius(12)
            .shadow(color: .black.opacity(0.3), radius: 10, y: 5)

            Spacer()
        }
        .padding(.horizontal, 20)
        .padding(.top, 60)
        .transition(.move(edge: .top).combined(with: .opacity))
    }
}

// MARK: - Tab Badge View
struct TabBadge: View {
    var body: some View {
        Circle()
            .fill(Color.red)
            .frame(width: 8, height: 8)
            .offset(x: -12, y: -2)
    }
}

// MARK: - New Card Badge
struct NewCardBadge: View {
    var body: some View {
        Text("NEW")
            .font(.system(size: 10, weight: .bold))
            .foregroundColor(.white)
            .padding(.horizontal, 6)
            .padding(.vertical, 3)
            .background(Color.red)
            .cornerRadius(4)
    }
}

#Preview {
    UpdateToastView(count: 3, isShowing: .constant(true))
}
