//
//  PracticeCenterView.swift
//  jue
//
//  修行中心(PRD §2.1 修行 tab)。
//  V1.0 提供今日实践摘要;修行计划/修行日记/每日语录随 V1.1 提供
//  (开发文档 §13 第二阶段「完整修行系统」)。
//  状态描述保持中性,不作负面警告(PRD §3.1 E)。
//

import SwiftUI

struct PracticeCenterView: View {

    let container: AppContainer

    @State private var todayStatistics: DailyStatistics?
    @State private var isLoading = false
    @State private var errorMessage: String?

    var body: some View {
        ScrollView {
            VStack(spacing: JUESpacing.lg) {
                if isLoading && todayStatistics == nil {
                    JUELoadingView(message: "加载今日实践")
                } else {
                    todaySummaryCard

                    if let errorMessage {
                        Text(errorMessage)
                            .font(JUETypography.caption)
                            .foregroundStyle(JUEColors.destructive)
                            .multilineTextAlignment(.center)
                            .accessibilityLabel("加载失败:\(errorMessage)")
                    }
                }

                // V1.1 修行日记入口
                journalEntryCard

                // V1.1 修行计划入口
                practicePlanEntryCard

                // V1.1 每日语录入口
                quoteEntryCard

                upcomingSection
            }
            .padding(.horizontal, JUESpacing.lg)
            .padding(.vertical, JUESpacing.md)
        }
        .background(JUEColors.background)
        .navigationTitle("修行")
        .task {
            await loadToday()
        }
    }

    // MARK: - 今日实践摘要

