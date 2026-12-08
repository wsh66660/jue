//
//  HistoryViewModel.swift
//  jue
//
//  历史记录 ViewModel(PRD §3.6 P006:日期选择器/当日概览/事件列表/筛选/新增)。
//  按日期加载(开发文档 §9.1:历史记录支持分页或按日期加载)。
//  筛选条件:模式/念头分类/场景/回归状态(PRD §3.6)。
//

import Foundation
import Observation

@MainActor
@Observable
final class HistoryViewModel {

    // MARK: - 页面状态

    /// 当前选中日期(日粒度;导航经 shiftSelectedDay/goToToday)
    var selectedDate = Date()

    /// 是否选中今天
    var isToday: Bool {
        guard let selected = dayStart(of: selectedDate), let today = dayStart(of: dateProvider.now) else { return false }
        return selected == today
    }

    /// 是否可前往后一天(未来日期无记录,不可前往)
    var canGoToNextDay: Bool {
        guard let selected = dayStart(of: selectedDate), let today = dayStart(of: dateProvider.now) else { return false }
        return selected < today
    }

    /// 平移 N 天并重新加载(负数 = 前一天)
    func shiftSelectedDay(_ direction: Int) async {
        let calendar = calendarProvider.calendar(timezoneID: timezoneID)
        selectedDate = calendar.date(byAdding: .day, value: direction, to: selectedDate) ?? selectedDate
        await loadDay()
    }

    /// 回到今天并重新加载
    func goToToday() async {
        selectedDate = dateProvider.now
        await loadDay()
    }

    private func dayStart(of date: Date) -> Date? {
        calendarProvider.dayInterval(of: date, timezoneID: timezoneID)?.start
    }

    private(set) var events: [AwarenessEvent] = []
    /// 选中日期的完整概览(不受筛选影响,PRD §3.6 顶部)
    private(set) var dayStatistics: DailyStatistics?
    private(set) var categories: [ThoughtCategory] = []
    private(set) var contexts: [AwarenessContext] = []

    // MARK: - 筛选(PRD §3.6)

    var filterMode: AwarenessMode?
    var filterCategoryID: UUID?
    var filterContextID: UUID?
    var filterReturnStatus: ReturnStatus?

    var hasActiveFilters: Bool {
        filterMode != nil || filterCategoryID != nil || filterContextID != nil || filterReturnStatus != nil
    }

    func clearFilters() {
        filterMode = nil
        filterCategoryID = nil
        filterContextID = nil
        filterReturnStatus = nil
    }

    // MARK: - 状态

    var isLoading = false
    var errorMessage: String?

    // MARK: - 依赖

    private let awarenessService: any AwarenessServiceProtocol
    private let statisticsService: any StatisticsServiceProtocol
    private let calendarProvider: CalendarProvider
    private let dateProvider: any DateProvider

    /// V1 统计时区跟随设备当前时区(reporting_timezone 设置随 V1.1 提供)
    private var timezoneID: String { TimeZone.current.identifier }

    init(
        awarenessService: any AwarenessServiceProtocol,
        statisticsService: any StatisticsServiceProtocol,
        calendarProvider: CalendarProvider = CalendarProvider(),
        dateProvider: any DateProvider = SystemDateProvider()
    ) {
        self.awarenessService = awarenessService
        self.statisticsService = statisticsService
        self.calendarProvider = calendarProvider
        self.dateProvider = dateProvider
    }

    // MARK: - 加载

    func loadOptions() async {
        do {
            async let categoriesTask = awarenessService.fetchCategories()
            async let contextsTask = awarenessService.fetchContexts()
            categories = try await categoriesTask
            contexts = try await contextsTask
        } catch {
            errorMessage = error.jueDisplayMessage
        }
    }

    /// 加载选中日期 [start, end) 的事件与当日概览
    func loadDay() async {
        isLoading = true
        defer { isLoading = false }
        guard let dayInterval = calendarProvider.dayInterval(of: selectedDate, timezoneID: timezoneID) else {
            errorMessage = "无法计算日期区间"
            return
        }
        do {
            async let eventsTask = awarenessService.fetchEvents(
                range: dayInterval.start,
                end: dayInterval.end,
                mode: filterMode,
                categoryID: filterCategoryID,
                contextID: filterContextID,
                returnStatus: filterReturnStatus,
                limit: nil,
                offset: 0
            )
            async let statsTask = statisticsService.getDailyStatistics(date: selectedDate, timezoneID: timezoneID)
            events = try await eventsTask
            dayStatistics = try await statsTask
            errorMessage = nil
        } catch {
            errorMessage = error.jueDisplayMessage
        }
    }

    // MARK: - 操作

    /// 以当前时间新增一条记录(PRD §3.6 底部「新增记录」;默认日常模式),返回新事件 ID
    @discardableResult
    func addRecordNow() async -> UUID? {
        do {
            let id = try await awarenessService.recordDaily(at: dateProvider.now)
            await loadDay()
            return id
        } catch {
            errorMessage = error.jueDisplayMessage
            return nil
        }
    }

    /// 查询单条事件(新增后打开编辑器补充详情)
    func fetchEvent(id: UUID) async -> AwarenessEvent? {
        do {
            return try await awarenessService.fetchEvent(id: id)
        } catch {
            errorMessage = error.jueDisplayMessage
            return nil
        }
    }

    // MARK: - 展示辅助

    func categoryName(for id: UUID?) -> String? {
        guard let id else { return nil }
        return categories.first(where: { $0.id == id })?.name
    }

    func contextName(for id: UUID?) -> String? {
        guard let id else { return nil }
        return contexts.first(where: { $0.id == id })?.name
    }
}
