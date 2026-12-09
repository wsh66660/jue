//
//  PracticePlanListViewModel.swift
//  jue
//
//  修行计划列表 ViewModel
//  加载计划列表 + 今日进度计算
//

import Foundation
import Observation

@MainActor
@Observable
final class PracticePlanListViewModel {

    private(set) var plans: [PracticePlan] = []
    private(set) var todayProgress: [PracticeProgress] = []
    var isLoading = false
    var errorMessage: String?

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
    }

    func load() async {
        isLoading = true
        defer { isLoading = false }

        do {
            let now = dateProvider.now
            let timezoneID = TimeZone.current.identifier

            async let plansTask = practiceService.fetchPlans(status: .active)
            async let progressTask = practiceService.fetchDailyProgress(date: now, timezoneID: timezoneID)

            plans = try await plansTask
            todayProgress = try await progressTask
            errorMessage = nil
        } catch {
            errorMessage = error.jueDisplayMessage
        }
    }

    func pausePlan(id: UUID) async {
        do {
            try await practiceService.pausePlan(id: id)
            await load()  // 重新加载列表
        } catch {
            errorMessage = error.jueDisplayMessage
        }
    }

    func endPlan(id: UUID) async {
        do {
            try await practiceService.endPlan(id: id)
            await load()
        } catch {
            errorMessage = error.jueDisplayMessage
        }
    }
}
