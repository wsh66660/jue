//
//  HomeViewModel.swift
//  jue
//
//  首页 ViewModel(详细开发文档 §8.2、PRD §3.1)。
//  首页不执行复杂计算,所有数字由 StatisticsService 返回(开发文档 §8.2);
//  一键记录默认只执行"记录"一步,不弹分类表单(PRD §3.2)。
//

import Foundation
import Observation

@MainActor
@Observable
final class HomeViewModel {

    // MARK: - 页面数据(PRD §3.1)

    private(set) var dailyStatistics: DailyStatistics?
    private(set) var recentEvents: [AwarenessEvent] = []
    private(set) var todayJournalExists = false
    /// 当前未结束的静坐场次(首页「静坐进行中」状态展示,优化文档 4.1)
    private(set) var activeSession: MeditationSession?
    private(set) var categories: [ThoughtCategory] = []
    private(set) var contexts: [AwarenessContext] = []

    // MARK: - 状态

    var isLoading = false
    var errorMessage: String?

    /// 最近一次一键记录的事件 ID(撤销入口,PRD §3.2)
    private(set) var lastRecordedEventID: UUID?

    // MARK: - 依赖

    private let awarenessService: any AwarenessServiceProtocol
    private let statisticsService: any StatisticsServiceProtocol
    private let journalService: any JournalServiceProtocol
    private let meditationService: any MeditationServiceProtocol
    private let calendarProvider: CalendarProvider
    private let dateProvider: any DateProvider

    /// V1 统计时区跟随设备当前时区(reporting_timezone 设置随 V1.1 提供)
    private var timezoneID: String { TimeZone.current.identifier }

    init(
        awarenessService: any AwarenessServiceProtocol,
        statisticsService: any StatisticsServiceProtocol,
        journalService: any JournalServiceProtocol,
        meditationService: any MeditationServiceProtocol,
        calendarProvider: CalendarProvider = CalendarProvider(),
        dateProvider: any DateProvider = SystemDateProvider()
    ) {
        self.awarenessService = awarenessService
        self.statisticsService = statisticsService
        self.journalService = journalService
        self.meditationService = meditationService
        self.calendarProvider = calendarProvider
        self.dateProvider = dateProvider
    }

    // MARK: - 加载

    func loadToday() async {
        // 首次加载显示 loading;后续静默刷新,避免界面闪烁
        if dailyStatistics == nil { isLoading = true }
        defer { isLoading = false }
        do {
            let now = dateProvider.now
            let dayString = calendarProvider.localDateString(now, timezoneID: timezoneID)

            async let statsTask = statisticsService.getDailyStatistics(date: now, timezoneID: timezoneID)
            async let recentTask = awarenessService.fetchRecentEvents(limit: 5)
            async let journalTask = journalService.loadJournal(for: now, timezoneID: timezoneID)
            async let categoriesTask = awarenessService.fetchCategories()
            async let contextsTask = awarenessService.fetchContexts()
            async let activeTask = meditationService.fetchActiveSession()

            dailyStatistics = try await statsTask
            recentEvents = try await recentTask
            todayJournalExists = (try await journalTask) != nil
            activeSession = try await activeTask
            categories = try await categoriesTask
            contexts = try await contextsTask
            errorMessage = nil
        } catch {
            errorMessage = error.jueDisplayMessage
        }
    }

    /// 记录后静默刷新数字与最近记录(首页数字实时更新,PRD §3.1 交互规则 5)
    private func refreshAfterRecord() async {
        do {
            async let statsTask = statisticsService.getDailyStatistics(date: dateProvider.now, timezoneID: timezoneID)
            async let recentTask = awarenessService.fetchRecentEvents(limit: 5)
            dailyStatistics = try await statsTask
            recentEvents = try await recentTask
        } catch {
            errorMessage = error.jueDisplayMessage
        }
    }

    // MARK: - 一键觉察(PRD §3.2)

    /// 记录一次日常觉察;返回新事件 ID(nil 表示失败,原因见 errorMessage)。
    /// 每次真实点击都允许记录,不做防抖合并(PRD §3.2)
    @discardableResult
    func recordDailyAwareness() async -> UUID? {
        do {
            let id = try await awarenessService.recordDaily(at: dateProvider.now)
            lastRecordedEventID = id
            await refreshAfterRecord()
            return id
        } catch {
            errorMessage = error.jueDisplayMessage
            return nil
        }
    }

    /// 撤销最近一次记录:删除对应事件、更新今日统计、不影响其他历史(PRD §3.2)
    func undoLastRecord() async {
        guard let id = lastRecordedEventID else { return }
        do {
            try await awarenessService.deleteEvent(id: id)
            lastRecordedEventID = nil
            await refreshAfterRecord()
        } catch {
            errorMessage = error.jueDisplayMessage
        }
    }

    // MARK: - 展示辅助

    /// 分类名映射(最近记录/历史列表显示用)
    func categoryName(for id: UUID?) -> String? {
        guard let id else { return nil }
        return categories.first(where: { $0.id == id })?.name
    }

    func contextName(for id: UUID?) -> String? {
        guard let id else { return nil }
        return contexts.first(where: { $0.id == id })?.name
    }

    /// 今日状态(PRD §3.1 E):中性描述,不显示为负面警告
    var todayStatusLines: [String] {
        var lines: [String] = []
        if let stats = dailyStatistics {
            if stats.meditationDuration > 0 {
                lines.append("今日静坐 \(JUEFormat.durationText(stats.meditationDuration))")
            } else if stats.sessionCount > 0 {
                lines.append("今日静坐 \(stats.sessionCount) 场")
            }
        }
        if todayJournalExists {
            lines.append("今日日记已记录")
        }
        return lines
    }

    /// 问候语(按日轮换,PRD §3.1 A)
    var greeting: String {
        // .dayOfYear 组件需要 iOS 18;ordinality 自 iOS 9 可用(部署目标 17)
        let dayOfYear = Calendar.current.ordinality(of: .day, in: .year, for: dateProvider.now) ?? 1
        return JUEFormat.dailyGreeting(dayOfYear: dayOfYear)
    }
}
