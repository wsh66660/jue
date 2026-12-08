//
//  AwarenessContext.swift
//  jue
//
//  觉察场景领域模型(PRD §3.4、开发文档 §3.8)
//

import Foundation

struct AwarenessContext: Identifiable, Codable, Sendable, Hashable {
    let id: UUID
    var name: String
    var sortOrder: Int
    var isDefault: Bool
    var isEnabled: Bool
    let createdAt: Date
    var updatedAt: Date
    var deletedAt: Date?

    init(
        id: UUID = UUID(),
        name: String,
        sortOrder: Int = 0,
        isDefault: Bool = false,
        isEnabled: Bool = true,
        createdAt: Date = Date(),
        updatedAt: Date = Date(),
        deletedAt: Date? = nil
    ) {
        self.id = id
        self.name = name
        self.sortOrder = sortOrder
        self.isDefault = isDefault
        self.isEnabled = isEnabled
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.deletedAt = deletedAt
    }
}

/// 默认觉察场景种子数据(开发文档 §3.8)
enum DefaultAwarenessContexts {
    static let seeds: [(name: String, sortOrder: Int)] = [
        ("工作", 1),
        ("学习", 2),
        ("生活", 3),
        ("行走", 4),
        ("休息", 5),
        ("情绪", 6),
        ("其他", 7),
    ]
}
