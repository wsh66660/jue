//
//  RecordSupport.swift
//  jue
//
//  数据库 Record 与领域模型转换的共用工具。
//  数据库统一保存 UTC Unix Timestamp(毫秒,INTEGER);UUID 以 TEXT 保存。
//

import Foundation

enum RecordConverters {

    // MARK: - 时间(毫秒 <-> Date)

    static func millis(_ date: Date) -> Int64 {
        Int64((date.timeIntervalSince1970 * 1000).rounded())
    }

    static func date(_ millis: Int64) -> Date {
        Date(timeIntervalSince1970: Double(millis) / 1000.0)
    }

    static func optionalMillis(_ date: Date?) -> Int64? {
        date.map { millis($0) }
    }

    static func optionalDate(_ millis: Int64?) -> Date? {
        millis.map { date($0) }
    }

    // MARK: - UUID(String <-> UUID)

    /// 解析必填 UUID;非法值抛出数据库错误,避免静默生成新 ID 导致后续更新落空。
    static func uuid(_ string: String) throws -> UUID {
        guard let value = UUID(uuidString: string) else {
            throw JUEError.databaseError(underlying: "invalid UUID in database: \(string)")
        }
        return value
    }

    static func optionalUUID(_ string: String?) throws -> UUID? {
        try string.map { try uuid($0) }
    }

    static func uuidString(_ value: UUID) -> String {
        value.uuidString
    }

    static func optionalUUIDString(_ value: UUID?) -> String? {
        value.map { uuidString($0) }
    }
}
