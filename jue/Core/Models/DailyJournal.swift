//
//  DailyJournal.swift
//  jue
//
//  修行日记领域模型(PRD §3.10、开发文档 §3.9)
//  日记属于高度私密数据,默认仅保存在本地,不进入普通日志。
//

import Foundation

struct DailyJournal: Identifiable, Codable, Sendable, Hashable {
    let id: UUID
    /// 用户当地自然日,格式 yyyy-MM-dd(不是 UTC 日期)
    var journalDate: String
    /// 创建时所在 IANA 时区,避免未来更改时区后无法追溯原始日期
    var timezoneID: String
    var content: String
    /// 主观状态 1...5
    var selfRating: Int?
    let createdAt: Date
    var updatedAt: Date
    var deletedAt: Date?

    init(
        id: UUID = UUID(),
        journalDate: String,
        timezoneID: String,
        content: String = "",
        selfRating: Int? = nil,
        createdAt: Date = Date(),
        updatedAt: Date = Date(),
        deletedAt: Date? = nil
    ) {
        self.id = id
        self.journalDate = journalDate
        self.timezoneID = timezoneID
        self.content = content
        self.selfRating = selfRating
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.deletedAt = deletedAt
    }
}

/// 日记引导模板(PRD §3.10)
enum JournalPrompts {
    static let questions: [String] = [
        "今天主要觉察到了哪些念头?",
        "哪个场景最容易让自己分心?",
        "今天是否有比较安静的时刻?",
        "今天是否更容易回到当下?",
        "其他感悟。",
    ]
}
