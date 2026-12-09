//
//  Quote.swift
//  jue
//
//  每日语录领域模型(V1.1 开发文档 §4.2.4)
//  语录 ID 稳定(不每次启动随机生成);收藏关系持久化
//  未核实出处的语录必须明确标记(isVerified)
//

import Foundation

enum QuoteCategory: String, Codable, Sendable, CaseIterable {
    case quiet        // 清静
    case shouYi     // 守一
    case guanXin    // 观心
    case xiuShen    // 修身
    case wuWei     // 无为
    case jingZuo    // 静坐

    var displayName: String {
        switch self {
        case .quiet: return "清静"
        case .shouYi: return "守一"
        case .guanXin: return "观心"
        case .xiuShen: return "修身"
        case .wuWei: return "无为"
        case .jingZuo: return "静坐"
        }
    }
}

struct Quote: Identifiable, Codable, Sendable, Hashable {
    let id: String           // 稳定 ID(如 "jue.quote.000001")
    let content: String
    let author: String?
    let source: String?     // 作品名称
    let explanation: String? // 白话解释
    let category: QuoteCategory?
    let sortOrder: Int
    let isVerified: Bool     // 出处是否已核实
    let createdAt: Date

    init(
        id: String,
        content: String,
        author: String? = nil,
        source: String? = nil,
        explanation: String? = nil,
        category: QuoteCategory? = nil,
        sortOrder: Int = 0,
        isVerified: Bool = false,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.content = content
        self.author = author
        self.source = source
        self.explanation = explanation
        self.category = category
        self.sortOrder = sortOrder
        self.isVerified = isVerified
        self.createdAt = createdAt
    }
}

struct QuoteFavorite: Identifiable, Codable, Sendable, Hashable {
    let id: UUID
    let quoteID: String
    let createdAt: Date

    init(
        id: UUID = UUID(),
        quoteID: String,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.quoteID = quoteID
        self.createdAt = createdAt
    }
}
