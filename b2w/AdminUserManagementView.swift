import SwiftUI

struct AdminUserManagementView: View {
    @StateObject private var adminService = AdminService.shared
    @State private var searchQuery = ""
    @State private var suggestions: [AdminUserSuggestion] = []
    @State private var searchTask: Task<Void, Never>?
    @State private var isSearching = false
    @State private var errorMessage: String?

    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                // 검색 바
                SearchBar(text: $searchQuery)
                    .padding()
                    .onChange(of: searchQuery) { newValue in
                        performAutocomplete(query: newValue)
                    }

                if isSearching {
                    ProgressView()
                        .padding()
                } else if let error = errorMessage, !error.isEmpty {
                    VStack(spacing: 8) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.system(size: 40))
                            .foregroundColor(.orange)
                        Text(error)
                            .foregroundColor(.gray)
                            .multilineTextAlignment(.center)
                            .font(.system(size: 14))
                    }
                    .padding()
                } else if suggestions.isEmpty && !searchQuery.isEmpty && searchQuery.count >= 2 {
                    VStack(spacing: 8) {
                        Image(systemName: "person.fill.questionmark")
                            .font(.system(size: 40))
                            .foregroundColor(.gray.opacity(0.5))
                        Text("검색 결과가 없습니다")
                            .foregroundColor(.gray)
                    }
                    .padding()
                } else if searchQuery.count < 2 && !searchQuery.isEmpty {
                    Text("최소 2글자 이상 입력해주세요")
                        .foregroundColor(.gray)
                        .font(.system(size: 14))
                        .padding()
                } else if !suggestions.isEmpty {
                    // 자동완성 결과 목록
                    List(suggestions) { suggestion in
                        NavigationLink(destination: AdminUserDetailsViewFromSuggestion(suggestion: suggestion)) {
                            SuggestionRow(suggestion: suggestion)
                        }
                    }
                    .listStyle(PlainListStyle())
                }

                Spacer()
            }
            .navigationTitle("유저 관리")
            .navigationBarTitleDisplayMode(.large)
        }
    }

    private func performAutocomplete(query: String) {
        // 이전 검색 취소
        searchTask?.cancel()

        // 에러 메시지 초기화
        errorMessage = nil

        guard query.count >= 2 else {
            suggestions = []
            isSearching = false
            print("⚠️ [AdminUI-Autocomplete] Query too short, clearing suggestions")
            return
        }

        print("🔍 [AdminUI-Autocomplete] Starting autocomplete with query: '\(query)'")

        // 디바운싱을 위한 딜레이
        searchTask = Task {
            await MainActor.run {
                isSearching = true
            }

            try? await Task.sleep(nanoseconds: 300_000_000) // 0.3초 대기

            guard !Task.isCancelled else {
                await MainActor.run {
                    isSearching = false
                }
                return
            }

            if let results = await adminService.autocompleteUsers(query: query) {
                await MainActor.run {
                    suggestions = results
                    isSearching = false
                    print("✅ [AdminUI-Autocomplete] Received \(suggestions.count) suggestions")
                }
            } else {
                await MainActor.run {
                    isSearching = false
                    errorMessage = adminService.errorMessage
                    print("❌ [AdminUI-Autocomplete] No suggestions received")
                    if let error = errorMessage {
                        print("❌ [AdminUI-Autocomplete] Error: \(error)")
                    }
                }
            }
        }
    }
}

struct SearchBar: View {
    @Binding var text: String

    var body: some View {
        HStack {
            Image(systemName: "magnifyingglass")
                .foregroundColor(.gray)
                .padding(.leading, 8)

            TextField("유저명, 이메일, 닉네임 검색 (최소 2글자)", text: $text)
                .textFieldStyle(PlainTextFieldStyle())
                .autocapitalization(.none)
                .disableAutocorrection(true)

            if !text.isEmpty {
                Button(action: {
                    text = ""
                }) {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundColor(.gray)
                        .padding(.trailing, 8)
                }
            }
        }
        .padding(.vertical, 8)
        .background(Color.gray.opacity(0.1))
        .cornerRadius(10)
    }
}

struct SuggestionRow: View {
    let suggestion: AdminUserSuggestion

