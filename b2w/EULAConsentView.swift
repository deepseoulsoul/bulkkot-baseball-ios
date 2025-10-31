import SwiftUI

struct EULAConsentView: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var viewModel = EULAConsentViewModel()

    var body: some View {
        NavigationView {
            ZStack {
                // 배경색
                Color.white.ignoresSafeArea()

                ScrollView {
                    VStack(alignment: .leading, spacing: 24) {
                        // 헤더
                        VStack(alignment: .leading, spacing: 12) {
                            Text("서비스 이용을 위해\n약관 동의가 필요합니다")
                                .font(.system(size: 24, weight: .bold))
                                .foregroundColor(.black)

                            Text("불꽃야구 Fans 서비스를 이용하시려면\n아래 약관에 동의해주세요.")
                                .font(.system(size: 14))
                                .foregroundColor(.gray)
                        }
                        .padding(.top, 20)
                        .padding(.horizontal, 20)

                        Divider()
                            .padding(.horizontal, 20)

                        // 전체 동의
                        Button(action: {
                            viewModel.toggleAllAgreements()
                        }) {
                            HStack(spacing: 12) {
                                Image(systemName: viewModel.allAgreed ? "checkmark.circle.fill" : "circle")
                                    .font(.system(size: 24))
                                    .foregroundColor(viewModel.allAgreed ? .blue : .gray.opacity(0.3))

                                Text("전체 동의")
                                    .font(.system(size: 16, weight: .semibold))
                                    .foregroundColor(.black)

                                Spacer()
                            }
                            .padding(.horizontal, 20)
                            .padding(.vertical, 16)
                            .background(Color.gray.opacity(0.05))
                            .cornerRadius(12)
                        }
                        .padding(.horizontal, 20)

                        // 개별 약관 동의
                        VStack(spacing: 16) {
                            // 이용약관 (필수)
                            AgreementRow(
                                isAgreed: $viewModel.agreedToTerms,
                                title: "이용약관",
                                isRequired: true,
                                onDetailTap: {
                                    viewModel.showTermsDetail = true
                                }
                            )

                            // 개인정보 처리방침 (필수)
                            AgreementRow(
                                isAgreed: $viewModel.agreedToPrivacy,
                                title: "개인정보 처리방침",
                                isRequired: true,
                                onDetailTap: {
                                    viewModel.showPrivacyDetail = true
                                }
                            )

                            // 만 14세 이상 (필수)
                            AgreementRow(
                                isAgreed: $viewModel.agreedToAge,
                                title: "만 14세 이상입니다",
                                isRequired: true,
                                onDetailTap: nil
                            )

                            // 마케팅 정보 수신 (선택)
                            AgreementRow(
                                isAgreed: $viewModel.agreedToMarketing,
                                title: "마케팅 정보 수신 동의",
                                isRequired: false,
                                onDetailTap: nil
                            )
                        }
                        .padding(.horizontal, 20)

                        Spacer(minLength: 100)
                    }
                }

                // 하단 동의 버튼
                VStack {
                    Spacer()

                    Button(action: {
                        Task {
                            await viewModel.submitConsent()
                        }
                    }) {
                        HStack {
                            if viewModel.isSubmitting {
                                ProgressView()
                                    .progressViewStyle(CircularProgressViewStyle(tint: .white))
                            } else {
                                Text("동의하고 시작하기")
                                    .font(.system(size: 17, weight: .semibold))
                            }
                        }
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 56)
                        .background(viewModel.canSubmit ? Color.blue : Color.gray.opacity(0.3))
                        .cornerRadius(12)
                    }
                    .disabled(!viewModel.canSubmit || viewModel.isSubmitting)
                    .padding(.horizontal, 20)
                    .padding(.bottom, 20)
                    .background(
                        Color.white
                            .shadow(color: Color.black.opacity(0.1), radius: 10, y: -5)
                    )
                }
            }
            .navigationBarHidden(true)
        }
        .interactiveDismissDisabled(true)
        .sheet(isPresented: $viewModel.showTermsDetail) {
            TermsDetailView(title: "이용약관", content: viewModel.termsContent)
        }
        .sheet(isPresented: $viewModel.showPrivacyDetail) {
            TermsDetailView(title: "개인정보 처리방침", content: viewModel.privacyContent)
        }
        .alert("오류", isPresented: $viewModel.showErrorAlert) {
            Button("확인", role: .cancel) {}
        } message: {
            Text(viewModel.errorMessage)
        }
    }
}

