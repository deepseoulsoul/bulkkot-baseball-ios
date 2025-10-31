//
//  NotificationView.swift
//  b2w
//
//  Created by Claude on 10/17/25.
//

import SwiftUI
import UIKit

struct NotificationView: View {
    @StateObject private var viewModel = NotificationViewModel()
    @ObservedObject private var notificationService = NotificationService.shared
    @Environment(\.dismiss) var dismiss
    @Environment(\.scenePhase) var scenePhase
    @Binding var navigationPath: NavigationPath

    var body: some View {
        ZStack {
            Color.white
                .ignoresSafeArea(edges: .all)

            if viewModel.isLoading && viewModel.notifications.isEmpty {
                // 로딩 중
                VStack(spacing: 16) {
                    ProgressView()
                        .tint(.gray)
                    Text("알림을 불러오는 중...")
                        .font(.system(size: 14))
                        .foregroundColor(.gray)
                }
            } else if viewModel.notifications.isEmpty {
                // 알림 없음
                VStack(spacing: 16) {
                    Image(systemName: "bell.slash")
                        .font(.system(size: 60))
                        .foregroundColor(.gray.opacity(0.3))
                    Text("알림이 없습니다")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundColor(.gray)
                }
            } else {
                // 알림 목록
                List {
                    ForEach(viewModel.notifications) { notification in
                        VStack(spacing: 0) {
                            NotificationRow(notification: notification)
                                .contentShape(Rectangle())
                                .onTapGesture {
                                    viewModel.handleNotificationTap(notification) { destination in
                                        navigationPath.append(destination)
                                    }
                                }

                            if notification.id != viewModel.notifications.last?.id {
                                Divider()
                                    .background(Color.gray.opacity(0.2))
                            }
                        }
                        .listRowInsets(EdgeInsets())
                        .listRowSeparator(.hidden)
                        .listRowBackground(Color.white)
                        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                            Button(role: .destructive) {
                                Task {
                                    await viewModel.deleteNotification(notification)
                                }
                            } label: {
                                Label("삭제", systemImage: "trash")
                            }
                        }
                        .onAppear {
                            // 무한 스크롤
                            if notification.id == viewModel.notifications.last?.id {
                                viewModel.loadMoreIfNeeded()
                            }
                        }
                    }

                    if viewModel.hasMore {
                        HStack {
                            Spacer()
                            ProgressView()
                                .tint(.gray)
                            Spacer()
                        }
                        .listRowInsets(EdgeInsets())
                        .listRowSeparator(.hidden)
                        .listRowBackground(Color.white)
                        .padding()
                    }
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
                .background(Color.white)
                .refreshable {
                    await viewModel.refresh()
                }
            }
        }
        .background(Color.white)
        .navigationTitle("알림")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(true)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                Button(action: {
                    dismiss()
                }) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundColor(.black)
                }
            }

            ToolbarItem(placement: .navigationBarTrailing) {
                Menu {
                    Button {
                        Task {
                            await viewModel.markAllAsRead()
                        }
                    } label: {
                        Label("모두 읽음", systemImage: "checkmark.circle")
                    }
                    .disabled(viewModel.notifications.filter { !$0.isRead }.isEmpty)

                    Button(role: .destructive) {
                        viewModel.showDeleteAllAlert = true
                    } label: {
                        Label("모두 삭제", systemImage: "trash")
                    }
                    .disabled(viewModel.notifications.isEmpty)
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.system(size: 20))
                        .foregroundColor(.black)
                }
            }
        }
        .toolbarBackground(Color.white, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbarColorScheme(.light, for: .navigationBar)
        .task {
            await viewModel.loadNotifications()
        }
        .onDisappear {
            Task {
                await notificationService.fetchUnreadCount()
            }
        }
        .onChange(of: scenePhase) { oldPhase, newPhase in
            if newPhase == .active && navigationPath.count == 1 {
                // navigationPath.count == 1이면 NotificationView만 있는 상태
                Task {
                    await viewModel.refresh()
                }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .refreshNotifications)) { _ in
            Task {
                await viewModel.refresh()
            }
        }
        .alert("모든 알림 삭제", isPresented: $viewModel.showDeleteAllAlert) {
            Button("취소", role: .cancel) {}
            Button("삭제", role: .destructive) {
                Task {
                    await viewModel.deleteAllNotifications()
                }
            }
        } message: {
            Text("모든 알림을 삭제하시겠습니까?")
        }
        .background(
            SwipeBackGesture()
        )
    }
}

