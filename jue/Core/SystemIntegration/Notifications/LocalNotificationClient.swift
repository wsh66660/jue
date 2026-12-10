//
//  LocalNotificationClient.swift
//  jue
//
//  系统通知客户端协议与实现(V1.1 开发文档 §5.1.4)
//  封装 UserNotifications 系统 API;提醒配置修改后同步更新系统通知
//  通知文案不包含私人日记/念头描述/用户情绪描述
//

import Foundation
import UserNotifications

enum NotificationAuthorizationStatus: Sendable {
    case notDetermined
    case denied
    case authorized
}

protocol LocalNotificationClient: Sendable {

    func authorizationStatus() async -> NotificationAuthorizationStatus

    func requestAuthorization() async throws -> Bool

    func schedule(request: LocalReminderRequest) async throws

    func cancel(identifier: String) async

    func cancelAll() async
}

struct LocalReminderRequest: Sendable {
    let identifier: String
    let title: String
    let body: String
    let hour: Int
    let minute: Int
    let weekdays: [Int]?  // 1=周一...7=周日;nil 表示每天

    init(identifier: String, title: String, body: String = "", hour: Int, minute: Int, weekdays: [Int]? = nil) {
        self.identifier = identifier
        self.title = title
        self.body = body
        self.hour = hour
        self.minute = minute
        self.weekdays = weekdays
    }
}

final class UNLocalNotificationClient: LocalNotificationClient {

    // UNUserNotificationCenter 非 Sendable,但系统单例线程安全;每次使用时创建新引用
    private var center: UNUserNotificationCenter { UNUserNotificationCenter.current() }

    func authorizationStatus() async -> NotificationAuthorizationStatus {
        let settings = await center.notificationSettings()
        switch settings.authorizationStatus {
        case .notDetermined: return .notDetermined
        case .denied: return .denied
        case .authorized, .provisional, .ephemeral: return .authorized
        @unknown default: return .notDetermined
        }
    }

    func requestAuthorization() async throws -> Bool {
        try await center.requestAuthorization(options: [.alert, .sound, .badge])
    }

    func schedule(request: LocalReminderRequest) async throws {
        var components = DateComponents()
        components.hour = request.hour
        components.minute = request.minute

        // 星期重复(如果指定)
        if let weekdays = request.weekdays, !weekdays.isEmpty {
            // 转换星期编号:1=周一...7=周日 → Calendar 的 1=周日...7=周六
            let calendarWeekdays = weekdays.map { weekday in
                ((weekday + 5) % 7) + 1  // 周一(1)→2,周日(7)→1...
            }
            components.weekday = calendarWeekdays.first  // UNCalendarNotificationTrigger 只支持单个 weekday
            // 多星期重复需要创建多个通知(简化:V1 只支持单星期或每天)
        }

        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: true)

        let content = UNMutableNotificationContent()
        content.title = request.title
        content.body = request.body
        content.sound = .default

        let notificationRequest = UNNotificationRequest(
            identifier: request.identifier,
            content: content,
            trigger: trigger
        )

        try await center.add(notificationRequest)
    }

    func cancel(identifier: String) async {
        center.removePendingNotificationRequests(withIdentifiers: [identifier])
    }

    func cancelAll() async {
        center.removeAllPendingNotificationRequests()
    }
}
