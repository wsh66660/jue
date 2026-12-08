//
//  GRDBMeditationRepository.swift
//  jue
//
//  静坐数据访问 GRDB 实现。
//  跨表操作(删除场次及其关联事件)在单一事务中执行(开发文档 §4.3)。
//

import Foundation
import GRDB

struct GRDBMeditationRepository: MeditationRepositoryProtocol {

    private let dbPool: DatabasePool
    private let dateProvider: any DateProvider

    init(dbPool: DatabasePool, dateProvider: any DateProvider = SystemDateProvider()) {
        self.dbPool = dbPool
        self.dateProvider = dateProvider
    }

    func insertSession(_ session: MeditationSession) async throws {
        try await dbPool.write { db in
            try MeditationSessionRecord(session).insert(db)
        }
    }

    func updateSession(_ session: MeditationSession) async throws {
        try await dbPool.write { db in
            guard var record = try MeditationSessionRecord.fetchOne(db, key: session.id.uuidString) else {
                throw JUEError.sessionNotFound
            }
            record.endTime = RecordConverters.optionalMillis(session.endTime)
            record.actualDuration = session.actualDuration
            record.sessionStatus = session.status.rawValue
            record.sessionType = session.sessionType.rawValue
            record.selfRating = session.selfRating
            record.note = session.note
            record.lastCheckpointAt = RecordConverters.optionalMillis(session.lastCheckpointAt)
            record.updatedAt = RecordConverters.millis(dateProvider.now)
            try record.update(db)
        }
    }

    func fetchSession(id: UUID) async throws -> MeditationSession? {
        try await dbPool.read { db in
            let record = try MeditationSessionRecord
                .filter(Column("id") == id.uuidString)
                .filter(Column("deleted_at") == nil)
                .fetchOne(db)
            return try record.map { try $0.toDomain() }
        }
    }

    func fetchActiveSession() async throws -> MeditationSession? {
        try await dbPool.read { db in
            // running(0) / paused(1);CHECK 约束保证 session_status ∈ 0...4
            let record = try MeditationSessionRecord
                .filter(Column("deleted_at") == nil)
                .filter(Column("session_status") == MeditationStatus.running.rawValue
                        || Column("session_status") == MeditationStatus.paused.rawValue)
                .order(Column("start_time").desc)
                .fetchOne(db)
            return try record.map { try $0.toDomain() }
        }
    }

    func fetchSessions(range start: Date, end: Date) async throws -> [MeditationSession] {
        try await dbPool.read { db in
            let records = try MeditationSessionRecord
                .filter(Column("deleted_at") == nil)
                .filter(Column("start_time") >= RecordConverters.millis(start))
                .filter(Column("start_time") < RecordConverters.millis(end))
                .order(Column("start_time"))
                .fetchAll(db)
            return try records.map { try $0.toDomain() }
        }
    }

    func fetchRecentSessions(limit: Int) async throws -> [MeditationSession] {
        try await dbPool.read { db in
            let records = try MeditationSessionRecord
                .filter(Column("deleted_at") == nil)
                .order(Column("start_time").desc)
                .limit(limit)
                .fetchAll(db)
            return try records.map { try $0.toDomain() }
        }
    }

    func fetchPauses(sessionID: UUID) async throws -> [PauseInterval] {
        try await dbPool.read { db in
            let records = try MeditationPauseRecord
                .filter(Column("session_id") == sessionID.uuidString)
                .order(Column("pause_time"))
                .fetchAll(db)
            return records.map { $0.toPauseInterval() }
        }
    }

    func fetchPauses(sessionIDs: [UUID]) async throws -> [(sessionID: UUID, pause: PauseInterval)] {
        try await dbPool.read { db in
            var result: [(sessionID: UUID, pause: PauseInterval)] = []
            result.reserveCapacity(sessionIDs.count)
            for sessionID in sessionIDs {
                // 单事务内逐场次索引查询(idx_meditation_pause_session),
                // 索引点查开销极小,避免跨连接多次往返
                let records = try MeditationPauseRecord
                    .filter(Column("session_id") == sessionID.uuidString)
                    .order(Column("pause_time"))
                    .fetchAll(db)
                for record in records {
                    let (_, sid, interval) = try record.toDomain()
                    result.append((sid, interval))
                }
            }
            return result
        }
    }