// MARK: - Notification Row

struct NotificationRow: View {
    let notification: InAppNotification

    private var hasLink: Bool {
        return notification.targetId != nil
    }

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            // 아이콘
            notificationIcon
                .frame(width: 44, height: 44)
                .background(iconBackgroundColor)
                .clipShape(Circle())

            // 내용
            VStack(alignment: .leading, spacing: 6) {
                Text(notification.title)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(notification.isRead ? .gray : .black)

                Text(notification.message)
                    .font(.system(size: 14))
                    .foregroundColor(.gray)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)

                // 커뮤니티 알림인 경우 게시글 제목 표시
                if (notification.type == "comment" || notification.type == "reply"),
                   let postTitle = notification.postTitle {
                    HStack(spacing: 4) {
                        Image(systemName: "doc.text")
                            .font(.system(size: 11))
                            .foregroundColor(.gray.opacity(0.6))

                        Text(postTitle)
                            .font(.system(size: 12))
                            .foregroundColor(.gray.opacity(0.6))
                            .lineLimit(1)
                    }
                }

                Text(timeAgoString(from: notification.createdAt))
                    .font(.system(size: 12))
                    .foregroundColor(.gray.opacity(0.5))
            }

            Spacer()

            // 우측 표시 (링크가 있으면 > 표시, 없으면 읽지 않음 표시)
            if hasLink {
                Image(systemName: "chevron.right")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(.gray.opacity(0.3))
            } else if !notification.isRead {
                Circle()
                    .fill(Color(hex: "2AC1BC"))
                    .frame(width: 8, height: 8)
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .background(notification.isRead ? Color.white : Color(hex: "F0F9FF"))
    }

    @ViewBuilder
    private var notificationIcon: some View {
        switch notification.type {
        case "comment", "reply":
            Image(systemName: "bubble.left.fill")
                .font(.system(size: 18))
                .foregroundColor(.gray.opacity(0.6))
        case "like":
            Image(systemName: "heart.fill")
                .font(.system(size: 18))
                .foregroundColor(.gray.opacity(0.6))
        case "LINEUP_RESULT":
            Image(systemName: "list.number")
                .font(.system(size: 18))
                .foregroundColor(.gray.opacity(0.6))
        case "system", "announcement":
            Image(systemName: "megaphone.fill")
                .font(.system(size: 18))
                .foregroundColor(.gray.opacity(0.6))
        case "ticket":
            Image(systemName: "ticket.fill")
                .font(.system(size: 18))
                .foregroundColor(.gray.opacity(0.6))
        case "checkin":
            Image(systemName: "checkmark.seal.fill")
                .font(.system(size: 18))
                .foregroundColor(.gray.opacity(0.6))
        default:
            Image(systemName: "bell.fill")
                .font(.system(size: 18))
                .foregroundColor(.gray.opacity(0.6))
        }
    }

    private var iconBackgroundColor: Color {
        return Color.gray.opacity(0.1)
    }

    private func timeAgoString(from date: Date) -> String {
        let now = Date()
        let interval = now.timeIntervalSince(date)

        if interval < 60 {
            return "방금"
        } else if interval < 3600 {
            let minutes = Int(interval / 60)
            return "\(minutes)분 전"
        } else if interval < 86400 {
            let hours = Int(interval / 3600)
            return "\(hours)시간 전"
        } else if interval < 604800 {
            let days = Int(interval / 86400)
            return "\(days)일 전"
        } else if interval < 2592000 {
            let weeks = Int(interval / 604800)
            return "\(weeks)주 전"
        } else if interval < 31536000 {
            let months = Int(interval / 2592000)
            return "\(months)개월 전"
        } else {
            let years = Int(interval / 31536000)
            return "\(years)년 전"
        }
    }
}

// MARK: - ViewModel

@MainActor
class NotificationViewModel: ObservableObject {
    @Published var notifications: [InAppNotification] = []
    @Published var isLoading: Bool = false
    @Published var hasMore: Bool = true
    @Published var showDeleteAllAlert: Bool = false

    private var currentPage: Int = 1
    private let pageLimit: Int = 20
    private let notificationService = NotificationService.shared

