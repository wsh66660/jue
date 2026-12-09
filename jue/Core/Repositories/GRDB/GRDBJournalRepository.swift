//
//  GRDBJournalRepository.swift
//  jue
//
//  修行日记数据访问 GRDB 实现(V1.1 开发文档 §3.3.6)
//  日记属于高度私密数据:不写日志、不进通知(开发文档 §16.4)
//

import Foundation
import GRDB

struct GRDBJournalRepository: JournalRepositoryProtocol {

    private let dbPool: DatabasePool
    private let dateProvider: any DateProvider

    init(dbPool: DatabasePool, dateProvider: any DateProvider = SystemDateProvider()) {
        self.dbPool = dbPool
        self.dateProvider = dateProvider
    }

    func fetch(id: UUID) async throws -> DailyJournal? {
        try await dbPool.read { db in
            let record = try DailyJournalRecord
                .filter(Column("id") == id.uuidString)
                .filter(Column("deleted_at") == nil)
                .fetchOne(db)
            return try record.map { try $0.toDomain() }
        }
    }

    func fetch(journalDate: String) async throws -> DailyJournal? {
        try await dbPool.read { db in
            let record = try DailyJournalRecord
                .filter(Column("journal_date") == journalDate)
                .filter(Column("deleted_at") == nil)
                .fetchOne(db)
            return try record.map { try $0.toDomain() }
        }
    }

    func fetchList(
        from startDate: String,
        to endDate: String,
        limit: Int,
        cursor: String?
    ) async throws -> [DailyJournal] {
        try await dbPool.read { db in
            var query = DailyJournalRecord
                .filter(Column("deleted_at") == nil)
                .filter(Column("journal_date") >= startDate)
                .filter(Column("journal_date") <= endDate)

            // Keyset pagination:cursor 为上一页最后一条的 journal_date
            if let cursor {
                query = query.filter(Column("journal_date") < cursor)
            }

            query = query
                .order(Column("journal_date").desc)
                .limit(limit)

            let records = try query.fetchAll(db)
            return try records.map { try $0.toDomain() }
        }
    }

    func insert(_ entry: DailyJournal) async throws {
        try await dbPool.write { db in
            try DailyJournalRecord(entry).insert(db)
        }
    }

    func update(_ entry: DailyJournal) async throws {
        try await dbPool.write { db in
            guard var record = try DailyJournalRecord.fetchOne(db, key: entry.id.uuidString) else {
                throw JUEError.journalNotFound
            }
            // 已软删除的日记不允许"复活"编辑
            guard record.deletedAt == nil else { throw JUEError.journalNotFound }
            record.content = entry.content
            record.selfRating = entry.selfRating
            record.updatedAt = RecordConverters.millis(entry.updatedAt)
            try record.update(db)
        }
    }

    func softDelete(id: UUID, at date: Date) async throws {
        try await dbPool.write { db in
            guard var record = try DailyJournalRecord.fetchOne(db, key: id.uuidString) else {
                throw JUEError.journalNotFound
            }
            // 幂等:已删除则直接返回
            guard record.deletedAt == nil else { return }
            let now = RecordConverters.millis(date)
            record.deletedAt = now
            record.updatedAt = now
            try record.update(db)
        }
    }
}
