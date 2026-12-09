//
//  QuoteCenterView.swift
//  jue
//
//  每日语录中心(V1.1 开发文档 §4.2.2)
//  每日推荐 + 分类浏览 + 收藏列表
//

import SwiftUI

struct QuoteCenterView: View {

    let container: AppContainer

    @State private var viewModel: QuoteCenterViewModel
    @State private var selectedTab = 0  // 0=每日推荐, 1=分类浏览, 2=收藏

    init(container: AppContainer) {
        self.container = container
        _viewModel = State(initialValue: QuoteCenterViewModel(
            quoteService: container.quoteService
        ))
    }

    var body: some View {
        VStack(spacing: 0) {
            // 顶部 Tab 切换
            Picker("", selection: $selectedTab) {
                Text("每日推荐").tag(0)
                Text("分类浏览").tag(1)
                Text("收藏").tag(2)
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, JUESpacing.lg)
            .padding(.vertical, JUESpacing.sm)
            .accessibilityLabel("语录中心视图切换")

            // 内容区
            ScrollView {
                VStack(spacing: JUESpacing.lg) {
                    switch selectedTab {
                    case 0:
                        dailyQuoteSection
                    case 1:
                        categoryBrowseSection
                    default:
                        favoritesSection
                    }

                    if let errorMessage = viewModel.errorMessage {
                        Text(errorMessage)
                            .font(JUETypography.caption)
                            .foregroundStyle(JUEColors.destructive)
                            .multilineTextAlignment(.center)
                    }
                }
                .padding(.horizontal, JUESpacing.lg)
                .padding(.vertical, JUESpacing.md)
            }
        }
        .background(JUEColors.background)
        .navigationTitle("每日语录")
        .task {
            await viewModel.loadDailyQuote()
            await viewModel.loadQuotes()
            await viewModel.loadFavorites()
        }
        .onChange(of: selectedTab) { _, newTab in
            Task {
                switch newTab {
                case 0: await viewModel.loadDailyQuote()
                case 1: await viewModel.loadQuotes()
                default: await viewModel.loadFavorites()
                }
            }
        }
    }

    // MARK: - 每日推荐

    private var dailyQuoteSection: some View {
        Group {
            if viewModel.isLoading && viewModel.dailyQuote == nil {
                JUELoadingView(message: "加载今日语录")
            } else if let quote = viewModel.dailyQuote {
                QuoteCard(quote: quote, isFavorite: nil)  // 收藏状态异步加载
            } else {
                JUEEmptyState(
                    "text.bubble",
                    title: "暂无每日语录",
                    message: "语录资源尚未导入。"
                )
            }
        }
    }

    // MARK: - 分类浏览

    private var categoryBrowseSection: some View {
        VStack(spacing: JUESpacing.md) {
            // 分类选择器
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: JUESpacing.sm) {
                    CategoryChip(title: "全部", isSelected: viewModel.selectedCategory == nil) {
                        Task { await viewModel.loadQuotes(category: nil) }
                    }
                    ForEach(QuoteCategory.allCases, id: \.self) { category in
                        CategoryChip(title: category.displayName, isSelected: viewModel.selectedCategory == category) {
                            Task { await viewModel.loadQuotes(category: category) }
                        }
                    }
                }
                .padding(.horizontal, JUESpacing.lg)
            }

            // 语录列表
            if viewModel.quotes.isEmpty && !viewModel.isLoading {
                JUEEmptyState(
                    "text.bubble",
                    title: "该分类暂无语录",
                    message: "尝试其他分类或等待资源更新。"
                )
            } else {
                LazyVStack(spacing: JUESpacing.md) {
                    ForEach(viewModel.quotes) { quote in
                        QuoteCard(quote: quote, isFavorite: nil)
                            .onAppear {
                                Task {
                                    let isFav = await viewModel.isFavorite(quoteID: quote.id)
                                    // 简化:不更新 UI,仅用于未来扩展
                                    _ = isFav
                                }
                            }
                    }
                }
            }
        }
    }

    // MARK: - 收藏列表

    private var favoritesSection: some View {
        Group {
            if viewModel.favorites.isEmpty && !viewModel.isLoading {
                JUEEmptyState(
                    "heart",
                    title: "还没有收藏语录",
                    message: "在分类浏览中收藏喜欢的语录。"
                )
            } else {
                LazyVStack(spacing: JUESpacing.md) {
                    ForEach(viewModel.favorites) { quote in
                        QuoteCard(
                            quote: quote,
                            isFavorite: true,
                            onToggleFavorite: {
                                Task { await viewModel.toggleFavorite(quoteID: quote.id) }
                            }
                        )
                    }
                }
            }
        }
    }
}

// MARK: - 语录卡片

struct QuoteCard: View {
    let quote: Quote
    let isFavorite: Bool?
    var onToggleFavorite: (() -> Void)? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: JUESpacing.md) {
            // 语录正文
            Text(quote.content)
                .font(JUETypography.body)
                .foregroundStyle(JUEColors.textPrimary)
                .multilineTextAlignment(.leading)

            // 作者与出处
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    if let author = quote.author {
                        Text("—— \(author)")
                            .font(JUETypography.caption)
                            .foregroundStyle(JUEColors.textSecondary)
                    }
                    if let source = quote.source {
                        Text(source)
                            .font(JUETypography.caption)
                            .foregroundStyle(JUEColors.textSecondary)
                    }
                    if !quote.isVerified {
                        Text("(出处待核实)")
                            .font(JUETypography.caption)
                            .foregroundStyle(JUEColors.textSecondary)
                            .italic()
                    }
                }
                Spacer()
                // 收藏按钮
                if let onToggle = onToggleFavorite {
                    Button {
                        onToggle()
                    } label: {
                        Image(systemName: isFavorite == true ? "heart.fill" : "heart")
                            .font(.title3)
                            .foregroundStyle(isFavorite == true ? JUEColors.destructive : JUEColors.textSecondary)
                            .frame(width: 44, height: 44)
                            .accessibilityLabel(isFavorite == true ? "取消收藏" : "收藏语录")
                    }
                    .buttonStyle(.plain)
                }
            }

            // 白话解释(可展开)
            if let explanation = quote.explanation, !explanation.isEmpty {
                DisclosureGroup {
                    Text(explanation)
                        .font(JUETypography.caption)
                        .foregroundStyle(JUEColors.textSecondary)
                        .padding(.top, JUESpacing.sm)
                } label: {
                    Text("查看解释")
                        .font(JUETypography.caption)
                        .foregroundStyle(JUEColors.primary)
                }
            }
        }
        .padding(JUESpacing.md)
        .background(JUEColors.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("语录:\(quote.content)")
    }
}

// MARK: - 分类 Chip

struct CategoryChip: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(JUETypography.caption)
                .foregroundStyle(isSelected ? JUEColors.primary : JUEColors.textSecondary)
                .padding(.horizontal, JUESpacing.md)
                .padding(.vertical, JUESpacing.sm)
                .background(
                    isSelected ? JUEColors.primary.opacity(0.15) : JUEColors.surface,
                    in: Capsule()
                )
                .overlay(
                    Capsule().stroke(isSelected ? JUEColors.primary : Color.clear, lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("分类:\(title)")
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }
}