    var body: some View {
        let _ = print("📋 [SuggestionRow] Rendering: nickname=\(suggestion.nickname ?? "nil"), name=\(suggestion.name), email=\(suggestion.email)")

        HStack(spacing: 12) {
            // 프로필 이미지
            if let imageUrl = suggestion.profileImage, let url = URL(string: imageUrl) {
                AsyncImage(url: url) { image in
                    image
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                } placeholder: {
                    Circle()
                        .fill(Color.gray.opacity(0.3))
                }
                .frame(width: 40, height: 40)
                .clipShape(Circle())
            } else {
                Circle()
                    .fill(Color.gray.opacity(0.3))
                    .frame(width: 40, height: 40)
                    .overlay(
                        Image(systemName: "person.fill")
                            .font(.system(size: 18))
                            .foregroundColor(.white)
                    )
            }

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    // 닉네임이 있으면 닉네임을 굵게 표시
                    if let nickname = suggestion.nickname, !nickname.isEmpty {
                        Text(nickname)
                            .font(.system(size: 16, weight: .bold))
                            .foregroundColor(.primary)
                    } else {
                        Text(suggestion.name)
                            .font(.system(size: 16, weight: .bold))
                            .foregroundColor(.primary)
                    }

                    if suggestion.isSuspended {
                        Text("정지")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(.white)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 2)
                            .background(Color.red)
                            .cornerRadius(3)
                    }
                }

                // 닉네임이 있으면 이름도 표시
                if let nickname = suggestion.nickname, !nickname.isEmpty, nickname != suggestion.name {
                    Text(suggestion.name)
                        .font(.system(size: 13))
                        .foregroundColor(.secondary)
                }

                Text(suggestion.email)
                    .font(.system(size: 12))
                    .foregroundColor(.secondary)
            }

            Spacer()

            Image(systemName: "chevron.right")
                .font(.system(size: 12))
                .foregroundColor(.gray.opacity(0.5))
        }
        .padding(.vertical, 4)
    }
}

struct AdminUserDetailsViewFromSuggestion: View {
    let suggestion: AdminUserSuggestion
    @ObservedObject private var adminService = AdminService.shared
    @State private var userDetails: AdminUserDetails?
    @State private var showGiveMysteryBoxes = false
    @State private var showAdjustPoints = false
    @State private var showAdjustTickets = false
    @State private var showGiveCard = false
    @State private var showSuspend = false

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                if let details = userDetails {
                    // 유저 정보
                    UserInfoSection(details: details)

                    // 통계
                    StatsSection(details: details)

                    // 액션 버튼들
                    ActionButtonsSection(
                        details: details,
                        showGiveMysteryBoxes: $showGiveMysteryBoxes,
                        showAdjustPoints: $showAdjustPoints,
                        showAdjustTickets: $showAdjustTickets,
                        showGiveCard: $showGiveCard,
                        showSuspend: $showSuspend
                    )
                } else if adminService.isLoading {
                    ProgressView()
                        .padding()
                } else {
                    Text("유저 정보를 불러올 수 없습니다")
                        .foregroundColor(.gray)
                        .padding()
                }
            }
            .padding()
        }
        .navigationTitle("유저 상세")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            loadUserDetails()
        }
        .sheet(isPresented: $showGiveMysteryBoxes) {
            GiveMysteryBoxesView(googleId: suggestion.googleId) {
                loadUserDetails()
            }
        }
        .sheet(isPresented: $showAdjustPoints) {
            AdjustPointsView(googleId: suggestion.googleId) {
                loadUserDetails()
            }
        }
        .sheet(isPresented: $showAdjustTickets) {
            AdjustTicketsView(googleId: suggestion.googleId) {
                loadUserDetails()
            }
        }
        .sheet(isPresented: $showGiveCard) {
            GiveCardView(googleId: suggestion.googleId) {
                loadUserDetails()
            }
        }
        .sheet(isPresented: $showSuspend) {
            SuspendUserView(googleId: suggestion.googleId, userName: suggestion.name, isSuspended: userDetails?.user.isSuspended ?? false) {
                loadUserDetails()
            }
        }
    }

    private func loadUserDetails() {
        print("🔍 [AdminUserDetails] Loading details for googleId: \(suggestion.googleId)")
        Task {
            if let details = await adminService.getUserDetails(googleId: suggestion.googleId) {
                await MainActor.run {
                    userDetails = details
                    print("✅ [AdminUserDetails] Details loaded successfully")
                }
            } else {
                print("❌ [AdminUserDetails] Failed to load details")
                if let error = adminService.errorMessage {
                    print("❌ [AdminUserDetails] Error: \(error)")
                }
            }
        }
    }
}

