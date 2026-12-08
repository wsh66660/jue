//
//  AwarenessRepositoryProtocol.swift
//  jue
//
//  觉察数据访问契约(开发文档 §1.3 分层职责、§2 目录结构)。
//  ViewModel 只接触领域模型,不接触 Row / Database 连接(开发文档 §5)。
//

import Foundation

protocol AwarenessRepositoryProtocol: Sendable {

    // MARK: - 觉察事件

    /// 创建觉察事件(事务写入)
    func insertEvent(_ event: AwarenessEvent) async throws

    /// 更新觉察事件的可变字段(分类/场景/迟缓程度/备注/回归状态)。
    /// id、mode、event_time 等不可变字段不修改;
    /// 统计从原始事件实时计算,更新后自动保持一致(PRD §4.6)。
    func updateEvent(_ event: AwarenessEvent) async throws

    /// 查询单条未删除事件
    func fetchEvent(id: UUID) async throws -> AwarenessEvent?

    /// 查询 [start, end) 内事件,可选模式/分类/场景/回归状态筛选,
    /// 按 event_time 降序,支持分页(PRD §3.6)
    func fetchEvents(
        range start: Date,
        end: Date,
        mode: AwarenessMode?,
        categoryID: UUID?,
        contextID: UUID?,
        returnStatus: ReturnStatus?,
        limit: Int?,
        offset: Int
    ) async throws -> [AwarenessEvent]

    /// 查询最近 N 条事件(首页"最近记录")
    func fetchRecentEvents(limit: Int) async throws -> [AwarenessEvent]

    /// 统计 [start, end) 内事件数,可选模式
    func countEvents(range start: Date, end: Date, mode: AwarenessMode?) async throws -> Int

    /// 统计某静坐场次的觉察事件数(静坐报告使用)
    func countEvents(sessionID: UUID) async throws -> Int

    /// 软删除事件(默认删除策略;已删除事件不进入统计,PRD §4.6)
    func softDeleteEvent(id: UUID) async throws

    /// 恢复软删除的事件(误删除后的短期撤销,PRD §4.6)
    func restoreEvent(id: UUID) async throws

    // MARK: - 念头分类与觉察场景

    /// 查询启用中的分类(按 sort_order 排序)
    func fetchEnabledCategories() async throws -> [ThoughtCategory]

    /// 查询启用中的场景(按 sort_order 排序)
    func fetchEnabledContexts() async throws -> [AwarenessContext]
}
