//
//  StatisticsView.swift
//  jue
//
//  统计中心(PRD §3.7 P007、详细开发文档 §8.9)。
//  四个时间维度:日/周/月/年,支持上一周期导航。
//  图表使用 Swift Charts(开发文档 §1.1);支持空数据与少量数据状态(PRD §3.8);
//  图表提供文本摘要供 VoiceOver 使用(开发文档 §10.7)。
//

import SwiftUI
import Charts

struct StatisticsView: View {

    @State private var viewModel: StatisticsViewModel

    init(container: AppContainer) {
        _viewModel = State(initialValue: StatisticsViewModel(statisticsService: container.statisticsService))
    }

    var body: some View {
        ScrollView {
            VStack(spacing: JUESpacing.lg) {
                periodSelector

                if viewModel.isLoading && viewModel.summaryItems.isEmpty {
                    JUELoadingView(message: "加载统计")
                } else if viewModel.isPeriodEmpty {
                    JUEEmptyState(
                        "chart.bar",
                        title: "该时间段还没有觉察记录",
                        message: "在首页完成记录后,这里会出现你的统计。"
                    )
                } else {
                    summaryCard

                    if !viewModel.trendPoints.isEmpty {
                        trendChartCard
                    }

                    if !viewModel.categoryDistribution.isEmpty {
                        categoryChartCard
                    }

                    metricsFootnote
                }
            }
            .padding(.horizontal, JUESpacing.lg)
            .padding(.vertical, JUESpacing.md)
        }
        .background(JUEColors.background)
        .navigationTitle("统计")
        .task {
            await viewModel.load()
        }
        .onChange(of: viewModel.period) { _, _ in
            Task { await viewModel.load() }
        }
        .overlay(alignment: .top) {
            if let errorMessage = viewModel.errorMessage {
                errorBanner(errorMessage)
                    .padding(.horizontal, JUESpacing.lg)
                    .padding(.top, JUESpacing.sm)
            }
        }
    }

    // MARK: - 周期选择(分段控件 + 上/下周期导航)

