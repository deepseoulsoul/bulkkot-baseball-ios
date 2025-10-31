import SwiftUI
import PhotosUI

struct EditPostView: View {
    let postId: Int
    let initialTitle: String
    let initialContent: String
    let initialCategoryId: String
    let initialImages: [String]
    let sharedCardId: String?
    let sharedLineupId: String?

    @Environment(\.dismiss) var dismiss
    @ObservedObject private var communityService = CommunityService.shared
    @State private var title: String
    @State private var content: String
    @State private var selectedCategory: Category?
    @State private var existingImageUrls: [String]
    @State private var newImages: [UIImage] = []
    @State private var deletedImageUrls: [String] = []
    @State private var showImagePicker = false
    @State private var showCategoryPicker = false
    @State private var isSubmitting = false
    @FocusState private var isTitleFocused: Bool
    @FocusState private var isContentFocused: Bool

    init(postId: Int, title: String, content: String, category: String, images: [String], sharedCardId: String? = nil, sharedLineupId: String? = nil) {
        self.postId = postId
        self.initialTitle = title
        self.initialContent = content
        self.initialCategoryId = category
        self.initialImages = images
        self.sharedCardId = sharedCardId
        self.sharedLineupId = sharedLineupId
        self._title = State(initialValue: title)
        self._content = State(initialValue: content)
        self._existingImageUrls = State(initialValue: images)
    }

    // 카드/라인업 공유글인지 확인
    var isSharedPost: Bool {
        sharedCardId != nil || sharedLineupId != nil
    }

    // 관리자 전용 카테고리 필터링 (공지 제외)
    var availableCategories: [Category] {
        let isAdmin = communityService.isAdmin
        let filtered = communityService.categories.filter { $0.id != "notice" && (!$0.isAdminOnly || isAdmin) }
        return filtered
    }

    var totalImageCount: Int {
        existingImageUrls.count + newImages.count
    }

    var isPostValid: Bool {
        !title.isEmpty && !content.isEmpty && (
            title != initialTitle ||
            content != initialContent ||
            !newImages.isEmpty ||
            !deletedImageUrls.isEmpty ||
            (selectedCategory != nil && selectedCategory!.id != initialCategoryId)
        )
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
                        Text("[\(selectedCategory?.name ?? "카테고리 로딩중...")]")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(isSharedPost ? .gray : .black)

                        if !isSharedPost {
                            Image(systemName: "chevron.down")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(.gray)
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(Color(white: 0.95))
                    .cornerRadius(6)
                }
                .disabled(isSharedPost)  // 카드/라인업 공유 글은 카테고리 변경 불가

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

            // Content Input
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

            // Photo Toolbar (only when content is focused)
            if isContentFocused {
                HStack(spacing: 12) {
                    Button(action: {
                        showImagePicker = true
                    }) {
                        HStack(spacing: 6) {
                            Image(systemName: "photo")
                                .font(.system(size: 18))
                                .foregroundColor(.black)

                            Text(totalImageCount == 0 ? "사진" : "\(totalImageCount)")
                                .font(.system(size: 14))
                                .foregroundColor(totalImageCount == 0 ? .black : .gray)
                        }
                    }
                    .disabled(totalImageCount >= 5)

                    if totalImageCount > 0 {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 6) {
                                // 기존 이미지 (URL)
                                ForEach(Array(existingImageUrls.enumerated()), id: \.offset) { index, imageUrl in
                                    ZStack(alignment: .topTrailing) {
                                        AsyncImage(url: URL(string: imageUrl)) { image in
                                            image
                                                .resizable()
                                                .aspectRatio(contentMode: .fill)
                                        } placeholder: {
                                            Color.gray
                                        }
                                        .frame(width: 32, height: 32)
                                        .cornerRadius(4)
                                        .clipped()

                                        Button(action: {
                                            existingImageUrls.remove(at: index)
                                            deletedImageUrls.append(imageUrl)
                                        }) {
                                            Image(systemName: "xmark.circle.fill")
                                                .font(.system(size: 14))
                                                .foregroundColor(.white)
                                                .background(Circle().fill(Color.black.opacity(0.6)))
                                        }
                                        .offset(x: 4, y: -4)
                                    }
                                }

                                // 새 이미지 (UIImage)
                                ForEach(Array(newImages.enumerated()), id: \.offset) { index, image in
                                    ZStack(alignment: .topTrailing) {
                                        Image(uiImage: image)
                                            .resizable()
                                            .aspectRatio(contentMode: .fill)
                                            .frame(width: 32, height: 32)
                                            .cornerRadius(4)
                                            .clipped()

                                        Button(action: {
                                            newImages.remove(at: index)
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
        .navigationTitle("글 수정")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                if isSubmitting {
                    ProgressView()
                        .tint(.blue)
                } else {
                    Button("수정") {
                        hideKeyboard()
                        submitEdit()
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
            EditImagePicker(selectedImages: $newImages, maxCount: 5 - totalImageCount)
        }
        .confirmationDialog("카테고리 선택", isPresented: $showCategoryPicker, titleVisibility: .visible) {
            ForEach(availableCategories) { category in
                Button(category.name) {
                    selectedCategory = category
                }
            }
            Button("취소", role: .cancel) {}
        }
        .onAppear {
            // 카테고리 로드 후 현재 카테고리 설정
            Task {
                await communityService.fetchCategories()

                // ✅ 카테고리 로드 완료 후 selectedCategory 설정
                if let currentCategory = communityService.categories.first(where: { $0.id == initialCategoryId }) {
                    selectedCategory = currentCategory
                    print("✅ [EditPost] Initial category set: \(currentCategory.name) (id=\(currentCategory.id))")
                }
            }
        }
        .onChange(of: communityService.categories) { _, _ in
            // 카테고리가 로드되면 현재 카테고리를 selectedCategory로 설정
            if selectedCategory == nil {
                if let currentCategory = communityService.categories.first(where: { $0.id == initialCategoryId }) {
                    selectedCategory = currentCategory
                }
            }
        }
    }

    private func submitEdit() {
        guard !isSubmitting else { return }

        Task {
            isSubmitting = true

            let categoryToSend = selectedCategory?.id != initialCategoryId ? selectedCategory?.id : nil
            print("📝 [EditPost] selectedCategory.id=\(selectedCategory?.id ?? "nil"), initialCategoryId=\(initialCategoryId)")
            print("📝 [EditPost] categoryToSend=\(categoryToSend ?? "nil")")

            let success = await communityService.updatePost(
                postId: postId,
                title: title,
                content: content,
                category: categoryToSend,
                newImages: newImages,
                deletedImageUrls: deletedImageUrls
            )

            await MainActor.run {
                isSubmitting = false

                if success {
                    // 햅틱 피드백
                    let generator = UINotificationFeedbackGenerator()
                    generator.notificationOccurred(.success)

                    dismiss()
                } else {
                    print("❌ 게시글 수정 실패: \(communityService.errorMessage ?? "Unknown error")")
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

// Edit Image Picker
struct EditImagePicker: UIViewControllerRepresentable {
    @Binding var selectedImages: [UIImage]
    let maxCount: Int
    @Environment(\.dismiss) var dismiss

    func makeUIViewController(context: Context) -> PHPickerViewController {
        var config = PHPickerConfiguration()
        config.filter = .images
        config.selectionLimit = maxCount

        let picker = PHPickerViewController(configuration: config)
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: PHPickerViewController, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    class Coordinator: NSObject, PHPickerViewControllerDelegate {
        let parent: EditImagePicker

        init(_ parent: EditImagePicker) {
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
