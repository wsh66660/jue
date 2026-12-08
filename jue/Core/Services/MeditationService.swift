//
//  MeditationService.swift
//  jue
//
//  静坐生命周期与计时服务(详细开发文档 §6.3、§7.1~§7.3)。
//
//  计时规则(开发文档 §7.2 约束一):
//  - UI 计时器只负责界面刷新;实际时长由本服务根据
//    开始时间 + 暂停区间 + 系统时钟计算,不依赖 Timer 累加。
//  - App 进入后台/被终止:依赖数据库中的持久化时间点恢复;
//    iOS 不保证终止前收到清理回调,因此检查点为 best-effort。
//  - 跨进程恢复发现未结束场次时,必须经用户确认(恢复界面),
//    不得未经确认把数小时甚至数天的时间计入静坐(开发文档 §7.2)。
//

import Foundation

protocol MeditationServiceProtocol: Sendable {

    /// 开始静坐。目标时长必须 > 0;同一时间只允许一场未结束静坐
    /// (检查与创建在同一事务,开发文档 §6.3)
    func startSession(targetDuration: Int, type: MeditationSessionType) async throws -> UUID

    /// 暂停静坐(同一事务:创建暂停区间 + 状态 paused)
    func pauseSession(sessionID: UUID) async throws

    /// 恢复静坐(同一事务:闭合暂停区间 + 状态 running)
    func resumeSession(sessionID: UUID) async throws

    /// 结束静坐,生成报告。重复结束抛 sessionNotRunning(开发文档 §17)
    func finishSession(sessionID: UUID, rating: Int?, note: String?) async throws -> MeditationReport

    /// 标记异常中断(保留已有时长数据,状态 interrupted)
    func interruptSession(sessionID: UUID) async throws

    /// 恢复未完成场次的用户决策处理(开发文档 §7.2 恢复流程)
    func recoverSession(sessionID: UUID, decision: RecoveryDecision) async throws

    /// 计算有效时长(秒)。进行中场次按时间点+暂停区间实时计算;
    /// 已结束场次返回确认后的 actual_duration
    func calculateDuration(sessionID: UUID, asOf date: Date) async throws -> Int

    /// 查询当前未结束的场次(启动恢复 / 静坐进行页使用)
    func fetchActiveSession() async throws -> MeditationSession?

    /// 查询单条场次
    func fetchSession(id: UUID) async throws -> MeditationSession?

    /// 某场次的觉察事件数(静坐进行中的实时计数与报告,开发文档 §8.5)
    func awarenessCount(sessionID: UUID) async throws -> Int

    /// 某场次的暂停区间数(报告字段,开发文档 §8.6)
    func pauseCount(sessionID: UUID) async throws -> Int

    /// App 进入后台时尽力保存检查点(开发文档 §7.2 后台处理)。
    /// 系统终止不保证调用,恢复逻辑必须以数据库时间点为准
    func saveCheckpoint(sessionID: UUID) async throws
}

final class MeditationService: MeditationServiceProtocol {

    private let meditationRepository: any MeditationRepositoryProtocol
    private let awarenessRepository: any AwarenessRepositoryProtocol
    private let dateProvider: any DateProvider

    init(
        meditationRepository: any MeditationRepositoryProtocol,
        awarenessRepository: any AwarenessRepositoryProtocol,
        dateProvider: any DateProvider = SystemDateProvider()
    ) {
        self.meditationRepository = meditationRepository
        self.awarenessRepository = awarenessRepository
        self.dateProvider = dateProvider
    }

    // MARK: - 生命周期

    func startSession(targetDuration: Int, type: MeditationSessionType) async throws -> UUID {
        guard targetDuration > 0 else { throw JUEError.invalidDuration }
        let now = dateProvider.now
        let session = MeditationSession(
            startTime: now,
            targetDuration: targetDuration,
            sessionType: type,
            lastCheckpointAt: now,
            createdAt: now,
            updatedAt: now
        )
        guard try await meditationRepository.insertSessionIfNoneActive(session) else {
            throw JUEError.sessionAlreadyRunning
        }
        return session.id
    }

    func pauseSession(sessionID: UUID) async throws {
        guard let session = try await meditationRepository.fetchSession(id: sessionID) else {
            throw JUEError.sessionNotFound
        }
        guard session.status == .running else { throw JUEError.invalidSession }
        try await meditationRepository.pauseSession(sessionID: sessionID, pauseTime: dateProvider.now)
    }

    func resumeSession(sessionID: UUID) async throws {
        guard let session = try await meditationRepository.fetchSession(id: sessionID) else {
            throw JUEError.sessionNotFound
        }
        guard session.status == .paused else { throw JUEError.invalidSession }
        try await meditationRepository.resumeSession(sessionID: sessionID, resumeTime: dateProvider.now)
    }

