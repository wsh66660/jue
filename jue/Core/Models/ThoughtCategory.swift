//
//  ThoughtCategory.swift
//  jue
//
//  念头分类领域模型(PRD §3.5、开发文档 §3.7)
//  分类使用稳定 ID 关联,不使用分类名称作为数据库关联键。
//

import Foundation

struct ThoughtCategory: Identifiable, Codable, Sendable, Hashable {
    let id: UUID
    var name: String
    /// SF Symbol 图标名称
    var icon: String?
    var sortOrder: Int
    var isDefault: Bool
    var isEnabled: Bool
    let createdAt: Date
    var updatedAt: Date
    var deletedAt: Date?

    init(
        id: UUID = UUID(),
        name: String,
        icon: String? = nil,
        sortOrder: Int = 0,
        isDefault: Bool = false,
        isEnabled: Bool = true,
        createdAt: Date = Date(),
        updatedAt: Date = Date(),
        deletedAt: Date? = nil
    ) {
        self.id = id
        self.name = name
        self.icon = icon
        self.sortOrder = sortOrder
        self.isDefault = isDefault
        self.isEnabled = isEnabled
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.deletedAt = deletedAt
    }
}

/// 默认念头分类种子数据(开发文档 §3.7)。
/// 实际初始化时 ID 由 UUIDGenerator 生成、时间字段取真实 UTC 时间。
enum DefaultThoughtCategories {
    static let seeds: [(name: String, icon: String, sortOrder: Int)] = [
        ("回忆", "clock.arrow.circlepath", 1),
        ("担忧", "cloud.fill", 2),
        ("欲望", "heart.fill", 3),
        ("情绪", "waveform.path.ecg", 4),
        ("幻想", "sparkles", 5),
        ("工作", "briefcase.fill", 6),
        ("身体", "figure.stand", 7),
        ("其他", "circle.dashed", 8),
    ]
}