// MARK: - Agreement Row

struct AgreementRow: View {
    @Binding var isAgreed: Bool
    let title: String
    let isRequired: Bool
    let onDetailTap: (() -> Void)?

    var body: some View {
        HStack(spacing: 12) {
            Button(action: {
                isAgreed.toggle()
            }) {
                Image(systemName: isAgreed ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 22))
                    .foregroundColor(isAgreed ? .blue : .gray.opacity(0.3))
            }

            HStack(spacing: 4) {
                Text(title)
                    .font(.system(size: 15))
                    .foregroundColor(.black)

                if isRequired {
                    Text("(필수)")
                        .font(.system(size: 13))
                        .foregroundColor(.red)
                } else {
                    Text("(선택)")
                        .font(.system(size: 13))
                        .foregroundColor(.gray)
                }
            }

            Spacer()

            if let onDetailTap = onDetailTap {
                Button(action: onDetailTap) {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 14))
                        .foregroundColor(.gray)
                }
            }
        }
    }
}

// MARK: - Terms Detail View

struct TermsDetailView: View {
    @Environment(\.dismiss) private var dismiss
    let title: String
    let content: String

    var body: some View {
        NavigationView {
            ZStack {
                // 배경색
                Color.white.ignoresSafeArea()

                ScrollView {
                    Text(content)
                        .font(.system(size: 14))
                        .foregroundColor(.black)
                        .padding(20)
                }
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("닫기") {
                        dismiss()
                    }
                }
            }
        }
    }
}

// MARK: - View Model

@MainActor
class EULAConsentViewModel: ObservableObject {
    @Published var agreedToTerms = false
    @Published var agreedToPrivacy = false
    @Published var agreedToAge = false
    @Published var agreedToMarketing = false

    @Published var showTermsDetail = false
    @Published var showPrivacyDetail = false

    @Published var isSubmitting = false
    @Published var showErrorAlert = false
    @Published var errorMessage = ""

    // 전체 동의 여부
    var allAgreed: Bool {
        agreedToTerms && agreedToPrivacy && agreedToAge && agreedToMarketing
    }

    // 필수 항목 동의 여부 (제출 가능 여부)
    var canSubmit: Bool {
        agreedToTerms && agreedToPrivacy && agreedToAge
    }

