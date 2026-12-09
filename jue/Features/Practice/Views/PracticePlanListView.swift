//
//  PracticePlanListView.swift
//  jue
//
//  修行计划列表页(V1.1 开发文档 §4.1.2)
//  展示进行中计划 + 今日进度;支持暂停/结束操作
//

import SwiftUI

struct PracticePlanListView: View {

    let container: AppContainer

    @State private var viewModel: PracticePlanListViewModel
    @State private var showEditor = false
    @State private var editingPlanID: UUID?

    init(container: AppContainer) {
        self.container = container
        _viewModel = State(initialValue: PracticePlanListViewModel(
            practiceService: container.practiceService
        ))
    }

    var body: some View {
        Group {
            if viewModel.isLoading && viewModel.plans.isEmpty {
                JUELoadingView(message: "加载修行计划")
            } else if viewModel.plans.isEmpty {
                JUEEmptyState(
                    "calendar.badge.plus",
                    title: "还没有修行计划",
                    message: "创建第一个修行计划,开始你的觉察之旅。"
                )
            } else {
                List {
                    Section("进行中") {
                        ForEach(viewModel.plans) { plan in
                            PracticePlanRow(
                                plan: plan,
                                progress: viewModel.todayProgress.first(where: { $0.plan.id == plan.id })
                            )
                            .contentShape(Rectangle())
                            .onTapGesture {
                                editingPlanID = plan.id
                                showEditor = true
                            }
                            .swipeActions(edge: .trailing) {
                                Button("暂停") {
                                    Task { await viewModel.pausePlan(id: plan.id) }
                                }
                                .tint(JUEColors.secondary)

                                Button("结束", role: .destructive) {
                                    Task { await viewModel.endPlan(id: plan.id) }
                                }
                            }
                            .accessibilityHint("点击查看或编辑计划;左滑暂停或结束")
                        }
                    }

                    if let errorMessage = viewModel.errorMessage {
                        Section {
                            Text(errorMessage)
                                .font(JUETypography.caption)
                                .foregroundStyle(JUEColors.destructive)
                        }
                    }
                }
                .listStyle(.insetGrouped)
            }
        }
        .background(JUEColors.background)
        .navigationTitle("修行计划")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    editingPlanID = nil
                    showEditor = true
                } label: {
                    Image(systemName: "plus")
                }
                .accessibilityLabel("创建新计划")
            }
        }
        .task {
            await viewModel.load()
        }
        .sheet(isPresented: $showEditor) {
            NavigationStack {
                PracticePlanEditorView(
                    container: container,
                    planID: editingPlanID
                )
            }
        }
    }
}

struct PracticePlanRow: View {
    let plan: PracticePlan
    let progress: PracticeProgress?

    var body: some View {
        HStack(spacing: JUESpacing.md) {
            VStack(alignment: .leading, spacing: JUESpacing.xs) {
                Text(plan.name)
                    .font(JUETypography.sectionHeader)
                    .foregroundStyle(JUEColors.textPrimary)

                Text(plan.type.displayName)
                    .font(JUETypography.caption)
                    .foregroundStyle(JUEColors.textSecondary)

                if let progress {
                    HStack(spacing: JUESpacing.sm) {
                        Text(progress.isCompleted ? "今日:已完成" : "今日:尚未记录")
                            .font(JUETypography.caption)
                            .foregroundStyle(progress.isCompleted ? JUEColors.primary : JUEColors.textSecondary)

                        if plan.type == .meditation {
                            Text("\(progress.actualValue / 60) 分钟 / \(plan.targetValue) 分钟")
                                .font(JUETypography.caption)
                                .foregroundStyle(JUEColors.textSecondary)
                        }
                    }
                }
            }

            Spacer()

            Image(systemName: "chevron.right")
                .font(.caption)
                .foregroundStyle(JUEColors.textSecondary)
                .accessibilityHidden(true)
        }
        .padding(.vertical, JUESpacing.sm)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(plan.name),\(plan.type.displayName)")
    }
}
