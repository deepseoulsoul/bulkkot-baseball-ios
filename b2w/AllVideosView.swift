import SwiftUI

struct AllVideosView: View {
    @ObservedObject var videoManager: VideoDataManager
    @Binding var selectedVideo: VideoItem?
    @Environment(\.presentationMode) var presentationMode

    var body: some View {
        ZStack(alignment: .leading) {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    VideoGridSection(videos: videoManager.allVideos, selectedVideo: $selectedVideo)
                }
                .padding(.top, 16)
                .padding(.bottom, 100)
            }
            .background(Color(hex: "f8f8f8"))

            // 왼쪽 가장자리 제스처 영역
            SwipeBackArea {
                presentationMode.wrappedValue.dismiss()
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(true)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                Button(action: {
                    presentationMode.wrappedValue.dismiss()
                }) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundColor(.black)
                }
            }

            ToolbarItem(placement: .principal) {
                Text("전체 영상")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(.black)
            }
        }
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbarBackground(
            Color.white.opacity(0.7),
            for: .navigationBar
        )
        .toolbarColorScheme(.light, for: .navigationBar)
    }
}

// 왼쪽 가장자리 스와이프 제스처 영역
struct SwipeBackArea: View {
    let onSwipeBack: () -> Void
    @State private var dragAmount: CGFloat = 0

    var body: some View {
        HStack {
            Rectangle()
                .fill(Color.clear)
                .frame(width: 30)
                .contentShape(Rectangle())
                .gesture(
                    DragGesture()
                        .onChanged { value in
                            // 오른쪽 방향 드래그만
                            if value.translation.width > 0 {
                                dragAmount = value.translation.width
                            }
                        }
                        .onEnded { value in
                            if value.translation.width > 80 {
                                onSwipeBack()
                            }
                            dragAmount = 0
                        }
                )

            Spacer()
        }
    }
}