struct UserRow: View {
    let user: AdminUser

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(user.nickname ?? user.name)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(.black)

                if user.isSuspended {
                    Text("정지")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background(Color.red)
                        .cornerRadius(4)
                }

                Spacer()

                Text("Lv.\(user.level)")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(.gray)
            }

            Text(user.email)
                .font(.system(size: 13))
                .foregroundColor(.gray)

            HStack(spacing: 12) {
                Label("\(user.points)P", systemImage: "star.fill")
                    .font(.system(size: 12))
                    .foregroundColor(.orange)

                Label("\(user.tickets)", systemImage: "ticket.fill")
                    .font(.system(size: 12))
                    .foregroundColor(.blue)
            }
        }
        .padding(.vertical, 8)
    }
}

struct AdminUserDetailsView: View {
    let user: AdminUser
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var adminService = AdminService.shared
    @State private var userDetails: AdminUserDetails?
    @State private var showActionSheet = false
    @State private var showGiveMysteryBoxes = false
    @State private var showAdjustPoints = false
    @State private var showAdjustTickets = false
    @State private var showGiveCard = false
    @State private var showSuspend = false

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 20) {
                    if let details = userDetails {
                        // 유저 정보
                        UserInfoSection(details: details)

                        // 통계
                        StatsSection(details: details)

                        // 액션 버튼들
                        ActionButtonsSection(
                            details: details,
                            showGiveMysteryBoxes: $showGiveMysteryBoxes,
                            showAdjustPoints: $showAdjustPoints,
                            showAdjustTickets: $showAdjustTickets,
                            showGiveCard: $showGiveCard,
                            showSuspend: $showSuspend
                        )
                    } else if adminService.isLoading {
                        ProgressView()
                            .padding()
                    }
                }
                .padding()
            }
            .navigationTitle("유저 상세")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("닫기") {
                        dismiss()
                    }
                }
            }
            .onAppear {
                loadUserDetails()
            }
            .sheet(isPresented: $showGiveMysteryBoxes) {
                GiveMysteryBoxesView(googleId: user.googleId) {
                    loadUserDetails()
                }
            }
            .sheet(isPresented: $showAdjustPoints) {
                AdjustPointsView(googleId: user.googleId) {
                    loadUserDetails()
                }
            }
            .sheet(isPresented: $showAdjustTickets) {
                AdjustTicketsView(googleId: user.googleId) {
                    loadUserDetails()
                }
            }
            .sheet(isPresented: $showGiveCard) {
                GiveCardView(googleId: user.googleId) {
                    loadUserDetails()
                }
            }
            .sheet(isPresented: $showSuspend) {
                SuspendUserView(googleId: user.googleId, userName: user.name, isSuspended: userDetails?.user.isSuspended ?? false) {
                    loadUserDetails()
                }
            }
        }
    }

    private func loadUserDetails() {
        Task {
            if let details = await adminService.getUserDetails(googleId: user.googleId) {
                await MainActor.run {
                    userDetails = details
                }
            }
        }
    }
}

struct UserInfoSection: View {
    let details: AdminUserDetails

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(details.user.nickname ?? details.user.name)
                    .font(.system(size: 24, weight: .bold))

                if details.user.isSuspended {
                    Text("정지")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Color.red)
                        .cornerRadius(6)
                }
            }

            Text(details.user.email)
                .font(.system(size: 14))
                .foregroundColor(.gray)

            if let reason = details.user.suspendReason {
                Text("정지 사유: \(reason)")
                    .font(.system(size: 13))
                    .foregroundColor(.red)
                    .padding(8)
                    .background(Color.red.opacity(0.1))
                    .cornerRadius(8)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(Color.white)
        .cornerRadius(12)
        .shadow(color: Color.black.opacity(0.05), radius: 5)
    }
}

struct StatsSection: View {
    let details: AdminUserDetails

