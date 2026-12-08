//
//  MeditationRecords.swift
//  jue
//
//  meditation_session / meditation_pause 数据库 Record(开发文档 §3.5、§3.6)。
//

import Foundation
import GRDB

// MARK: - meditation_session

struct MeditationSessionRecord: Codable, FetchableRecord, PersistableRecord, Sendable {
    static let databaseTableName = "meditation_session"

    var id: String
    var startTime: Int64
    var endTime: Int64?
    var targetDuration: Int
    var actualDuration: Int
    var sessionStatus: Int
    var sessionType: Int
    var selfRating: Int?
    var note: String?
    var lastCheckpointAt: Int64?
    var createdAt: Int64
    var updatedAt: Int64
    var deletedAt: Int64?

    enum CodingKeys: String, CodingKey {
        case id
        case startTime = "start_time"
        case endTime = "end_time"
        case targetDuration = "target_duration"
        case actualDuration = "actual_duration"
        case sessionStatus = "session_status"
        case sessionType = "session_type"
        case selfRating = "self_rating"
        case note
        case lastCheckpointAt = "last_checkpoint_at"
        case createdAt = "created_at"
        case updatedAt = "updated_at"
        case deletedAt = "deleted_at"
    }

    init(_ domain: MeditationSession) {
        id = domain.id.uuidString
        startTime = RecordConverters.millis(domain.startTime)
        endTime = domain.endTime.map { RecordConverters.millis($0) }
        targetDuration = domain.targetDuration
        actualDuration = domain.actualDuration
        sessionStatus = domain.status.rawValue
        sessionType = domain.sessionType.rawValue
        selfRating = domain.selfRating
        note = domain.note
        lastCheckpointAt = domain.lastCheckpointAt.map { RecordConverters.millis($0) }
        createdAt = RecordConverters.millis(domain.createdAt)
        updatedAt = RecordConverters.millis(domain.updatedAt)
        deletedAt = domain.deletedAt.map { RecordConverters.millis($0) }
    }

    func toDomain() throws -> MeditationSession {
        MeditationSession(
            id: try RecordConverters.uuid(id),
            startTime: RecordConverters.date(startTime),
            endTime: RecordConverters.optionalDate(endTime),
            targetDuration: targetDuration,
            actualDuration: actualDuration,
            // sessionStatus/sessionType 受 CHECK 约束保护
            status: MeditationStatus(rawValue: sessionStatus) ?? .interrupted,
            sessionType: MeditationSessionType(rawValue: sessionType) ?? .free,
            selfRating: selfRating,
            note: note,
            lastCheckpointAt: RecordConverters.optionalDate(lastCheckpointAt),
            createdAt: RecordConverters.date(createdAt),
            updatedAt: RecordConverters.date(updatedAt),
            deletedAt: RecordConverters.optionalDate(deletedAt)
        )
    }
}

// MARK: - meditation_pause

struct MeditationPauseRecord: Codable, FetchableRecord, PersistableRecord, Sendable {
    static let databaseTableName = "meditation_pause"

    var id: String
    var sessionID: String
    var pauseTime: Int64
    var resumeTime: Int64?
    var createdAt: Int64

    enum CodingKeys: String, CodingKey {
        case id
        case sessionID = "session_id"
        case pauseTime = "pause_time"
        case resumeTime = "resume_time"
        case createdAt = "created_at"
    }

    init(id: UUID = UUID(), sessionID: UUID, pauseTime: Date, resumeTime: Date? = nil, createdAt: Date = Date()) {
        self.id = id.uuidString
        self.sessionID = sessionID.uuidString
        self.pauseTime = RecordConverters.millis(pauseTime)
        self.resumeTime = resumeTime.map { RecordConverters.millis($0) }
        self.createdAt = RecordConverters.millis(createdAt)
    }

    func toDomain() throws -> (id: UUID, sessionID: UUID, interval: PauseInterval) {
        (
            try RecordConverters.uuid(id),
            try RecordConverters.uuid(sessionID),
            PauseInterval(
                pauseTime: RecordConverters.date(pauseTime),
                resumeTime: RecordConverters.optionalDate(resumeTime)
            )
        )
    }

    func toPauseInterval() -> PauseInterval {
        PauseInterval(
            pauseTime: RecordConverters.date(pauseTime),
            resumeTime: RecordConverters.optionalDate(resumeTime)
        )
    }
}
