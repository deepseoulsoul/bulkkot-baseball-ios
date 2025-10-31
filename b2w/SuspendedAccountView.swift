import SwiftUI

struct SuspendedAccountView: View {
    let suspendReason: String
    @ObservedObject private var authManager = GoogleSignInManager.shared
    @State private var isLoggingOut = false

    var body: some View {
        ZStack {
            Color.black.opacity(0.9)
                .ignoresSafeArea()

            VStack(spacing: 32) {
                Spacer()

                // 아이콘
                ZStack {
                    Circle()
                        .fill(Color.red.opacity(0.2))
                        .frame(width: 120, height: 120)

                    Image(systemName: "exclamationmark.shield.fill")
                        .font(.system(size: 60))
                        .foregroundColor(.red)
                }

                // 메시지
                VStack(spacing: 16) {
                    Text("계정이 정지되었습니다")
                        .font(.system(size: 28, weight: .bold))
                        .foregroundColor(.white)

                    VStack(spacing: 8) {
                        Text("정지 사유")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundColor(.gray)

                        Text(suspendReason)
                            .font(.system(size: 16))
                            .foregroundColor(.white)
                            .padding(.horizontal, 24)
                            .padding(.vertical, 16)
                            .background(Color.white.opacity(0.1))
                            .cornerRadius(12)
                            .multilineTextAlignment(.center)
                    }
                    .padding(.horizontal, 20)
                }

                Spacer()

                // 로그아웃 버튼
                Button(action: {
                    isLoggingOut = true
                    Task {
                        await authManager.signOut()
                        isLoggingOut = false
                    }
                }) {
                    HStack(spacing: 8) {
                        if isLoggingOut {
                            ProgressView()
                                .tint(.white)
                        } else {
                            Image(systemName: "rectangle.portrait.and.arrow.right")
                                .font(.system(size: 18))
                            Text("로그아웃")
                                .font(.system(size: 17, weight: .semibold))
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(Color.white.opacity(0.2))
                    .foregroundColor(.white)
                    .cornerRadius(12)
                }
                .disabled(isLoggingOut)
                .padding(.horizontal, 20)
                .padding(.bottom, 50)
            }
        }
    }
}

#Preview {
    SuspendedAccountView(suspendReason: "부적절한 언어 사용으로 인한 정지 처분입니다.")
}
