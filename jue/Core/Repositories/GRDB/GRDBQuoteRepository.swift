//
//  GRDBQuoteRepository.swift
//  jue
//
//  每日语录数据访问 GRDB 实现(V1.1 开发文档 §4.2.7)
//  语录正文属于应用内置资源;收藏关系持久化
//

import Foundation
import GRDB

struct GRDBQuoteRepository: QuoteRepositoryProtocol {

    private let dbPool: DatabasePool

    init(dbPool: DatabasePool) {
        self.dbPool = dbPool
    }

    func fetchQuotes(
        category: QuoteCategory?,
        limit: Int,
        cursor: String?
    ) async throws -> [Quote] {
        try await dbPool.read { db in
            var query = QuoteRecord.all()

            if let category {
                query = query.filter(Column("category") == category.rawValue)
            }

            if let cursor {
                // Keyset pagination:cursor 为上一页最后一条的 sort_order
                query = query.filter(Column("sort_order") > cursor)
            }

            query = query
                .order(Column("sort_order").asc)
                .limit(limit)

            let records = try query.fetchAll(db)
            return try records.map { try self.toDomain($0) }
        }
    }

    func fetchQuote(id: String) async throws -> Quote? {
        try await dbPool.read { db in
            let record = try QuoteRecord.fetchOne(db, key: id)
            return try record.map { try self.toDomain($0) }
        }
    }

    func fetchFavorites() async throws -> [Quote] {
        try await dbPool.read { db in
            let records = try QuoteFavoriteRecord
                .order(Column("created_at").desc)
                .fetchAll(db)

            var favorites: [Quote] = []
            for favRecord in records {
                if let quoteRecord = try QuoteRecord.fetchOne(db, key: favRecord.quoteID) {
                    favorites.append(try self.toDomain(quoteRecord))
                }
            }
            return favorites
        }
    }

    func addFavorite(quoteID: String) async throws {
        try await dbPool.write { db in
            // 检查是否已收藏(唯一索引 quote_id)
            let existing = try QuoteFavoriteRecord
                .filter(Column("quote_id") == quoteID)
                .fetchOne(db)

            guard existing == nil else { return }  // 已收藏,幂等返回

            try QuoteFavoriteRecord(
                id: UUID().uuidString,
                quoteID: quoteID,
                createdAt: RecordConverters.millis(Date())
            ).insert(db)
        }
    }

    func removeFavorite(quoteID: String) async throws {
        try await dbPool.write { db in
            _ = try QuoteFavoriteRecord
                .filter(Column("quote_id") == quoteID)
                .deleteAll(db)
        }
    }

    func isFavorite(quoteID: String) async throws -> Bool {
        try await dbPool.read { db in
            let count = try QuoteFavoriteRecord
                .filter(Column("quote_id") == quoteID)
                .fetchCount(db)
            return count > 0
        }
    }

    func upsertQuotes(_ quotes: [Quote]) async throws {
        try await dbPool.write { db in
            for quote in quotes {
                // 查询是否已存在
                let existing = try QuoteRecord.fetchOne(db, key: quote.id)

                if existing == nil {
                    // 插入新语录
                    try QuoteRecord(
                        id: quote.id,
                        content: quote.content,
                        author: quote.author,
                        source: quote.source,
                        explanation: quote.explanation,
                        category: quote.category?.rawValue,
                        sortOrder: quote.sortOrder,
                        createdAt: RecordConverters.millis(quote.createdAt)
                    ).insert(db)
                }
                // 已存在则不更新(保护用户数据;未来可扩展版本化更新)
            }
        }
    }

    func countQuotes() async throws -> Int {
        try await dbPool.read { db in
            try QuoteRecord.fetchCount(db)
        }
    }

    // MARK: - Record → Domain 转换辅助

    private func toDomain(_ record: QuoteRecord) throws -> Quote {
        Quote(
            id: record.id,
            content: record.content,
            author: record.author,
            source: record.source,
            explanation: record.explanation,
            category: record.category.flatMap { QuoteCategory(rawValue: $0) },
            sortOrder: record.sortOrder,
            isVerified: false,  // V1 Record 无 is_verified 字段,默认未核实
            createdAt: RecordConverters.date(record.createdAt)
        )
    }
}
