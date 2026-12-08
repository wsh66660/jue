//
//  MeditationRepositoryProtocol.swift
//  jue
//
//  静坐数据访问契约(开发文档 §6.3)
//

import Foundation

protocol MeditationRepositoryProtocol: Sendable {

    /// 创建静坐场次
    func insertSession(_ session: MeditationSession) async throws

    /// 更新静坐场次可变字段(状态/结束时间/有效时长/自评/备注/检查点)
    func updateSession(_ session: MeditationSession) async throws

    /// 查询单条未删除场次
    func fetchSession(id: UUID) async throws -> MeditationSession?

    /// 查询当前未结束(running/paused)的场次。
    /// 同一用户同时最多存在一场(开发文档 §6.3,由 Service 在事务中保证)
    func fetchActiveSession() async throws -> MeditationSession?

    /// 查询 start_time 落在 [start, end) 的场次。
    /// 用于场次计数归属;跨午夜场次的时长分摊另由 DurationCalculator 处理(PRD §7.3)
    func fetchSessions(range start: Date, end: Date) async throws -> [MeditationSession]

    /// 查询最近 N 条场次(修行中心"最近静坐")
    func fetchRecentSessions(limit: Int) async throws -> [MeditationSession]

    /// 查询某场次的全部暂停区间(按 pause_time 排序)
    func fetchPauses(sessionID: UUID) async throws -> [PauseInterval]

    /// 批量查询多个场次的暂停区间(单事务内逐场次索引查询,避免 N+1 网络往返)
    func fetchPauses(sessionIDs: [UUID]) async throws -> [(sessionID: UUID, pause: PauseInterval)]

    /// 暂停:同一事务内创建暂停区间并将会次状态更新为 paused
    /// (开发文档 §6.3、§20.1:跨表写操作必须在事务中执行)
    func pauseSession(sessionID: UUID, pauseTime: Date) async throws

    /// 恢复:同一事务内闭合未恢复的暂停区间并将会次状态更新为 running
    func resumeSession(sessionID: UUID, resumeTime: Date) async throws

    /// 仅当不存在未结束场次时创建新场次(检查与创建同一事务,开发文档 §6.3);
    /// 已存在活跃场次时返回 false,防止重复开始
    func insertSessionIfNoneActive(_ session: MeditationSession) async throws -> Bool

    /// 软删除场次。deleteRelatedEvents 决定是否同时软删除关联觉察事件
    /// (PRD §4.6:删除静坐场次时需明确选择;跨表操作在事务中执行)
    func softDeleteSession(id: UUID, deleteRelatedEvents: Bool) async throws
}
