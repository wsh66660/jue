//
//  AwarenessEvent.swift
//  jue
//
//  觉察事件领域模型(详细开发文档 §5、PRD §4)
//

import Foundation

/// 觉察模式:1 静坐、2 日常(PRD §4.3 两种模式隔离)
enum AwarenessMode: Int, Codable, Sendable, CaseIterable, Hashable {
    case meditation = 1
    case daily = 2

    var displayName: String {
        switch self {
        case .meditation: return "静坐"
        case .daily: return "日常"
        }
    }
}

/// 回归状态:0 未填写、1 已回归、2 尚未回归
enum ReturnStatus: Int, Codable, Sendable, CaseIterable, Hashable {
    case notSpecified = 0
    case returned = 1
    case notReturned = 2

    var displayName: String {
        switch self {
        case .notSpecified: return "未填写"
        case .returned: return "已回归"
        case .notReturned: return "尚未回归"
        }
    }

    /// 是否已填写回归状态(回归完成率分母只包含已填写的记录)
    var isEvaluated: Bool { self != .notSpecified }
}

/// 觉察迟缓程度(主观选择,不换算精确秒数,PRD §4.5)
enum AwarenessDelayLevel: Int, Codable, Sendable, CaseIterable, Hashable {
    case notSpecified = 0
    case soon = 1        // 很快发现
    case later = 2       // 过了一会儿才发现
    case prolonged = 3   // 陷入思绪较久后才发现

    var displayName: String {
        switch self {
        case .notSpecified: return "不填写"
        case .soon: return "很快发现"
        case .later: return "过了一会儿"
        case .prolonged: return "陷入较久"
        }
    }
}

/// 一次觉察事件:用户主动意识到偏离注意对象并记录的行为。
/// 记录的是觉察行为,不是大脑真实产生的念头总数(PRD §4.1)。
struct AwarenessEvent: Identifiable, Codable, Sendable, Hashable {
    let id: UUID
    /// 静坐场次 ID;静坐模式必填,日常模式必须为空
    var sessionID: UUID?
    let mode: AwarenessMode
    var eventTime: Date
    var categoryID: UUID?
    var contextID: UUID?
    var delayLevel: AwarenessDelayLevel
    var returnStatus: ReturnStatus
    var returnTime: Date?
    var note: String?
    let createdAt: Date
    var updatedAt: Date
    /// 软删除时间;非空记录不进入统计
    var deletedAt: Date?

    init(
        id: UUID = UUID(),
        sessionID: UUID? = nil,
        mode: AwarenessMode,
        eventTime: Date,
        categoryID: UUID? = nil,
        contextID: UUID? = nil,
        delayLevel: AwarenessDelayLevel = .notSpecified,
        returnStatus: ReturnStatus = .notSpecified,
        returnTime: Date? = nil,
        note: String? = nil,
        createdAt: Date = Date(),
        updatedAt: Date = Date(),
        deletedAt: Date? = nil
    ) {
        self.id = id
        self.sessionID = sessionID
        self.mode = mode
        self.eventTime = eventTime
        self.categoryID = categoryID
        self.contextID = contextID
        self.delayLevel = delayLevel
        self.returnStatus = returnStatus
        self.returnTime = returnTime
        self.note = note
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.deletedAt = deletedAt
    }
}
