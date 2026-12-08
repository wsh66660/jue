//
//  HomeView.swift
//  jue
//
//  首页:觉察中心(详细开发文档 §8.2、PRD §3.1 P001)。
//  设计目标:打开 App 后不需要思考,立即就能完成一次觉察记录。
//  结构:顶部区域 / 今日觉察数据 / 核心操作区域 / 最近记录 / 今日状态(PRD §3.1)。
//

import SwiftUI

struct HomeView: View {

    let container: AppContainer

    @State private var viewModel: HomeViewModel

    // 导航
    @State private var showHistory = false
    @State private var showMeditation = false

    // 编辑 sheet
    @State private var showEditor = false
    @State private var editingEvent: AwarenessEvent?

    // 撤销横幅(PRD §3.2:记录后短时间内提供撤销入口)
    @State private var showUndoBanner = false
    @State private var undoBannerGeneration = 0

    init(container: AppContainer) {
        self.container = container
        _viewModel = State(initialValue: HomeViewModel(
            awarenessService: container.awarenessService,
            statisticsService: container.statisticsService,
            journalService: container.journalService,
            meditationService: container.meditationService
        ))
    }

    var body: some View {
        Group {
            if viewModel.isLoading && viewModel.dailyStatistics == nil {
                JUELoadingView(message: "加载今日数据")
            } else {
                content
            }
        }
        .background(JUEColors.background)
        .navigationDestination(isPresented: $showHistory) {
            HistoryView(container: container)
        }
        .fullScreenCover(isPresented: $showMeditation) {
            MeditationFlowView(
                container: container,
                onFlowComplete: { Task { await viewModel.loadToday() } }
            )
        }
        .sheet(isPresented: $showEditor) {
            if let editingEvent {
                AwarenessEventEditorView(
                    event: editingEvent,
                    awarenessService: container.awarenessService,
                    onSaved: { Task { await viewModel.loadToday() } },
                    onDeleted: { Task { await viewModel.loadToday() } }
                )
            }
        }
        .overlay(alignment: .top) {
            if let errorMessage = viewModel.errorMessage {
                messageBanner(text: errorMessage, tone: .error) {
                    viewModel.errorMessage = nil
                }
                .padding(.horizontal, JUESpacing.lg)
                .padding(.top, JUESpacing.sm)
                .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .overlay(alignment: .bottom) {
            if showUndoBanner, viewModel.lastRecordedEventID != nil {
                undoBanner
                    .padding(.horizontal, JUESpacing.lg)
                    .padding(.bottom, JUESpacing.lg)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(JUEAnimation.pageTransition, value: viewModel.errorMessage)
        .animation(JUEAnimation.pageTransition, value: showUndoBanner)
        .task {
            await viewModel.loadToday()
            // 启动发现未结束静坐场次 → 直接进入恢复界面(开发文档 §7.2)
            do {
                if try await container.meditationService.fetchActiveSession() != nil {
                    showMeditation = true
                }
            } catch {
                // 恢复检查失败不影响首页使用
            }
        }
    }

    private var content: some View {
        ScrollView {
            VStack(spacing: JUESpacing.lg) {
                headerSection
                activeMeditationBanner
                TodayCounterCard(statistics: viewModel.dailyStatistics)
                mainActions
                RecentAwarenessList(
                    events: viewModel.recentEvents,
                    resolveCategory: { viewModel.categoryName(for: $0) },
                    resolveContext: { viewModel.contextName(for: $0) },
                    selectEvent: { event in openEditor(event: event) },
                    seeAll: { showHistory = true }
                )
                todayStatusSection
            }
            .padding(.horizontal, JUESpacing.lg)
            .padding(.vertical, JUESpacing.md)
        }
        .scrollIndicators(.hidden)
    }

    // MARK: - 静坐进行中状态条(优化文档 4.1:有活动静坐时首页明确显示当前状态)

    @ViewBuilder
    private var activeMeditationBanner: some View {
        if let session = viewModel.activeSession {
            HStack(spacing: JUESpacing.md) {
                Image(systemName: session.status == .paused ? "pause.circle.fill" : "leaf.fill")
                    .font(.title3)
                    .foregroundStyle(JUEColors.primary)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(session.status == .paused ? "静坐已暂停" : "静坐进行中")
                        .font(JUETypography.sectionHeader)
                        .foregroundStyle(JUEColors.textPrimary)
                    Text("开始于 \(JUEDateFormat.dateTimeString(session.startTime))")
                        .font(JUETypography.caption)
                        .foregroundStyle(JUEColors.textSecondary)
                }
                Spacer()
                Button("去处理") {
                    showMeditation = true
                }
                .juePlainButton()
                .accessibilityHint("进入静坐流程处理当前场次")
            }
            .padding(JUESpacing.md)
            .background(JUEColors.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .accessibilityElement(children: .combine)
        }
    }

    // MARK: - A. 顶部区域(PRD §3.1)

    private var headerSection: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 2) {
                Text("觉 JUE")
                    .font(.title2)
                    .fontWeight(.semibold)
                    .foregroundStyle(JUEColors.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                Text(JUEDateFormat.dateStringWithWeekday(Date()))
                    .font(JUETypography.caption)
                    .foregroundStyle(JUEColors.textSecondary)
                Text(viewModel.greeting)
                    .font(JUETypography.caption)
                    .foregroundStyle(JUEColors.accent)
            }
            Spacer()
            Button {
                showHistory = true
            } label: {
                Image(systemName: "clock.arrow.circlepath")
                    .font(.title3)
                    .foregroundStyle(JUEColors.textSecondary)
                    .frame(width: 44, height: 44)
                    .accessibilityLabel("历史记录")
            }
            .buttonStyle(.plain)
        }
        .padding(.top, JUESpacing.sm)
    }

    // MARK: - C. 核心操作区域(PRD §3.1:两个视觉上明确区分的入口)

    private var mainActions: some View {
        HStack(spacing: JUESpacing.md) {
            // 入口一:静坐
            Button {
                showMeditation = true
            } label: {
                VStack(spacing: JUESpacing.sm) {
                    Image(systemName: "leaf.fill")
                        .font(.system(size: 30, weight: .regular))
                        .accessibilityHidden(true)
                    Text("静坐")
                        .font(JUETypography.sectionHeader)
                        .fontWeight(.semibold)
                    Text("开始一场静坐练习")
                        .font(JUETypography.caption)
                }
                .foregroundStyle(JUEColors.textPrimary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, JUESpacing.xl)
                .background(JUEColors.surface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                .accessibilityElement(children: .combine)
                .accessibilityHint("进入静坐准备")
            }
            .buttonStyle(.plain)

            // 入口二:日常觉察(一键记录,核心动作)
            AwarenessButton(action: { await recordAndShowBanner() })
                .frame(maxWidth: .infinity)
        }
    }

    // MARK: - E. 今日状态(PRD §3.1:中性描述,不作负面警告)

    @ViewBuilder
    private var todayStatusSection: some View {
        let lines = viewModel.todayStatusLines
        if !lines.isEmpty {
            JUECard {
                VStack(alignment: .leading, spacing: JUESpacing.sm) {
                    Text("今日状态")
                        .font(JUETypography.sectionHeader)
                        .foregroundStyle(JUEColors.textSecondary)
                        .accessibilityAddTraits(.isHeader)
                    ForEach(lines, id: \.self) { line in
                        Text(line)
                            .font(JUETypography.body)
                            .foregroundStyle(JUEColors.textPrimary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    // MARK: - 交互

    /// 一键记录 + 撤销横幅(5 秒后自动收起,世代计数防止旧任务熄灭新横幅)
    private func recordAndShowBanner() async -> UUID? {
        let id = await viewModel.recordDailyAwareness()
        guard id != nil else { return nil }
        undoBannerGeneration += 1
        showUndoBanner = true
        let generation = undoBannerGeneration
        Task {
            try? await Task.sleep(for: .seconds(5))
            if undoBannerGeneration == generation {
                showUndoBanner = false
            }
        }
        return id
    }

    private func openEditor(event: AwarenessEvent) {
        editingEvent = event
        showEditor = true
    }

    /// 横幅"补充详情":打开刚记录事件的编辑器
    private func openEditorForLastRecord() {
        guard let lastID = viewModel.lastRecordedEventID else { return }
        if let event = viewModel.recentEvents.first(where: { $0.id == lastID }) {
            openEditor(event: event)
            showUndoBanner = false
        }
    }

    private var undoBanner: some View {
        HStack(spacing: JUESpacing.md) {
            Text("已记录这次觉察")
                .font(JUETypography.caption)
                .foregroundStyle(JUEColors.textPrimary)
            Spacer()
            Button("撤销") {
                Task {
                    await viewModel.undoLastRecord()
                    showUndoBanner = false
                }
            }
            .font(JUETypography.caption)
            .fontWeight(.medium)
            .foregroundStyle(JUEColors.primary)
            .frame(minHeight: 32)
            .accessibilityHint("删除刚记录的这条觉察")
            Button("补充详情") {
                openEditorForLastRecord()
            }
            .font(JUETypography.caption)
            .foregroundStyle(JUEColors.textSecondary)
            .frame(minHeight: 32)
            Button {
                showUndoBanner = false
            } label: {
                Image(systemName: "xmark")
                    .font(.caption)
                    .foregroundStyle(JUEColors.textSecondary)
                    .frame(width: 32, height: 32)
                    .accessibilityLabel("关闭")
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, JUESpacing.lg)
        .padding(.vertical, JUESpacing.sm)
        .background(JUEColors.surface, in: Capsule())
        .shadow(color: Color.black.opacity(0.10), radius: 10, y: 3)
        .accessibilityElement(children: .combine)
    }

    private enum BannerTone {
        case error
    }

    private func messageBanner(text: String, tone: BannerTone, onDismiss: @escaping () -> Void) -> some View {
        HStack(spacing: JUESpacing.md) {
            Image(systemName: "exclamationmark.circle.fill")
                .foregroundStyle(tone == .error ? JUEColors.destructive : JUEColors.accent)
                .accessibilityHidden(true)
            Text(text)
                .font(JUETypography.caption)
                .foregroundStyle(JUEColors.textPrimary)
            Spacer()
            Button(action: onDismiss) {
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
