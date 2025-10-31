import SwiftUI

// MARK: - Toast Types

enum ToastType {
    case points(Int)
    case tickets(Int)
    case cards(Int)
    case coins(Int)
    case levelUp(Int, String)
    case collectionComplete  // 컬렉션 100% 달성
    case success(String)
    case error(String)
    case info(String)

    var icon: String {
        switch self {
        case .points: return "checkmark.circle.fill"
        case .tickets: return "checkmark.circle.fill"
        case .cards: return "checkmark.circle.fill"
        case .coins: return "checkmark.circle.fill"
        case .levelUp: return "arrow.up.circle.fill"
        case .collectionComplete: return "trophy.fill"
        case .success: return "checkmark.circle.fill"
        case .error: return "xmark.circle.fill"
        case .info: return "info.circle.fill"
        }
    }

    var color: Color {
        switch self {
        case .points: return .orange
        case .tickets: return .blue
        case .cards: return .purple
        case .coins: return .yellow
        case .levelUp: return .purple
        case .collectionComplete: return .yellow
        case .success: return .green
        case .error: return .red
        case .info: return .gray
        }
    }

    var title: String {
        switch self {
        case .points(let amount):
            return "+\(amount) 포인트"
        case .tickets(let amount):
            return "+\(amount) 카드팩"
        case .cards(let amount):
            return "+\(amount) 카드"
        case .coins(let amount):
            return "+\(amount) 코인"
        case .levelUp(let level, _):
            return "레벨 \(level) 달성!"
        case .collectionComplete:
            return "컬렉션 100% 달성!"
        case .success(let message):
            return message
        case .error(let message):
            return message
        case .info(let message):
            return message
        }
    }

    var subtitle: String? {
        switch self {
        case .levelUp(_, let name):
            return name
        case .collectionComplete:
            return "모든 선수를 수집했습니다"
        default:
            return nil
        }
    }
}

// MARK: - Toast View

struct ToastView: View {
    let type: ToastType
    @Binding var isShowing: Bool
    @State private var appeared = false

    var body: some View {
        VStack {
            if appeared {
                HStack(spacing: 12) {
                    // Icon
                    Image(systemName: type.icon)
                        .font(.system(size: 22, weight: .bold))
                        .foregroundColor(.white)

                    // Content
                    VStack(alignment: .leading, spacing: 2) {
                        Text(type.title)
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(.white)

                        if let subtitle = type.subtitle {
                            Text(subtitle)
                                .font(.system(size: 13, weight: .medium))
                                .foregroundColor(.white.opacity(0.9))
                        }
                    }

                    Spacer()
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 14)
                .background(
                    RoundedRectangle(cornerRadius: 14)
                        .fill(Color.black)
                        .shadow(color: Color.black.opacity(0.3), radius: 8, x: 0, y: 4)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 14)
                        .stroke(Color.white.opacity(0.15), lineWidth: 1)
                )
                .padding(.horizontal, 16)
                .transition(.asymmetric(
                    insertion: .move(edge: .top).combined(with: .opacity),
                    removal: .move(edge: .top).combined(with: .opacity)
                ))
            }

            Spacer()
        }
        .padding(.top, 0)
        .onAppear {
            // Haptic feedback
            let generator = UINotificationFeedbackGenerator()
            switch type {
            case .points, .tickets, .cards, .coins, .levelUp, .collectionComplete, .success:
                generator.notificationOccurred(.success)
            case .error:
                generator.notificationOccurred(.error)
            case .info:
                generator.notificationOccurred(.warning)
            }

            // Show toast with animation
            withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
                appeared = true
            }

            // Auto dismiss after 2 seconds
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                    appeared = false
                }

                // Wait for animation to complete before setting isShowing to false
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                    isShowing = false
                }
            }
        }
    }
}

// MARK: - Toast Manager

@MainActor
class ToastManager: ObservableObject {
    static let shared = ToastManager()

    @Published var currentToast: ToastType?
    @Published var isShowing = false

    private var toastQueue: [ToastType] = []
    private var isProcessing = false

    private init() {}

    func show(_ type: ToastType) {
        toastQueue.append(type)
        processQueue()
    }

    func showPoints(_ amount: Int) {
        show(.points(amount))
    }

    func showTickets(_ amount: Int) {
        show(.tickets(amount))
    }

    func showCards(_ amount: Int) {
        show(.cards(amount))
    }

    func showCoins(_ amount: Int) {
        show(.coins(amount))
    }

    func showLevelUp(_ level: Int, _ name: String) {
        show(.levelUp(level, name))
    }

    func showCollectionComplete() {
        show(.collectionComplete)
    }

    func showSuccess(_ message: String) {
        show(.success(message))
    }

    func showError(_ message: String) {
        show(.error(message))
    }

    func showInfo(_ message: String) {
        show(.info(message))
    }

    private func processQueue() {
        guard !isProcessing, !toastQueue.isEmpty else { return }

        isProcessing = true
        let toast = toastQueue.removeFirst()

        currentToast = toast
        isShowing = true

        // Wait for toast to disappear (2.5 seconds total: 2.0s display + 0.5s animation)
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
            self.currentToast = nil
            self.isShowing = false
            self.isProcessing = false

            // Process next toast after a short delay
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                self.processQueue()
            }
        }
    }
}

// MARK: - Toast Modifier

struct ToastModifier: ViewModifier {
    @ObservedObject var toastManager = ToastManager.shared

    func body(content: Content) -> some View {
        ZStack {
            content

            if toastManager.isShowing, let toast = toastManager.currentToast {
                ToastView(type: toast, isShowing: $toastManager.isShowing)
                    .zIndex(999)
            }
        }
    }
}

extension View {
    func toast() -> some View {
        modifier(ToastModifier())
    }
}

// MARK: - Preview

#Preview {
    VStack(spacing: 20) {
        Button("Show Points") {
            ToastManager.shared.showPoints(50)
        }

        Button("Show Tickets") {
            ToastManager.shared.showTickets(3)
        }

        Button("Show Level Up") {
            ToastManager.shared.showLevelUp(5, "레전드")
        }

        Button("Show Success") {
            ToastManager.shared.showSuccess("게시글이 작성되었습니다")
        }
    }
    .toast()
}