    // 약관 내용 (실제로는 서버에서 가져오거나 별도 파일로 관리)
    let termsContent = """
    제1조 (목적)
    본 약관은 불꽃야구 Fans(이하 "회사")가 제공하는 서비스의 이용과 관련하여 회사와 회원 간의 권리, 의무 및 책임사항, 기타 필요한 사항을 규정함을 목적으로 합니다.

    제2조 (정의)
    1. "서비스"란 회사가 제공하는 불꽃야구 Fans 애플리케이션 및 관련 제반 서비스를 의미합니다.
    2. "회원"이란 본 약관에 동의하고 회사와 서비스 이용계약을 체결한 자를 말합니다.
    3. "게시물"이란 회원이 서비스에 게시한 문자, 사진, 영상 및 각종 파일과 링크 등을 의미합니다.

    제3조 (약관의 효력 및 변경)
    1. 본 약관은 서비스를 이용하고자 하는 모든 회원에게 그 효력이 발생합니다.
    2. 회사는 필요한 경우 관련 법령을 위배하지 않는 범위에서 본 약관을 변경할 수 있습니다.

    제4조 (서비스의 제공 및 변경)
    1. 회사는 다음과 같은 서비스를 제공합니다:
       - 야구 카드 수집 및 관리
       - 커뮤니티 게시판
       - 사용자 간 카드 배틀
       - 기타 회사가 정하는 서비스
    2. 회사는 서비스의 내용을 변경할 수 있으며, 변경 시 사전에 공지합니다.

    제5조 (회원의 의무 및 부적절한 콘텐츠 금지)
    1. 회원은 다음 행위를 하여서는 안 되며, 이를 위반할 경우 즉시 계정 정지 및 영구 제재 조치될 수 있습니다:
       - 타인의 정보 도용
       - 허위 정보 게시
       - 저작권 등 타인의 권리 침해
       - 음란물, 폭력적, 혐오적, 차별적 콘텐츠 게시
       - 욕설, 비방, 명예훼손, 괴롭힘
       - 불법적이거나 위협적인 콘텐츠
       - 스팸 또는 상업적 광고
       - 서비스 운영 방해
    2. 회사는 부적절한 콘텐츠에 대해 무관용 원칙을 적용하며, 신고된 콘텐츠는 24시간 이내에 검토하고 조치합니다.
    3. 회원은 부적절한 콘텐츠를 발견 시 즉시 신고할 수 있으며, 회사는 신고된 콘텐츠를 신속히 삭제하고 해당 사용자를 제재합니다.
    4. 회원은 관계법령, 본 약관, 이용안내 및 서비스와 관련하여 공지한 주의사항을 준수하여야 합니다.

    제6조 (콘텐츠 신고 및 조치)
    1. 회원은 앱 내 신고 기능을 통해 부적절한 콘텐츠를 신고할 수 있습니다.
    2. 회사는 신고된 콘텐츠를 24시간 이내에 검토하고, 부적절하다고 판단될 경우 즉시 삭제합니다.
    3. 부적절한 콘텐츠를 게시한 회원은 경고 없이 계정 정지 또는 영구 제재될 수 있습니다.
    4. 회원은 다른 회원을 차단하여 해당 회원의 콘텐츠를 보지 않을 수 있습니다.

    제7조 (서비스 이용 제한)
    회사는 회원이 본 약관을 위반한 경우 서비스 이용을 제한하거나 계약을 해지할 수 있습니다.

    제8조 (개인정보보호)
    회사는 관련 법령이 정하는 바에 따라 회원의 개인정보를 보호하기 위해 노력합니다.

    제9조 (면책조항)
    1. 회사는 천재지변, 전쟁, 기타 불가항력으로 인하여 서비스를 제공할 수 없는 경우 책임이 면제됩니다.
    2. 회사는 회원 간 또는 회원과 제3자 간에 발생한 분쟁에 대해 책임을 지지 않습니다.

    부칙
    본 약관은 2025년 1월 1일부터 시행합니다.
    """

    let privacyContent = """
    개인정보 처리방침

    불꽃야구 Fans(이하 "회사")는 정보통신망 이용촉진 및 정보보호 등에 관한 법률, 개인정보보호법 등 관련 법령상의 개인정보보호 규정을 준수합니다.

    제1조 (개인정보의 수집 및 이용 목적)
    회사는 다음의 목적을 위하여 개인정보를 처리합니다:
    1. 회원 가입 및 관리
    2. 서비스 제공
    3. 고객 문의 응대
    4. 마케팅 및 광고 (선택 동의 시)

    제2조 (수집하는 개인정보의 항목)
    회사는 다음의 개인정보를 수집합니다:
    1. 필수 항목: 이메일, 이름, 프로필 사진 (Google 계정 정보)
    2. 선택 항목: 닉네임, 사용자 지정 프로필 사진
    3. 자동 수집 항목: 서비스 이용기록, 접속 로그, 쿠키, 기기정보

    제3조 (개인정보의 보유 및 이용기간)
    회사는 회원 탈퇴 시까지 개인정보를 보유하며, 탈퇴 후 즉시 파기합니다.
    단, 관련 법령에 따라 일정 기간 보존이 필요한 경우 해당 기간 동안 보관합니다.

    제4조 (개인정보의 제3자 제공)
    회사는 원칙적으로 회원의 개인정보를 제3자에게 제공하지 않습니다.
    단, 다음의 경우는 예외로 합니다:
    1. 회원의 사전 동의가 있는 경우
    2. 법령의 규정에 의거하거나, 수사 목적으로 법령에 정해진 절차와 방법에 따라 수사기관의 요구가 있는 경우

    제5조 (개인정보의 파기)
    회사는 개인정보 보유기간의 경과, 처리목적 달성 등 개인정보가 불필요하게 되었을 때에는 지체없이 해당 개인정보를 파기합니다.

    제6조 (이용자 및 법정대리인의 권리)
    회원은 언제든지 자신의 개인정보를 조회하거나 수정할 수 있으며, 회원 탈퇴를 통해 개인정보의 삭제를 요청할 수 있습니다.

    제7조 (개인정보 보호책임자)
    회사는 개인정보 처리에 관한 업무를 총괄해서 책임지고, 개인정보 처리와 관련한 정보주체의 불만처리 및 피해구제를 위하여 아래와 같이 개인정보 보호책임자를 지정하고 있습니다.

    개인정보 보호책임자
    - 이메일: support@yadug.club

    제8조 (개인정보 처리방침의 변경)
    본 개인정보 처리방침은 법령, 정책 또는 보안기술의 변경에 따라 내용의 추가, 삭제 및 수정이 있을 시에는 시행하기 최소 7일 전에 공지사항을 통해 알려드립니다.

    공고일자: 2025년 1월 1일
    시행일자: 2025년 1월 1일
    """