    func pauseSession(sessionID: UUID, pauseTime: Date) async throws {
        try await dbPool.write { db in
            guard var sessionRecord = try MeditationSessionRecord.fetchOne(db, key: sessionID.uuidString) else {
                throw JUEError.sessionNotFound
            }
            guard sessionRecord.sessionStatus == MeditationStatus.running.rawValue else {
                throw JUEError.invalidSession
            }
            // 同一事务:创建暂停区间(唯一部分索引保证最多一条未恢复暂停)
            try MeditationPauseRecord(sessionID: sessionID, pauseTime: pauseTime).insert(db)
            // 同一事务:更新状态为 paused,并写入检查点
            sessionRecord.sessionStatus = MeditationStatus.paused.rawValue
            sessionRecord.updatedAt = RecordConverters.millis(pauseTime)
            sessionRecord.lastCheckpointAt = RecordConverters.millis(pauseTime)
            try sessionRecord.update(db)
        }
    }

    func resumeSession(sessionID: UUID, resumeTime: Date) async throws {
        try await dbPool.write { db in
            guard var sessionRecord = try MeditationSessionRecord.fetchOne(db, key: sessionID.uuidString) else {
                throw JUEError.sessionNotFound
            }
            guard sessionRecord.sessionStatus == MeditationStatus.paused.rawValue else {
                throw JUEError.invalidSession
            }
            guard var pauseRecord = try MeditationPauseRecord
                .filter(Column("session_id") == sessionID.uuidString)
                .filter(Column("resume_time") == nil)
                .fetchOne(db) else {
                // 状态异常:paused 但没有未恢复的暂停区间
                throw JUEError.invalidSession
            }
            guard resumeTime >= RecordConverters.date(pauseRecord.pauseTime) else {
                throw JUEError.invalidDuration
            }
            // 同一事务:闭合暂停区间 + 更新状态为 running
            pauseRecord.resumeTime = RecordConverters.millis(resumeTime)
            try pauseRecord.update(db)
            sessionRecord.sessionStatus = MeditationStatus.running.rawValue
            sessionRecord.updatedAt = RecordConverters.millis(resumeTime)
            sessionRecord.lastCheckpointAt = RecordConverters.millis(resumeTime)
            try sessionRecord.update(db)
        }
    }

    func insertSessionIfNoneActive(_ session: MeditationSession) async throws -> Bool {
        try await dbPool.write { db in
            // 检查与创建同一事务,防止重复开始(开发文档 §6.3)
            let activeCount = try MeditationSessionRecord
                .filter(Column("deleted_at") == nil)
                .filter(Column("session_status") == MeditationStatus.running.rawValue
                        || Column("session_status") == MeditationStatus.paused.rawValue)
                .fetchCount(db)
            guard activeCount == 0 else { return false }
            try MeditationSessionRecord(session).insert(db)
            return true
        }
    }

    func softDeleteSession(id: UUID, deleteRelatedEvents: Bool) async throws {
        try await dbPool.write { db in
            guard var sessionRecord = try MeditationSessionRecord.fetchOne(db, key: id.uuidString) else {
                throw JUEError.sessionNotFound
            }
            let now = RecordConverters.millis(dateProvider.now)

            if deleteRelatedEvents {
                // 同时软删除关联觉察事件(事务内,PRD §4.6)
                let eventRecords = try AwarenessEventRecord
                    .filter(Column("session_id") == id.uuidString)
                    .filter(Column("deleted_at") == nil)
                    .fetchAll(db)
                for var eventRecord in eventRecords {
                    eventRecord.deletedAt = now
                    eventRecord.updatedAt = now
                    try eventRecord.update(db)
                }
            }
            // 不删除关联事件时:事件保留为独立觉察记录(仍计入日常统计口径之外的静坐事件),
            // 场次本身软删除,不再出现在场次列表与报告中。

            sessionRecord.deletedAt = now
            sessionRecord.updatedAt = now
            try sessionRecord.update(db)
        }
    }
}
