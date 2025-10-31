import SwiftUI
import PhotosUI

struct WritePostView: View {
    @Environment(\.dismiss) var dismiss
    @ObservedObject private var communityService = CommunityService.shared
    @State private var selectedCategory: Category?
    @State private var title = ""
    @State private var content = ""
    @State private var selectedImages: [UIImage] = []
    @State private var showImagePicker = false
    @State private var showCategoryPicker = false
    @State private var isSubmitting = false
    @State private var showErrorAlert = false
    @State private var errorMessage = ""
    @State private var showCancelAlert = false
    @FocusState private var isTitleFocused: Bool
    @FocusState private var isContentFocused: Bool

    let onSuccess: (Int) -> Void
    var sharedCard: SharedCardInfo? = nil  // 공유된 카드 정보 (옵셔널)

    // 작성 중인 내용이 있는지 확인
    var hasUnsavedChanges: Bool {
        !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
        !content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
        !selectedImages.isEmpty ||
        sharedCard != nil  // 카드가 있으면 unsaved changes로 간주
    }

    // 관리자 전용 카테고리 필터링
    var availableCategories: [Category] {
        let isAdmin = communityService.isAdmin
        if isAdmin {
            // 관리자: 모든 카테고리 표시 (공지 포함)
            return communityService.categories
        } else {
            // 일반 사용자: 공지 및 관리자 전용 카테고리 제외
            return communityService.categories.filter { $0.id != "notice" && !$0.isAdminOnly }
        }
    }

    private let minContentLength = 20

    // 공백/줄바꿈을 제거한 실제 글자수
    var trimmedContent: String {
        content.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var isPostValid: Bool {
        selectedCategory != nil &&
        !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        trimmedContent.count >= minContentLength
    }

    var contentCharacterCount: Int {
        trimmedContent.count
    }

    var isContentTooShort: Bool {
        !content.isEmpty && trimmedContent.count < minContentLength
    }

    var body: some View {
        VStack(spacing: 0) {
            // Category Selection
            HStack {
                Button(action: {
                    hideKeyboard()
                    showCategoryPicker = true
                }) {
                    HStack(spacing: 6) {
                        Text("[\(selectedCategory?.name ?? "카테고리 선택")]")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(sharedCard != nil ? .gray : .black)

                        Image(systemName: "chevron.down")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(.gray)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(Color(white: 0.95))
                    .cornerRadius(6)
                }
                .disabled(sharedCard != nil)  // 카드 공유 글은 카테고리 변경 불가

                Spacer()
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
            .background(Color.white)

            Divider()

            // Title Input
            TextField("", text: $title, prompt: Text("제목").foregroundColor(Color(white: 0.7)))
                .font(.system(size: 17, weight: .regular))
                .foregroundColor(.black)
                .padding(.horizontal, 20)
                .padding(.vertical, 16)
                .background(Color.white)
                .focused($isTitleFocused)
                .submitLabel(.next)
                .onSubmit {
                    isContentFocused = true
                }

            Divider()

            // Content Input (expands to fill remaining space)
            ZStack(alignment: .topLeading) {
                if content.isEmpty && !isContentFocused {
                    Text("내용을 입력하세요")
                        .font(.system(size: 16))
                        .foregroundColor(Color(white: 0.7))
                        .padding(.horizontal, 24)
                        .padding(.vertical, 20)
                        .allowsHitTesting(false)
                }

                TextEditor(text: $content)
                    .font(.system(size: 16))
                    .foregroundColor(.black)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .focused($isContentFocused)
                    .scrollContentBackground(.hidden)
            }
            .frame(maxHeight: .infinity)

            Divider()

            // Shared Card Preview (if shared card exists)
            if let card = sharedCard {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Image(systemName: "rectangle.portrait.on.rectangle.portrait.angled.fill")
                            .font(.system(size: 14))
                            .foregroundColor(.blue)

                        Text("공유된 카드")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(.blue)

                        Spacer()
                    }

                    // 카드 이미지 프리뷰
                    CachedCardImageURL(imageURL: card.imageUrl)
                        .frame(maxWidth: 60, maxHeight: 80)
                        .cornerRadius(6)

                    // 카드 정보
                    VStack(alignment: .leading, spacing: 4) {
                        if let playerName = card.playerName {
                            Text(playerName)
                                .font(.system(size: 13, weight: .medium))
                                .foregroundColor(.black)
                        }
                        if let tier = card.tier {
                            Text(tier)
                                .font(.system(size: 12))
                                .foregroundColor(.gray)
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 12)
                .background(Color.white)

                Divider()
            }

            // Photo Toolbar (only when content is focused)
            if isContentFocused {
                HStack(spacing: 12) {
                // 글자 수 표시
                Text("\(contentCharacterCount)/\(minContentLength)")
                    .font(.system(size: 13))
                    .foregroundColor(isContentTooShort ? .red : (contentCharacterCount >= minContentLength ? .green : .gray))

                Button(action: {
                    showImagePicker = true
                }) {
                    HStack(spacing: 6) {
                        Image(systemName: "photo")
                            .font(.system(size: 18))
                            .foregroundColor(.black)

                        Text(selectedImages.isEmpty ? "사진" : "\(selectedImages.count)")
                            .font(.system(size: 14))
                            .foregroundColor(selectedImages.isEmpty ? .black : .gray)
                    }
                }

                if !selectedImages.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            ForEach(Array(selectedImages.enumerated()), id: \.offset) { index, image in
                                ZStack(alignment: .topTrailing) {
                                    Image(uiImage: image)
                                        .resizable()
                                        .aspectRatio(contentMode: .fill)
                                        .frame(width: 32, height: 32)
                                        .cornerRadius(4)
                                        .clipped()

                                    Button(action: {
                                        selectedImages.remove(at: index)
                                    }) {
                                        Image(systemName: "xmark.circle.fill")
                                            .font(.system(size: 14))
                                            .foregroundColor(.white)
                                            .background(Circle().fill(Color.black.opacity(0.6)))
                                    }
                                    .offset(x: 4, y: -4)
                                }
                            }
                        }
                    }
                }

                Spacer()
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(Color.white)
            }
        }
        .background(Color.white)
        .contentShape(Rectangle())
        .onTapGesture {
            hideKeyboard()
        }
        .navigationTitle("글쓰기")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(true)
        .interactivePopGestureHandler(
            hasUnsavedChanges: hasUnsavedChanges,
            showCancelAlert: $showCancelAlert
        )  // 스와이프 뒤로가기 with 확인 메시지
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                Button(action: {
                    handleBackButton()
                }) {
                    HStack(spacing: 4) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundColor(.black)

                        // 터치 영역 확장을 위한 투명 영역
                        Color.clear
                            .frame(width: 30, height: 44)
                    }
                }
                .contentShape(Rectangle())  // 전체 영역 터치 가능하게
            }

