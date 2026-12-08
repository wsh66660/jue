//
//  GRDBStatisticsRepository.swift
//  jue
//
//  统计数据访问 GRDB 实现。
//  所有查询命中 idx_awareness_event_time / idx_meditation_session_start 索引;
//  软删除记录(deleted_at 非空)一律排除(开发文档 §3.4 规则 6)。
//

import Foundation
import GRDB

struct GRDBStatisticsRepository: StatisticsRepositoryProtocol {

    private let dbPool: DatabasePool

    init(dbPool: DatabasePool) {
        self.dbPool = dbPool
    }

    func fetchEventStatsRows(startMillis: Int64, endMillis: Int64) async throws -> [EventStatsRow] {
        try await dbPool.read { db in
            let records = try AwarenessEventRecord
                .filter(Column("deleted_at") == nil)
                .filter(Column("event_time") >= startMillis)
                .filter(Column("event_time") < endMillis)
                .order(Column("event_time"))
                .fetchAll(db)
            return try records.map { record in
                EventStatsRow(
                    eventTime: RecordConverters.date(record.eventTime),
                    // mode 受 CHECK 约束保护
                    mode: AwarenessMode(rawValue: record.mode) ?? .daily,
                    categoryID: try RecordConverters.optionalUUID(record.categoryID),
                    contextID: try RecordConverters.optionalUUID(record.contextID),
                    returnStatus: ReturnStatus(rawValue: record.returnStatus) ?? .notSpecified
                )
            }
        }
    }

    func countEvents(startMillis: Int64, endMillis: Int64, mode: AwarenessMode?) async throws -> Int {
        try await dbPool.read { db in
            var query = AwarenessEventRecord
                .filter(Column("deleted_at") == nil)
                .filter(Column("event_time") >= startMillis)
                .filter(Column("event_time") < endMillis)
            if let mode { query = query.filter(Column("mode") == mode.rawValue) }
            return try query.fetchCount(db)
        }
    }

    func countSessionsStarting(startMillis: Int64, endMillis: Int64) async throws -> Int {
        try await dbPool.read { db in
            try MeditationSessionRecord
                .filter(Column("deleted_at") == nil)
                .filter(Column("start_time") >= startMillis)
                .filter(Column("start_time") < endMillis)
                .fetchCount(db)
        }
    }

    func fetchSessionsOverlapping(startMillis: Int64, endMillis: Int64) async throws -> [MeditationSession] {
        try await dbPool.read { db in
            // 重叠判定:start_time < end 且 (end_time IS NULL 或 end_time > start)
            let records = try MeditationSessionRecord
                .filter(Column("deleted_at") == nil)
                .filter(Column("start_time") < endMillis)
                .filter(Column("end_time") == nil || Column("end_time") > startMillis)
                .order(Column("start_time"))
                .fetchAll(db)
            return try records.map { try $0.toDomain() }
        }
    }
}
