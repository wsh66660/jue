//
//  GRDBAwarenessRepository.swift
//  jue
//
//  觉察数据访问 GRDB 实现。
//  SQL 与事务边界封装在 Repository 层;UI 不直接接触数据库(开发文档 §1.3、§20.1)。
//

import Foundation
import GRDB

struct GRDBAwarenessRepository: AwarenessRepositoryProtocol {

    private let dbPool: DatabasePool
    private let dateProvider: any DateProvider

    init(dbPool: DatabasePool, dateProvider: any DateProvider = SystemDateProvider()) {
        self.dbPool = dbPool
        self.dateProvider = dateProvider
    }

    // MARK: - 觉察事件

    func insertEvent(_ event: AwarenessEvent) async throws {
        try await dbPool.write { db in
            try AwarenessEventRecord(event).insert(db)
        }
    }

    func updateEvent(_ event: AwarenessEvent) async throws {
        try await dbPool.write { db in
            guard var record = try AwarenessEventRecord.fetchOne(db, key: event.id.uuidString) else {
                throw JUEError.eventNotFound
            }
            // 只修改可变字段;CHECK 约束(return_status/return_time 一致性)由数据库兜底
            record.categoryID = event.categoryID.map { $0.uuidString }
            record.contextID = event.contextID.map { $0.uuidString }
            record.delayLevel = event.delayLevel.rawValue
            record.returnStatus = event.returnStatus.rawValue
            record.returnTime = event.returnTime.map { RecordConverters.millis($0) }
            record.note = event.note
            record.updatedAt = RecordConverters.millis(dateProvider.now)
            try record.update(db)
        }
    }

    func fetchEvent(id: UUID) async throws -> AwarenessEvent? {
        try await dbPool.read { db in
            let record = try AwarenessEventRecord
                .filter(Column("id") == id.uuidString)
                .filter(Column("deleted_at") == nil)
                .fetchOne(db)
            return try record.map { try $0.toDomain() }
        }
    }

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
        try await dbPool.read { db in
            var query = AwarenessEventRecord
                .filter(Column("deleted_at") == nil)
                .filter(Column("event_time") >= RecordConverters.millis(start))
                .filter(Column("event_time") < RecordConverters.millis(end))
            if let mode { query = query.filter(Column("mode") == mode.rawValue) }
            if let categoryID { query = query.filter(Column("category_id") == categoryID.uuidString) }
            if let contextID { query = query.filter(Column("context_id") == contextID.uuidString) }
            if let returnStatus { query = query.filter(Column("return_status") == returnStatus.rawValue) }
            query = query.order(Column("event_time").desc)
            if let limit { query = query.limit(limit, offset: offset) }
            let records = try query.fetchAll(db)
            return try records.map { try $0.toDomain() }
        }
    }

    func fetchRecentEvents(limit: Int) async throws -> [AwarenessEvent] {
        try await dbPool.read { db in
            let records = try AwarenessEventRecord
                .filter(Column("deleted_at") == nil)
                .order(Column("event_time").desc)
                .limit(limit)
                .fetchAll(db)
            return try records.map { try $0.toDomain() }
        }
    }

    func countEvents(range start: Date, end: Date, mode: AwarenessMode?) async throws -> Int {
        try await dbPool.read { db in
            var query = AwarenessEventRecord
                .filter(Column("deleted_at") == nil)
                .filter(Column("event_time") >= RecordConverters.millis(start))
                .filter(Column("event_time") < RecordConverters.millis(end))
            if let mode { query = query.filter(Column("mode") == mode.rawValue) }
            return try query.fetchCount(db)
        }
    }

    func countEvents(sessionID: UUID) async throws -> Int {
        try await dbPool.read { db in
            try AwarenessEventRecord
                .filter(Column("session_id") == sessionID.uuidString)
                .filter(Column("deleted_at") == nil)
                .fetchCount(db)
        }
    }

    func softDeleteEvent(id: UUID) async throws {
        try await dbPool.write { db in
            guard var record = try AwarenessEventRecord.fetchOne(db, key: id.uuidString) else {
                throw JUEError.eventNotFound
            }
            // 幂等:已删除则直接返回
            guard record.deletedAt == nil else { return }
            let now = RecordConverters.millis(dateProvider.now)
            record.deletedAt = now
            record.updatedAt = now
            try record.update(db)
        }
    }

    func restoreEvent(id: UUID) async throws {
        try await dbPool.write { db in
            guard var record = try AwarenessEventRecord.fetchOne(db, key: id.uuidString) else {
                throw JUEError.eventNotFound
            }
            guard record.deletedAt != nil else { return }
            record.deletedAt = nil
            record.updatedAt = RecordConverters.millis(dateProvider.now)
            try record.update(db)
        }
    }

    // MARK: - 念头分类与觉察场景

    func fetchEnabledCategories() async throws -> [ThoughtCategory] {
        try await dbPool.read { db in
            let records = try ThoughtCategoryRecord
                .filter(Column("deleted_at") == nil)
                .filter(Column("is_enabled") == 1)
                .order(Column("sort_order"))
                .fetchAll(db)
            return try records.map { try $0.toDomain() }
        }
    }

    func fetchEnabledContexts() async throws -> [AwarenessContext] {
        try await dbPool.read { db in
            let records = try AwarenessContextRecord
                .filter(Column("deleted_at") == nil)
                .filter(Column("is_enabled") == 1)
                .order(Column("sort_order"))
                .fetchAll(db)
            return try records.map { try $0.toDomain() }
        }
    }
}
