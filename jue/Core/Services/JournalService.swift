//
//  JournalService.swift
//  jue
//
//  修行日记服务(V1.1 开发文档 §3.3.7、§3.3.8)
//  所有日记写入必须经过本服务(开发文档 §20.2)
//
//  自动保存算法(开发文档 §3.3.8):
//  - 用户输入 → 更新 ViewModel 内存状态 → 取消上一次保存 Task → 等待 600ms
//    → 检查内容版本号 → 执行数据库保存 → 更新保存状态
//  - 必须使用版本号防止旧请求覆盖新内容
//

import Foundation

protocol JournalServiceProtocol: Sendable {

    /// 加载某日的日记(不存在则返回 nil;UI 层负责创建草稿)
    func loadJournal(for date: Date, timezoneID: String) async throws -> DailyJournal?

    /// 保存草稿(自动保存;不存在则创建,存在则更新)
    func saveDraft(
        for date: Date,
        timezoneID: String,
        content: String
    ) async throws -> DailyJournal

    /// 更新自评(1~5,可为空)
    func updateRating(journalID: UUID, rating: Int?) async throws

    /// 删除日记(软删除;UI 层负责二次确认)
    func deleteJournal(id: UUID) async throws

    /// 搜索日记正文(按关键词;日记内容不进入普通日志)
    func search(keyword: String) async throws -> [DailyJournal]

    /// 查询日期范围内的日记列表
    func fetchList(
        from startDate: String,
        to endDate: String,
        limit: Int,
        cursor: String?
    ) async throws -> [DailyJournal]
}

final class JournalService: JournalServiceProtocol {

    private let journalRepository: any JournalRepositoryProtocol
    private let calendarProvider: CalendarProvider
    private let dateProvider: any DateProvider

    init(
        journalRepository: any JournalRepositoryProtocol,
        calendarProvider: CalendarProvider = CalendarProvider(),
        dateProvider: any DateProvider = SystemDateProvider()
    ) {
        self.journalRepository = journalRepository
        self.calendarProvider = calendarProvider
        self.dateProvider = dateProvider
    }

    func loadJournal(for date: Date, timezoneID: String) async throws -> DailyJournal? {
        let journalDate = calendarProvider.localDateString(date, timezoneID: timezoneID)
        return try await journalRepository.fetch(journalDate: journalDate)
    }

    func saveDraft(
        for date: Date,
        timezoneID: String,
        content: String
    ) async throws -> DailyJournal {
        let journalDate = calendarProvider.localDateString(date, timezoneID: timezoneID)
        let now = dateProvider.now

        // 查询是否已存在(每天最多一篇有效日记)
        if let existing = try await journalRepository.fetch(journalDate: journalDate) {
            // 更新现有日记
            var updated = existing
            updated.content = content
            updated.updatedAt = now
            try await journalRepository.update(updated)
            return updated
        } else {
            // 创建新日记
            let entry = DailyJournal(
                journalDate: journalDate,
                timezoneID: timezoneID,
                content: content,
                createdAt: now,
                updatedAt: now
            )
            try await journalRepository.insert(entry)
            return entry
        }
    }

    func updateRating(journalID: UUID, rating: Int?) async throws {
        guard var entry = try await journalRepository.fetch(id: journalID) else {
            throw JUEError.journalNotFound
        }
        entry.selfRating = rating
        entry.updatedAt = dateProvider.now
        try await journalRepository.update(entry)
    }

    func deleteJournal(id: UUID) async throws {
        try await journalRepository.softDelete(id: id, at: dateProvider.now)
    }

    func search(keyword: String) async throws -> [DailyJournal] {
        // V1 简单实现:查询全部日记后在内存中过滤(日记数量有限)
        // 未来可考虑 SQLite FTS 全文搜索
        let today = dateProvider.now
        let monthAgo = today.addingTimeInterval(-30 * 24 * 3600)
        let startDate = calendarProvider.localDateString(
            calendarProvider.dayInterval(of: monthAgo, timezoneID: TimeZone.current.identifier)?.start ?? monthAgo,
            timezoneID: TimeZone.current.identifier
        )
        let endDate = calendarProvider.localDateString(today, timezoneID: TimeZone.current.identifier)
        let allEntries = try await journalRepository.fetchList(
            from: startDate,
            to: endDate,
            limit: 1000,  // V1 限制最大返回数
            cursor: nil
        )
        let keywordLower = keyword.lowercased()
        return allEntries.filter { $0.content.lowercased().contains(keywordLower) }
    }

    func fetchList(
        from startDate: String,
        to endDate: String,
        limit: Int,
        cursor: String?
    ) async throws -> [DailyJournal] {
        try await journalRepository.fetchList(
            from: startDate,
            to: endDate,
            limit: limit,
            cursor: cursor
        )
    }
}
