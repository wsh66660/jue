//
//  QuoteRepositoryProtocol.swift
//  jue
//
//  每日语录数据访问契约(V1.1 开发文档 §4.2.7)
//  语录正文属于应用内置资源,可由新版本重新初始化;
//  用户收藏关系必须导出/导入。
//

import Foundation

protocol QuoteRepositoryProtocol: Sendable {

    /// 查询语录(按分类筛选;category 为 nil 时返回全部)
    func fetchQuotes(
        category: QuoteCategory?,
        limit: Int,
        cursor: String?
    ) async throws -> [Quote]

    /// 按 ID 查询单条语录
    func fetchQuote(id: String) async throws -> Quote?

    /// 查询收藏列表(按收藏时间降序)
    func fetchFavorites() async throws -> [Quote]

    /// 添加收藏(唯一索引 quote_id 保证不重复)
    func addFavorite(quoteID: String) async throws

    /// 取消收藏
    func removeFavorite(quoteID: String) async throws

    /// 判断是否已收藏
    func isFavorite(quoteID: String) async throws -> Bool

    /// 导入语录资源(upsert;不覆盖用户收藏关系)
    func upsertQuotes(_ quotes: [Quote]) async throws

    /// 查询语录总数(用于每日语录选择算法取模)
    func countQuotes() async throws -> Int
}
