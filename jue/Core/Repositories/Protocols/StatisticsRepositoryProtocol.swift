//
//  StatisticsRepositoryProtocol.swift
//  jue
//
//  统计数据访问契约(详细开发文档 §6.4、§7.4、§7.7)。
//  统计区间统一 [start, end)(毫秒 UTC 时间戳);
//  时区相关的自然日分桶由 Service 层用 CalendarProvider 完成,
//  Repository 只负责按绝对时间范围取数(约束二:UTC 与本地自然日分开处理)。
//

import Foundation

/// 统计原始行:一条觉察事件参与统计所需的最小字段集
struct EventStatsRow: Sendable {
    let eventTime: Date
    let mode: AwarenessMode
    let categoryID: UUID?
    let contextID: UUID?
    let returnStatus: ReturnStatus
}

protocol StatisticsRepositoryProtocol: Sendable {

    /// 查询 [startMillis, endMillis) 内觉察事件原始行(排除软删除),
    /// 按 event_time 升序。单次查询供 Service 完成计数/分布/趋势/回归率分桶,
    /// 避免 N+1 查询(开发文档 §15.3)
    func fetchEventStatsRows(startMillis: Int64, endMillis: Int64) async throws -> [EventStatsRow]

    /// 统计 [startMillis, endMillis) 内事件数,可选模式
    func countEvents(startMillis: Int64, endMillis: Int64, mode: AwarenessMode?) async throws -> Int

    /// 统计 start_time 落在 [startMillis, endMillis) 的场次数(场次计数归属)
    func countSessionsStarting(startMillis: Int64, endMillis: Int64) async throws -> Int

    /// 查询与 [startMillis, endMillis) 重叠的未删除场次:
    /// start_time < end 且 (end_time 为空 或 end_time > start)。
    /// 用于静坐时长按自然日分摊(跨午夜,PRD §7.3)
    func fetchSessionsOverlapping(startMillis: Int64, endMillis: Int64) async throws -> [MeditationSession]
}
