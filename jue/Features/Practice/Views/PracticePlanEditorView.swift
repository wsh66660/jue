//
//  PracticePlanEditorView.swift
//  jue
//
//  修行计划创建/编辑页(V1.1 开发文档 §4.1.3)
//  支持五种计划类型、每日/每周重复、开始/结束日期
//

import SwiftUI

struct PracticePlanEditorView: View {

    let container: AppContainer
    let planID: UUID?

    @State private var viewModel: PracticePlanEditorViewModel
    @Environment(\.dismiss) private var dismiss

    init(container: AppContainer, planID: UUID?) {
        self.container = container
        self.planID = planID
        _viewModel = State(initialValue: PracticePlanEditorViewModel(
            practiceService: container.practiceService
        ))
    }

    var body: some View {
        Form {
            Section("基本信息") {
                TextField("计划名称", text: $viewModel.name)
                    .accessibilityLabel("计划名称输入框")

                TextField("描述(可选)", text: $viewModel.description)
                    .accessibilityLabel("计划描述输入框")

                Picker("计划类型", selection: $viewModel.type) {
                    ForEach(PracticePlanType.allCases, id: \.self) { type in
                        Text(type.displayName).tag(type)
                    }
                }
                .accessibilityLabel("计划类型选择器")
            }

            Section("目标设置") {
                Picker("目标类型", selection: $viewModel.targetUnit) {
                    ForEach(PracticeTargetUnit.allCases, id: \.self) { unit in
                        Text(unit.displayName).tag(unit)
                    }
                }
                .accessibilityLabel("目标类型选择器")

                Stepper("目标值:\(viewModel.targetValue)", value: $viewModel.targetValue, in: 1...999)
                    .accessibilityLabel("目标值步进器,当前值 \(viewModel.targetValue)")
            }

            Section("重复规则") {
                Picker("重复类型", selection: $viewModel.repeatType) {
                    Text("每天").tag(RepeatType.daily)
                    Text("每周").tag(RepeatType.weekly)
                    Text("指定星期").tag(RepeatType.selectedWeekdays)
                }
                .accessibilityLabel("重复类型选择器")

                if viewModel.repeatType == .selectedWeekdays {
                    WeekdaySelector(selectedWeekdays: $viewModel.selectedWeekdays)
                }
            }

            Section("日期范围") {
                TextField("开始日期(yyyy-MM-dd)", text: $viewModel.startDate)
                    .accessibilityLabel("开始日期输入框")

                TextField("结束日期(可选,yyyy-MM-dd)", text: $viewModel.endDate)
                    .accessibilityLabel("结束日期输入框")
            }

            if let errorMessage = viewModel.errorMessage {
                Section {
                    Text(errorMessage)
                        .font(JUETypography.caption)
                        .foregroundStyle(JUEColors.destructive)
                }
            }
        }
        .navigationTitle(planID == nil ? "创建计划" : "编辑计划")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("保存") {
                    Task {
                        if await viewModel.save() {
                            dismiss()
                        }
                    }
                }
                .disabled(viewModel.isLoading || viewModel.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .task {
            if let planID {
                await viewModel.loadPlan(id: planID)
            }
        }
    }
}

struct WeekdaySelector: View {
    @Binding var selectedWeekdays: [Int]  // 1=周一...7=周日

    private let weekdays: [(Int, String)] = [
        (1, "周一"), (2, "周二"), (3, "周三"),
        (4, "周四"), (5, "周五"), (6, "周六"), (7, "周日")
    ]

    var body: some View {
        VStack(spacing: JUESpacing.sm) {
            ForEach(weekdays, id: \.0) { day in
                Toggle(isOn: Binding(
                    get: { selectedWeekdays.contains(day.0) },
                    set: { isOn in
                        if isOn {
                            if !selectedWeekdays.contains(day.0) {
                                selectedWeekdays.append(day.0)
                                selectedWeekdays.sort()
                            }
                        } else {
                            selectedWeekdays.removeAll { $0 == day.0 }
                        }
                    }
                )) {
                    Text(day.1)
                        .font(JUETypography.body)
                }
                .accessibilityLabel("选择\(day.1)")
            }
        }
        .padding(.vertical, JUESpacing.sm)
    }
}
