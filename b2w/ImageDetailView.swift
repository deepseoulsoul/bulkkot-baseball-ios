import SwiftUI

struct ImageDetailView: View {
    let imageURL: String
    @Environment(\.dismiss) var dismiss

    @State private var scale: CGFloat = 1.0
    @State private var lastScale: CGFloat = 1.0
    @State private var offset: CGPoint = .zero
    @State private var lastOffset: CGPoint = .zero
    @GestureState private var magnifyBy: CGFloat = 1.0

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            AsyncImage(url: URL(string: imageURL)) { phase in
                switch phase {
                case .empty:
                    ProgressView()
                        .tint(.white)
                case .success(let image):
                    GeometryReader { geometry in
                        image
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(width: geometry.size.width, height: geometry.size.height)
                            .scaleEffect(scale * magnifyBy)
                            .offset(x: offset.x, y: offset.y)
                            .gesture(
                                MagnificationGesture()
                                    .updating($magnifyBy) { currentState, gestureState, _ in
                                        gestureState = currentState
                                    }
                                    .onEnded { value in
                                        let oldScale = scale
                                        scale *= value

                                        // Limit scale between 1.0 and 4.0
                                        if scale < 1.0 {
                                            withAnimation(.easeOut(duration: 0.2)) {
                                                scale = 1.0
                                                offset = .zero
                                                lastOffset = .zero
                                            }
                                        } else if scale > 4.0 {
                                            scale = 4.0
                                            // Adjust offset proportionally
                                            let ratio = 4.0 / oldScale
                                            offset = CGPoint(x: offset.x * ratio, y: offset.y * ratio)
                                            lastOffset = offset
                                        } else {
                                            // Adjust offset proportionally to maintain position
                                            let ratio = scale / oldScale
                                            offset = CGPoint(x: offset.x * ratio, y: offset.y * ratio)
                                            lastOffset = offset
                                        }
                                    }
                            )
                            .simultaneousGesture(
                                DragGesture()
                                    .onChanged { value in
                                        if scale > 1.0 {
                                            let newOffset = CGPoint(
                                                x: lastOffset.x + value.translation.width,
                                                y: lastOffset.y + value.translation.height
                                            )

                                            // Calculate bounds
                                            let imageWidth = geometry.size.width * scale
                                            let imageHeight = geometry.size.height * scale
                                            let maxX = max(0, (imageWidth - geometry.size.width) / 2)
                                            let maxY = max(0, (imageHeight - geometry.size.height) / 2)

                                            // Limit offset to image bounds
                                            offset = CGPoint(
                                                x: min(max(newOffset.x, -maxX), maxX),
                                                y: min(max(newOffset.y, -maxY), maxY)
                                            )
                                        }
                                    }
                                    .onEnded { _ in
                                        lastOffset = offset
                                    }
                            )
                            .onTapGesture(count: 2) {
                                withAnimation(.easeInOut(duration: 0.25)) {
                                    if scale > 1.0 {
                                        scale = 1.0
                                        offset = .zero
                                        lastOffset = .zero
                                    } else {
                                        scale = 2.5
                                    }
                                }
                            }
                    }
                case .failure:
                    VStack(spacing: 12) {
                        Image(systemName: "exclamationmark.triangle")
                            .font(.system(size: 40))
                            .foregroundColor(.white)
                        Text("이미지를 불러올 수 없습니다")
                            .font(.system(size: 14))
                            .foregroundColor(.white.opacity(0.7))
                    }
                @unknown default:
                    EmptyView()
                }
            }
        }
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(true)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                Button(action: {
                    dismiss()
                }) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundColor(.white)
                }
            }
        }
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbarBackground(Color.black.opacity(0.8), for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
    }
}

#Preview {
    ImageDetailView(imageURL: "https://yadug.club/cards/010101.png")
}
