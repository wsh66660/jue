//
//  JournalRepositoryProtocol.swift
//  jue
//
//  修行日记数据访问契约(V1.1 开发文档 §3.3.6)
//  journal_date 为用户当地自然日字符串(yyyy-MM-dd),非 UTC 日期;
//  固定宽度格式下字符串比较等价于日期比较。
//

import Foundation

protocol JournalRepositoryProtocol: Sendable {

    /// 按 ID 查询(未删除)
    func fetch(id: UUID) async throws -> DailyJournal?

    /// 按本地日期查询(未删除;每天最多一篇有效日记,数据库唯一索引保证)
    func fetch(journalDate: String) async throws -> DailyJournal?

    /// 查询日期范围 [startDate, endDate](含两端)内的日记,按日期降序
    func fetchList(
        from startDate: String,
        to endDate: String,
        limit: Int,
        cursor: String?
    ) async throws -> [DailyJournal]

    /// 创建日记(唯一索引保证每天最多一篇有效日记)
    func insert(_ entry: DailyJournal) async throws

    /// 更新日记内容与自评
    func update(_ entry: DailyJournal) async throws

    /// 软删除日记(UI 层负责二次确认,开发文档 §4.6)
    func softDelete(id: UUID, at date: Date) async throws
}
