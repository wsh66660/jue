//
//  TaxonomyRecords.swift
//  jue
//
//  thought_category / awareness_context 数据库 Record(开发文档 §3.7、§3.8)。
//

import Foundation
import GRDB

// MARK: - thought_category

struct ThoughtCategoryRecord: Codable, FetchableRecord, PersistableRecord, Sendable {
    static let databaseTableName = "thought_category"

    var id: String
    var name: String
    var icon: String?
    var sortOrder: Int
    var isDefault: Int
    var isEnabled: Int
    var createdAt: Int64
    var updatedAt: Int64
    var deletedAt: Int64?

    enum CodingKeys: String, CodingKey {
        case id
        case name
        case icon
        case sortOrder = "sort_order"
        case isDefault = "is_default"
        case isEnabled = "is_enabled"
        case createdAt = "created_at"
        case updatedAt = "updated_at"
        case deletedAt = "deleted_at"
    }

    init(_ domain: ThoughtCategory) {
        id = domain.id.uuidString
        name = domain.name
        icon = domain.icon
        sortOrder = domain.sortOrder
        isDefault = domain.isDefault ? 1 : 0
        isEnabled = domain.isEnabled ? 1 : 0
        createdAt = RecordConverters.millis(domain.createdAt)
        updatedAt = RecordConverters.millis(domain.updatedAt)
        deletedAt = domain.deletedAt.map { RecordConverters.millis($0) }
    }

    func toDomain() throws -> ThoughtCategory {
        ThoughtCategory(
            id: try RecordConverters.uuid(id),
            name: name,
            icon: icon,
            sortOrder: sortOrder,
            isDefault: isDefault == 1,
            isEnabled: isEnabled == 1,
            createdAt: RecordConverters.date(createdAt),
            updatedAt: RecordConverters.date(updatedAt),
            deletedAt: RecordConverters.optionalDate(deletedAt)
        )
    }
}

// MARK: - awareness_context

struct AwarenessContextRecord: Codable, FetchableRecord, PersistableRecord, Sendable {
    static let databaseTableName = "awareness_context"

    var id: String
    var name: String
    var sortOrder: Int
    var isDefault: Int
    var isEnabled: Int
    var createdAt: Int64
    var updatedAt: Int64
    var deletedAt: Int64?

    enum CodingKeys: String, CodingKey {
        case id
        case name
        case sortOrder = "sort_order"
        case isDefault = "is_default"
        case isEnabled = "is_enabled"
        case createdAt = "created_at"
        case updatedAt = "updated_at"
        case deletedAt = "deleted_at"
    }

    init(_ domain: AwarenessContext) {
        id = domain.id.uuidString
        name = domain.name
        sortOrder = domain.sortOrder
        isDefault = domain.isDefault ? 1 : 0
        isEnabled = domain.isEnabled ? 1 : 0
        createdAt = RecordConverters.millis(domain.createdAt)
        updatedAt = RecordConverters.millis(domain.updatedAt)
        deletedAt = domain.deletedAt.map { RecordConverters.millis($0) }
    }

    func toDomain() throws -> AwarenessContext {
        AwarenessContext(
            id: try RecordConverters.uuid(id),
            name: name,
            sortOrder: sortOrder,
            isDefault: isDefault == 1,
            isEnabled: isEnabled == 1,
            createdAt: RecordConverters.date(createdAt),
            updatedAt: RecordConverters.date(updatedAt),
            deletedAt: RecordConverters.optionalDate(deletedAt)
        )
    }
}
