//
//  HistoryView.swift
//  jue
//
//  历史记录页(PRD §3.6 P006):日期选择器/当日概览/事件列表/筛选/新增。
//  底部操作:新增记录、筛选;导出随 V1.1 提供(完整 JSON 备份已在「我的」)。
//  编辑/删除通过事件编辑器完成(删除含二次确认,PRD §4.6)。
//

import SwiftUI

struct HistoryView: View {

    let container: AppContainer

    @State private var viewModel: HistoryViewModel

    @State private var showFilterSheet = false
    @State private var showEditor = false
    @State private var editingEvent: AwarenessEvent?

    init(container: AppContainer) {
        self.container = container
        _viewModel = State(initialValue: HistoryViewModel(
            awarenessService: container.awarenessService,
            statisticsService: container.statisticsService
        ))
    }

    var body: some View {
        VStack(spacing: 0) {
            headerSection
            eventList
            bottomBar
        }
        .background(JUEColors.background)
        .navigationTitle("历史记录")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await viewModel.loadOptions()
            await viewModel.loadDay()
        }
        .sheet(isPresented: $showFilterSheet) {
            filterPanel
        }
        .sheet(isPresented: $showEditor) {
            if let editingEvent {
                AwarenessEventEditorView(
                    event: editingEvent,
                    awarenessService: container.awarenessService,
                    onSaved: { Task { await viewModel.loadDay() } },
                    onDeleted: { Task { await viewModel.loadDay() } }
                )
            }
        }
        .overlay(alignment: .top) {
            if let errorMessage = viewModel.errorMessage {
                errorBanner(errorMessage)
                    .padding(.horizontal, JUESpacing.lg)
                    .padding(.top, JUESpacing.sm)
            }
        }
        .animation(JUEAnimation.pageTransition, value: viewModel.errorMessage)
    }

    // MARK: - 顶部:日期导航(中文格式)+ 当日概览(PRD §3.6)

    private var headerSection: some View {
        VStack(spacing: JUESpacing.md) {
            // 日期导航:自定义中文格式控件(不依赖系统语言,不会出现英文月份)
            HStack(spacing: JUESpacing.md) {
                Button {
                    Task { await viewModel.shiftSelectedDay(-1) }
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.title3)
                        .foregroundStyle(JUEColors.textSecondary)
                        .frame(width: 44, height: 44)
                        .accessibilityLabel("前一天")
                }
                .buttonStyle(.plain)

                Button {
                    Task { await viewModel.goToToday() }
                } label: {
                    VStack(spacing: 2) {
                        Text(JUEDateFormat.dateStringWithWeekday(viewModel.selectedDate))
                            .font(JUETypography.sectionHeader)
                            .foregroundStyle(JUEColors.textPrimary)
                        Text(viewModel.isToday ? "今天" : "回到今天")
                            .font(JUETypography.caption)
                            .foregroundStyle(viewModel.isToday ? JUEColors.textSecondary : JUEColors.primary)
                    }
                    .frame(maxWidth: .infinity)
                    .accessibilityLabel(viewModel.isToday ? "今天" : "已选 \(JUEDateFormat.dateString(viewModel.selectedDate)),点按回到今天")
                }
                .buttonStyle(.plain)

                Button {
                    Task { await viewModel.shiftSelectedDay(1) }
                } label: {
                    Image(systemName: "chevron.right")
                        .font(.title3)
                        .foregroundStyle(JUEColors.textSecondary)
                        .frame(width: 44, height: 44)
                        .accessibilityLabel("后一天")
                }
                .buttonStyle(.plain)
                .disabled(!viewModel.canGoToNextDay)
                .opacity(viewModel.canGoToNextDay ? 1 : 0.3)
            }

            HStack(spacing: 0) {
                statCell(title: "总觉察", count: viewModel.dayStatistics?.totalCount ?? 0)
                Rectangle()
                    .fill(JUEColors.divider)
                    .frame(width: 1, height: 36)
                    .accessibilityHidden(true)
                statCell(title: "静坐", count: viewModel.dayStatistics?.meditationCount ?? 0)
                Rectangle()
                    .fill(JUEColors.divider)
                    .frame(width: 1, height: 36)
                    .accessibilityHidden(true)
                statCell(title: "日常", count: viewModel.dayStatistics?.dailyCount ?? 0)
            }
            .accessibilityElement(children: .combine)

            Text("静坐时长:\(JUEFormat.durationText(viewModel.dayStatistics?.meditationDuration ?? 0))")
                .font(JUETypography.caption)
                .foregroundStyle(JUEColors.textSecondary)
                .accessibilityLabel("静坐时长 \(JUEFormat.durationText(viewModel.dayStatistics?.meditationDuration ?? 0))")
        }
        .padding(.horizontal, JUESpacing.lg)
        .padding(.vertical, JUESpacing.sm)
    }

    private func statCell(title: String, count: Int) -> some View {
        VStack(spacing: JUESpacing.xs) {
            Text("\(count)")
                .font(.title3)
                .monospacedDigit()
                .foregroundStyle(JUEColors.textPrimary)
            Text(title)
                .font(JUETypography.caption)
                .foregroundStyle(JUEColors.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(title) \(count) 次")
    }

    // MARK: - 中部:事件列表(按时间排序,fetchEvents 已按 event_time 降序)

    @ViewBuilder
    private var eventList: some View {
        if viewModel.isLoading && viewModel.dayStatistics == nil {
            JUELoadingView(message: "加载记录")
        } else if viewModel.events.isEmpty {
            JUEEmptyState(
                viewModel.hasActiveFilters ? "line.3.horizontal.decrease.circle" : "calendar",
                title: viewModel.hasActiveFilters ? "没有符合筛选的记录" : "这天还没有觉察记录",
                message: viewModel.hasActiveFilters ? "调整筛选条件,或清除筛选。" : "下方可新增一条记录。"
            )
        } else {
            ScrollView {
                LazyVStack(spacing: JUESpacing.sm) {
                    ForEach(viewModel.events) { event in
                        Button {
                            editingEvent = event
                            showEditor = true
                        } label: {
                            AwarenessEventRow(
                                event: event,
                                categoryName: viewModel.categoryName(for: event.categoryID),
                                contextName: viewModel.contextName(for: event.contextID)
                            )
                        }
                        .buttonStyle(.plain)
                        .accessibilityHint("编辑这条觉察记录")
                    }
                }
                .padding(.horizontal, JUESpacing.lg)
                .padding(.vertical, JUESpacing.sm)
            }
            .scrollIndicators(.hidden)
        }
    }

    // MARK: - 底部:新增记录 + 筛选(PRD §3.6)

    private var bottomBar: some View {
        HStack(spacing: JUESpacing.md) {
            Button("新增记录") {
                Task {
                    if let id = await viewModel.addRecordNow(),
                       let event = await viewModel.fetchEvent(id: id) {
                        editingEvent = event
                        showEditor = true
                    }
                }
            }
            .jueSecondaryButton()

            Button {
                showFilterSheet = true
            } label: {
                HStack(spacing: JUESpacing.sm) {
                    Image(systemName: "line.3.horizontal.decrease.circle")
                        .accessibilityHidden(true)
                    Text("筛选")
                    if viewModel.hasActiveFilters {
                        Circle()
                            .fill(JUEColors.accent)
                            .frame(width: 8, height: 8)
                            .accessibilityHidden(true)
                    }
                }
            }
            .jueSecondaryButton()
            .accessibilityValue(viewModel.hasActiveFilters ? "筛选条件已生效" : "无筛选条件")
        }
        .padding(.horizontal, JUESpacing.lg)
        .padding(.vertical, JUESpacing.md)
        .overlay(alignment: .top) {
            Rectangle()
                .fill(JUEColors.divider)
                .frame(height: 1)
                .accessibilityHidden(true)
        }
    }

    // MARK: - 筛选面板(PRD §3.6 筛选条件;「完成」时统一应用)

    private var filterPanel: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: JUESpacing.lg) {
                    filterSection(title: "模式") {
                        SelectableChip("不限", isSelected: viewModel.filterMode == nil) {
                            viewModel.filterMode = nil
                        }
                        ForEach(AwarenessMode.allCases, id: \.self) { mode in
                            SelectableChip(mode.displayName, isSelected: viewModel.filterMode == mode) {
                                viewModel.filterMode = mode
                            }
                        }
                    }

                    filterSection(title: "念头分类") {
                        SelectableChip("不限", isSelected: viewModel.filterCategoryID == nil) {
                            viewModel.filterCategoryID = nil
                        }
                        ForEach(viewModel.categories) { category in
                            SelectableChip(category.name, isSelected: viewModel.filterCategoryID == category.id) {
                                viewModel.filterCategoryID = category.id
                            }
                        }
                    }

                    filterSection(title: "觉察场景") {
                        SelectableChip("不限", isSelected: viewModel.filterContextID == nil) {
                            viewModel.filterContextID = nil
                        }
                        ForEach(viewModel.contexts) { context in
                            SelectableChip(context.name, isSelected: viewModel.filterContextID == context.id) {
                                viewModel.filterContextID = context.id
                            }
                        }
                    }

                    filterSection(title: "回归状态") {
                        SelectableChip("不限", isSelected: viewModel.filterReturnStatus == nil) {
                            viewModel.filterReturnStatus = nil
                        }
                        ForEach(ReturnStatus.allCases, id: \.self) { status in
                            SelectableChip(status.displayName, isSelected: viewModel.filterReturnStatus == status) {
                                viewModel.filterReturnStatus = status
                            }
                        }
                    }

                    Button("清除筛选") {
                        viewModel.clearFilters()
                        showFilterSheet = false
                        Task { await viewModel.loadDay() }
                    }
                    .juePlainButton()
                    .frame(maxWidth: .infinity)
                }
                .padding(.horizontal, JUESpacing.lg)
                .padding(.vertical, JUESpacing.md)
            }
            .background(JUEColors.background)
            .navigationTitle("筛选")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") {
                        showFilterSheet = false
                        Task { await viewModel.loadDay() }
                    }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func filterSection<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: JUESpacing.sm) {
            Text(title)
                .font(JUETypography.sectionHeader)
                .foregroundStyle(JUEColors.textPrimary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityAddTraits(.isHeader)
            LazyVGrid(
                columns: [GridItem(.adaptive(minimum: 84, maximum: 132), spacing: JUESpacing.sm)],
                spacing: JUESpacing.sm
            ) {
                content()
            }
        }
    }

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
