import SwiftUI

struct SettingsView: View {
    @ObservedObject private var authManager = GoogleSignInManager.shared
    @ObservedObject private var assetManager = AssetManager.shared
    @Environment(\.dismiss) private var dismiss
    @State private var showLogoutConfirm = false
    @State private var showCacheClearConfirm = false
    @State private var showCacheClearSuccess = false

    var body: some View {
        List {
            Section {
                // 계정 정보
                HStack(spacing: 16) {
                    if let profileImageURL = authManager.userProfile?.profileImageURL,
                       let url = URL(string: profileImageURL) {
                        AsyncImage(url: url) { image in
                            image
                                .resizable()
                                .aspectRatio(contentMode: .fill)
                        } placeholder: {
                            Circle()
                                .fill(Color.gray.opacity(0.3))
                        }
                        .frame(width: 50, height: 50)
                        .clipShape(Circle())
                    } else {
                        Circle()
                            .fill(Color.gray.opacity(0.3))
                            .frame(width: 50, height: 50)
                            .overlay(
                                Image(systemName: "person.fill")
                                    .font(.system(size: 24))
                                    .foregroundColor(.white)
                            )
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        if let nickname = authManager.userProfile?.nickname {
                            Text(nickname)
                                .font(.system(size: 17, weight: .semibold))
                                .foregroundColor(.black)
                        } else {
                            Text(authManager.userProfile?.name ?? "사용자")
                                .font(.system(size: 17, weight: .semibold))
                                .foregroundColor(.black)
                        }

                        Text(authManager.userProfile?.email ?? "")
                            .font(.system(size: 14))
                            .foregroundColor(.gray)
                    }
                }
                .padding(.vertical, 8)
            }
            .listRowBackground(Color.white)

            Section {
                SettingsMenuItem(
                    icon: "bell.fill",
                    title: "알림 설정",
                    iconColor: .orange
                )
                .listRowBackground(Color.white)

                SettingsMenuItem(
                    icon: "lock.fill",
                    title: "개인정보 보호",
                    iconColor: .blue
                )
                .listRowBackground(Color.white)

                SettingsMenuItem(
                    icon: "questionmark.circle.fill",
                    title: "고객센터",
                    iconColor: .green
                )
                .listRowBackground(Color.white)

                SettingsMenuItem(
                    icon: "doc.text.fill",
                    title: "이용약관",
                    iconColor: .gray
                )
                .listRowBackground(Color.white)
            }

            Section {
                Button(action: {
                    showCacheClearConfirm = true
                }) {
                    HStack {
                        Image(systemName: "arrow.clockwise.circle.fill")
                            .font(.system(size: 18))
                            .foregroundColor(.orange)

                        Text("캐시 초기화")
                            .font(.system(size: 16))
                            .foregroundColor(.orange)
                    }
                }
                .listRowBackground(Color.white)
            } header: {
                Text("개발자")
            }

            Section {
                Button(action: {
                    showLogoutConfirm = true
                }) {
                    HStack {
                        Image(systemName: "rectangle.portrait.and.arrow.right")
                            .font(.system(size: 18))
                            .foregroundColor(.red)

                        Text("로그아웃")
                            .font(.system(size: 16))
                            .foregroundColor(.red)
                    }
                }
                .listRowBackground(Color.white)
            }

            Section {
                HStack {
                    Spacer()
                    VStack(spacing: 4) {
                        Text("버전 1.2")
                            .font(.system(size: 13))
                            .foregroundColor(.gray)
                        Text("© 2025 불꽃야구")
                            .font(.system(size: 12))
                            .foregroundColor(.gray.opacity(0.7))
                    }
                    Spacer()
                }
                .listRowBackground(Color.clear)
            }
        }
        .scrollContentBackground(.hidden)
        .background(Color.white)
        .navigationTitle("설정")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarColorScheme(.light, for: .navigationBar)
        .toolbarBackground(Color.white, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .alert("로그아웃", isPresented: $showLogoutConfirm) {
            Button("취소", role: .cancel) {}
            Button("로그아웃", role: .destructive) {
                authManager.signOut()
                dismiss()
            }
        } message: {
            Text("정말 로그아웃 하시겠습니까?")
        }
        .alert("캐시 초기화", isPresented: $showCacheClearConfirm) {
            Button("취소", role: .cancel) {}
            Button("초기화", role: .destructive) {
                assetManager.clearAllCache()
                showCacheClearSuccess = true

                // 백그라운드에서 새 데이터 다운로드
                Task {
                    await assetManager.checkAndDownloadAssets()
                }
            }
        } message: {
            Text("모든 캐시를 삭제하고 최신 데이터를 다운로드합니다. 계속하시겠습니까?")
        }
        .alert("초기화 완료", isPresented: $showCacheClearSuccess) {
            Button("확인", role: .cancel) {}
        } message: {
            Text("캐시가 초기화되었습니다. 최신 선수 명단이 업데이트됩니다.")
        }
    }
}

struct SettingsMenuItem: View {
    let icon: String
    let title: String
    let iconColor: Color

    var body: some View {
        Button(action: {
            print("Tapped: \(title)")
        }) {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.system(size: 18))
                    .foregroundColor(iconColor)
                    .frame(width: 28)

                Text(title)
                    .font(.system(size: 16))
                    .foregroundColor(.black)

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.system(size: 14))
                    .foregroundColor(.gray.opacity(0.5))
            }
        }
    }
}

#Preview {
    NavigationView {
        SettingsView()
    }
}
