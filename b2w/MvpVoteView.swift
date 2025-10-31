import SwiftUI

struct MvpVoteView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var service = MvpService.shared
    @State private var selectedPlayerId: Int? = nil
    @State private var isSubmitting = false

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            if let todayGame = service.todayGame {
                if todayGame.hasGame, let game = todayGame.game {
                    ScrollView {
                        VStack(spacing: 20) {
                            // 경기 정보
                            gameInfoSection(game: game)

                            // 투표 불가 상태 안내 (투표 시작 전/마감/종료)
                            if !game.canVote && service.myVote == nil {
                                voteStatusMessage(game: game)
                            }

                            // 투표 마감 카운트다운
                            if game.canVote {
                                countdownSection(game: game)
                            }

                            // 내 투표 정보 (이미 투표한 경우)
                            if let myVote = service.myVote {
                                myVoteSection(myVote: myVote)
                            }

                            // 투표 결과 (선수 선택 위에 표시)
                            if service.voteResults != nil {
                                resultsSection()
                            }

                            // 선수 목록 (항상 표시)
                            playersSection(game: game)

                            // 투표 버튼 (투표 가능하고 선수를 선택한 경우)
                            if game.canVote && selectedPlayerId != nil {
                                voteButton(game: game)
                            }
                        }
                        .padding()
                        .padding(.bottom, 60) // 탭바에 가려지지 않도록 하단 여백 추가
                    }
                } else {
                    noGameView(message: todayGame.message ?? "오늘은 경기가 없습니다")
                }
            } else {
                loadingView()
            }
        }
        .navigationTitle("MVP 투표")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(true)
        .toolbarBackground(.ultraThinMaterial, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "chevron.left")
                        .foregroundColor(.white)
                }
            }
        }
        .gesture(
            DragGesture()
                .onEnded { value in
                    if value.translation.width > 100 {
                        dismiss()
                    }
                }
        )
        .onAppear {
            Task {
                await service.fetchTodayGame()
                if let gameId = service.todayGame?.game?.id {
                    await service.fetchMyVote(gameId: gameId)
                    await service.fetchVoteResults(gameId: gameId)
                }
            }
        }
    }

    // MARK: - Game Info Section
    @ViewBuilder
    private func gameInfoSection(game: MvpGame) -> some View {
        VStack(spacing: 8) {
            Text(game.formattedDate)
                .font(.system(size: 16, weight: .semibold))
                .foregroundColor(.white.opacity(0.8))

            HStack(spacing: 12) {
                Text("불꽃파이터즈")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundColor(.white)

                Text("vs")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundColor(.white.opacity(0.6))

                Text(game.cleanOpponent)
                    .font(.system(size: 20, weight: .bold))
                    .foregroundColor(.white)
            }

            Text("경기 시작: \(game.formattedGameTime)")
                .font(.system(size: 14))
                .foregroundColor(.white.opacity(0.6))
        }
        .padding()
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color.white.opacity(0.05))
        )
    }

    // MARK: - Countdown Section
    @ViewBuilder
    private func countdownSection(game: MvpGame) -> some View {
        VStack(spacing: 8) {
            Text("투표 마감까지")
                .font(.system(size: 14))
                .foregroundColor(.white.opacity(0.8))

            MvpCountdownView(textColor: .white, backgroundColor: Color.white.opacity(0.15))
        }
        .padding()
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color.red.opacity(0.15))
                .overlay(
                    RoundedRectangle(cornerRadius: 16)
                        .stroke(Color.red.opacity(0.3), lineWidth: 1)
                )
        )
    }

    // MARK: - My Vote Section
    @ViewBuilder
    private func myVoteSection(myVote: MyVote) -> some View {
        VStack(spacing: 12) {
            HStack {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundColor(.green)
                Text("투표 완료")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(.white)
                Spacer()

                // 투표 변경 안내 (투표 가능한 경우에만)
                if let game = service.todayGame?.game, game.canVote {
                    Text("아래에서 다시 선택하여 변경 가능")
                        .font(.system(size: 12))
                        .foregroundColor(.white.opacity(0.6))
                }
            }

            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(myVote.playerName)
                        .font(.system(size: 18, weight: .bold))
                        .foregroundColor(.white)

                    Text(positionText(myVote.position))
                        .font(.system(size: 14))
                        .foregroundColor(.white.opacity(0.6))
                }
                Spacer()
            }
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color.green.opacity(0.15))
                .overlay(
                    RoundedRectangle(cornerRadius: 16)
                        .stroke(Color.green.opacity(0.3), lineWidth: 1)
                )
        )
    }

    // MARK: - Players Section
    @ViewBuilder
    private func playersSection(game: MvpGame) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("선수 선택")
                .font(.system(size: 18, weight: .bold))
                .foregroundColor(.white)

            // 전체 선수 리스트 (포지션별 구분 없이)
            VStack(spacing: 12) {
                ForEach(game.lineup) { player in
                    playerRow(player: player, canVote: game.canVote)
                }
            }
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color.white.opacity(0.05))
        )
    }

    // MARK: - Player Row
    @ViewBuilder
    private func playerRow(player: MvpPlayer, canVote: Bool) -> some View {
        Button {
            if canVote {
                selectedPlayerId = player.id
            }
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(player.name)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(.white)

                    Text(player.displayPosition)
                        .font(.system(size: 13))
                        .foregroundColor(.white.opacity(0.6))
                }

                Spacer()

                if canVote {
                    if selectedPlayerId == player.id {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundColor(.blue)
                            .font(.system(size: 24))
                    } else if service.myVote?.playerId == player.id {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundColor(.green)
                            .font(.system(size: 24))
                    } else {
                        Image(systemName: "circle")
                            .foregroundColor(.white.opacity(0.3))
                            .font(.system(size: 24))
                    }
                }
            }
            .padding()
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(selectedPlayerId == player.id ? Color.blue.opacity(0.2) :
                          (service.myVote?.playerId == player.id ? Color.green.opacity(0.1) : Color.white.opacity(0.05)))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(selectedPlayerId == player.id ? Color.blue :
                                    (service.myVote?.playerId == player.id ? Color.green.opacity(0.5) : Color.clear),
                                    lineWidth: 2)
                    )
            )
        }
        .disabled(!canVote)
    }

    // MARK: - Vote Button
    @ViewBuilder
    private func voteButton(game: MvpGame) -> some View {
        Button {
            guard let playerId = selectedPlayerId else { return }
            isSubmitting = true

            // 투표 전에 기존 투표가 있었는지 체크
            let hadPreviousVote = service.myVote != nil

            Task {
                let response = await service.submitVote(gameId: game.id, playerId: playerId)
                isSubmitting = false

                if response?.success == true {
                    // 투표 성공 시 결과 갱신
                    await service.fetchVoteResults(gameId: game.id)

                    if hadPreviousVote {
                        ToastManager.shared.showSuccess("투표가 변경되었습니다")
                    } else {
                        ToastManager.shared.showSuccess("투표가 완료되었습니다")
                    }

                    // 선택 초기화
                    selectedPlayerId = nil
                } else if let error = response?.error {
                    ToastManager.shared.showError(error.message)
                }
            }
        } label: {
            HStack {
                if isSubmitting {
                    ProgressView()
                        .progressViewStyle(CircularProgressViewStyle(tint: .white))
                } else {
                    Text(service.myVote != nil ? "투표 변경하기" : "투표하기")
                        .font(.system(size: 18, weight: .bold))
                }
            }
            .frame(maxWidth: .infinity)
            .padding()
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color.blue)
            )
            .foregroundColor(.white)
        }
        .disabled(isSubmitting)
    }

    // MARK: - Results Section
    @ViewBuilder
    private func resultsSection() -> some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("투표 결과")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(.white)

                Spacer()

                if let voteResults = service.voteResults {
                    Text("총 \(voteResults.totalVotes)표")
                        .font(.system(size: 14))
                        .foregroundColor(.white.opacity(0.6))
                }
            }

            if let voteResults = service.voteResults {
                ForEach(voteResults.results) { result in
                    resultRow(result: result, totalVotes: voteResults.totalVotes)
                }
            } else {
                Text("투표 결과를 불러오는 중...")
                    .font(.system(size: 14))
                    .foregroundColor(.white.opacity(0.6))
            }
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color.white.opacity(0.05))
        )
    }

    // MARK: - Result Row
    @ViewBuilder
    private func resultRow(result: VoteResult, totalVotes: Int) -> some View {
        VStack(spacing: 8) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(result.playerName)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(.white)

                    Text(positionText(result.position))
                        .font(.system(size: 13))
                        .foregroundColor(.white.opacity(0.6))
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 4) {
                    Text("\(result.voteCount)표")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(.white)

                    Text(String(format: "%.1f%%", result.votePercentage))
                        .font(.system(size: 13))
                        .foregroundColor(.white.opacity(0.6))
                }
            }

            // 진행률 바
            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 4)
                        .fill(Color.white.opacity(0.1))
                        .frame(width: geometry.size.width, height: 8)

                    RoundedRectangle(cornerRadius: 4)
                        .fill(Color.blue)
                        .frame(width: geometry.size.width * CGFloat(result.votePercentage / 100), height: 8)
                }
            }
            .frame(height: 8)
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color.white.opacity(0.05))
        )
    }

    // MARK: - No Game View
    @ViewBuilder
    private func noGameView(message: String) -> some View {
        VStack(spacing: 16) {
            Image(systemName: "calendar.badge.exclamationmark")
                .font(.system(size: 60))
                .foregroundColor(.white.opacity(0.3))

            Text(message)
                .font(.system(size: 16))
                .foregroundColor(.white.opacity(0.6))
        }
    }

    // MARK: - Loading View
    @ViewBuilder
    private func loadingView() -> some View {
        VStack(spacing: 16) {
            ProgressView()
                .progressViewStyle(CircularProgressViewStyle(tint: .white))

            Text("로딩 중...")
                .font(.system(size: 16))
                .foregroundColor(.white.opacity(0.6))
        }
    }

    // MARK: - Vote Status Message
    @ViewBuilder
    private func voteStatusMessage(game: MvpGame) -> some View {
        VStack(spacing: 8) {
            Image(systemName: "info.circle.fill")
                .font(.system(size: 40))
                .foregroundColor(.orange.opacity(0.8))

            if !game.hasStarted {
                Text("투표 시작 전입니다")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(.white)
                Text("경기 시작 후 투표가 가능합니다")
                    .font(.system(size: 14))
                    .foregroundColor(.white.opacity(0.6))
            } else if game.hasEnded {
                Text("투표가 종료되었습니다")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(.white)
            } else if game.isClosed {
                Text("투표가 마감되었습니다")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(.white)
            }
        }
        .frame(maxWidth: .infinity)
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color.orange.opacity(0.15))
                .overlay(
                    RoundedRectangle(cornerRadius: 16)
                        .stroke(Color.orange.opacity(0.3), lineWidth: 1)
                )
        )
    }

    // MARK: - Helper
    private func positionText(_ position: String) -> String {
        switch position {
        case "pitcher": return "투수"
        case "catcher": return "포수"
        case "infielder": return "내야수"
        case "outfielder": return "외야수"
        default: return position
        }
    }
}

#Preview {
    MvpVoteView()
}
