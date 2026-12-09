//
//  QuoteService.swift
//  jue
//
//  每日语录服务(V1.1 开发文档 §4.2.7、§4.2.3)
//  每日语录选择算法:稳定日期 Hash + 取模(不使用 Swift hashValue)
//  使用 SHA-256 或固定种子哈希保证跨运行稳定
//

import Foundation
import CryptoKit

protocol QuoteServiceProtocol: Sendable {

    /// 获取今日语录(按本地日期稳定选择)
    func dailyQuote(
        date: Date,
        timezoneID: String
    ) async throws -> Quote?

    /// 查询语录(按分类筛选)
    func fetchQuotes(
        category: QuoteCategory?,
        limit: Int,
        cursor: String?
    ) async throws -> [Quote]

    /// 查询收藏列表
    func fetchFavorites() async throws -> [Quote]

    /// 添加收藏
    func addFavorite(quoteID: String) async throws

    /// 取消收藏
    func removeFavorite(quoteID: String) async throws

    /// 判断是否已收藏
    func isFavorite(quoteID: String) async throws -> Bool
}

final class QuoteService: QuoteServiceProtocol {

    private let quoteRepository: any QuoteRepositoryProtocol
    private let calendarProvider: CalendarProvider

    init(
        quoteRepository: any QuoteRepositoryProtocol,
        calendarProvider: CalendarProvider = CalendarProvider()
    ) {
        self.quoteRepository = quoteRepository
        self.calendarProvider = calendarProvider
    }

    func dailyQuote(
        date: Date,
        timezoneID: String
    ) async throws -> Quote? {
        let dateKey = calendarProvider.localDateString(date, timezoneID: timezoneID)  // yyyy-MM-dd
        let quoteCount = try await quoteRepository.countQuotes()

        guard quoteCount > 0 else { return nil }

        // 稳定日期 Hash(SHA-256 前 4 字节转 Int)
        let hash = stableHash(dateKey)
        let index = hash % quoteCount

        // 查询第 index 条语录(按 sort_order 排序)
        let quotes = try await quoteRepository.fetchQuotes(
            category: nil,
            limit: quoteCount,
            cursor: nil
        )

        guard index < quotes.count else { return quotes.first }
        return quotes[index]
    }

    func fetchQuotes(
        category: QuoteCategory?,
        limit: Int,
        cursor: String?
    ) async throws -> [Quote] {
        try await quoteRepository.fetchQuotes(
            category: category,
            limit: limit,
            cursor: cursor
        )
    }

    func fetchFavorites() async throws -> [Quote] {
        try await quoteRepository.fetchFavorites()
    }

    func addFavorite(quoteID: String) async throws {
        try await quoteRepository.addFavorite(quoteID: quoteID)
    }

    func removeFavorite(quoteID: String) async throws {
        try await quoteRepository.removeFavorite(quoteID: quoteID)
    }

    func isFavorite(quoteID: String) async throws -> Bool {
        try await quoteRepository.isFavorite(quoteID: quoteID)
    }

    // MARK: - 稳定哈希算法

    /// 稳定日期哈希(SHA-256 前 4 字节转 Int,保证跨运行稳定)
    /// 不使用 Swift hashValue(不保证进程间一致性)
    private func stableHash(_ string: String) -> Int {
        let data = Data(string.utf8)
        let hash = SHA256.hash(data: data)
        // 取前 4 字节(大端序)转 UInt32
        let bytes = Array(hash.prefix(4))
        let value = bytes.withUnsafeBufferPointer { buffer -> UInt32 in
            buffer.baseAddress!.withMemoryRebound(to: UInt32.self, capacity: 1) { $0.pointee }
        }
        return Int(value % UInt32(Int.max))  // 保证正数
    }
}
