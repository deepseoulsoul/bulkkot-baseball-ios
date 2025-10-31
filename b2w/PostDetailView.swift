//
//  PostDetailView.swift
//  b2w
//
//  Created by Claude Code on 10/11/25.
//  Purpose: 게시글 상세 화면 + Analytics 추적
//

import SwiftUI

struct PostDetailView: View {
    let postId: Int
    let highlightCommentId: Int?  // 알림에서 온 경우 하이라이트할 댓글 ID

    @Environment(\.dismiss) var dismiss
    @ObservedObject private var communityService = CommunityService.shared
    @ObservedObject private var authManager = GoogleSignInManager.shared
    @ObservedObject private var notificationService = NotificationListService.shared
    @State private var post: Post?
    @State private var comments: [Comment] = []
    @State private var commentText = ""
    @State private var commentImage: UIImage?
    @State private var showCommentImagePicker = false
    @State private var isLoading = true
    @State private var showDeleteAlert = false
    @State private var showEditSheet = false
    @State private var isSubmittingComment = false
    @FocusState private var isCommentFocused: Bool

    // 답글 관련 상태
    @State private var replyToComment: Comment?
    @State private var replyToUsername: String?

    // 해시태그 로딩 상태
    @State private var isLoadingHashtags = false
    @State private var shouldLoadHashtags = false  // 신규 게시글인 경우 true

    // 로그인 후 댓글 입력 자동 포커스
    @State private var shouldFocusCommentAfterLogin = false

    // 모더레이션 에러 Alert
    @State private var showModerationAlert = false
    @State private var moderationErrorMessage = ""

    // 로그인 필요 Alert
    @State private var showLoginRequiredAlert = false

    // 좋아요 실패 Alert
    @State private var showLikeErrorAlert = false
    @State private var likeErrorMessage = ""

    // 신고 관련 State
    @State private var showReportPostSheet = false
    @State private var showReportCommentSheet = false
    @State private var reportTargetCommentId: Int?
    @State private var showReportSuccessAlert = false
    @State private var showReportErrorAlert = false
    @State private var reportErrorMessage = ""

    // 차단 관련 State
    @State private var showBlockUserAlert = false
    @State private var blockTargetUserId: Int?  // ✅ String? → Int?로 변경
    @State private var blockTargetUsername: String?

    // ✅ Analytics 추적 변수
    @State private var viewStartTime = Date()
    @State private var didInteract = false

    // ScrollViewProxy 저장
    @State private var scrollProxy: ScrollViewProxy?

    // 이니셜라이저
    init(postId: Int, highlightCommentId: Int? = nil, isNewPost: Bool = false) {
        self.postId = postId
        self.highlightCommentId = highlightCommentId
        self._shouldLoadHashtags = State(initialValue: isNewPost)
    }

    // MARK: - Computed Properties