    private var todaySummaryCard: some View {
        JUECard {
            VStack(spacing: JUESpacing.md) {
                Text("今日实践")
                    .font(JUETypography.sectionHeader)
                    .foregroundStyle(JUEColors.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityAddTraits(.isHeader)

                HStack(spacing: 0) {
                    summaryCell(value: JUEFormat.durationText(todayStatistics?.meditationDuration ?? 0), title: "静坐时长")
                    Rectangle()
                        .fill(JUEColors.divider)
                        .frame(width: 1, height: 36)
                        .accessibilityHidden(true)
                    summaryCell(value: "\(todayStatistics?.sessionCount ?? 0)", title: "静坐场次")
                    Rectangle()
                        .fill(JUEColors.divider)
                        .frame(width: 1, height: 36)
                        .accessibilityHidden(true)
                    summaryCell(value: "\(todayStatistics?.totalCount ?? 0)", title: "总觉察")
                }

                Text(todayStatusText)
                    .font(JUETypography.caption)
                    .foregroundStyle(JUEColors.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private func summaryCell(value: String, title: String) -> some View {
        VStack(spacing: JUESpacing.xs) {
            Text(value)
                .font(.title3)
                .fontWeight(.semibold)
                .monospacedDigit()
                .foregroundStyle(JUEColors.textPrimary)
            Text(title)
                .font(JUETypography.caption)
                .foregroundStyle(JUEColors.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(title) \(value)")
    }

    /// 中性状态描述(不显示为负面警告)
    private var todayStatusText: String {
        guard let stats = todayStatistics else { return "" }
        if stats.meditationDuration > 0 {
            return "今日静坐 \(JUEFormat.durationText(stats.meditationDuration)),觉察 \(stats.meditationCount) 次"
        }
        if stats.totalCount > 0 {
            return "今日已记录觉察 \(stats.totalCount) 次"
        }
        return "静坐与日常觉察,随时可以开始"
    }

    // MARK: - V1.1 功能预告(中性措辞)

    private var upcomingSection: some View {
        VStack(spacing: JUESpacing.sm) {
            featurePreviewRow(icon: "list.bullet", title: "修行计划", note: "制定自己的训练计划与节奏")
            featurePreviewRow(icon: "square.and.pencil", title: "修行日记", note: "每日复盘与感悟记录")
            featurePreviewRow(icon: "text.bubble", title: "每日语录", note: "经典语录与提醒")
        }
    }

    private func featurePreviewRow(icon: String, title: String, note: String) -> some View {
        HStack(spacing: JUESpacing.md) {
            Image(systemName: icon)
                .foregroundStyle(JUEColors.textSecondary)
                .frame(width: 24)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(JUETypography.body)
                    .foregroundStyle(JUEColors.textPrimary)
                Text(note)
                    .font(JUETypography.caption)
                    .foregroundStyle(JUEColors.textSecondary)
            }
            Spacer()
            Text("下一版本")
                .font(JUETypography.caption)
                .foregroundStyle(JUEColors.textSecondary)
                .padding(.horizontal, JUESpacing.sm)
                .padding(.vertical, 2)
                .background(JUEColors.secondary, in: Capsule())
        }
        .padding(JUESpacing.md)
        .background(JUEColors.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(title),\(note),下一版本提供")
    }

    // MARK: - V1.1 修行日记入口

    private var journalEntryCard: some View {
        NavigationLink {
            JournalListView(container: container)
        } label: {
            HStack(spacing: JUESpacing.md) {
                Image(systemName: "book.closed.fill")
                    .font(.title3)
                    .foregroundStyle(JUEColors.primary)
                    .frame(width: 32)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text("修行日记")
                        .font(JUETypography.sectionHeader)
                        .foregroundStyle(JUEColors.textPrimary)
                    Text("记录今天的觉察与感悟,支持自动保存")
                        .font(JUETypography.caption)
                        .foregroundStyle(JUEColors.textSecondary)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption)
                    .foregroundStyle(JUEColors.textSecondary)
                    .accessibilityHidden(true)
            }
            .padding(JUESpacing.md)
            .background(JUEColors.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .accessibilityElement(children: .combine)
            .accessibilityHint("打开修行日记列表")
        }
    }

    // MARK: - V1.1 修行计划入口

    private var practicePlanEntryCard: some View {
        NavigationLink {
            PracticePlanListView(container: container)
        } label: {
            HStack(spacing: JUESpacing.md) {
                Image(systemName: "calendar.badge.checkmark")
                    .font(.title3)
                    .foregroundStyle(JUEColors.primary)
                    .frame(width: 32)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text("修行计划")
                        .font(JUETypography.sectionHeader)
                        .foregroundStyle(JUEColors.textPrimary)
                    Text("设置每日静坐/觉察/日记目标,长期观察修行进度")
                        .font(JUETypography.caption)
                        .foregroundStyle(JUEColors.textSecondary)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption)
                    .foregroundStyle(JUEColors.textSecondary)
                    .accessibilityHidden(true)
            }
            .padding(JUESpacing.md)
            .background(JUEColors.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .accessibilityElement(children: .combine)
            .accessibilityHint("打开修行计划列表")
        }
    }

    // MARK: - V1.1 每日语录入口

    private var quoteEntryCard: some View {
        NavigationLink {
            QuoteCenterView(container: container)
        } label: {
            HStack(spacing: JUESpacing.md) {
                Image(systemName: "text.bubble.fill")
                    .font(.title3)
                    .foregroundStyle(JUEColors.primary)
                    .frame(width: 32)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text("每日语录")
                        .font(JUETypography.sectionHeader)
                        .foregroundStyle(JUEColors.textPrimary)
                    Text("经典语录与提醒,支持收藏与分类浏览")
                        .font(JUETypography.caption)
                        .foregroundStyle(JUEColors.textSecondary)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption)
                    .foregroundStyle(JUEColors.textSecondary)
                    .accessibilityHidden(true)
            }
            .padding(JUESpacing.md)
            .background(JUEColors.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .accessibilityElement(children: .combine)
            .accessibilityHint("打开每日语录中心")
        }
    }

    // MARK: - 加载

    private func loadToday() async {
        isLoading = true
        defer { isLoading = false }
        do {
            todayStatistics = try await container.statisticsService.getDailyStatistics(
                date: Date(),
                timezoneID: TimeZone.current.identifier
            )
            errorMessage = nil
        } catch {
            errorMessage = error.jueDisplayMessage
        }
    }
}
