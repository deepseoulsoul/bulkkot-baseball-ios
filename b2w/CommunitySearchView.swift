//
//  CommunitySearchView.swift
//  b2w
//
//  Community search functionality with history
//

import SwiftUI

struct CommunitySearchView: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var communityService = CommunityService.shared
    @StateObject private var viewModel = SearchViewModel()
    @FocusState private var isSearchFieldFocused: Bool

    var body: some View {
        ZStack {
            // 전체 배경 - 밝은 회색 (터치 시 키보드 숨김)
            Color(hex: "f8f8f8")
                .ignoresSafeArea()
                .onTapGesture {
                    isSearchFieldFocused = false
                }

            VStack(spacing: 0) {
                // 상단 섹션 (검색 타입 + 검색바)
                VStack(spacing: 0) {
                    // 검색 타입 선택 (Segmented Control)
                    Picker("검색 타입", selection: $viewModel.searchType) {
                        ForEach(SearchType.allCases, id: \.self) { type in
                            Text(type.displayName)
                                .font(.system(size: 14, weight: .medium))
                                .tag(type)
                        }
                    }
                    .pickerStyle(.segmented)
                    .frame(height: 32)
                    .padding(.horizontal, 16)
                    .padding(.top, 16)
                    .padding(.bottom, 12)
                    .colorScheme(.light)

                    // 검색바
                    HStack(spacing: 12) {
                        Image(systemName: "magnifyingglass")
                            .foregroundColor(.gray)
                            .font(.system(size: 17))

                        TextField(viewModel.searchType.placeholder, text: $viewModel.searchQuery)
                            .focused($isSearchFieldFocused)
                            .textFieldStyle(.plain)
                            .submitLabel(.search)
                            .autocorrectionDisabled()
                            .textInputAutocapitalization(.never)
                            .keyboardType(.default)
                            .foregroundColor(.black)
                            .onSubmit {
                                performSearch()
                            }

                        if !viewModel.searchQuery.isEmpty {
                            Button(action: {
                                viewModel.searchQuery = ""
                            }) {
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundColor(.gray)
                                    .font(.system(size: 17))
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(Color(UIColor(white: 0.95, alpha: 1.0)))
                    .cornerRadius(10)
                    .padding(.horizontal, 16)
                    .colorScheme(.light)

                    Divider()
                        .padding(.top, 16)
                }
                .background(Color.white)

                // 메인 콘텐츠
                if viewModel.searchQuery.isEmpty || !viewModel.hasPerformedSearch {
                    // 최근 검색어 (검색어가 비어있거나 아직 검색을 실행하지 않은 경우)
                    recentSearchesView
                } else {
                    // 검색 결과 (검색을 실행한 경우)
                    searchResultsView
                }
            }
        }
        .navigationTitle("글 검색")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(true)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                Button(action: { dismiss() }) {
                    Image(systemName: "chevron.left")
                        .foregroundColor(.black)
                        .font(.system(size: 17, weight: .semibold))
                }
            }
        }
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbarBackground(Color.white, for: .navigationBar)
        .toolbarColorScheme(.light, for: .navigationBar)
        .background(SwipeBackGestureEnabler())  // 스와이프 뒤로가기 활성화
        .onAppear {
            viewModel.loadRecentSearches()
        }
        .onChange(of: viewModel.searchQuery) { oldValue, newValue in
            // 검색어가 지워지면 검색 상태 초기화
            if newValue.isEmpty {
                viewModel.hasPerformedSearch = false
            }
        }
        .onChange(of: viewModel.searchType) { _ in
            // 검색 타입 변경 시 검색어가 있으면 자동으로 재검색
            if !viewModel.searchQuery.isEmpty {
                Task {
                    await viewModel.performSearch()
                }
            }
        }
    }

    // MARK: - 최근 검색어 뷰

    @ViewBuilder
    private var recentSearchesView: some View {
        if viewModel.recentSearches.isEmpty {
            Spacer()
        } else {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    // 헤더
                    HStack {
                        Text("최근 검색어")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundColor(.black)

                        Spacer()

                        Button("전체 삭제") {
                            withAnimation {
                                viewModel.clearAllSearches()
                            }
                        }
                        .font(.system(size: 14))
                        .foregroundColor(.gray)
                    }
                    .padding(.horizontal, 20)
                    .padding(.vertical, 16)

                    // 검색어 목록
                    ForEach(viewModel.recentSearches, id: \.self) { search in
                        VStack(spacing: 0) {
                            Button(action: {
                                viewModel.searchQuery = search
                                performSearch()
                            }) {
                                HStack(spacing: 12) {
                                    Image(systemName: "clock")
                                        .font(.system(size: 16))
                                        .foregroundColor(.gray)

                                    Text(search)
                                        .font(.system(size: 16))
                                        .foregroundColor(.black)
                                        .frame(maxWidth: .infinity, alignment: .leading)

                                    Button(action: {
                                        withAnimation {
                                            viewModel.removeSearch(search)
                                        }
                                    }) {
                                        Image(systemName: "xmark")
                                            .font(.system(size: 14))
                                            .foregroundColor(.gray)
                                    }
                                    .buttonStyle(.plain)
                                }
                                .padding(.horizontal, 20)
                                .padding(.vertical, 16)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)

                            if search != viewModel.recentSearches.last {
                                Divider()
                                    .padding(.leading, 52)
                            }
                        }
                        .background(Color.white)
                    }
                }
            }
            .background(Color.white)
            .scrollDismissesKeyboard(.immediately)

            Spacer()
        }
    }

    // MARK: - 검색 결과 뷰

    @ViewBuilder
    private var searchResultsView: some View {
        if viewModel.isLoading {
            VStack {
                ProgressView()
                    .padding()
                Text("검색 중...")
                    .font(.system(size: 14))
                    .foregroundColor(.gray)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color.white)
        } else if viewModel.searchResults.isEmpty {
            VStack(spacing: 16) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 48))
                    .foregroundColor(.gray.opacity(0.5))

                Text("검색 결과가 없습니다")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundColor(.gray)

                Text("다른 검색어로 시도해보세요")
                    .font(.system(size: 14))
                    .foregroundColor(.gray.opacity(0.7))
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color.white)
        } else {
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(viewModel.searchResults) { post in
                        NavigationLink(value: CommunityDestination.postDetail(post.id)) {
                            SearchPostRowView(post: post)
                        }
                        .buttonStyle(.plain)

                        Divider()
                            .padding(.leading, 20)
                    }

                    // 무한 스크롤
                    if viewModel.hasMore {
                        ProgressView()
                            .padding()
                            .onAppear {
                                loadMoreResults()
                            }
                    }
                }
                .padding(.bottom, 100)
            }
            .background(Color.white)
            .scrollDismissesKeyboard(.immediately)
        }
    }

    // MARK: - Methods

    private func performSearch() {
        guard !viewModel.searchQuery.isEmpty else { return }

        // 키보드 숨김
        isSearchFieldFocused = false

        // 검색어 히스토리에 추가
        viewModel.addToHistory(viewModel.searchQuery)

        // 검색 수행
        Task {
            await viewModel.performSearch()
        }
    }

    private func loadMoreResults() {
        guard !viewModel.isLoading && viewModel.hasMore else { return }

        Task {
            await viewModel.loadMore()
        }
    }
}