    func finishSession(sessionID: UUID, rating: Int?, note: String?) async throws -> MeditationReport {
        guard var session = try await meditationRepository.fetchSession(id: sessionID) else {
            throw JUEError.sessionNotFound
        }
        guard session.status.isActive else {
            // 重复结束保护(开发文档 §17 业务错误)
            throw JUEError.sessionNotRunning
        }
        let now = dateProvider.now

        // 暂停状态下结束:先在同一事务闭合暂停区间,保证时长计算准确
        if session.status == .paused {
            try await meditationRepository.resumeSession(sessionID: sessionID, resumeTime: now)
            session.status = .running
        }

        // 有效时长 = 总经过时长 - 暂停时长(开发文档 §7.1),
        // 基于开始时间与暂停区间计算,独立于任何 Timer
        let pauses = try await meditationRepository.fetchPauses(sessionID: sessionID)
        let duration = DurationCalculator.calculate(start: session.startTime, end: now, pauses: pauses)

        // 单表原子更新:end_time / actual_duration / 状态 / 自评 / 备注 / 检查点
        session.endTime = now
        session.actualDuration = duration
        // 达到目标时长为 completed,否则 endedEarly(开发文档 §3.5 状态定义)
        session.status = duration >= session.targetDuration ? .completed : .endedEarly
        session.selfRating = rating
        session.note = note
        session.lastCheckpointAt = now
        session.updatedAt = now
        try await meditationRepository.updateSession(session)

        return try await makeReport(session: session)
    }

    func interruptSession(sessionID: UUID) async throws {
        guard var session = try await meditationRepository.fetchSession(id: sessionID) else {
            throw JUEError.sessionNotFound
        }
        guard session.status.isActive else { throw JUEError.sessionNotRunning }
        let now = dateProvider.now
        if session.status == .paused {
            try await meditationRepository.resumeSession(sessionID: sessionID, resumeTime: now)
            session.status = .running
        }
        let pauses = try await meditationRepository.fetchPauses(sessionID: sessionID)
        session.endTime = now
        session.actualDuration = DurationCalculator.calculate(start: session.startTime, end: now, pauses: pauses)
        session.status = .interrupted
        session.lastCheckpointAt = now
        session.updatedAt = now
        try await meditationRepository.updateSession(session)
    }

    // MARK: - 异常中断恢复(开发文档 §7.2)

    func recoverSession(sessionID: UUID, decision: RecoveryDecision) async throws {
        switch decision {
        case .resume:
            // 继续:仅更新检查点。未闭合的暂停区间保持原样,
            // 时长计算以其为右边界(当前时间),恢复后数据自洽
            guard var session = try await meditationRepository.fetchSession(id: sessionID) else {
                throw JUEError.sessionNotFound
            }
            guard session.status.isActive else { throw JUEError.sessionNotRunning }
            let now = dateProvider.now
            session.lastCheckpointAt = now
            session.updatedAt = now
            try await meditationRepository.updateSession(session)
        case .finish:
            // 结束保存:生成报告。注意:UI 层在"当前时间 - 检查点"间隔过大时
            // 必须明确警告用户(可能把中断时间计入),或引导选择 discard
            _ = try await finishSession(sessionID: sessionID, rating: nil, note: nil)
        case .discard:
            // 放弃:软删除场次及其关联觉察事件(UI 层负责二次确认)
            try await meditationRepository.softDeleteSession(id: sessionID, deleteRelatedEvents: true)
        }
    }

    // MARK: - 时长与查询

    func calculateDuration(sessionID: UUID, asOf date: Date) async throws -> Int {
        guard let session = try await meditationRepository.fetchSession(id: sessionID) else {
            throw JUEError.sessionNotFound
        }
        guard session.status.isActive else {
            // 已结束场次:使用确认后的 actual_duration(可由时间点重算验证)
            return session.actualDuration
        }
        // 未闭合的暂停区间以 date 为右边界(DurationCalculator 内部处理)
        let pauses = try await meditationRepository.fetchPauses(sessionID: sessionID)
        return DurationCalculator.calculate(start: session.startTime, end: date, pauses: pauses)
    }

    func fetchActiveSession() async throws -> MeditationSession? {
        try await meditationRepository.fetchActiveSession()
    }

    func fetchSession(id: UUID) async throws -> MeditationSession? {
        try await meditationRepository.fetchSession(id: id)
    }

    func awarenessCount(sessionID: UUID) async throws -> Int {
        try await awarenessRepository.countEvents(sessionID: sessionID)
    }

    func pauseCount(sessionID: UUID) async throws -> Int {
        (try await meditationRepository.fetchPauses(sessionID: sessionID)).count
    }

    func saveCheckpoint(sessionID: UUID) async throws {
        guard var session = try await meditationRepository.fetchSession(id: sessionID) else {
            throw JUEError.sessionNotFound
        }
        // 幂等:已结束场次忽略
        guard session.status.isActive else { return }
        let now = dateProvider.now
        session.lastCheckpointAt = now
        session.updatedAt = now
        try await meditationRepository.updateSession(session)
    }

    // MARK: - 报告

    private func makeReport(session: MeditationSession) async throws -> MeditationReport {
        let pauses = try await meditationRepository.fetchPauses(sessionID: session.id)
        let awarenessCount = try await awarenessRepository.countEvents(sessionID: session.id)
        return MeditationReport(
            session: session,
            awarenessCount: awarenessCount,
            pauseCount: pauses.count,
            // 觉察密度在有效时长为零时为 nil(开发文档 §7.5、§8.6)
            awarenessDensity: MeditationReport.density(
                awarenessCount: awarenessCount,
                durationSeconds: session.actualDuration
            )
        )
    }
}
