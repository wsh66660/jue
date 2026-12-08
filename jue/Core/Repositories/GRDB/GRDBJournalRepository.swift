//
//  GRDBJournalRepository.swift
//  jue
//
//  修行日记数据访问 GRDB 实现。
//  日记属于高度私密数据:不写日志、不进通知(开发文档 §16.4)。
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

    func insertJournal(_ journal: DailyJournal) async throws {
        try await dbPool.write { db in
            try DailyJournalRecord(journal).insert(db)
        }
    }

    func updateJournal(id: UUID, content: String, selfRating: Int?, updatedAt: Date) async throws {
        try await dbPool.write { db in
            guard var record = try DailyJournalRecord.fetchOne(db, key: id.uuidString) else {
                throw JUEError.journalNotFound
            }
            // 已软删除的日记不允许"复活"编辑
            guard record.deletedAt == nil else { throw JUEError.journalNotFound }
            record.content = content
            record.selfRating = selfRating
            record.updatedAt = RecordConverters.millis(updatedAt)
            try record.update(db)
        }
    }

    func fetchJournal(date: String) async throws -> DailyJournal? {
        try await dbPool.read { db in
            let record = try DailyJournalRecord
                .filter(Column("journal_date") == date)
                .filter(Column("deleted_at") == nil)
                .fetchOne(db)
            return try record.map { try $0.toDomain() }
        }
    }

    func fetchJournals(from startDate: String, to endDate: String) async throws -> [DailyJournal] {
        try await dbPool.read { db in
            let records = try DailyJournalRecord
                .filter(Column("deleted_at") == nil)
                .filter(Column("journal_date") >= startDate)
                .filter(Column("journal_date") <= endDate)
                .order(Column("journal_date").desc)
                .fetchAll(db)
            return try records.map { try $0.toDomain() }
        }
    }

    func fetchRecentJournals(limit: Int) async throws -> [DailyJournal] {
        try await dbPool.read { db in
            let records = try DailyJournalRecord
                .filter(Column("deleted_at") == nil)
                .order(Column("journal_date").desc)
                .limit(limit)
                .fetchAll(db)
            return try records.map { try $0.toDomain() }
        }
    }

    func softDeleteJournal(id: UUID) async throws {
        try await dbPool.write { db in
            guard var record = try DailyJournalRecord.fetchOne(db, key: id.uuidString) else {
                throw JUEError.journalNotFound
            }
            // 幂等:已删除则直接返回
            guard record.deletedAt == nil else { return }
            let now = RecordConverters.millis(dateProvider.now)
            record.deletedAt = now
            record.updatedAt = now
            try record.update(db)
        }
    }
}