    var body: some View {
        VStack(spacing: 12) {
            StatsRow(label: "레벨", value: "\(details.points.level) (\(details.points.levelName))")
            StatsRow(label: "포인트", value: "\(details.points.total)P")
            StatsRow(label: "티켓", value: "\(details.tickets.current)개")
            StatsRow(label: "컬렉션 완성도", value: String(format: "%.1f%%", details.collection.completionRate))
            StatsRow(label: "보유 카드", value: "\(details.collection.totalCards)장 (\(details.collection.uniqueCards)종)")
            StatsRow(label: "커뮤니티 활동", value: "게시글 \(details.community.totalPosts) · 댓글 \(details.community.totalComments)")
            StatsRow(label: "배틀 전적", value: "\(details.battle.wins)승 \(details.battle.losses)패 (승률 \(details.battle.winRate)%)")
            StatsRow(label: "합성 성공률", value: "\(details.synthesis.successRate)%")
            StatsRow(label: "미스터리박스", value: "오늘 \(details.mysteryBox.availableToday)개 · 총 \(details.mysteryBox.totalOpened)개 개봉")
            StatsRow(label: "출석 체크", value: "총 \(details.checkin.totalCheckins)회 · 최대 연속 \(details.checkin.maxStreak)일")
        }
        .padding()
        .background(Color.white)
        .cornerRadius(12)
        .shadow(color: Color.black.opacity(0.05), radius: 5)
    }
}

struct StatsRow: View {
    let label: String
    let value: String

    var body: some View {
        HStack {
            Text(label)
                .font(.system(size: 14))
                .foregroundColor(.gray)
            Spacer()
            Text(value)
                .font(.system(size: 14, weight: .medium))
                .foregroundColor(.black)
        }
    }
}

struct ActionButtonsSection: View {
    let details: AdminUserDetails
    @Binding var showGiveMysteryBoxes: Bool
    @Binding var showAdjustPoints: Bool
    @Binding var showAdjustTickets: Bool
    @Binding var showGiveCard: Bool
    @Binding var showSuspend: Bool

    var body: some View {
        VStack(spacing: 12) {
            Button(action: { showGiveMysteryBoxes = true }) {
                ActionButton(icon: "shippingbox.fill", label: "미스터리박스 지급", color: .purple)
            }

            Button(action: { showAdjustPoints = true }) {
                ActionButton(icon: "star.fill", label: "포인트 조정", color: .orange)
            }

            Button(action: { showAdjustTickets = true }) {
                ActionButton(icon: "ticket.fill", label: "티켓 조정", color: .blue)
            }

            Button(action: { showGiveCard = true }) {
                ActionButton(icon: "rectangle.portrait.on.rectangle.portrait.fill", label: "카드 지급", color: .green)
            }

            Button(action: { showSuspend = true }) {
                ActionButton(
                    icon: details.user.isSuspended ? "checkmark.circle.fill" : "xmark.circle.fill",
                    label: details.user.isSuspended ? "정지 해제" : "계정 정지",
                    color: details.user.isSuspended ? .green : .red
                )
            }
        }
        .padding(.bottom, 80)  // 하단 탭바 여유 공간
    }
}

struct ActionButton: View {
    let icon: String
    let label: String
    let color: Color

    var body: some View {
        HStack {
            Image(systemName: icon)
                .font(.system(size: 18))
            Text(label)
                .font(.system(size: 16, weight: .semibold))
            Spacer()
        }
        .foregroundColor(.white)
        .padding()
        .background(color)
        .cornerRadius(12)
    }
}

// MARK: - Action Sheets

struct GiveMysteryBoxesView: View {
    let googleId: String
    var onComplete: () -> Void
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var adminService = AdminService.shared
    @State private var amount = ""
    @State private var reason = ""

    var body: some View {
        NavigationView {
            Form {
                Section(header: Text("지급 정보")) {
                    TextField("개수 (1-100)", text: $amount)
                        .keyboardType(.numberPad)
                    TextField("사유", text: $reason)
                }

                Button("지급하기") {
                    guard let amountInt = Int(amount), !reason.isEmpty else { return }
                    Task {
                        if await adminService.giveMysteryBoxes(googleId: googleId, amount: amountInt, reason: reason) {
                            dismiss()
                            onComplete()
                        }
                    }
                }
                .disabled(amount.isEmpty || reason.isEmpty)
            }
            .navigationTitle("미스터리박스 지급")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("취소") {
                        dismiss()
                    }
                }
            }
        }
    }
}

struct AdjustPointsView: View {
    let googleId: String
    var onComplete: () -> Void
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var adminService = AdminService.shared
    @State private var amount = ""
    @State private var reason = ""
    @State private var isAdding = true

