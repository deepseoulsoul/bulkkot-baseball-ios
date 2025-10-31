//
//  PartnershipEventView.swift
//  b2w
//
//  배민 × 불꽃야구 솔드아웃 챌린지
//

import SwiftUI
import UIKit

struct PartnershipEventView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var showAlert = false
    @State private var alertMessage = ""
    @State private var animateGauge = false

    // 실시간 참여 데이터 (서버에서 받아올 데이터)
    @State private var currentOrders = 847
    let targetOrders = 1000

    var progressPercentage: Double {
        min(Double(currentOrders) / Double(targetOrders), 1.0)
    }

    var isAlmostComplete: Bool {
        progressPercentage >= 0.9
    }

    var body: some View {
        ZStack(alignment: .topTrailing) {
            // 배경: 흰색
            Color.white.ignoresSafeArea()

            ScrollView {
                VStack(spacing: 0) {
                    // Header Banner
                    Image("event01")
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(maxWidth: .infinity)
                        .clipped()

                    VStack(spacing: 32) {
                        // Title Section
                        VStack(spacing: 12) {
                            HStack(spacing: 8) {
                                Text("⚾️ 솔드아웃 챌린지")
                                    .font(.system(size: 28, weight: .heavy))
                                    .foregroundColor(.black)

                                if isAlmostComplete {
                                    Text("🔥")
                                        .font(.system(size: 24))
                                        .scaleEffect(animateGauge ? 1.2 : 1.0)
                                        .animation(.easeInOut(duration: 0.6).repeatForever(autoreverses: true), value: animateGauge)
                                }
                            }

                            Text("불꽃야구와 함께하는 실시간 배달 챌린지")
                                .font(.system(size: 16, weight: .medium))
                                .foregroundColor(.gray)
                        }
                        .padding(.top, 32)
                        .padding(.horizontal, 20)

                        // 실시간 참여 게이지
                        VStack(spacing: 20) {
                            // 게이지 헤더
                            VStack(spacing: 8) {
                                Text("실시간 참여 현황")
                                    .font(.system(size: 18, weight: .bold))
                                    .foregroundColor(.black)

                                HStack(spacing: 4) {
                                    Text("지금")
                                        .font(.system(size: 15, weight: .semibold))
                                        .foregroundColor(.baeminMint)

                                    Text("\(currentOrders)명")
                                        .font(.system(size: 24, weight: .black))
                                        .foregroundColor(.baeminMint)

                                    Text("이 함께하고 있어요!")
                                        .font(.system(size: 15, weight: .semibold))
                                        .foregroundColor(.black)
                                }
                            }

                            // 게이지 바
                            VStack(spacing: 12) {
                                ZStack(alignment: .leading) {
                                    // 배경
                                    RoundedRectangle(cornerRadius: 14)
                                        .fill(Color.gray.opacity(0.1))
                                        .frame(height: 28)

                                    // 프로그레스
                                    RoundedRectangle(cornerRadius: 14)
                                        .fill(
                                            LinearGradient(
                                                colors: [Color.baeminMint, Color.baeminMint.opacity(0.7)],
                                                startPoint: .leading,
                                                endPoint: .trailing
                                            )
                                        )
                                        .frame(width: (UIScreen.main.bounds.width - 40) * progressPercentage, height: 28)
                                        .overlay(
                                            HStack {
                                                Spacer()

                                                if progressPercentage > 0.15 {
                                                    Text("\(Int(progressPercentage * 100))%")
                                                        .font(.system(size: 14, weight: .black))
                                                        .foregroundColor(.white)
                                                        .padding(.trailing, 12)
                                                }
                                            }
                                        )
                                }
                                .frame(maxWidth: .infinity)

                                // 게이지 레이블
                                HStack {
                                    Text("현재 \(currentOrders)명")
                                        .font(.system(size: 14, weight: .semibold))
                                        .foregroundColor(.baeminMint)

                                    Spacer()

                                    Text("목표 \(targetOrders)명")
                                        .font(.system(size: 14, weight: .medium))
                                        .foregroundColor(.gray)
                                }
                            }
                        }
                        .padding(.horizontal, 20)
                        .padding(.vertical, 24)
                        .background(
                            RoundedRectangle(cornerRadius: 16)
                                .fill(Color.baeminMint.opacity(0.05))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 16)
                                .stroke(Color.baeminMint.opacity(0.3), lineWidth: 2)
                        )
                        .padding(.horizontal, 20)

                        // 챌린지 설명
                        VStack(spacing: 20) {
                            VStack(alignment: .leading, spacing: 16) {
                                HStack(spacing: 8) {
                                    Image(systemName: "star.circle.fill")
                                        .font(.system(size: 20))
                                        .foregroundColor(.baeminMint)

                                    Text("챌린지 미션")
                                        .font(.system(size: 20, weight: .bold))
                                        .foregroundColor(.black)
                                }

                                VStack(alignment: .leading, spacing: 12) {
                                    ChallengeMissionRow(
                                        emoji: "⚾️",
                                        title: "야구 시청 중",
                                        description: "불꽃야구 경기를 보면서"
                                    )

                                    ChallengeMissionRow(
                                        emoji: "🍗",
                                        title: "배민으로 주문",
                                        description: "치킨, 피자 등 야구 안주 주문"
                                    )

                                    ChallengeMissionRow(
                                        emoji: "💯",
                                        title: "1000명 달성",
                                        description: "함께 솔드아웃 시키기!"
                                    )
                                }
                                .padding(.leading, 8)
                            }
                        }
                        .padding(.horizontal, 20)

                        Divider()
                            .padding(.horizontal, 20)

                        // 혜택 안내
                        VStack(alignment: .leading, spacing: 16) {
                            HStack(spacing: 8) {
                                Image(systemName: "gift.fill")
                                    .font(.system(size: 20))
                                    .foregroundColor(.baeminMint)

                                Text("챌린지 보상")
                                    .font(.system(size: 20, weight: .bold))
                                    .foregroundColor(.black)
                            }

                            VStack(spacing: 12) {
                                RewardCard(
                                    icon: "🎁",
                                    title: "1,000명 달성 시",
                                    reward: "전원 2,000원 쿠폰",
                                    highlight: true
                                )

                                RewardCard(
                                    icon: "🏆",
                                    title: "추가 리워드",
                                    reward: "랜덤 10명 1만원 쿠폰",
                                    highlight: false
                                )
                            }
                        }
                        .padding(.horizontal, 20)

                        Divider()
                            .padding(.horizontal, 20)

                        // 참여 방법
                        VStack(alignment: .leading, spacing: 16) {
                            HStack(spacing: 8) {
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.system(size: 20))
                                    .foregroundColor(.baeminMint)

                                Text("참여 방법")
                                    .font(.system(size: 20, weight: .bold))
                                    .foregroundColor(.black)
                            }

                            VStack(alignment: .leading, spacing: 16) {
                                ParticipationStep(
                                    number: 1,
                                    text: "아래 '배민 앱에서 주문하기' 버튼 클릭"
                                )

                                ParticipationStep(
                                    number: 2,
                                    text: "배달의민족 앱에서 야구 안주 주문"
                                )

                                ParticipationStep(
                                    number: 3,
                                    text: "자동 참여 완료! 목표 달성 시 쿠폰 자동 지급"
                                )
                            }
                        }
                        .padding(.horizontal, 20)

                        Divider()
                            .padding(.horizontal, 20)

                        // 유의사항
                        VStack(alignment: .leading, spacing: 12) {
                            Text("유의사항")
                                .font(.system(size: 16, weight: .bold))
                                .foregroundColor(.black)

                            VStack(alignment: .leading, spacing: 8) {
                                NoticeRow(text: "쿠폰은 1,000명 달성 시에만 지급됩니다")
                                NoticeRow(text: "주문 취소 시 참여 인원에서 제외됩니다")
                                NoticeRow(text: "1인 1회 참여 가능 (중복 주문 인정 안 됨)")
                                NoticeRow(text: "쿠폰은 배민 앱 내 지급 (영업일 기준 3일 이내)")
                            }
                        }
                        .padding(.horizontal, 20)

                        // Bottom spacing
                        Spacer()
                            .frame(height: 120)
                    }
                }
            }

            // Close Button (X)
            Button(action: {
                dismiss()
            }) {
                Image(systemName: "xmark")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(.black)
                    .padding(8)
            }
            .padding(.top, 8)
            .padding(.trailing, 8)
        }
        .overlay(alignment: .bottom) {
            // CTA Button
            Button(action: {
                openBaeminApp()
            }) {
                HStack(spacing: 12) {
                    Image(systemName: "bicycle")
                        .font(.system(size: 22, weight: .bold))

                    Text("배민 앱에서 주문하기")
                        .font(.system(size: 18, weight: .bold))

                    Image(systemName: "arrow.right")
                        .font(.system(size: 16, weight: .bold))
                }
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 18)
                .background(Color.baeminMint)
                .cornerRadius(16)
                .shadow(color: Color.baeminMint.opacity(0.4), radius: 12, y: 4)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 90)  // Tab bar height + safe area
            .background(
                LinearGradient(
                    colors: [Color.white.opacity(0), Color.white, Color.white],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: 160)
                .allowsHitTesting(false)
            )
        }
        .alert("알림", isPresented: $showAlert) {
            Button("확인", role: .cancel) {}
        } message: {
            Text(alertMessage)
        }
        .navigationBarHidden(true)
        .background(
            SwipeBackGesture()
        )
        .onAppear {
            animateGauge = true
        }
    }

    private func openBaeminApp() {
        // 링크아웃 기능 제거됨
    }
}

