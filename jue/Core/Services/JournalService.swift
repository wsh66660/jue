//
//  JournalService.swift
//  jue
//
//  修行日记服务(详细开发文档 §6.5、PRD §3.10)。
//  所有日记写入必须经过本服务(开发文档 §20.2)。
//
//  保存原则(开发文档 §6.5):
//  - 自动保存由 UI 层防抖(500~800ms)后调用 saveJournalDraft;
//  - 离开页面前执行一次强制保存(UI 层职责);
//  - 保存失败时 UI 层保留当前编辑内容;
//  - 日记内容不进入普通日志、不进通知(开发文档 §16.4)。
//

import Foundation

protocol JournalServiceProtocol: Sendable {

    /// 创建某自然日的日记(当天已存在则抛 journalAlreadyExists)
    func createJournal(date: String, timezoneID: String, content: String) async throws -> UUID

    /// 更新日记内容与主观状态
    func updateJournal(id: UUID, content: String, rating: Int?) async throws

    /// 软删除日记(UI 层负责二次确认)
    func deleteJournal(id: UUID) async throws

    /// 查询某自然日(yyyy-MM-dd)的日记
    func getJournal(date: String) async throws -> DailyJournal?

    /// 查询日期范围 [startDate, endDate](含两端)内的日记
    func getJournals(from startDate: String, to endDate: String) async throws -> [DailyJournal]

    /// 自动保存草稿:不存在则创建,存在则更新(幂等 upsert)
    func saveJournalDraft(date: String, timezoneID: String, content: String, rating: Int?) async throws -> UUID

    /// 查询最近 N 篇日记
    func fetchRecentJournals(limit: Int) async throws -> [DailyJournal]
}

final class JournalService: JournalServiceProtocol {

    private let journalRepository: any JournalRepositoryProtocol
    private let dateProvider: any DateProvider

    init(
        journalRepository: any JournalRepositoryProtocol,
        dateProvider: any DateProvider = SystemDateProvider()
    ) {
        self.journalRepository = journalRepository
        self.dateProvider = dateProvider
    }

    func createJournal(date: String, timezoneID: String, content: String) async throws -> UUID {
        guard isValidJournalDate(date) else {
            throw JUEError.databaseError(underlying: "invalid journal_date: \(date)")
        }
        guard try await journalRepository.fetchJournal(date: date) == nil else {
            throw JUEError.journalAlreadyExists
        }
        let now = dateProvider.now
        let journal = DailyJournal(
            journalDate: date,
            timezoneID: timezoneID,
            content: content,
            createdAt: now,
            updatedAt: now
        )
        try await journalRepository.insertJournal(journal)
        return journal.id
    }

    func updateJournal(id: UUID, content: String, rating: Int?) async throws {
        // self_rating 1...5 由 UI 选择器保证,数据库 CHECK 约束兜底
        try await journalRepository.updateJournal(
            id: id,
            content: content,
            selfRating: rating,
            updatedAt: dateProvider.now
        )
    }

    func deleteJournal(id: UUID) async throws {
        try await journalRepository.softDeleteJournal(id: id)
    }

    func getJournal(date: String) async throws -> DailyJournal? {
        try await journalRepository.fetchJournal(date: date)
    }

    func getJournals(from startDate: String, to endDate: String) async throws -> [DailyJournal] {
        try await journalRepository.fetchJournals(from: startDate, to: endDate)
    }

    func saveJournalDraft(date: String, timezoneID: String, content: String, rating: Int?) async throws -> UUID {
        guard isValidJournalDate(date) else {
            throw JUEError.databaseError(underlying: "invalid journal_date: \(date)")
        }
        let now = dateProvider.now
        if let existing = try await journalRepository.fetchJournal(date: date) {
            try await journalRepository.updateJournal(
                id: existing.id,
                content: content,
                selfRating: rating,
                updatedAt: now
            )
            return existing.id
        }
        let journal = DailyJournal(
            journalDate: date,
            timezoneID: timezoneID,
            content: content,
            selfRating: rating,
            createdAt: now,
            updatedAt: now
        )
        try await journalRepository.insertJournal(journal)
        return journal.id
    }

    func fetchRecentJournals(limit: Int) async throws -> [DailyJournal] {
        try await journalRepository.fetchRecentJournals(limit: limit)
    }

    // MARK: - 私有

    /// 校验 yyyy-MM-dd 且为合法日历日期(拒绝 2026-13-45 之类)
    private func isValidJournalDate(_ date: String) -> Bool {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.isLenient = false
        return formatter.date(from: date) != nil
    }
}