    func toggleAllAgreements() {
        let newValue = !allAgreed
        agreedToTerms = newValue
        agreedToPrivacy = newValue
        agreedToAge = newValue
        agreedToMarketing = newValue
    }

    func submitConsent() async {
        guard canSubmit else { return }

        isSubmitting = true
        defer { isSubmitting = false }

        // 서버에 동의 정보 전송
        guard let url = URL(string: "\(APIConfig.apiBaseURL)/users/accept-terms") else {
            errorMessage = "잘못된 URL입니다"
            showErrorAlert = true
            return
        }

        guard let token = KeychainManager.shared.getAccessToken() else {
            errorMessage = "로그인이 필요합니다"
            showErrorAlert = true
            return
        }

        do {
            var request = URLRequest(url: url)
            request.httpMethod = "POST"
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")

            let body: [String: Any] = [
                "agreedToTerms": agreedToTerms,
                "agreedToPrivacy": agreedToPrivacy,
                "agreedToAge": agreedToAge,
                "agreedToMarketing": agreedToMarketing,
                "acceptedAt": ISO8601DateFormatter().string(from: Date())
            ]
            request.httpBody = try JSONSerialization.data(withJSONObject: body)

            let (data, response) = try await URLSession.shared.data(for: request)

            guard let httpResponse = response as? HTTPURLResponse else {
                errorMessage = "잘못된 응답입니다"
                showErrorAlert = true
                return
            }

            if (200...299).contains(httpResponse.statusCode) {
                // 성공 - 프로필 새로고침 (반드시 완료될 때까지 대기)
                print("✅ [EULA] 서버 동의 처리 성공, 프로필 새로고침 시작...")
                await GoogleSignInManager.shared.fetchUserProfile()

                // 프로필 업데이트 확인
                print("✅ [EULA] 프로필 새로고침 완료 - hasAcceptedTerms: \(GoogleSignInManager.shared.userProfile?.hasAcceptedTerms ?? false)")

                // Toast 메시지 표시
                await MainActor.run {
                    ToastManager.shared.showSuccess("약관 동의가 완료되었습니다")
                }

                // 화면은 authManager.userProfile 변경으로 자동으로 닫힘
                print("✅ [EULA] 약관 동의 완료 - 화면이 자동으로 닫혀야 함")
            } else {
                if let errorString = String(data: data, encoding: .utf8) {
                    print("❌ [EULA] 에러 응답: \(errorString)")
                }
                errorMessage = "약관 동의 처리 중 오류가 발생했습니다"
                showErrorAlert = true
            }
        } catch {
            errorMessage = "약관 동의 실패: \(error.localizedDescription)"
            showErrorAlert = true
        }
    }
}

#Preview {
    EULAConsentView()
}