// MARK: - Components

private struct ChallengeMissionRow: View {
    let emoji: String
    let title: String
    let description: String

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Text(emoji)
                .font(.system(size: 28))
                .frame(width: 40)

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(.black)

                Text(description)
                    .font(.system(size: 14))
                    .foregroundColor(.gray)
            }

            Spacer()
        }
    }
}

private struct RewardCard: View {
    let icon: String
    let title: String
    let reward: String
    let highlight: Bool

    var body: some View {
        HStack(spacing: 12) {
            Text(icon)
                .font(.system(size: 32))

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(highlight ? .baeminMint : .gray)

                Text(reward)
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(.black)
            }

            Spacer()

            if highlight {
                Image(systemName: "star.fill")
                    .font(.system(size: 20))
                    .foregroundColor(.yellow)
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(highlight ? Color.baeminMint.opacity(0.1) : Color.gray.opacity(0.05))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(highlight ? Color.baeminMint.opacity(0.5) : Color.clear, lineWidth: 2)
        )
    }
}

private struct ParticipationStep: View {
    let number: Int
    let text: String

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            ZStack {
                Circle()
                    .fill(Color.baeminMint)
                    .frame(width: 32, height: 32)

                Text("\(number)")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(.white)
            }

            Text(text)
                .font(.system(size: 15))
                .foregroundColor(.black)
                .padding(.top, 6)

            Spacer()
        }
    }
}

private struct NoticeRow: View {
    let text: String

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Text("•")
                .font(.system(size: 14))
                .foregroundColor(.gray)

            Text(text)
                .font(.system(size: 13))
                .foregroundColor(.gray)

            Spacer()
        }
    }
}

// MARK: - Color Extension

extension Color {
    static let baeminMint = Color(red: 42/255, green: 193/255, blue: 188/255)
}

extension UIColor {
    static let baeminMint = UIColor(red: 42/255, green: 193/255, blue: 188/255, alpha: 1.0)
}