            ToolbarItem(placement: .navigationBarTrailing) {
                if isSubmitting {
                    ProgressView()
                        .tint(.black)
                } else {
                    Button("등록") {
                        hideKeyboard()
                        submitPost()
                    }
                    .foregroundColor(isPostValid ? .black : .gray)
                    .fontWeight(.semibold)
                    .disabled(!isPostValid)
                }
            }
        }
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbarBackground(Color.white, for: .navigationBar)
        .toolbarColorScheme(.light, for: .navigationBar)
        .sheet(isPresented: $showImagePicker) {
            ImagePicker(selectedImages: $selectedImages)
        }
        .confirmationDialog("카테고리 선택", isPresented: $showCategoryPicker, titleVisibility: .visible) {
            ForEach(availableCategories) { category in
                Button(category.name) {
                    selectedCategory = category
                }
            }
            Button("취소", role: .cancel) {}
        }
        .alert("게시글 작성 실패", isPresented: $showErrorAlert) {
            Button("확인", role: .cancel) {}
        } message: {
            Text(errorMessage)
        }
        .alert("작성 취소", isPresented: $showCancelAlert) {
            Button("계속 작성", role: .cancel) {}
            Button("취소", role: .destructive) {
                dismiss()
            }
        } message: {
            Text("작성 중인 내용이 있습니다.\n글쓰기를 취소하시겠습니까?")
        }
        .onAppear {
            // 카테고리 로드
            Task {
                await communityService.fetchCategories()
            }

            // Auto-select card_show category if sharing a card
            if let _ = sharedCard {
                if let cardShowCategory = communityService.categories.first(where: { $0.id == "card_show" }) {
                    selectedCategory = cardShowCategory
                }
            } else if selectedCategory == nil && !availableCategories.isEmpty {
                selectedCategory = availableCategories[0]
            }
        }
        .onChange(of: communityService.categories) { _, _ in
            // Auto-select card_show category if sharing a card
            if let _ = sharedCard {
                if let cardShowCategory = communityService.categories.first(where: { $0.id == "card_show" }) {
                    selectedCategory = cardShowCategory
                }
            } else if selectedCategory == nil && !availableCategories.isEmpty {
                selectedCategory = availableCategories[0]
            }
        }
    }

    private func handleBackButton() {
        if hasUnsavedChanges {
            showCancelAlert = true
        } else {
            dismiss()
        }
    }

    private func submitPost() {
        guard !isSubmitting else { return }

        // 카테고리 선택 확인
        guard let category = selectedCategory else {
            errorMessage = "카테고리를 선택해주세요"
            showErrorAlert = true
            return
        }

        Task {
            isSubmitting = true

            // 🔍 디버그 로그
            if let card = sharedCard {
                print("📤 [WritePost] Submitting with sharedCard: cardId=\(card.cardId), player=\(card.playerName ?? "nil")")
            } else {
                print("📤 [WritePost] Submitting without sharedCard")
            }

            // 게시글 작성 API 호출 (카테고리 ID 전송)
            let postId = await communityService.createPost(
                category: category.id,  // ← ID 전송 (예: "free", "trade")
                title: title.trimmingCharacters(in: .whitespacesAndNewlines),
                content: trimmedContent,
                images: selectedImages,
                sharedCard: sharedCard  // ← 공유된 카드 정보 전송 (해시태그 생성용)
            )

            await MainActor.run {
                isSubmitting = false

                if let postId = postId {
                    // 햅틱 피드백
                    let generator = UINotificationFeedbackGenerator()
                    generator.notificationOccurred(.success)

                    // 상세 페이지로 이동 (네비게이션 스택은 콜백에서 처리)
                    onSuccess(postId)
                } else {
                    // 실패 시 에러 메시지 표시
                    if let error = communityService.errorMessage, !error.isEmpty {
                        // 서버에서 받은 에러 메시지를 그대로 표시
                        errorMessage = error
                    } else {
                        // 기본 에러 메시지
                        errorMessage = """
                        게시글 작성에 실패했습니다.

                        • 내용이 \(minContentLength)자 이상인지 확인해주세요
                        • 제목과 내용이 모두 입력되었는지 확인해주세요

                        현재 내용: \(trimmedContent.count)자
                        """
                    }
                    showErrorAlert = true

                    // 실패 햅틱
                    let generator = UINotificationFeedbackGenerator()
                    generator.notificationOccurred(.error)
                }
            }
        }
    }

    private func hideKeyboard() {
        isTitleFocused = false
        isContentFocused = false
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }
}