    private var periodSelector: some View {
        VStack(spacing: JUESpacing.sm) {
            Picker("统计周期", selection: $viewModel.period) {
                ForEach(StatisticsPeriod.allCases, id: \.self) { period in
                    Text(period.displayName).tag(period)
                }
            }
            .pickerStyle(.segmented)
            .accessibilityLabel("统计周期选择")

            HStack(spacing: JUESpacing.lg) {
                Button {
                    Task { await viewModel.goPrevious() }
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.title3)
                        .foregroundStyle(JUEColors.textSecondary)
                        .frame(width: 44, height: 44)
                        .accessibilityLabel("上一周期")
                }
                .buttonStyle(.plain)

                Text(viewModel.periodTitle)
                    .font(JUETypography.sectionHeader)
                    .foregroundStyle(JUEColors.textPrimary)
                    .frame(maxWidth: .infinity)
                    .multilineTextAlignment(.center)
                    .accessibilityAddTraits(.isHeader)

                Button {
                    Task { await viewModel.goNext() }
                } label: {
                    Image(systemName: "chevron.right")
                        .font(.title3)
                        .foregroundStyle(JUEColors.textSecondary)
                        .frame(width: 44, height: 44)
                        .accessibilityLabel("下一周期")
                }
                .buttonStyle(.plain)
                .disabled(!viewModel.canGoNext)
                .opacity(viewModel.canGoNext ? 1 : 0.3)
            }
        }
    }

    // MARK: - 汇总卡片(3×2 网格)

    private var summaryCard: some View {
        JUECard {
            LazyVGrid(
                columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())],
                spacing: JUESpacing.lg
            ) {
                ForEach(Array(viewModel.summaryItems.enumerated()), id: \.offset) { _, item in
                    summaryStatCell(item)
                }
            }
        }
    }

    private func summaryStatCell(_ item: (title: String, value: String)) -> some View {
        VStack(spacing: JUESpacing.xs) {
            Text(item.value)
                .font(.title3)
                .fontWeight(.semibold)
                .monospacedDigit()
                .foregroundStyle(JUEColors.textPrimary)
            Text(item.title)
                .font(JUETypography.caption)
                .foregroundStyle(JUEColors.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(item.title) \(item.value)")
    }

    // MARK: - 趋势折线图(周/月:按日;年:按月)

    private var trendChartCard: some View {
        JUECard {
            VStack(alignment: .leading, spacing: JUESpacing.md) {
                Text(trendTitle)
                    .font(JUETypography.sectionHeader)
                    .foregroundStyle(JUEColors.textPrimary)
                    .accessibilityAddTraits(.isHeader)

                Chart {
                    ForEach(viewModel.trendPoints) { point in
                        LineMark(
                            x: .value("日期", point.date),
                            y: .value("静坐觉察", point.meditationCount)
                        )
                        .foregroundStyle(JUEColors.primary)

                        LineMark(
                            x: .value("日期", point.date),
                            y: .value("日常觉察", point.dailyCount)
                        )
                        .foregroundStyle(JUEColors.accent)
                    }
                }
                .frame(height: 180)
                // 图表文本摘要(VoiceOver,开发文档 §10.7)
                .accessibilityLabel(trendSummaryText)

                // 手动图例(直接颜色样式不自动生成图例)
                HStack(spacing: JUESpacing.lg) {
                    legendItem(color: JUEColors.primary, text: "静坐觉察")
                    legendItem(color: JUEColors.accent, text: "日常觉察")
                }
                .accessibilityHidden(true)
            }
        }
    }

    private func legendItem(color: Color, text: String) -> some View {
        HStack(spacing: JUESpacing.xs) {
            Circle()
                .fill(color)
                .frame(width: 8, height: 8)
            Text(text)
                .font(JUETypography.caption)
                .foregroundStyle(JUEColors.textSecondary)
        }
    }

    private var trendTitle: String {
        switch viewModel.period {
        case .year: return "每月觉察趋势"
        default: return "每日觉察趋势"
        }
    }

    private var trendSummaryText: String {
        let points = viewModel.trendPoints
        let meditation = points.reduce(0) { $0 + $1.meditationCount }
        let daily = points.reduce(0) { $0 + $1.dailyCount }
        return "觉察趋势图:静坐觉察共 \(meditation) 次,日常觉察共 \(daily) 次,共 \(points.count) 个数据点"
    }

    // MARK: - 念头分类分布(横向柱状图)

    private var categoryChartCard: some View {
        JUECard {
            VStack(alignment: .leading, spacing: JUESpacing.md) {
                Text("念头分类分布")
                    .font(JUETypography.sectionHeader)
                    .foregroundStyle(JUEColors.textPrimary)
                    .accessibilityAddTraits(.isHeader)

                Chart {
                    // 元素按值捕获(enumerated),避免 indices 区间与数组在异步刷新间失配导致越界
                    ForEach(Array(viewModel.categoryDistribution.enumerated()), id: \.offset) { _, item in
                        categoryBar(item)
                    }
                }
                .frame(height: CGFloat(max(120, viewModel.categoryDistribution.count * 36)))
                .accessibilityLabel(categorySummaryText)
            }
        }
    }

    private func categoryBar(_ item: CategoryStatistics) -> some ChartContent {
        BarMark(
            x: .value("次数", item.count),
            y: .value("分类", item.name)
        )
        .foregroundStyle(JUEColors.primary)
        .annotation(position: .trailing) {
            Text("\(item.count)")
                .font(JUETypography.caption)
                .foregroundStyle(JUEColors.textSecondary)
        }
    }

    private var categorySummaryText: String {
        let top = viewModel.categoryDistribution.prefix(5)
            .map { "\($0.name) \($0.count) 次" }
            .joined(separator:",")
        return "念头分类分布: \(top)"
    }

    // MARK: - 指标说明(优化文档 4.7:轻量解释统计口径,避免误解)

    private var metricsFootnote: some View {
        JUECard {
            VStack(alignment: .leading, spacing: JUESpacing.sm) {
                Text("指标说明")
                    .font(JUETypography.sectionHeader)
                    .foregroundStyle(JUEColors.textSecondary)
                    .accessibilityAddTraits(.isHeader)
                footnoteRow("有效静坐时长", "总静坐时间减去暂停区间;跨午夜的静坐按自然日分摊。")
                footnoteRow("觉察密度", "静坐期间每小时记录的觉察次数;无静坐时长时不显示。")
                footnoteRow("回归率", "在已填写回归状态的记录中,标记为已回归的比例;未填写不计入分母。")
                Text("统计只描述客观记录;觉察次数不代表修行水平。")
                    .font(JUETypography.caption)
                    .foregroundStyle(JUEColors.textSecondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func footnoteRow(_ title: String, _ text: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(JUETypography.caption)
                .fontWeight(.medium)
                .foregroundStyle(JUEColors.textPrimary)
            Text(text)
                .font(JUETypography.caption)
                .foregroundStyle(JUEColors.textSecondary)
        }
    }

    // MARK: - 错误横幅

    private func errorBanner(_ text: String) -> some View {
        HStack(spacing: JUESpacing.md) {
            Image(systemName: "exclamationmark.circle.fill")
                .foregroundStyle(JUEColors.destructive)
                .accessibilityHidden(true)
            Text(text)
                .font(JUETypography.caption)
                .foregroundStyle(JUEColors.textPrimary)
            Spacer()
            Button {
                viewModel.errorMessage = nil
            } label: {
                Image(systemName: "xmark")
                    .font(.caption)
                    .foregroundStyle(JUEColors.textSecondary)
                    .frame(width: 32, height: 32)
                    .accessibilityLabel("关闭提示")
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, JUESpacing.lg)
        .padding(.vertical, JUESpacing.sm)
        .background(JUEColors.surface, in: Capsule())
        .shadow(color: Color.black.opacity(0.10), radius: 10, y: 3)
        .accessibilityElement(children: .combine)
    }
}
