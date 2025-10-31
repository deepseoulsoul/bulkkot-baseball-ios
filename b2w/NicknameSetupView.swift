import SwiftUI

struct NicknameSetupView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var nicknameService = NicknameService.shared

    @State private var nickname = ""
    @State private var validationMessage = ""
    @State private var isValid = false
    @State private var isAvailable = false
    @State private var showError = false
    @State private var debounceTask: Task<Void, Never>?

    var body: some View {
        ZStack {
            Color(hex: "f8f8f8")
                .ignoresSafeArea()

            VStack(spacing: 32) {
                Spacer()

                // 타이틀
                VStack(spacing: 12) {
                    Image(systemName: "person.circle.fill")
                        .font(.system(size: 80))
                        .foregroundColor(.black.opacity(0.7))

                    Text("환영합니다!")
                        .font(.system(size: 28, weight: .bold))
                        .foregroundColor(.black)

                    Text("닉네임을 설정해주세요")
                        .font(.system(size: 17))
                        .foregroundColor(.gray)
                }

                // 입력 필드
                VStack(alignment: .leading, spacing: 12) {
                    // TextField
                    TextField("닉네임 입력", text: $nickname)
                        .font(.system(size: 17))
                        .foregroundColor(.black)
                        .padding()
                        .background(Color.white)
                        .cornerRadius(12)
                        .overlay(
                            RoundedRectangle(cornerRadius: 12)
                                .stroke(borderColor, lineWidth: 2)
                        )
                        .onChange(of: nickname) { newValue in
                            handleNicknameChange(newValue)
                        }
                        .autocapitalization(.none)
                        .disableAutocorrection(true)

                    // 피드백 메시지
                    HStack(spacing: 8) {
                        if nicknameService.isChecking {
                            ProgressView()
                                .scaleEffect(0.8)
                            Text("확인 중...")
                                .font(.system(size: 14))
                                .foregroundColor(.gray)
                        } else if !validationMessage.isEmpty {
                            Image(systemName: feedbackIcon)
                                .font(.system(size: 14))
                                .foregroundColor(feedbackColor)
                            Text(validationMessage)
                                .font(.system(size: 14))
                                .foregroundColor(feedbackColor)
                        }
                    }
                    .frame(height: 20)
                }
                .padding(.horizontal, 32)

                // 안내 문구
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) {
                        Image(systemName: "checkmark.circle")
                            .font(.system(size: 12))
                            .foregroundColor(.gray)
                        Text("2-10자")
                            .font(.system(size: 13))
                            .foregroundColor(.gray)
                    }
                    HStack(spacing: 8) {
                        Image(systemName: "checkmark.circle")
                            .font(.system(size: 12))
                            .foregroundColor(.gray)
                        Text("한글, 영문, 숫자, 언더스코어(_)")
                            .font(.system(size: 13))
                            .foregroundColor(.gray)
                    }
                    HStack(spacing: 8) {
                        Image(systemName: "exclamationmark.circle")
                            .font(.system(size: 12))
                            .foregroundColor(.orange)
                        Text("한 번만 설정 가능 (변경 불가)")
                            .font(.system(size: 13))
                            .foregroundColor(.orange)
                    }
                }
                .padding(.horizontal, 32)

                Spacer()

                // 시작하기 버튼
                Button(action: {
                    Task {
                        await setNickname()
                    }
                }) {
                    HStack(spacing: 8) {
                        if nicknameService.isSetting {
                            ProgressView()
                                .tint(.white)
                        } else {
                            Text("시작하기")
                                .font(.system(size: 17, weight: .semibold))
                            Image(systemName: "checkmark")
                                .font(.system(size: 17, weight: .semibold))
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(isSubmitEnabled ? Color.black : Color.gray.opacity(0.3))
                    .foregroundColor(.white)
                    .cornerRadius(12)
                }
                .disabled(!isSubmitEnabled)
                .padding(.horizontal, 32)
                .padding(.bottom, 50)
            }
        }
        .alert("오류", isPresented: $showError) {
            Button("확인", role: .cancel) { }
        } message: {
            Text(validationMessage)
        }
        .interactiveDismissDisabled() // 뒤로가기 제스처 비활성화
    }

    // MARK: - Computed Properties

    private var borderColor: Color {
        if nicknameService.isChecking {
            return .gray.opacity(0.3)
        } else if isValid && isAvailable {
            return .green
        } else if !validationMessage.isEmpty && !isValid {
            return .red
        } else {
            return .gray.opacity(0.3)
        }
    }

    private var feedbackIcon: String {
        if isValid && isAvailable {
            return "checkmark.circle.fill"
        } else {
            return "xmark.circle.fill"
        }
    }

    private var feedbackColor: Color {
        if isValid && isAvailable {
            return .green
        } else {
            return .red
        }
    }

    private var isSubmitEnabled: Bool {
        return isValid && isAvailable && !nicknameService.isChecking && !nicknameService.isSetting
    }

    // MARK: - Actions

    private func handleNicknameChange(_ newValue: String) {
        // 기존 debounce 작업 취소
        debounceTask?.cancel()

        // 초기화
        isValid = false
        isAvailable = false

        // 클라이언트 유효성 검사
        let validation = nicknameService.validateNickname(newValue)
        switch validation {
        case .valid:
            isValid = true
            // 중복 확인 (0.3초 debounce)
            debounceTask = Task {
                try? await Task.sleep(nanoseconds: 300_000_000) // 0.3초
                if !Task.isCancelled {
                    await checkAvailability(newValue)
                }
            }
        case .invalid(let message):
            validationMessage = message
            isValid = false
            isAvailable = false
        }
    }

    private func checkAvailability(_ nickname: String) async {
        let result = await nicknameService.checkNicknameAvailability(nickname)

        await MainActor.run {
            switch result {
            case .success(let available):
                if available {
                    validationMessage = "사용 가능한 닉네임입니다"
                    isAvailable = true
                } else {
                    validationMessage = "이미 사용 중인 닉네임입니다"
                    isAvailable = false
                }
            case .failure(let error):
                validationMessage = error.localizedDescription
                isAvailable = false
            }
        }
    }

    private func setNickname() async {
        let trimmed = nickname.trimmingCharacters(in: .whitespaces)
        let result = await nicknameService.setNickname(trimmed)

        await MainActor.run {
            switch result {
            case .success(let nickname):
                print("✅ [UI] 닉네임 설정 완료: \(nickname)")
                // 닉네임 설정 성공 - ProfileView의 onChange가 자동으로 모달을 닫음
                // dismiss()는 호출하지 않음 (ProfileView가 처리)
            case .failure(let error):
                // 에러 표시
                validationMessage = error.localizedDescription
                showError = true
            }
        }
    }
}

#Preview {
    NicknameSetupView()
}