// MARK: - Search ViewModel

@MainActor
class SearchViewModel: ObservableObject {
    @Published var searchQuery = ""
    @Published var searchType: SearchType = .content
    @Published var searchResults: [Post] = []
    @Published var isLoading = false
    @Published var hasMore = false
    @Published var recentSearches: [String] = []
    @Published var hasPerformedSearch = false  // 검색 실행 여부 추적

    private var currentPage = 1
    private let communityService = CommunityService.shared
    private let historyManager = SearchHistoryManager.shared

    func performSearch() async {
        let query = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else {
            hasPerformedSearch = false
            return
        }

        isLoading = true
        hasPerformedSearch = true  // 검색 시작 표시
        currentPage = 1

        do {
            let result = try await communityService.searchPosts(
                query: query,
                searchType: searchType,
                page: currentPage
            )

            searchResults = result.posts
            hasMore = result.pagination.hasNext
            isLoading = false
        } catch {
            print("🔴 검색 실패: \(error.localizedDescription)")
            searchResults = []
            hasMore = false
            isLoading = false
        }
    }

    func loadMore() async {
        let query = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty, hasMore, !isLoading else { return }

        isLoading = true
        currentPage += 1

        do {
            let result = try await communityService.searchPosts(
                query: query,
                searchType: searchType,
                page: currentPage
            )

            searchResults.append(contentsOf: result.posts)
            hasMore = result.pagination.hasNext
            isLoading = false
        } catch {
            print("🔴 추가 로드 실패: \(error.localizedDescription)")
            currentPage -= 1
            isLoading = false
        }
    }

