import SwiftUI

/// MVP 투표 마감 카운트다운 타이머 (API voteEndTime 기준)
struct MvpCountdownView: View {
    @ObservedObject private var service = MvpService.shared
    var textColor: Color = .black
    var backgroundColor: Color = Color.black.opacity(0.05)

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1.0)) { context in
            Group {
                if let game = service.todayGame?.game {
                    if !game.hasStarted {
                        // 경기 시작 전
                        Text("예정")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(.gray)
                    } else if service.isVoteDeadlinePassed() {
                        // 마감되었을 때
                        Text("마감")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(.gray)
                    } else {
                        // 카운트다운 표시
                        Text(service.mvpCountdownText())
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(textColor)
                            .monospacedDigit()
                    }
                } else {
                    // 경기 데이터가 없을 때
                    Text("예정")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(.gray)
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(backgroundColor)
            .cornerRadius(10)
        }
    }
}

#Preview {
    MvpCountdownView()
}