    @ViewBuilder
    private var postMenuButton: some View {
        if let post = post {
            Menu {
                // 본인 게시글일 경우: 수정/삭제
                if isMyPost(post) || communityService.isAdmin {
                    if isMyPost(post) {
                        Button(action: {
                            showEditSheet = true
                        }) {
                            Label("수정", systemImage: "pencil")
                        }
                    }

                    Button(role: .destructive, action: {
                        showDeleteAlert = true
                    }) {
                        Label("삭제", systemImage: "trash")
                    }
                }

                // 다른 사용자 게시글일 경우: 신고/차단
                if !isMyPost(post) {
                    if isMyPost(post) || communityService.isAdmin {
                        Divider()
                    }

                    Button(action: {
                        showReportPostSheet = true
                    }) {
                        Label("신고하기", systemImage: "exclamationmark.triangle")
                    }

                    Button(action: {
                        blockTargetUserId = post.user.id
                        blockTargetUsername = post.user.displayName
                        showBlockUserAlert = true
                    }) {
                        Label("사용자 차단", systemImage: "hand.raised")
                    }
                }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 20))
                    .foregroundColor(.black)
            }
        }
    }

    private func levelColor(for level: Int) -> Color {
        switch level {
        case 1...10:   return Color(red: 0.8, green: 0.5, blue: 0.2)   // Bronze
        case 11...20:  return Color(red: 0.75, green: 0.75, blue: 0.75) // Silver
        case 21...30:  return Color(red: 1.0, green: 0.84, blue: 0.0)  // Gold
        case 31...40:  return Color(red: 0.7, green: 0.9, blue: 1.0)   // Platinum
        case 41...50:  return Color(red: 0.7, green: 0.9, blue: 1.0)   // Diamond
        case 51...60:  return Color(red: 0.6, green: 0.4, blue: 0.8)   // Master (Purple)
        case 61...70:  return Color(red: 0.5, green: 0.2, blue: 0.7)   // Grandmaster (Deep Purple)
        case 71...80:  return Color(red: 1.0, green: 0.6, blue: 0.0)   // Challenger (Orange)
        case 81...90:  return Color(red: 1.0, green: 0.84, blue: 0.0)  // Legend (Gold)
        case 91...99:  return Color(red: 1.0, green: 0.2, blue: 0.4)   // Immortal (Red/Pink)
        default: return .gray
        }
    }

    private func formatTime(_ dateString: String) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]

        guard let utcDate = formatter.date(from: dateString) else {
            formatter.formatOptions = [.withInternetDateTime]
            guard let date = formatter.date(from: dateString) else {
                return dateString
            }
            return formatTimeInterval(from: date)
        }

        return formatTimeInterval(from: utcDate)
    }

    private func formatTimeInterval(from date: Date) -> String {
        let interval = Date().timeIntervalSince(date)
        let minutes = Int(interval / 60)
        let hours = Int(interval / 3600)
        let days = Int(interval / 86400)
        let weeks = Int(interval / 604800)
        let months = Int(interval / 2592000)

        if months > 0 {
            return "\(months)개월 전"
        } else if weeks > 0 {
            return "\(weeks)주 전"
        } else if days > 0 {
            return "\(days)일 전"
        } else if hours > 0 {
            return "\(hours)시간 전"
        } else if minutes > 0 {
            return "\(minutes)분 전"
        } else {
            return "방금"
        }
    }

    @ViewBuilder
    private func postHeaderView(for post: Post) -> some View {
        VStack(alignment: .leading, spacing: 12) {
                                // 카테고리 + 해시태그 영역
                                HStack(spacing: 8) {
                                    // 공지글 뱃지 (카테고리 ID로 비교)
                                    if post.category == "notice" {
                                        HStack(spacing: 4) {
                                            Image(systemName: "megaphone.fill")
                                                .font(.system(size: 12))
                                            Text("공지")
                                                .font(.system(size: 13, weight: .bold))
                                        }
                                        .foregroundColor(.white)
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 5)
                                        .background(Color(red: 0.0, green: 0.48, blue: 1.0))
                                        .cornerRadius(6)
                                    } else {
                                        // 카테고리 ID를 한글 이름으로 변환
                                        let categoryName = communityService.categories.first(where: { $0.id == post.category })?.name ?? post.category
                                        Text("[\(categoryName)]")
                                            .font(.system(size: 13, weight: .medium))
                                            .foregroundColor(.gray)
                                    }

                                    // 해시태그 표시
                                    if isLoadingHashtags {
                                        // 스켈레톤 효과
                                        HStack(spacing: 4) {
                                            ForEach(0..<3, id: \.self) { _ in
                                                RoundedRectangle(cornerRadius: 4)
                                                    .fill(Color.gray.opacity(0.2))
                                                    .frame(width: 50, height: 16)
                                                    .shimmering()
                                            }
                                        }
                                    } else if let hashtags = post.hashtags, !hashtags.isEmpty {
                                        // 실제 해시태그
                                        HStack(spacing: 4) {
                                            ForEach(hashtags, id: \.self) { tag in
                                                Text("#\(tag)")
                                                    .font(.system(size: 11, weight: .medium))
                                                    .foregroundColor(Color(red: 0.0, green: 0.48, blue: 1.0))
                                            }
                                        }
                                        .transition(.opacity)
                                    }
                                }

                                Text(post.title)
                                    .font(.system(size: 20, weight: .bold))
                                    .foregroundColor(.black)

                                HStack(spacing: 8) {
                                    // 프로필 사진
                                    if let profileImageURL = post.user.profileImage, let url = URL(string: profileImageURL) {
                                        AsyncImage(url: url) { image in
                                            image
                                                .resizable()
                                                .aspectRatio(contentMode: .fill)
                                        } placeholder: {
                                            Circle()
                                                .fill(Color.gray.opacity(0.3))
                                        }
                                        .frame(width: 24, height: 24)
                                        .clipShape(Circle())
                                    } else {
                                        Circle()
                                            .fill(Color.gray.opacity(0.3))
                                            .frame(width: 24, height: 24)
                                            .overlay(
                                                Text(String(post.user.displayName.prefix(1)))
                                                    .font(.system(size: 10, weight: .semibold))
                                                    .foregroundColor(.white)
                                            )
                                    }

                                    // Nickname + Level
                                    HStack(spacing: 4) {
                                        Text(post.user.displayName)
                                            .font(.system(size: 14, weight: .semibold))
                                            .foregroundColor(.gray)

                                        if let level = post.user.level {
                                            Text("Lv.\(level)")
                                                .font(.system(size: 12, weight: .bold))
                                                .foregroundColor(levelColor(for: level))
                                        }
                                    }

                                    Text("•")
                                        .font(.system(size: 12))
                                        .foregroundColor(.gray.opacity(0.5))

                                    Text(formatTime(post.createdAt))
                                        .font(.system(size: 14))
                                        .foregroundColor(.gray)

                                    Spacer()

                                    // 좋아요 버튼
                                    Button(action: {
                                        // 로그인 체크
                                        guard authManager.isSignedIn else {
                                            showLoginRequiredAlert = true
                                            return
                                        }

                                        Task {
                                            await toggleLike()
                                            // ✅ Analytics: 상호작용 발생
                                            didInteract = true
                                        }
                                    }) {
                                        HStack(spacing: 4) {
                                            Image(systemName: post.isLiked ? "heart.fill" : "heart")
                                                .font(.system(size: 18))
                                            Text("\(post.likeCount)")
                                                .font(.system(size: 14, weight: .medium))
                                        }
                                        .foregroundColor(post.isLiked ? .red : .gray)
                                    }
                                }
                            }
        .padding(.horizontal, 20)
        .padding(.vertical, 16)
    }

    @ViewBuilder
    private func postContentView(for post: Post) -> some View {
        VStack(alignment: .leading, spacing: 16) {
                                Text(post.content)
                                    .font(.system(size: 16))
                                    .foregroundColor(.black)

                                // 공유된 카드 비디오 (루핑 재생)
                                if let cardVideoUrl = post.sharedCardVideoUrl {
                                    CommunityCardVideoPlayerView(
                                        cardId: post.sharedCardId,
                                        videoUrl: cardVideoUrl
                                    )
                                    .scaleEffect(1.7)  // 70% 확대
                                    .clipped()  // 확대된 영역이 넘치지 않도록
                                    .cornerRadius(12)
                                    .padding(.top, 8)
                                }

                                // 이미지
                                if let thumbnails = post.thumbnails, !thumbnails.isEmpty {
                                    ForEach(thumbnails, id: \.self) { imageUrl in
                                        NavigationLink(destination: ImageDetailView(imageURL: imageUrl)) {
                                            AsyncImage(url: URL(string: imageUrl)) { phase in
                                                switch phase {
                                                case .empty:
                                                    ProgressView()
                                                        .frame(height: 200)
                                                case .success(let image):
                                                    image
                                                        .resizable()
                                                        .aspectRatio(contentMode: .fit)
                                                case .failure:
                                                    Color.gray.opacity(0.3)
                                                        .frame(height: 200)
                                                        .overlay(
                                                            Image(systemName: "photo")
                                                                .foregroundColor(.gray)
                                                        )
                                                @unknown default:
                                                    EmptyView()
                                                }
                                            }
                                            .cornerRadius(8)
                                        }
                                    }
                                }
                            }
        .padding(.horizontal, 20)
        .padding(.vertical, 20)
    }

    @ViewBuilder
    private var commentsListView: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("댓글")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundColor(.black)

                Text("\(comments.count)")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundColor(.gray)

                Spacer()
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 16)

            Divider()

            VStack(spacing: 0) {
                ForEach(comments) { comment in
                    commentRowView(comment: comment)
                }
            }
        }
    }

    @ViewBuilder
    private func commentRowView(comment: Comment) -> some View {
        Group {
            // 최상위 댓글
            CommentItemView(
                comment: comment,
                onDelete: { refreshComments() },
                onLike: { Task { await toggleCommentLike(comment) } },
                onReply: {
                    replyToComment = comment
                    replyToUsername = comment.user.displayName
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                        isCommentFocused = true
                    }
                },
                isNested: false
            )
            .id(comment.id)  // 스크롤 타겟 ID 추가

            // 대댓글 표시
            if let replies = comment.replies, !replies.isEmpty {
                ForEach(replies) { reply in
                    CommentItemView(
                        comment: reply,
                        onDelete: { refreshComments() },
                        onLike: { Task { await toggleCommentLike(reply) } },
                        onReply: { },
                        isNested: true
                    )
                    .id(reply.id)  // 스크롤 타겟 ID 추가

                    if reply.id != replies.last?.id {
                        Divider()
                            .padding(.leading, 80)
                    }
                }
            }

            if comment.id != comments.last?.id {
                Divider()
                    .padding(.leading, 60)
            }
        }
    }

    @ViewBuilder
    private func commentInputFormView(proxy: ScrollViewProxy) -> some View {
        VStack(spacing: 0) {
            Divider()

            CommentInputView(
                commentText: $commentText,
                commentImage: $commentImage,
                isCommentFocused: $isCommentFocused,
                showCommentImagePicker: $showCommentImagePicker,
                isSubmitting: $isSubmittingComment,
                onSubmit: submitComment,
                scrollProxy: proxy,
                replyToUsername: replyToComment != nil ? replyToUsername : nil,
                onCancelReply: replyToComment != nil ? {
                    replyToComment = nil
                    replyToUsername = nil
                    commentText = ""
                    isCommentFocused = false
                } : nil,
                profileImageURL: authManager.userProfile?.profileImageURL,
                nickname: authManager.userProfile?.nickname
            )
            .padding(.bottom, isCommentFocused ? 0 : 50)
            .animation(.easeOut(duration: 0.25), value: isCommentFocused)
        }
        .background(Color.white)
    }

    @ViewBuilder
    private func mainScrollView(for post: Post, proxy: ScrollViewProxy) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                postHeaderView(for: post)
                Divider()
                postContentView(for: post)
                Divider()
                commentsListView
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            commentInputFormView(proxy: proxy)
        }
        .onAppear {
            // ScrollViewProxy 저장
            scrollProxy = proxy
        }
    }

    private var loadingView: some View {
        ProgressView()
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var errorView: some View {
        VStack(spacing: 16) {
            Image(systemName: "exclamationmark.triangle")
                .font(.system(size: 50))
                .foregroundColor(.gray.opacity(0.5))

            Text("게시글을 찾을 수 없습니다")
                .font(.system(size: 18, weight: .semibold))
                .foregroundColor(.black)

            Text("삭제되었거나 존재하지 않는 게시글입니다")
                .font(.system(size: 14))
                .foregroundColor(.gray)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.white)
    }

    @ViewBuilder
    private func postContentArea(for post: Post) -> some View {
        ScrollViewReader { proxy in
            mainScrollView(for: post, proxy: proxy)
        }
    }

    var body: some View {
        contentWithModifiers
    }

    @ViewBuilder
    private var mainView: some View {
        if isLoading {
            loadingView
        } else if let post = post {
            postContentArea(for: post)
        } else {
            errorView
        }
    }

    private var contentWithModifiers: some View {
        VStack(spacing: 0) {
            mainView
        }
        .modifier(NavigationModifier(post: post, dismiss: dismiss, menuButton: postMenuButton))
        .onTapGesture {
            isCommentFocused = false
        }
        .alert("게시글 삭제", isPresented: $showDeleteAlert) {
            Button("취소", role: .cancel) {}
            Button("삭제", role: .destructive) {
                deletePost()
            }
        } message: {
            Text("이 게시글을 삭제하시겠습니까?")
        }
        .alert("댓글 작성 실패", isPresented: $showModerationAlert) {
            Button("확인", role: .cancel) {}
        } message: {
            Text(moderationErrorMessage)
        }
        .alert("로그인 필요", isPresented: $showLoginRequiredAlert) {
            Button("확인", role: .cancel) {}
        } message: {
            Text("좋아요를 하려면 로그인이 필요합니다")
        }
        .alert("좋아요 실패", isPresented: $showLikeErrorAlert) {
            Button("확인", role: .cancel) {}
        } message: {
            Text(likeErrorMessage)
        }
        .alert("신고 완료", isPresented: $showReportSuccessAlert) {
            Button("확인", role: .cancel) {}
        } message: {
            Text("신고가 접수되었습니다. 검토 후 조치하겠습니다.")
        }
        .alert("신고 실패", isPresented: $showReportErrorAlert) {
            Button("확인", role: .cancel) {}
        } message: {
            Text(reportErrorMessage)
        }
        .alert("사용자 차단", isPresented: $showBlockUserAlert) {
            Button("취소", role: .cancel) {}
            Button("차단", role: .destructive) {
                if let userId = blockTargetUserId {
                    Task {
                        do {
                            try await communityService.blockUser(userId: userId)
                            showReportSuccessAlert = true
                        } catch {
                            reportErrorMessage = "차단에 실패했습니다: \(error.localizedDescription)"
                            showReportErrorAlert = true
                        }
                    }
                }
            }
        } message: {
            if let username = blockTargetUsername {
                Text("\(username) 사용자를 차단하시겠습니까?\n차단 후 이 사용자의 게시글과 댓글이 보이지 않습니다.")
            }
        }
        .sheet(isPresented: $showReportPostSheet) {
            ReportSheet(
                title: "게시글 신고",
                onSubmit: { reason in
                    Task {
                        do {
                            try await communityService.reportPost(postId: postId, reason: reason)
                            showReportPostSheet = false
                            showReportSuccessAlert = true
                        } catch {
                            showReportPostSheet = false
                            reportErrorMessage = "신고에 실패했습니다: \(error.localizedDescription)"
                            showReportErrorAlert = true
                        }
                    }
                }
            )
        }
        .sheet(isPresented: $showReportCommentSheet) {
            ReportSheet(
                title: "댓글 신고",
                onSubmit: { reason in
                    if let commentId = reportTargetCommentId {
                        Task {
                            do {
                                try await communityService.reportComment(commentId: commentId, reason: reason)
                                showReportCommentSheet = false
                                showReportSuccessAlert = true
                            } catch {
                                showReportCommentSheet = false
                                reportErrorMessage = "신고에 실패했습니다: \(error.localizedDescription)"
                                showReportErrorAlert = true
                            }
                        }
                    }
                }
            )
        }
        .sheet(isPresented: $showEditSheet, onDismiss: {
            // 수정 후 게시글 및 목록 새로고침
            Task {
                await loadPostData()

                // 목록의 해당 게시글도 업데이트
                if let updatedPost = post,
                   let index = communityService.posts.firstIndex(where: { $0.id == postId }) {
                    communityService.posts[index] = updatedPost
                }
            }
        }) {
            if let post = post {
                NavigationView {
                    EditPostView(
                        postId: post.id,
                        title: post.title,
                        content: post.content,
                        category: post.category,
                        images: post.thumbnails ?? [],
                        sharedCardId: post.sharedCardId,
                        sharedLineupId: nil  // TODO: Add when lineup sharing is implemented
                    )
                }
            }
        }
        .sheet(isPresented: $showCommentImagePicker) {
            CommentImagePicker(selectedImage: $commentImage)
        }
        .onAppear {
            // ✅ Analytics: 조회 시작 시간 기록
            viewStartTime = Date()

            Task {
                await loadPostData()

                // ✅ 게시글 진입 시 해당 게시글의 모든 알림을 읽음 처리
                await notificationService.markPostNotificationsAsRead(postId: postId)

                // ✅ 신규 게시글인 경우 해시태그 로딩 시작 및 자동 업데이트
                if shouldLoadHashtags {
                    isLoadingHashtags = true

                    // 최대 15초 동안 3초 간격으로 폴링 (총 5번 시도)
                    var attemptCount = 0
                    let maxAttempts = 5
                    var hasHashtags = false

                    while attemptCount < maxAttempts && !hasHashtags {
                        attemptCount += 1

                        // 3초 대기 (첫 시도 전에도 대기)
                        try? await Task.sleep(nanoseconds: 3_000_000_000)

                        hasHashtags = await updateHashtagsOnly()

                        if hasHashtags {
                            break
                        } else if attemptCount >= maxAttempts {
                            await MainActor.run {
                                isLoadingHashtags = false
                            }
                        }
                    }
                }
            }
        }
        .onDisappear {
            // ✅ Analytics: 게시글 조회 이벤트 전송
            guard let post = post else { return }

            let duration = Date().timeIntervalSince(viewStartTime)

            Task {
                await EventLogger.shared.logCommunityPostView(
                    postId: post.id,
                    category: post.category,
                    authorId: String(post.user.id),  // ✅ Int → String 변환
                    viewDuration: duration,
                    scrollDepth: 0,  // 선택사항 - 나중에 구현 가능
                    hasImages: post.thumbnails?.isEmpty == false,
                    hasVideos: false,  // 현재 비디오 없음
                    commentCount: post.commentCount,
                    likeCount: post.likeCount
                )
            }
        }
        .onChange(of: authManager.isSignedIn) { oldValue, newValue in
            // 로그인 완료 후 댓글 입력창 자동 포커스
            if !oldValue && newValue && shouldFocusCommentAfterLogin {
                shouldFocusCommentAfterLogin = false

                // 커뮤니티 탭으로 복귀
                NotificationCenter.default.post(name: .navigateToTab, object: 3)

                // 댓글 입력창 포커스
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                    isCommentFocused = true
                }
            }
        }
    }

    private func isMyPost(_ post: Post) -> Bool {
        guard let userProfile = authManager.userProfile else {
            return false
        }

        // ✅ 서버가 userId (Int)를 보내도록 변경됨
        // userProfile.userId (String)를 Int로 변환해서 비교
        let postUserId = post.user.id

        if let myUserIdInt = Int(userProfile.userId) {
            return postUserId == myUserIdInt
        } else {
            return false
        }
    }

    private func deletePost() {
        Task {
            let success: Bool

            // 관리자인 경우 adminDeletePost 호출, 아니면 일반 deletePost 호출
            if communityService.isAdmin, let post = post, !isMyPost(post) {
                success = await communityService.adminDeletePost(postId: postId)
            } else {
                success = await communityService.deletePost(postId: postId)
            }

            if success {
                // 햅틱 피드백
                let generator = UINotificationFeedbackGenerator()
                generator.notificationOccurred(.success)

                // 화면 닫기
                await MainActor.run {
                    dismiss()
                }
            }
        }
    }

    private func loadPostData() async {
        isLoading = true

        // Fetch post detail
        if let fetchedPost = await communityService.fetchPostDetail(postId: postId) {
            self.post = fetchedPost
        }

        // Fetch comments
        self.comments = await communityService.fetchComments(postId: postId)

        isLoading = false

        // 알림에서 온 경우 특정 댓글로 스크롤
        if let highlightId = highlightCommentId, let proxy = scrollProxy {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                withAnimation {
                    proxy.scrollTo(highlightId, anchor: .center)
                }
            }
        }
    }

    private func toggleLike() async {
        guard let currentPost = post else {
            print("❌ [PostDetail] toggleLike - post is nil")
            return
        }

        guard let likeData = await communityService.toggleLike(postId: postId) else {
            // API 호출 실패
            print("❌ [PostDetail] toggleLike API failed for postId: \(postId)")
            await MainActor.run {
                likeErrorMessage = "좋아요 처리에 실패했습니다. 다시 시도해주세요."
                showLikeErrorAlert = true
            }
            return
        }

        print("✅ [PostDetail] toggleLike success - isLiked: \(likeData.isLiked), likeCount: \(likeData.likeCount)")

        // Update post with new like status
        await MainActor.run {
            self.post = Post(
                id: currentPost.id,
                category: currentPost.category,
                title: currentPost.title,
                content: currentPost.content,
                user: currentPost.user,
                createdAt: currentPost.createdAt,
                updatedAt: currentPost.updatedAt,
                thumbnails: currentPost.thumbnails,
                commentCount: currentPost.commentCount,
                likeCount: likeData.likeCount,
                viewCount: currentPost.viewCount,
                isHot: currentPost.isHot,
                isLiked: likeData.isLiked,
                hotScore: currentPost.hotScore,
                hashtags: currentPost.hashtags,
                sharedCardId: currentPost.sharedCardId,
                sharedCardVideoUrl: currentPost.sharedCardVideoUrl,
                sharedCardImageUrl: currentPost.sharedCardImageUrl
            )
        }
    }

    private func submitComment() {
        guard !commentText.isEmpty, !isSubmittingComment else {
            return
        }

        Task {
            isSubmittingComment = true

            let success = await communityService.createComment(
                postId: postId,
                content: commentText,
                parentId: replyToComment?.id,
                image: commentImage
            )

            if success {
                // ✅ Analytics: 댓글 작성 = 상호작용
                didInteract = true

                // 답글 대상 ID 저장 (스크롤용)
                let targetCommentId = replyToComment?.id

                // Refresh comments
                self.comments = await communityService.fetchComments(postId: postId)

                // Refresh post to update comment count
                if let updatedPost = await communityService.fetchPostDetail(postId: postId) {
                    self.post = updatedPost

                    // 목록의 해당 게시글도 업데이트
                    if let index = communityService.posts.firstIndex(where: { $0.id == postId }) {
                        communityService.posts[index] = updatedPost
                    }
                }

                // 햅틱 피드백
                let generator = UINotificationFeedbackGenerator()
                generator.notificationOccurred(.success)

                // 입력 필드 초기화
                await MainActor.run {
                    commentText = ""
                    commentImage = nil
                    replyToComment = nil
                    replyToUsername = nil
                    isCommentFocused = false

                    // 새로 작성된 댓글로 스크롤
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                        if let scrollProxy = scrollProxy {
                            withAnimation {
                                if let targetId = targetCommentId {
                                    // 답글인 경우 부모 댓글로 스크롤
                                    scrollProxy.scrollTo(targetId, anchor: .center)
                                } else if let lastComment = comments.last {
                                    // 새 댓글인 경우 마지막 댓글로 스크롤
                                    scrollProxy.scrollTo(lastComment.id, anchor: .bottom)
                                }
                            }
                        }
                    }
                }
            } else {
                // 실패 시 에러 메시지 표시
                await MainActor.run {
                    if let error = communityService.errorMessage, !error.isEmpty {
                        moderationErrorMessage = error
                    } else {
                        moderationErrorMessage = "댓글 작성에 실패했습니다."
                    }
                    showModerationAlert = true

                    // 실패 햅틱
                    let generator = UINotificationFeedbackGenerator()
                    generator.notificationOccurred(.error)
                }
            }

            isSubmittingComment = false
        }
    }

    private func refreshComments() {
        Task {
            self.comments = await communityService.fetchComments(postId: postId)

            // 게시글 댓글 수도 업데이트
            if let updatedPost = await communityService.fetchPostDetail(postId: postId) {
                self.post = updatedPost

                // 목록의 해당 게시글도 업데이트
                if let index = communityService.posts.firstIndex(where: { $0.id == postId }) {
                    communityService.posts[index] = updatedPost
                }
            }
        }
    }

    private func toggleCommentLike(_ comment: Comment) async {
        let success = await communityService.toggleCommentLike(commentId: comment.id)

        if success {
            // 댓글 목록 새로고침
            self.comments = await communityService.fetchComments(postId: postId)

            // ✅ Analytics: 상호작용 발생
            didInteract = true
        }
    }

    // MARK: - Hashtag Update (lightweight, no full refresh)

    @discardableResult
    private func updateHashtagsOnly() async -> Bool {
        // 해시태그만 업데이트 (전체 화면 새로고침 X)
        guard let updatedPost = await communityService.fetchPostDetail(postId: postId) else {
            await MainActor.run {
                isLoadingHashtags = false
            }
            return false
        }

        let hasHashtags = !(updatedPost.hashtags?.isEmpty ?? true)

        // post의 hashtags만 업데이트
        if let currentPost = post {
            await MainActor.run {
                withAnimation(.easeInOut(duration: 0.3)) {
                    self.post = Post(
                        id: currentPost.id,
                        category: currentPost.category,
                        title: currentPost.title,
                        content: currentPost.content,
                        user: currentPost.user,
                        createdAt: currentPost.createdAt,
                        updatedAt: currentPost.updatedAt,
                        thumbnails: currentPost.thumbnails,
                        commentCount: currentPost.commentCount,
                        likeCount: currentPost.likeCount,
                        viewCount: currentPost.viewCount,
                        isHot: currentPost.isHot,
                        isLiked: currentPost.isLiked,
                        hotScore: currentPost.hotScore,
                        hashtags: updatedPost.hashtags,  // ← 해시태그만 업데이트
                        sharedCardId: currentPost.sharedCardId,
                        sharedCardVideoUrl: currentPost.sharedCardVideoUrl,
                        sharedCardImageUrl: currentPost.sharedCardImageUrl
                    )
                    // 해시태그가 있으면 로딩 종료, 없으면 계속 로딩 표시
                    if hasHashtags {
                        isLoadingHashtags = false
                    }
                }
            }
        } else {
            await MainActor.run {
                isLoadingHashtags = false
            }
        }

        return hasHashtags
    }
}

