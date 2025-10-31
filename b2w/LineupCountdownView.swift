import SwiftUI

/// 라인업 예상 게임 카운트다운 타이머 (API deadline 기준)
struct LineupCountdownView: View {
    @ObservedObject private var service = LineupPredictionService.shared
    @State private var currentTime = Date()

    let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        Group {
            if let game = service.todayGame?.game, !game.deadline.isEmpty {
                if service.isDeadlinePassed() {
                    // 마감되었을 때
                    Text("마감")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(.gray)
                } else {
                    // 카운트다운 표시
                    Text(service.lineupCountdownText())
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(.black)
                        .monospacedDigit()
                }
            } else {
                // 경기 데이터가 없거나 deadline이 없을 때
                Text("예정")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(.gray)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(Color.black.opacity(0.05))
        .cornerRadius(10)
        .onReceive(timer) { _ in
            currentTime = Date()
        }
    }
}

#Preview {
    LineupCountdownView()
}
