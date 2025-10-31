import Foundation
import UIKit
import SwiftUI

class ProfileImageService: ObservableObject {
    static let shared = ProfileImageService()

    @Published var isUploading = false
    @Published var isDeleting = false
    @Published var uploadError: String?

    private init() {}

    // MARK: - Upload Profile Image

    /// 프로필 이미지 업로드
    func uploadProfileImage(_ image: UIImage) async -> Result<String, Error> {
        await MainActor.run {
            self.isUploading = true
            self.uploadError = nil
        }

        defer {
            Task { @MainActor in
                self.isUploading = false
            }
        }

        guard let token = KeychainManager.shared.getAccessToken() else {
            let error = NSError(domain: "ProfileImageService", code: 401, userInfo: [NSLocalizedDescriptionKey: "인증 토큰이 없습니다"])
            return .failure(error)
        }

        guard let url = APIConfig.Endpoint.uploadProfileImage.url else {
            let error = NSError(domain: "ProfileImageService", code: 400, userInfo: [NSLocalizedDescriptionKey: "잘못된 URL입니다"])
            return .failure(error)
        }

        // 이미지를 JPEG로 변환 (품질 0.8)
        guard let imageData = image.jpegData(compressionQuality: 0.8) else {
            let error = NSError(domain: "ProfileImageService", code: 400, userInfo: [NSLocalizedDescriptionKey: "이미지 변환에 실패했습니다"])
            return .failure(error)
        }

        // 5MB 체크
        let maxSize = 5 * 1024 * 1024
        if imageData.count > maxSize {
            let error = NSError(domain: "ProfileImageService", code: 413, userInfo: [NSLocalizedDescriptionKey: "이미지 크기가 5MB를 초과합니다"])
            await MainActor.run {
                self.uploadError = "이미지 크기가 5MB를 초과합니다"
            }
            return .failure(error)
        }

        // Multipart form data 생성
        let boundary = UUID().uuidString
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")

        var body = Data()

        // 이미지 데이터 추가
        body.append("--\(boundary)\r\n".data(using: .utf8)!)
        body.append("Content-Disposition: form-data; name=\"image\"; filename=\"profile.jpg\"\r\n".data(using: .utf8)!)
        body.append("Content-Type: image/jpeg\r\n\r\n".data(using: .utf8)!)
        body.append(imageData)
        body.append("\r\n".data(using: .utf8)!)
        body.append("--\(boundary)--\r\n".data(using: .utf8)!)

        request.httpBody = body

        do {
            let (data, response) = try await URLSession.shared.data(for: request)

            guard let httpResponse = response as? HTTPURLResponse else {
                let error = NSError(domain: "ProfileImageService", code: 500, userInfo: [NSLocalizedDescriptionKey: "잘못된 응답입니다"])
                return .failure(error)
            }

            guard (200...299).contains(httpResponse.statusCode) else {
                if let errorResponse = try? JSONDecoder().decode(ErrorResponse.self, from: data) {
                    let error = NSError(domain: "ProfileImageService", code: httpResponse.statusCode, userInfo: [NSLocalizedDescriptionKey: errorResponse.error])
                    await MainActor.run {
                        self.uploadError = errorResponse.error
                    }
                    return .failure(error)
                }
                let error = NSError(domain: "ProfileImageService", code: httpResponse.statusCode, userInfo: [NSLocalizedDescriptionKey: "업로드에 실패했습니다"])
                return .failure(error)
            }

            // 성공 응답 파싱
            let uploadResponse = try JSONDecoder().decode(UploadResponse.self, from: data)

            // GoogleSignInManager의 userProfile 업데이트
            await MainActor.run {
                if var profile = GoogleSignInManager.shared.userProfile {
                    GoogleSignInManager.shared.userProfile = GoogleSignInManager.UserProfile(
                        userId: profile.userId,
                        email: profile.email,
                        name: profile.name,
                        profileImageURL: uploadResponse.profileImage,
                        nickname: profile.nickname,
                        hasNickname: profile.hasNickname,
                        hasCustomProfileImage: true,
                        googleId: profile.googleId,
                        isSuspended: profile.isSuspended,
                        suspendReason: profile.suspendReason,
                        hasAcceptedTerms: profile.hasAcceptedTerms
                    )
                }
            }

            return .success(uploadResponse.profileImage)

        } catch {
            print("❌ [ProfileImage] 업로드 에러: \(error)")
            await MainActor.run {
                self.uploadError = error.localizedDescription
            }
            return .failure(error)
        }
    }