// MARK: - Shimmering Effect (Skeleton Loading)

struct ShimmeringModifier: ViewModifier {
    @State private var phase: CGFloat = 0

    func body(content: Content) -> some View {
        content
            .overlay(
                LinearGradient(
                    gradient: Gradient(stops: [
                        .init(color: .clear, location: 0.0),
                        .init(color: .white.opacity(0.3), location: 0.4),
                        .init(color: .white.opacity(0.8), location: 0.5),
                        .init(color: .white.opacity(0.3), location: 0.6),
                        .init(color: .clear, location: 1.0)
                    ]),
                    startPoint: .leading,
                    endPoint: .trailing
                )
                .offset(x: phase)
                .mask(content)
            )
            .onAppear {
                withAnimation(Animation.linear(duration: 1.2).repeatForever(autoreverses: false)) {
                    phase = 400
                }
            }
    }
}

extension View {
    func shimmering() -> some View {
        self.modifier(ShimmeringModifier())
    }
}

// MARK: - Report Sheet

struct ReportSheet: View {
    @Environment(\.dismiss) private var dismiss
    let title: String
    let onSubmit: (String) -> Void

    @State private var selectedReason: ReportReason?
    @State private var customReason = ""
    @FocusState private var isCustomReasonFocused: Bool

    enum ReportReason: String, CaseIterable, Identifiable {
        case spam = "스팸 또는 광고"
        case inappropriate = "부적절한 콘텐츠"
        case harassment = "욕설 또는 괴롭힘"
        case falseInfo = "허위 정보"
        case other = "기타"