    func loadNotifications() async {
        guard !isLoading else {
            return
        }

        isLoading = true

        do {
            let data = try await notificationService.fetchNotifications(
                page: currentPage,
                limit: pageLimit
            )

            if currentPage == 1 {
                notifications = data.notifications
            } else {
                notifications.append(contentsOf: data.notifications)
            }

            hasMore = data.pagination.hasMore

        } catch {
            // 에러 처리
        }

        isLoading = false
    }

    func loadMoreIfNeeded() {
        guard hasMore && !isLoading else { return }
        currentPage += 1
        Task {
            await loadNotifications()
        }
    }

    func refresh() async {
        currentPage = 1
        hasMore = true
        await loadNotifications()
    }

    func handleNotificationTap(_ notification: InAppNotification, navigate: @escaping (HomeDestination) -> Void) {
        // 읽지 않은 알림이면 읽음 처리
        if !notification.isRead {
            Task {
                try? await notificationService.markAsRead(notificationId: notification.id)

                // 로컬 상태 업데이트
                if let index = notifications.firstIndex(where: { $0.id == notification.id }) {
                    notifications[index].isRead = true
                }

                // 배지 업데이트
                await notificationService.fetchUnreadCount()
            }
        }

        // Deep Link 처리
        if let targetId = notification.targetId {
            handleDeepLink(notification: notification, targetId: targetId, navigate: navigate)
        }
    }

    func markAllAsRead() async {
        do {
            try await notificationService.markAllAsRead()

            // 로컬 상태 업데이트
            for index in notifications.indices {
                notifications[index].isRead = true
            }

            // 배지 업데이트
            await notificationService.fetchUnreadCount()

        } catch {
            // 에러 처리
        }
    }

    func deleteNotification(_ notification: InAppNotification) async {
        do {
            try await notificationService.deleteNotification(notificationId: notification.id)

            // 로컬 상태에서 제거
            notifications.removeAll { $0.id == notification.id }

            // 배지 업데이트
            await notificationService.fetchUnreadCount()

        } catch {
            // 에러 처리
        }
    }

    func deleteAllNotifications() async {
        do {
            try await notificationService.deleteAllNotifications()

            // 로컬 상태 초기화
            notifications.removeAll()
            currentPage = 1
            hasMore = true

            // 배지 업데이트
            await notificationService.fetchUnreadCount()

        } catch {
            // 에러 처리
        }
    }

    private func handleDeepLink(notification: InAppNotification, targetId: String, navigate: @escaping (HomeDestination) -> Void) {
        switch notification.type {
        case "comment", "reply":
            // 게시글 상세로 직접 이동 (navigationPath 사용)
            if let postId = Int(targetId) {
                // commentId가 있으면 함께 전달하여 해당 댓글로 스크롤
                let commentId = notification.commentId.flatMap { Int($0) }
                navigate(.postDetail(postId: postId, commentId: commentId))
            }

        case "LINEUP_RESULT":
            // 라인업 예측 결과 화면으로 이동
            print("📋 [Notification] 라인업 예측 결과 알림 탭 - gameDate: \(targetId)")
            navigate(.lineupPrediction)

        case "checkin":
            // 커뮤니티 탭으로 이동 (출석 체크)
            NotificationCenter.default.post(name: .navigateToTab, object: 3)

        case "ticket":
            // 게임 탭으로 이동
            NotificationCenter.default.post(name: .navigateToTab, object: 2)

        case "leaderboard":
            // 게임 탭 > 리더보드
            NotificationCenter.default.post(name: .navigateToTab, object: 2)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                NotificationCenter.default.post(name: .showLeaderboard, object: nil)
            }

        default:
            break
        }
    }
}

// MARK: - Swipe Back Gesture Helper

struct SwipeBackGesture: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> UIViewController {
        return SwipeBackViewController()
    }

    func updateUIViewController(_ uiViewController: UIViewController, context: Context) {}

    class SwipeBackViewController: UIViewController {
        override func viewDidLoad() {
            super.viewDidLoad()
        }

        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)

            // NavigationController의 interactivePopGestureRecognizer 활성화
            if let navigationController = self.navigationController {
                // edge swipe back을 활성화 (화면 왼쪽 edge에서만 작동)
                navigationController.interactivePopGestureRecognizer?.isEnabled = true
                navigationController.interactivePopGestureRecognizer?.delegate = nil
            }
        }
    }
}

// MARK: - Preview

#Preview {
    NotificationView(navigationPath: .constant(NavigationPath()))
}
