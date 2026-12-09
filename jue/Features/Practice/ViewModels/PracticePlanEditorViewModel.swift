//
//  PracticePlanEditorViewModel.swift
//  jue
//
//  修行计划创建/编辑 ViewModel
//  支持五种计划类型、每日/每周重复、开始/结束日期
//

import Foundation
import Observation

@MainActor
@Observable
final class PracticePlanEditorViewModel {

    // MARK: - 表单状态

    var name: String = ""
    var description: String = ""
    var type: PracticePlanType = .meditation
    var targetValue: Int = 15
    var targetUnit: PracticeTargetUnit = .minutes
    var repeatType: RepeatType = .daily
    var selectedWeekdays: [Int] = []  // 1=周一...7=周日
    var startDate: String = ""
    var endDate: String = ""

    // MARK: - 状态

    var isEditing = false
    var editingPlanID: UUID?
    var isLoading = false
    var errorMessage: String?

    // MARK: - 依赖

    private let practiceService: any PracticeServiceProtocol
    private let calendarProvider: CalendarProvider
    private let dateProvider: any DateProvider

    init(
        practiceService: any PracticeServiceProtocol,
        calendarProvider: CalendarProvider = CalendarProvider(),
        dateProvider: any DateProvider = SystemDateProvider()
    ) {
        self.practiceService = practiceService
        self.calendarProvider = calendarProvider
        self.dateProvider = dateProvider

        // 默认开始日期为今天
        let now = dateProvider.now
        let timezoneID = TimeZone.current.identifier
        startDate = calendarProvider.localDateString(now, timezoneID: timezoneID)
    }

    func loadPlan(id: UUID) async {
        isLoading = true
        defer { isLoading = false }

        do {
            guard let plan = try await practiceService.fetchPlans(status: nil).first(where: { $0.id == id }) else {
                errorMessage = "找不到对应的修行计划"
                return
            }

            isEditing = true
            editingPlanID = id
            name = plan.name
            description = plan.description ?? ""
            type = plan.type
            targetValue = plan.targetValue
            targetUnit = plan.targetUnit
            repeatType = plan.repeatRule.type
            selectedWeekdays = plan.repeatRule.weekdays
            startDate = plan.startDate
            endDate = plan.endDate ?? ""
            errorMessage = nil
        } catch {
            errorMessage = error.jueDisplayMessage
        }
    }

    func save() async -> Bool {
        guard !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            errorMessage = "请输入计划名称"
            return false
        }
        guard targetValue > 0 else {
            errorMessage = "目标值必须大于 0"
            return false
        }

        isLoading = true
        defer { isLoading = false }

        do {
            let repeatRule = RepeatRule(type: repeatType, weekdays: selectedWeekdays)

            if isEditing, let planID = editingPlanID {
                // 更新现有计划
                try await practiceService.updatePlan(
                    id: planID,
                    name: name,
                    description: description.isEmpty ? nil : description,
                    targetValue: targetValue,
                    targetUnit: targetUnit,
                    repeatRule: repeatRule,
                    endDate: endDate.isEmpty ? nil : endDate
                )
            } else {
                // 创建新计划
                _ = try await practiceService.createPlan(
                    name: name,
                    description: description.isEmpty ? nil : description,
                    type: type,
                    targetValue: targetValue,
                    targetUnit: targetUnit,
                    repeatRule: repeatRule,
                    startDate: startDate,
                    endDate: endDate.isEmpty ? nil : endDate
                )
            }
            return true
        } catch {
            errorMessage = error.jueDisplayMessage
            return false
        }
    }
}
