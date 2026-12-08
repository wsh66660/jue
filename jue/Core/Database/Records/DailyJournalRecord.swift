//
//  DailyJournalRecord.swift
//  jue
//
//  daily_journal 数据库 Record(开发文档 §3.9)。
//

import Foundation
import GRDB

struct DailyJournalRecord: Codable, FetchableRecord, PersistableRecord, Sendable {
    static let databaseTableName = "daily_journal"

    var id: String
    var journalDate: String
    var timezoneID: String
    var content: String
    var selfRating: Int?
    var createdAt: Int64
    var updatedAt: Int64
    var deletedAt: Int64?

    enum CodingKeys: String, CodingKey {
        case id
        case journalDate = "journal_date"
        case timezoneID = "timezone_id"
        case content
        case selfRating = "self_rating"
        case createdAt = "created_at"
        case updatedAt = "updated_at"
        case deletedAt = "deleted_at"
    }

    init(_ domain: DailyJournal) {
        id = domain.id.uuidString
        journalDate = domain.journalDate
        timezoneID = domain.timezoneID
        content = domain.content
        selfRating = domain.selfRating
        createdAt = RecordConverters.millis(domain.createdAt)
        updatedAt = RecordConverters.millis(domain.updatedAt)
        deletedAt = domain.deletedAt.map { RecordConverters.millis($0) }
    }

    func toDomain() throws -> DailyJournal {
        DailyJournal(
            id: try RecordConverters.uuid(id),
            journalDate: journalDate,
            timezoneID: timezoneID,
            content: content,
            selfRating: selfRating,
            createdAt: RecordConverters.date(createdAt),
            updatedAt: RecordConverters.date(updatedAt),
            deletedAt: RecordConverters.optionalDate(deletedAt)
        )
    }
}