    // MARK: - 검색 히스토리

    func loadRecentSearches() {
        recentSearches = historyManager.getHistory()
    }

    func addToHistory(_ query: String) {
        historyManager.addQuery(query)
        loadRecentSearches()
    }

    func removeSearch(_ query: String) {
        historyManager.removeQuery(query)
        loadRecentSearches()
    }

    func clearAllSearches() {
        historyManager.clearAll()
        loadRecentSearches()
    }
}

// MARK: - Search Post Row View

struct SearchPostRowView: View {
    let post: Post
    @ObservedObject private var communityService = CommunityService.shared

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            // 왼쪽 콘텐츠
            VStack(alignment: .leading, spacing: 8) {
                // 제목
                Text(post.title)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(.black)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)

                // 카테고리 + 작성자
                HStack(spacing: 6) {
                    Text(categoryName(post.category))
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(.gray.opacity(0.7))

                    Text("•")
                        .font(.system(size: 10))
                        .foregroundColor(.gray.opacity(0.4))

                    Text(post.user.displayName)
                        .font(.system(size: 12))
                        .foregroundColor(.gray)
                }

                // 시간 + 참여도
                HStack(spacing: 10) {
                    Text(relativeTime(post.createdAt))
                        .font(.system(size: 11))
                        .foregroundColor(.gray.opacity(0.5))

                    HStack(spacing: 8) {
                        Label(String(post.commentCount), systemImage: "bubble.left")
                            .font(.system(size: 11))

                        Label(String(post.likeCount), systemImage: "heart")
                            .font(.system(size: 11))
                    }
                    .foregroundColor(.gray.opacity(0.6))
                }
            }

            Spacer(minLength: 12)

            // 오른쪽 썸네일
            if let thumbnails = post.thumbnails, !thumbnails.isEmpty, let firstThumbnail = thumbnails.first {
                AsyncImage(url: URL(string: firstThumbnail)) { image in
                    image
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                } placeholder: {
                    Rectangle()
                        .fill(Color.gray.opacity(0.15))
                }
                .frame(width: 70, height: 70)
                .cornerRadius(8)
                .clipped()
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 16)
        .background(Color.white)
    }

    private func categoryName(_ id: String) -> String {
        // API에서 받은 카테고리 데이터로 이름 변환
        return communityService.categories.first(where: { $0.id == id })?.name ?? id
    }

    private func relativeTime(_ isoString: String) -> String {
        let formatter = ISO8601DateFormatter()
        guard let date = formatter.date(from: isoString) else {
            return ""
        }

        let now = Date()
        let interval = now.timeIntervalSince(date)

        if interval < 60 {
            return "방금 전"
        } else if interval < 3600 {
            return "\(Int(interval / 60))분 전"
        } else if interval < 86400 {
            return "\(Int(interval / 3600))시간 전"
        } else if interval < 604800 {
            return "\(Int(interval / 86400))일 전"
        } else {
            let dateFormatter = DateFormatter()
            dateFormatter.dateFormat = "yy.MM.dd"
            return dateFormatter.string(from: date)
        }
    }
}

// MARK: - Swipe Back Gesture Enabler

struct SwipeBackGestureEnabler: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> SwipeBackViewController {
        SwipeBackViewController()
    }

    func updateUIViewController(_ uiViewController: SwipeBackViewController, context: Context) {}

    class SwipeBackViewController: UIViewController {
        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            navigationController?.interactivePopGestureRecognizer?.isEnabled = true
            navigationController?.interactivePopGestureRecognizer?.delegate = nil
        }
    }
}

#Preview {
    NavigationStack {
        CommunitySearchView()
    }
}