    // MARK: - Delete Profile Image

    /// 프로필 이미지 삭제 (Google 프로필로 복원)
    func deleteProfileImage() async -> Result<String, Error> {
        await MainActor.run {
            self.isDeleting = true
            self.uploadError = nil
        }

        defer {
            Task { @MainActor in
                self.isDeleting = false
            }
        }

        guard let token = KeychainManager.shared.getAccessToken() else {
            let error = NSError(domain: "ProfileImageService", code: 401, userInfo: [NSLocalizedDescriptionKey: "인증 토큰이 없습니다"])
            return .failure(error)
        }

        guard let url = APIConfig.Endpoint.deleteProfileImage.url else {
            let error = NSError(domain: "ProfileImageService", code: 400, userInfo: [NSLocalizedDescriptionKey: "잘못된 URL입니다"])
            return .failure(error)
        }

        var request = URLRequest(url: url)
        request.httpMethod = "DELETE"
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")

        do {
            let (data, response) = try await URLSession.shared.data(for: request)

            guard let httpResponse = response as? HTTPURLResponse else {
                let error = NSError(domain: "ProfileImageService", code: 500, userInfo: [NSLocalizedDescriptionKey: "잘못된 응답입니다"])
                return .failure(error)
            }

            guard (200...299).contains(httpResponse.statusCode) else {
                if let errorResponse = try? JSONDecoder().decode(ErrorResponse.self, from: data) {
                    let error = NSError(domain: "ProfileImageService", code: httpResponse.statusCode, userInfo: [NSLocalizedDescriptionKey: errorResponse.error])
                    await MainActor.run {
                        self.uploadError = errorResponse.error
                    }
                    return .failure(error)
                }
                let error = NSError(domain: "ProfileImageService", code: httpResponse.statusCode, userInfo: [NSLocalizedDescriptionKey: "삭제에 실패했습니다"])
                return .failure(error)
            }

            // 성공 응답 파싱
            let deleteResponse = try JSONDecoder().decode(DeleteResponse.self, from: data)

            // GoogleSignInManager의 userProfile 업데이트
            await MainActor.run {
                if var profile = GoogleSignInManager.shared.userProfile {
                    GoogleSignInManager.shared.userProfile = GoogleSignInManager.UserProfile(
                        userId: profile.userId,
                        email: profile.email,
                        name: profile.name,
                        profileImageURL: deleteResponse.profileImage,
                        nickname: profile.nickname,
                        hasNickname: profile.hasNickname,
                        hasCustomProfileImage: false,
                        googleId: profile.googleId,
                        isSuspended: profile.isSuspended,
                        suspendReason: profile.suspendReason,
                        hasAcceptedTerms: profile.hasAcceptedTerms
                    )
                }
            }

            return .success(deleteResponse.profileImage)

        } catch {
            print("❌ [ProfileImage] 삭제 에러: \(error)")
            await MainActor.run {
                self.uploadError = error.localizedDescription
            }
            return .failure(error)
        }
    }
}

// MARK: - Response Models

struct UploadResponse: Codable {
    let success: Bool
    let profileImage: String
}

struct DeleteResponse: Codable {
    let success: Bool
    let profileImage: String
}

struct ErrorResponse: Codable {
    let success: Bool
    let error: String
}
