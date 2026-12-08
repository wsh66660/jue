//
//  JournalRepositoryProtocol.swift
//  jue
//
//  修行日记数据访问契约(详细开发文档 §6.5)。
//  journal_date 为用户当地自然日字符串(yyyy-MM-dd),非 UTC 日期;
//  固定宽度格式下字符串比较等价于日期比较。
//

import Foundation

protocol JournalRepositoryProtocol: Sendable {

    /// 创建日记。唯一部分索引 idx_daily_journal_date 保证
    /// 每个本地日期最多一篇未删除日记
    func insertJournal(_ journal: DailyJournal) async throws

    /// 更新日记内容与主观状态(自动保存场景,UI 层负责 500~800ms 防抖)
    func updateJournal(id: UUID, content: String, selfRating: Int?, updatedAt: Date) async throws

    /// 查询某本地日期的日记(未删除)
    func fetchJournal(date: String) async throws -> DailyJournal?

    /// 查询日期范围 [startDate, endDate](含两端)内的日记,按日期降序
    func fetchJournals(from startDate: String, to endDate: String) async throws -> [DailyJournal]

    /// 查询最近 N 篇日记(修行中心"历史日记")
    func fetchRecentJournals(limit: Int) async throws -> [DailyJournal]

    /// 软删除日记
    func softDeleteJournal(id: UUID) async throws
}