    var body: some View {
        NavigationView {
            Form {
                Section(header: Text("포인트 조정")) {
                    Picker("타입", selection: $isAdding) {
                        Text("증정").tag(true)
                        Text("차감").tag(false)
                    }
                    .pickerStyle(SegmentedPickerStyle())

                    TextField("포인트", text: $amount)
                        .keyboardType(.numberPad)
                    TextField("사유", text: $reason)
                }

                Button(isAdding ? "지급하기" : "차감하기") {
                    guard let amountInt = Int(amount), !reason.isEmpty else { return }
                    let finalAmount = isAdding ? amountInt : -amountInt
                    Task {
                        if await adminService.adjustPoints(googleId: googleId, amount: finalAmount, reason: reason) {
                            dismiss()
                            onComplete()
                        }
                    }
                }
                .disabled(amount.isEmpty || reason.isEmpty)
            }
            .navigationTitle("포인트 조정")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("취소") {
                        dismiss()
                    }
                }
            }
        }
    }
}

struct AdjustTicketsView: View {
    let googleId: String
    var onComplete: () -> Void
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var adminService = AdminService.shared
    @State private var amount = ""
    @State private var reason = ""
    @State private var isAdding = true

    var body: some View {
        NavigationView {
            Form {
                Section(header: Text("티켓 조정")) {
                    Picker("타입", selection: $isAdding) {
                        Text("증정").tag(true)
                        Text("차감").tag(false)
                    }
                    .pickerStyle(SegmentedPickerStyle())

                    TextField("개수", text: $amount)
                        .keyboardType(.numberPad)
                    TextField("사유", text: $reason)
                }

                Button(isAdding ? "지급하기" : "차감하기") {
                    guard let amountInt = Int(amount), !reason.isEmpty else { return }
                    let finalAmount = isAdding ? amountInt : -amountInt
                    Task {
                        if await adminService.adjustTickets(googleId: googleId, amount: finalAmount, reason: reason) {
                            dismiss()
                            onComplete()
                        }
                    }
                }
                .disabled(amount.isEmpty || reason.isEmpty)
            }
            .navigationTitle("티켓 조정")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("취소") {
                        dismiss()
                    }
                }
            }
        }
    }
}

struct GiveCardView: View {
    let googleId: String
    var onComplete: () -> Void
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var adminService = AdminService.shared
    @State private var cardId = ""
    @State private var reason = ""

    var body: some View {
        NavigationView {
            Form {
                Section(header: Text("카드 지급")) {
                    TextField("카드 ID (예: 0102P1)", text: $cardId)
                    TextField("사유", text: $reason)
                }

                Button("지급하기") {
                    guard !cardId.isEmpty, !reason.isEmpty else { return }
                    Task {
                        if await adminService.giveCard(googleId: googleId, cardId: cardId, reason: reason) {
                            dismiss()
                            onComplete()
                        }
                    }
                }
                .disabled(cardId.isEmpty || reason.isEmpty)
            }
            .navigationTitle("카드 지급")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("취소") {
                        dismiss()
                    }
                }
            }
        }
    }
}

struct SuspendUserView: View {
    let googleId: String
    let userName: String
    let isSuspended: Bool
    var onComplete: () -> Void
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var adminService = AdminService.shared
    @State private var reason = ""

    var body: some View {
        NavigationView {
            Form {
                if isSuspended {
                    Section {
                        Text("'\(userName)' 계정의 정지를 해제하시겠습니까?")
                            .foregroundColor(.gray)
                    }

                    Button("정지 해제") {
                        Task {
                            if await adminService.unsuspendUser(googleId: googleId) {
                                dismiss()
                                onComplete()
                            }
                        }
                    }
                } else {
                    Section(header: Text("정지 사유")) {
                        TextEditor(text: $reason)
                            .frame(height: 100)
                    }

                    Button("계정 정지") {
                        guard reason.count >= 5 else {
                            ToastManager.shared.showError("사유를 5자 이상 입력해주세요")
                            return
                        }
                        Task {
                            if await adminService.suspendUser(googleId: googleId, reason: reason) {
                                dismiss()
                                onComplete()
                            }
                        }
                    }
                    .disabled(reason.count < 5)
                    .foregroundColor(.red)
                }
            }
            .navigationTitle(isSuspended ? "정지 해제" : "계정 정지")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("취소") {
                        dismiss()
                    }
                }
            }
        }
    }
}

#Preview {
    AdminUserManagementView()
}
