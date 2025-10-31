import SwiftUI

/// 데일리 체크인 카운트다운 타이머
struct CountdownTimerView: View {
    @ObservedObject private var pointsService = PointsService.shared
    @State private var currentTime = Date()

    let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        Text(pointsService.countdownText() ?? "TAP!")
            .font(.system(size: 13, weight: .bold))
            .foregroundColor(.black)
            .monospacedDigit()
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(Color.black.opacity(0.05))
            .cornerRadius(10)
            .onReceive(timer) { _ in
                currentTime = Date()

                // 카운트다운이 끝나면 상태 업데이트
                if let seconds = pointsService.secondsUntilNextCheckin(), seconds <= 0 {
                    Task {
                        // 서버에서 최신 체크인 상태 확인
                        _ = await pointsService.getCheckinStatus()
                    }
                }
            }
    }
}
