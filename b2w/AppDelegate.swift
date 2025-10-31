import UIKit
import FirebaseCore
import FirebaseMessaging
import UserNotifications

class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate, MessagingDelegate {

    static var orientationLock = UIInterfaceOrientationMask.portrait

    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey : Any]? = nil) -> Bool {

        // Firebase 초기화
        FirebaseApp.configure()

        // 푸시 알림 설정
        UNUserNotificationCenter.current().delegate = self
        Messaging.messaging().delegate = self

        // 푸시 알림 권한 요청
        requestNotificationPermission(application: application)

        return true
    }

    // MARK: - Notification Permission

    private func requestNotificationPermission(application: UIApplication) {
        let authOptions: UNAuthorizationOptions = [.alert, .badge, .sound]
        UNUserNotificationCenter.current().requestAuthorization(
            options: authOptions,
            completionHandler: { granted, error in
                if granted {
                    DispatchQueue.main.async {
                        application.registerForRemoteNotifications()
                    }
                }
            }
        )
    }

    // MARK: - APNs Registration

    func application(_ application: UIApplication,
                     didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
        // Firebase Messaging에 APNs 토큰 전달
        Messaging.messaging().apnsToken = deviceToken
    }

    func application(_ application: UIApplication,
                     didFailToRegisterForRemoteNotificationsWithError error: Error) {
        // APNs 등록 실패
    }

    // MARK: - FCM Token

    func messaging(_ messaging: Messaging, didReceiveRegistrationToken fcmToken: String?) {
        guard let token = fcmToken else {
            return
        }

        // FCM 토큰을 서버에 등록
        Task {
            await NotificationService.shared.registerFCMToken(token)
        }
    }

    // MARK: - Notification Handling (Foreground)

    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        // 포그라운드에서도 알림 표시
        completionHandler([[.banner, .badge, .sound]])

        // 알림 목록 실시간 업데이트
        NotificationCenter.default.post(name: .refreshNotifications, object: nil)

        // 읽지 않은 알림 개수 업데이트
        Task {
            await NotificationService.shared.fetchUnreadCount()
        }
    }

    // MARK: - Notification Handling (Tap)

    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                didReceive response: UNNotificationResponse,
                                withCompletionHandler completionHandler: @escaping () -> Void) {
        let userInfo = response.notification.request.content.userInfo

        // Deep Link 처리
        if let typeString = userInfo["type"] as? String,
           let type = NotificationType(rawValue: typeString) {
            NotificationService.shared.handleNotification(type: type, userInfo: userInfo)
        }

        completionHandler()
    }

    // MARK: - Orientation Lock

    func application(_ application: UIApplication, supportedInterfaceOrientationsFor window: UIWindow?) -> UIInterfaceOrientationMask {
        return AppDelegate.orientationLock
    }
}
