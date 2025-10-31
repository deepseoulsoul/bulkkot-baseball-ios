import UIKit

/// 햅틱 피드백 관리자
@MainActor
class HapticManager {
    static let shared = HapticManager()

    private init() {}

    // MARK: - 단일 햅틱
    /// 단순 충격 피드백
    func impact(style: UIImpactFeedbackGenerator.FeedbackStyle = .medium) {
        let generator = UIImpactFeedbackGenerator(style: style)
        generator.impactOccurred()
    }

    /// 성공 알림
    func success() {
        let generator = UINotificationFeedbackGenerator()
        generator.notificationOccurred(.success)
    }

    /// 경고 알림
    func warning() {
        let generator = UINotificationFeedbackGenerator()
        generator.notificationOccurred(.warning)
    }

    /// 에러 알림
    func error() {
        let generator = UINotificationFeedbackGenerator()
        generator.notificationOccurred(.error)
    }

    // MARK: - 카드 뽑기 햅틱 시퀀스
    /// 카드 포장지를 찢는 햅틱 피드백 시퀀스
    func playCardRipSequence() async {
        let generator = UIImpactFeedbackGenerator(style: .heavy)
        let pattern = UIConstants.Game.hapticPattern

        for (index, haptic) in pattern.enumerated() {
            if index > 0 {
                try? await Task.sleep(nanoseconds: UInt64(haptic.delay * 1_000_000_000))
            }
            generator.impactOccurred(intensity: haptic.intensity)
        }
    }

    // MARK: - 커스텀 시퀀스
    /// 커스텀 햅틱 시퀀스 재생
    /// - Parameter pattern: (지연시간(초), 강도) 배열
    func playCustomSequence(_ pattern: [(delay: Double, intensity: CGFloat)]) async {
        let generator = UIImpactFeedbackGenerator(style: .heavy)

        for (index, haptic) in pattern.enumerated() {
            if index > 0 {
                try? await Task.sleep(nanoseconds: UInt64(haptic.delay * 1_000_000_000))
            }
            generator.impactOccurred(intensity: haptic.intensity)
        }
    }
}
