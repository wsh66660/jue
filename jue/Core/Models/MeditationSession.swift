//
//  MeditationSession.swift
//  jue
//
//  静坐场次领域模型(详细开发文档 §5、§6.3)
//

import Foundation

/// 静坐场次状态
enum MeditationStatus: Int, Codable, Sendable, CaseIterable, Hashable {
    case running = 0      // 进行中
    case paused = 1       // 暂停中
    case completed = 2      // 已完成
    case endedEarly = 3    // 提前结束
    case interrupted = 4   // 异常中断

    /// 是否仍在进行中(含暂停),用于"同一时间只能有一场未结束静坐"约束
    var isActive: Bool { self == .running || self == .paused }
}

/// 静坐练习类型
enum MeditationSessionType: Int, Codable, Sendable, CaseIterable, Hashable {
    case free = 1        // 自由静坐
    case breathing = 2   // 调息
    case focusOne = 3    // 守一
    case calm = 4       // 静心
    case custom = 5     // 自定义

    var displayName: String {
        switch self {
        case .free: return "自由静坐"
        case .breathing: return "调息"
        case .focusOne: return "守一"
        case .calm: return "静心"
        case .custom: return "自定义"
        }
    }
}

/// 暂停区间;resumeTime 为空表示尚未恢复
struct PauseInterval: Sendable, Hashable {
    let pauseTime: Date
    let resumeTime: Date?
}

/// 静坐场次。
/// actualDuration 是最终确认的有效时长缓存,不是计时唯一依据;
/// 有效时长必须能通过开始时间和暂停区间重新计算(开发文档 §3.5)。
struct MeditationSession: Identifiable, Codable, Sendable, Hashable {
    let id: UUID
    let startTime: Date
    var endTime: Date?
    /// 目标时长(秒)
    let targetDuration: Int
    /// 实际有效时长(秒,排除暂停)
    var actualDuration: Int
    var status: MeditationStatus
    var sessionType: MeditationSessionType
    /// 主观安定程度 1...5
    var selfRating: Int?
    var note: String?
    /// 后台/中断恢复检查点
    var lastCheckpointAt: Date?
    let createdAt: Date
    var updatedAt: Date
    var deletedAt: Date?

    init(
        id: UUID = UUID(),
        startTime: Date,
        endTime: Date? = nil,
        targetDuration: Int,
        actualDuration: Int = 0,
        status: MeditationStatus = .running,
        sessionType: MeditationSessionType = .free,
        selfRating: Int? = nil,
        note: String? = nil,
        lastCheckpointAt: Date? = nil,
        createdAt: Date = Date(),
        updatedAt: Date = Date(),
        deletedAt: Date? = nil
    ) {
        self.id = id
        self.startTime = startTime
        self.endTime = endTime
        self.targetDuration = targetDuration
        self.actualDuration = actualDuration
        self.status = status
        self.sessionType = sessionType
        self.selfRating = selfRating
        self.note = note
        self.lastCheckpointAt = lastCheckpointAt
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.deletedAt = deletedAt
    }
}

/// 异常中断/未完成场次的恢复决策(开发文档 §6.3)
enum RecoveryDecision: Sendable {
    case resume    // 继续
    case finish    // 结束并保存报告
    case discard   // 放弃(软删除)
}

/// 静坐结束报告(开发文档 §8.6)
struct MeditationReport: Sendable, Identifiable {
    var id: UUID { session.id }
    let session: MeditationSession
    /// 本场静坐觉察次数
    let awarenessCount: Int
    /// 暂停次数
    let pauseCount: Int
    /// 觉察密度(次/小时);有效时长为零时为 nil(开发文档 §7.5)
    let awarenessDensity: Double?

    /// 觉察密度 = 静坐觉察次数 ÷ 有效静坐小时数
    static func density(awarenessCount: Int, durationSeconds: Int) -> Double? {
        guard durationSeconds > 0 else { return nil }
        let hours = Double(durationSeconds) / 3600.0
        guard hours > 0 else { return nil }
        return Double(awarenessCount) / hours
    }
}
