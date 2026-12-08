//
//  AwarenessService.swift
//  jue
//
//  觉察记录管理服务(详细开发文档 §6.2、PRD §4)。
//  所有觉察记录必须经过本服务(开发文档 §20.2);
//  Widget / App Intents 等系统入口不得绕过。
//
//  撤销语义(PRD §3.2、§4.6):
//  - 刚记录的误操作 → deleteEvent(软删除,统计实时更新)
//  - 已删除记录的短期撤销 → restoreEvent(恢复软删除)
//

import Foundation

protocol AwarenessServiceProtocol: Sendable {

    /// 记录一次日常觉察,返回事件 ID。
    /// 默认只执行"记录时间 + 模式"两步,不强制分类表单(PRD §3.4)
    func recordDaily(at date: Date) async throws -> UUID

    /// 记录一次静坐觉察(必须关联进行中的静坐场次),返回事件 ID
    func recordMeditation(sessionID: UUID, at date: Date) async throws -> UUID

    /// 更新事件的可变字段(分类/场景/迟缓程度/备注)。
    /// 修改分类后分类统计同步更新(统计从原始事件实时计算,PRD §4.6)
    func updateEvent(
        id: UUID,
        categoryID: UUID?,
        contextID: UUID?,
        delayLevel: AwarenessDelayLevel,
        note: String?
    ) async throws

    /// 更新回归状态(可选操作,PRD §3.2 记录方式 4)。
    /// status 为 returned 时若 returnTime 为空则取当前时间;
    /// 其余状态强制 returnTime 为空(数据库 CHECK 约束兜底)
    func updateReturnStatus(id: UUID, status: ReturnStatus, returnTime: Date?) async throws

    /// 软删除事件(删除后所有相关统计实时更新,PRD §4.6;UI 层负责二次确认)
    func deleteEvent(id: UUID) async throws

    /// 恢复软删除的事件(误删除后的短期撤销,PRD §4.6)
    func restoreEvent(id: UUID) async throws

    /// 查询 [start, end) 内事件,可选模式/分类/场景/回归状态筛选,支持分页
    /// (PRD §3.6 筛选条件;在文档最小接口 fetchEvents(from:to:mode:) 基础上扩展)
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

    /// 查询单条事件
    func fetchEvent(id: UUID) async throws -> AwarenessEvent?

    /// 查询启用中的念头分类
    func fetchCategories() async throws -> [ThoughtCategory]

    /// 查询启用中的觉察场景
    func fetchContexts() async throws -> [AwarenessContext]
}

final class AwarenessService: AwarenessServiceProtocol {

    private let awarenessRepository: any AwarenessRepositoryProtocol
    private let meditationRepository: any MeditationRepositoryProtocol
    private let dateProvider: any DateProvider

    init(
        awarenessRepository: any AwarenessRepositoryProtocol,
        meditationRepository: any MeditationRepositoryProtocol,
        dateProvider: any DateProvider = SystemDateProvider()
    ) {
        self.awarenessRepository = awarenessRepository
        self.meditationRepository = meditationRepository
        self.dateProvider = dateProvider
    }

    // MARK: - 记录

    func recordDaily(at date: Date) async throws -> UUID {
        let now = dateProvider.now
        let event = AwarenessEvent(
            mode: .daily,
            eventTime: date,
            createdAt: now,
            updatedAt: now
        )
        try await awarenessRepository.insertEvent(event)
        return event.id
    }

    func recordMeditation(sessionID: UUID, at date: Date) async throws -> UUID {
        // 开发文档 §6.2:验证静坐场次存在,且状态为 running
        guard let session = try await meditationRepository.fetchSession(id: sessionID) else {
            throw JUEError.sessionNotFound
        }
        guard session.status == .running else {
            throw JUEError.sessionNotRunning
        }
        let now = dateProvider.now
        let event = AwarenessEvent(
            sessionID: sessionID,
            mode: .meditation,
            eventTime: date,
            createdAt: now,
            updatedAt: now
        )
        try await awarenessRepository.insertEvent(event)
        return event.id
    }

    // MARK: - 修改

    func updateEvent(
        id: UUID,
        categoryID: UUID?,
        contextID: UUID?,
        delayLevel: AwarenessDelayLevel,
        note: String?
    ) async throws {
        guard var event = try await awarenessRepository.fetchEvent(id: id) else {
            throw JUEError.eventNotFound
        }
        // 校验分类/场景有效性(仅允许启用中的项)
        if let categoryID {
            let categories = try await awarenessRepository.fetchEnabledCategories()
            guard categories.contains(where: { $0.id == categoryID }) else {
                throw JUEError.invalidCategory
            }
        }
        if let contextID {
            let contexts = try await awarenessRepository.fetchEnabledContexts()
            guard contexts.contains(where: { $0.id == contextID }) else {
                throw JUEError.invalidCategory
            }
        }
        event.categoryID = categoryID
        event.contextID = contextID
        event.delayLevel = delayLevel
        event.note = note
        try await awarenessRepository.updateEvent(event)
    }

    func updateReturnStatus(id: UUID, status: ReturnStatus, returnTime: Date?) async throws {
        guard var event = try await awarenessRepository.fetchEvent(id: id) else {
            throw JUEError.eventNotFound
        }
        // 数据库 CHECK:return_status=1 要求 return_time 非空,其余要求为空
        switch status {
        case .returned:
            event.returnStatus = .returned
            event.returnTime = returnTime ?? dateProvider.now
        case .notReturned, .notSpecified:
            event.returnStatus = status
            event.returnTime = nil
        }
        try await awarenessRepository.updateEvent(event)
    }

    // MARK: - 删除与撤销

    func deleteEvent(id: UUID) async throws {
        try await awarenessRepository.softDeleteEvent(id: id)
    }

    func restoreEvent(id: UUID) async throws {
        try await awarenessRepository.restoreEvent(id: id)
    }

    // MARK: - 查询

    func fetchEvents(
        range start: Date,
        end: Date,
        mode: AwarenessMode?,
        categoryID: UUID?,
        contextID: UUID?,
        returnStatus: ReturnStatus?,
        limit: Int?,
        offset: Int
    ) async throws -> [AwarenessEvent] {
        try await awarenessRepository.fetchEvents(
            range: start,
            end: end,
            mode: mode,
            categoryID: categoryID,
            contextID: contextID,
            returnStatus: returnStatus,
            limit: limit,
            offset: offset
        )
    }

    func fetchRecentEvents(limit: Int) async throws -> [AwarenessEvent] {
        try await awarenessRepository.fetchRecentEvents(limit: limit)
    }

    func fetchEvent(id: UUID) async throws -> AwarenessEvent? {
        try await awarenessRepository.fetchEvent(id: id)
    }

    func fetchCategories() async throws -> [ThoughtCategory] {
        try await awarenessRepository.fetchEnabledCategories()
    }

    func fetchContexts() async throws -> [AwarenessContext] {
        try await awarenessRepository.fetchEnabledContexts()
    }
}