// Image Picker
struct ImagePicker: UIViewControllerRepresentable {
    @Binding var selectedImages: [UIImage]
    @Environment(\.dismiss) var dismiss

    func makeUIViewController(context: Context) -> PHPickerViewController {
        var config = PHPickerConfiguration()
        config.filter = .images
        config.selectionLimit = 5 - selectedImages.count

        let picker = PHPickerViewController(configuration: config)
        picker.delegate = context.coordinator

        return picker
    }

    func updateUIViewController(_ uiViewController: PHPickerViewController, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    class Coordinator: NSObject, PHPickerViewControllerDelegate {
        let parent: ImagePicker

        init(_ parent: ImagePicker) {
            self.parent = parent
        }

        func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
            parent.dismiss()

            for result in results {
                if result.itemProvider.canLoadObject(ofClass: UIImage.self) {
                    result.itemProvider.loadObject(ofClass: UIImage.self) { image, error in
                        if let image = image as? UIImage {
                            DispatchQueue.main.async {
                                self.parent.selectedImages.append(image)
                            }
                        }
                    }
                }
            }
        }
    }
}

// 스와이프 뒤로가기 with 확인 메시지
extension View {
    func interactivePopGestureHandler(hasUnsavedChanges: Bool, showCancelAlert: Binding<Bool>) -> some View {
        self.background(
            InteractivePopGestureHandler(
                hasUnsavedChanges: hasUnsavedChanges,
                showCancelAlert: showCancelAlert
            )
        )
    }
}

struct InteractivePopGestureHandler: UIViewControllerRepresentable {
    let hasUnsavedChanges: Bool
    @Binding var showCancelAlert: Bool

    func makeUIViewController(context: Context) -> UIViewController {
        return InteractivePopViewController(
            hasUnsavedChanges: hasUnsavedChanges,
            showCancelAlert: $showCancelAlert
        )
    }

    func updateUIViewController(_ uiViewController: UIViewController, context: Context) {
        if let popVC = uiViewController as? InteractivePopViewController {
            popVC.hasUnsavedChanges = hasUnsavedChanges
        }
    }
}

class InteractivePopViewController: UIViewController, UINavigationControllerDelegate {
    var hasUnsavedChanges: Bool
    var showCancelAlert: Binding<Bool>

    init(hasUnsavedChanges: Bool, showCancelAlert: Binding<Bool>) {
        self.hasUnsavedChanges = hasUnsavedChanges
        self.showCancelAlert = showCancelAlert
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        navigationController?.delegate = self
        navigationController?.interactivePopGestureRecognizer?.isEnabled = true
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        navigationController?.delegate = nil
    }

    // UINavigationControllerDelegate method
    func navigationController(
        _ navigationController: UINavigationController,
        didShow viewController: UIViewController,
        animated: Bool
    ) {
        // 뒤로가기가 완료된 후 호출됨
    }

    // 스와이프 제스처 감지를 위한 delegate 메서드는 없으므로
    // gesture recognizer의 delegate를 커스텀으로 설정
    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()

        if let gestureRecognizer = navigationController?.interactivePopGestureRecognizer {
            // 기존 delegate 제거하고 커스텀 delegate 설정
            gestureRecognizer.delegate = self
        }
    }
}

// UIGestureRecognizerDelegate 구현
extension InteractivePopViewController: UIGestureRecognizerDelegate {
    func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        // 스와이프 제스처가 시작될 때
        if hasUnsavedChanges {
            // 메인 스레드에서 알림 표시
            DispatchQueue.main.async {
                self.showCancelAlert.wrappedValue = true
            }
            return false  // 제스처 취소 (알림에서 선택하도록)
        }
        return true  // 제스처 허용
    }
}

#Preview {
    WritePostView { postId in
        print("Created post: \(postId)")
    }
}
