//
//  AwarenessEventRecord.swift
//  jue
//
//  awareness_event 数据库 Record(开发文档 §3.4)。
//  Record 与领域模型分离,通过明确的转换方法互转(开发文档 §5)。
//

import Foundation
import GRDB

struct AwarenessEventRecord: Codable, FetchableRecord, PersistableRecord, Sendable {
    static let databaseTableName = "awareness_event"

    var id: String
    var sessionID: String?
    var mode: Int
    var eventTime: Int64
    var categoryID: String?
    var contextID: String?
    var delayLevel: Int
    var returnStatus: Int
    var returnTime: Int64?
    var note: String?
    var createdAt: Int64
    var updatedAt: Int64
    var deletedAt: Int64?

    enum CodingKeys: String, CodingKey {
        case id
        case sessionID = "session_id"
        case mode
        case eventTime = "event_time"
        case categoryID = "category_id"
        case contextID = "context_id"
        case delayLevel = "delay_level"
        case returnStatus = "return_status"
        case returnTime = "return_time"
        case note
        case createdAt = "created_at"
        case updatedAt = "updated_at"
        case deletedAt = "deleted_at"
    }

    init(_ domain: AwarenessEvent) {
        id = domain.id.uuidString
        sessionID = domain.sessionID.map { $0.uuidString }
        mode = domain.mode.rawValue
        eventTime = RecordConverters.millis(domain.eventTime)
        categoryID = domain.categoryID.map { $0.uuidString }
        contextID = domain.contextID.map { $0.uuidString }
        delayLevel = domain.delayLevel.rawValue
        returnStatus = domain.returnStatus.rawValue
        returnTime = domain.returnTime.map { RecordConverters.millis($0) }
        note = domain.note
        createdAt = RecordConverters.millis(domain.createdAt)
        updatedAt = RecordConverters.millis(domain.updatedAt)
        deletedAt = domain.deletedAt.map { RecordConverters.millis($0) }
    }

    func toDomain() throws -> AwarenessEvent {
        AwarenessEvent(
            id: try RecordConverters.uuid(id),
            sessionID: try RecordConverters.optionalUUID(sessionID),
            // mode/delayLevel/returnStatus 受 CHECK 约束保护,rawValue 必然合法
            mode: AwarenessMode(rawValue: mode) ?? .daily,
            eventTime: RecordConverters.date(eventTime),
            categoryID: try RecordConverters.optionalUUID(categoryID),
            contextID: try RecordConverters.optionalUUID(contextID),
            delayLevel: AwarenessDelayLevel(rawValue: delayLevel) ?? .notSpecified,
            returnStatus: ReturnStatus(rawValue: returnStatus) ?? .notSpecified,
            returnTime: RecordConverters.optionalDate(returnTime),
            note: note,
            createdAt: RecordConverters.date(createdAt),
            updatedAt: RecordConverters.date(updatedAt),
            deletedAt: RecordConverters.optionalDate(deletedAt)
        )
    }
}
