//
//  ReminderSetting.swift
//  jue
//
//  提醒设置领域模型(V1.1 开发文档 §5.1.5)
//  支持四种提醒类型:静坐提醒/日常觉察提醒/日记提醒/自定义提醒
//  时区规则:默认跟随设备当前时区;用户改变时区后重新检查提醒
//

import Foundation

enum ReminderType: Int, Codable, Sendable, CaseIterable {
    case meditation = 1      // 静坐提醒
    case dailyAwareness = 2  // 日常觉察提醒
    case journal = 3       // 日记提醒
    case custom = 4        // 自定义提醒

    var displayName: String {
        switch self {
        case .meditation: return "静坐提醒"
        case .dailyAwareness: return "日常觉察提醒"
        case .journal: return "日记提醒"
        case .custom: return "自定义提醒"
        }
    }
}

enum TimezoneMode: String, Codable, Sendable {
    case deviceLocal  // 跟随设备当前时区
    case fixed       // 固定时区(未来扩展)

    var displayName: String {
        switch self {
        case .deviceLocal: return "跟随设备时区"
        case .fixed: return "固定时区"
        }
    }
}

struct ReminderSetting: Identifiable, Codable, Sendable, Hashable {
    let id: UUID
    var reminderType: ReminderType
    var title: String           // 通知标题(不包含私人内容)
    var hour: Int                // 0-23
    var minute: Int             // 0-59
    var weekdays: [Int]?        // 1=周一...7=周日;nil 表示每天
    var isEnabled: Bool
    var timezoneMode: TimezoneMode
    let createdAt: Date
    var updatedAt: Date

    init(
        id: UUID = UUID(),
        reminderType: ReminderType,
        title: String,
        hour: Int,
        minute: Int,
        weekdays: [Int]? = nil,
        isEnabled: Bool = true,
        timezoneMode: TimezoneMode = .deviceLocal,
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.reminderType = reminderType
        self.title = title
        self.hour = hour
        self.minute = minute
        self.weekdays = weekdays
        self.isEnabled = isEnabled
        self.timezoneMode = timezoneMode
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    /// 通知标识(稳定 identifier: jue.reminder.<reminderUUID>)
    var notificationIdentifier: String {
        "jue.reminder.\(id.uuidString)"
    }
}