        var id: String { rawValue }
    }

    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                // 신고 사유 선택
                List {
                    Section {
                        ForEach(ReportReason.allCases) { reason in
                            Button(action: {
                                selectedReason = reason
                                if reason != .other {
                                    customReason = ""
                                    isCustomReasonFocused = false
                                }
                            }) {
                                HStack {
                                    Text(reason.rawValue)
                                        .foregroundColor(.black)
                                    Spacer()
                                    if selectedReason == reason {
                                        Image(systemName: "checkmark.circle.fill")
                                            .foregroundColor(.blue)
                                    }
                                }
                            }
                        }
                    } header: {
                        Text("신고 사유를 선택하세요")
                    }

                    if selectedReason == .other {
                        Section {
                            TextField("상세 사유를 입력하세요", text: $customReason, axis: .vertical)
                                .lineLimit(3...6)
                                .focused($isCustomReasonFocused)
                        } header: {
                            Text("상세 사유")
                        }
                    }
                }
                .listStyle(.insetGrouped)

                // 제출 버튼
                VStack(spacing: 0) {
                    Divider()

                    Button(action: {
                        let reason: String
                        if selectedReason == .other {
                            reason = customReason.isEmpty ? "기타" : customReason
                        } else {
                            reason = selectedReason?.rawValue ?? ""
                        }
                        onSubmit(reason)
                    }) {
                        Text("신고하기")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 16)
                            .background(isSubmitEnabled ? Color.red : Color.gray)
                            .cornerRadius(12)
                    }
                    .disabled(!isSubmitEnabled)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                }
                .background(Color(UIColor.systemBackground))
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("취소") {
                        dismiss()
                    }
                }
            }
        }
        .onAppear {
            // 기타 선택 시 자동 포커스
            if selectedReason == .other {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                    isCustomReasonFocused = true
                }
            }
        }
    }

    private var isSubmitEnabled: Bool {
        guard selectedReason != nil else { return false }
        if selectedReason == .other {
            return !customReason.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
        return true
    }
}

// MARK: - Navigation Modifier

struct NavigationModifier: ViewModifier {
    let post: Post?
    let dismiss: DismissAction
    let menuButton: AnyView

    init(post: Post?, dismiss: DismissAction, menuButton: some View) {
        self.post = post
        self.dismiss = dismiss
        self.menuButton = AnyView(menuButton)
    }

    func body(content: Content) -> some View {
        content
            .background(Color.white)
            .navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
            .navigationBarBackButtonHidden(true)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbarBackground(Color.white, for: .navigationBar)
            .toolbarColorScheme(.light, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button(action: { dismiss() }) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundColor(.black)
                    }
                }

                if post != nil {
                    ToolbarItem(placement: .navigationBarTrailing) {
                        menuButton
                    }
                }
            }
            .tint(.black)
            .background(SwipeBackGesture())
    }
}