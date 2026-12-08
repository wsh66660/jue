//
//  SystemRecords.swift
//  jue
//
//  其余业务表的数据库 Record(user_profile / practice_plan / practice_completion /
//  quote / quote_favorite / reminder_setting / app_settings / daily_summary)。
//  这些表在 V1.0 暂无领域模型与页面(修行计划/语录/提醒属 V1.1),
//  Record 仅用于 BackupService 的完整导出与导入(开发文档 §12.1)。
//  DDL 与 DatabaseMigrator 保持一致。
//

import Foundation
import GRDB

// MARK: - user_profile

struct UserProfileRecord: Codable, FetchableRecord, PersistableRecord, Sendable {
    static let databaseTableName = "user_profile"

    var id: String
    var nickname: String
    var avatarPath: String?
    var timezoneID: String
    var createdAt: Int64
    var updatedAt: Int64

    enum CodingKeys: String, CodingKey {
        case id
        case nickname
        case avatarPath = "avatar_path"
        case timezoneID = "timezone_id"
        case createdAt = "created_at"
        case updatedAt = "updated_at"
    }
}

// MARK: - practice_plan

struct PracticePlanRecord: Codable, FetchableRecord, PersistableRecord, Sendable {
    static let databaseTableName = "practice_plan"

    var id: String
    var name: String
    var description: String?
    var planType: Int
    var targetValue: Int
    var targetUnit: Int
    var repeatRule: String
    var startDate: String
    var endDate: String?
    var isEnabled: Int
    var createdAt: Int64
    var updatedAt: Int64
    var deletedAt: Int64?

    enum CodingKeys: String, CodingKey {
        case id
        case name
        case description
        case planType = "plan_type"
        case targetValue = "target_value"
        case targetUnit = "target_unit"
        case repeatRule = "repeat_rule"
        case startDate = "start_date"
        case endDate = "end_date"
        case isEnabled = "is_enabled"
        case createdAt = "created_at"
        case updatedAt = "updated_at"
        case deletedAt = "deleted_at"
    }
}

// MARK: - practice_completion

struct PracticeCompletionRecord: Codable, FetchableRecord, PersistableRecord, Sendable {
    static let databaseTableName = "practice_completion"

    var id: String
    var planID: String
    var completionDate: String
    var actualValue: Int
    var isCompleted: Int
    var note: String?
    var createdAt: Int64
    var updatedAt: Int64

    enum CodingKeys: String, CodingKey {
        case id
        case planID = "plan_id"
        case completionDate = "completion_date"
        case actualValue = "actual_value"
        case isCompleted = "is_completed"
        case note
        case createdAt = "created_at"
        case updatedAt = "updated_at"
    }
}

// MARK: - quote

struct QuoteRecord: Codable, FetchableRecord, PersistableRecord, Sendable {
    static let databaseTableName = "quote"

    var id: String
    var content: String
    var author: String?
    var source: String?
    var explanation: String?
    var category: String?
    var sortOrder: Int
    var createdAt: Int64

    enum CodingKeys: String, CodingKey {
        case id
        case content
        case author
        case source
        case explanation
        case category
        case sortOrder = "sort_order"
        case createdAt = "created_at"
    }
}

// MARK: - quote_favorite

struct QuoteFavoriteRecord: Codable, FetchableRecord, PersistableRecord, Sendable {
    static let databaseTableName = "quote_favorite"

    var id: String
    var quoteID: String
    var createdAt: Int64

    enum CodingKeys: String, CodingKey {
        case id
        case quoteID = "quote_id"
        case createdAt = "created_at"
    }
}

// MARK: - reminder_setting

struct ReminderSettingRecord: Codable, FetchableRecord, PersistableRecord, Sendable {
    static let databaseTableName = "reminder_setting"

    var id: String
    var reminderType: Int
    var title: String
    var hour: Int
    var minute: Int
    var weekdays: String?
    var isEnabled: Int
    var createdAt: Int64
    var updatedAt: Int64

    enum CodingKeys: String, CodingKey {
        case id
        case reminderType = "reminder_type"
        case title
        case hour
        case minute
        case weekdays
        case isEnabled = "is_enabled"
        case createdAt = "created_at"
        case updatedAt = "updated_at"
    }
}

// MARK: - app_settings

struct AppSettingRecord: Codable, FetchableRecord, PersistableRecord, Sendable {
    static let databaseTableName = "app_settings"

    var key: String
    var value: String
    var updatedAt: Int64

    enum CodingKeys: String, CodingKey {
        case key
        case value
        case updatedAt = "updated_at"
    }
}

// MARK: - daily_summary

/// 派生数据缓存表 Record。仅用于覆盖恢复时清空缓存;
/// 备份导出不包含本表(可从原始数据重算,开发文档 §3.16)
struct DailySummaryRecord: Codable, FetchableRecord, PersistableRecord, Sendable {
    static let databaseTableName = "daily_summary"

    var id: String
    var localDate: String
    var timezoneID: String
    var dailyCount: Int
    var meditationCount: Int
    var dailyAwarenessCount: Int
    var meditationDuration: Int
    var meditationSessions: Int
    var updatedAt: Int64

    enum CodingKeys: String, CodingKey {
        case id
        case localDate = "local_date"
        case timezoneID = "timezone_id"
        case dailyCount = "daily_count"
        case meditationCount = "meditation_count"
        case dailyAwarenessCount = "daily_awareness_count"
        case meditationDuration = "meditation_duration"
        case meditationSessions = "meditation_sessions"
        case updatedAt = "updated_at"
    }
}
