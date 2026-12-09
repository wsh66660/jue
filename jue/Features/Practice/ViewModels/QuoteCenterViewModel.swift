//
//  QuoteCenterViewModel.swift
//  jue
//
//  每日语录中心 ViewModel
//  每日推荐 + 分类浏览 + 收藏列表
//

import Foundation
import Observation

@MainActor
@Observable
final class QuoteCenterViewModel {

    // MARK: - 状态

    private(set) var dailyQuote: Quote?
    private(set) var quotes: [Quote] = []
    private(set) var favorites: [Quote] = []
    private(set) var selectedCategory: QuoteCategory?
    var isLoading = false
    var errorMessage: String?

    // MARK: - 依赖

    private let quoteService: any QuoteServiceProtocol
    private let dateProvider: any DateProvider

    init(
        quoteService: any QuoteServiceProtocol,
        dateProvider: any DateProvider = SystemDateProvider()
    ) {
        self.quoteService = quoteService
        self.dateProvider = dateProvider
    }

    // MARK: - 加载

    func loadDailyQuote() async {
        isLoading = true
        defer { isLoading = false }

        do {
            let now = dateProvider.now
            let timezoneID = TimeZone.current.identifier
            dailyQuote = try await quoteService.dailyQuote(date: now, timezoneID: timezoneID)
            errorMessage = nil
        } catch {
            errorMessage = error.jueDisplayMessage
        }
    }

    func loadQuotes(category: QuoteCategory? = nil) async {
        isLoading = true
        defer { isLoading = false }

        do {
            selectedCategory = category
            quotes = try await quoteService.fetchQuotes(
                category: category,
                limit: 50,
                cursor: nil
            )
            errorMessage = nil
        } catch {
            errorMessage = error.jueDisplayMessage
        }
    }

    func loadFavorites() async {
        isLoading = true
        defer { isLoading = false }

        do {
            favorites = try await quoteService.fetchFavorites()
            errorMessage = nil
        } catch {
            errorMessage = error.jueDisplayMessage
        }
    }

    // MARK: - 收藏操作

    func toggleFavorite(quoteID: String) async {
        do {
            let isFav = try await quoteService.isFavorite(quoteID: quoteID)
            if isFav {
                try await quoteService.removeFavorite(quoteID: quoteID)
            } else {
                try await quoteService.addFavorite(quoteID: quoteID)
            }
            // 重新加载收藏列表
            await loadFavorites()
        } catch {
            errorMessage = error.jueDisplayMessage
        }
    }

    func isFavorite(quoteID: String) async -> Bool {
        do {
            return try await quoteService.isFavorite(quoteID: quoteID)
        } catch {
            return false
        }
    }
}
