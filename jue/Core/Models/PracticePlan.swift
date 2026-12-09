//
//  PracticePlan.swift
//  jue
//
//  修行计划领域模型(V1.1 开发文档 §4.1.4)
//  支持五种计划类型:每日静坐/每日觉察/每日日记/综合计划/自定义
//  重复规则使用版本化 Codable 模型,星期编号统一约定(1=周一...7=周日)
//

import Foundation

enum PracticePlanType: Int, Codable, Sendable, CaseIterable {
    case meditation = 1      // 每日静坐
    case dailyAwareness = 2  // 每日觉察
    case journal = 3       // 每日日记
    case combined = 4      // 综合计划
    case custom = 5        // 自定义计划

    var displayName: String {
        switch self {
        case .meditation: return "每日静坐"
        case .dailyAwareness: return "每日觉察"
        case .journal: return "每日日记"
        case .combined: return "综合计划"
        case .custom: return "自定义计划"
        }
    }
}

enum PracticePlanStatus: String, Codable, Sendable {
    case active    // 进行中
    case paused    // 已暂停
    case ended     // 已结束

    var displayName: String {
        switch self {
        case .active: return "进行中"
        case .paused: return "已暂停"
        case .ended: return "已结束"
        }
    }
}

enum PracticeTargetUnit: Int, Codable, Sendable, CaseIterable {
    case count = 1     // 次
    case minutes = 2   // 分钟
    case hours = 3     // 小时
    case days = 4     // 天

    var displayName: String {
        switch self {
        case .count: return "次"
        case .minutes: return "分钟"
        case .hours: return "小时"
        case .days: return "天"
        }
    }
}

enum RepeatType: String, Codable, Sendable {
    case daily             // 每天
    case weekly             // 每周
    case selectedWeekdays   // 指定星期
}

struct RepeatRule: Codable, Sendable, Hashable {
    let version: Int
    let type: RepeatType
    let weekdays: [Int]  // 1=周一...7=周日;type=.daily 时为空数组

    init(version: Int = 1, type: RepeatType, weekdays: [Int] = []) {
        self.version = version
        self.type = type
        self.weekdays = weekdays
    }

    /// 判断指定日期是否应执行计划
    func shouldExecute(on date: Date, timezoneID: String) -> Bool {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: timezoneID) ?? .current
        // 星期编号转换:Calendar 的 1=周日...7=周六 → 转换为 1=周一...7=周日
        let calendarWeekday = calendar.component(.weekday, from: date)
        let ourWeekday = ((calendarWeekday + 5) % 7) + 1  // 周日(1)→7,周一(2)→1...

        switch type {
        case .daily:
            return true
        case .weekly:
            return true  // 每周默认每天(简化;未来可扩展指定周几)
        case .selectedWeekdays:
            return weekdays.contains(ourWeekday)
        }
    }
}

struct PracticePlan: Identifiable, Codable, Sendable, Hashable {
    let id: UUID
    var name: String
    var description: String?
    var type: PracticePlanType
    var targetValue: Int
    var targetUnit: PracticeTargetUnit
    var repeatRule: RepeatRule
    var startDate: String      // yyyy-MM-dd
    var endDate: String?       // yyyy-MM-dd,可空
    var status: PracticePlanStatus
    let createdAt: Date
    var updatedAt: Date
    var deletedAt: Date?

    init(
        id: UUID = UUID(),
        name: String,
        description: String? = nil,
        type: PracticePlanType,
        targetValue: Int = 1,
        targetUnit: PracticeTargetUnit = .count,
        repeatRule: RepeatRule,
        startDate: String,
        endDate: String? = nil,
        status: PracticePlanStatus = .active,
        createdAt: Date = Date(),
        updatedAt: Date = Date(),
        deletedAt: Date? = nil
    ) {
        self.id = id
        self.name = name
        self.description = description
        self.type = type
        self.targetValue = targetValue
        self.targetUnit = targetUnit
        self.repeatRule = repeatRule
        self.startDate = startDate
        self.endDate = endDate
        self.status = status
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.deletedAt = deletedAt
    }
}

struct PracticeCompletion: Identifiable, Codable, Sendable, Hashable {
    let id: UUID
    let planID: UUID
    let completionDate: String   // yyyy-MM-dd
    let timezoneID: String?
    var actualValue: Int
    var isCompleted: Bool
    var note: String?
    let createdAt: Date
    var updatedAt: Date
    var deletedAt: Date?

    init(
        id: UUID = UUID(),
        planID: UUID,
        completionDate: String,
        timezoneID: String? = nil,
        actualValue: Int = 0,
        isCompleted: Bool = false,
        note: String? = nil,
        createdAt: Date = Date(),
        updatedAt: Date = Date(),
        deletedAt: Date? = nil
    ) {
        self.id = id
        self.planID = planID
        self.completionDate = completionDate
        self.timezoneID = timezoneID
        self.actualValue = actualValue
        self.isCompleted = isCompleted
        self.note = note
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.deletedAt = deletedAt
    }
}
