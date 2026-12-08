//
//  StatisticsViewModel.swift
//  jue
//
//  统计中心 ViewModel(详细开发文档 §8.9、PRD §3.7)。
//  所有图表与汇总数据经 StatisticsService 获取,页面不自行实现统计口径
//  (开发文档 §20.2);周期导航可查看上一周期,未来周期无数据。
//  统计只描述客观记录,不推断修行境界(PRD §3.7 统计原则)。
//

import Foundation
import Observation

/// 统计周期(开发文档 §8.9:日/周/月/年)
enum StatisticsPeriod: CaseIterable, Sendable {
    case day
    case week
    case month
    case year

    var displayName: String {
        switch self {
        case .day: return "日"
        case .week: return "周"
        case .month: return "月"
        case .year: return "年"
        }
    }

    var thisPeriodTitle: String {
        switch self {
        case .day: return "今日"
        case .week: return "本周"
        case .month: return "本月"
        case .year: return "今年"
        }
    }
}

@MainActor
@Observable
final class StatisticsViewModel {

    // MARK: - 周期状态

    /// 当前周期(分段控件绑定)
    var period: StatisticsPeriod = .day

    /// 周期锚点日期(周期内任意一天;导航时按周期单位平移)
    private(set) var anchorDate = Date()

    // MARK: - 统计数据

    private(set) var dailyStatistics: DailyStatistics?
    private(set) var weeklyStatistics: WeeklyStatistics?
    private(set) var monthlyStatistics: MonthlyStatistics?
    private(set) var yearlyStatistics: YearlyStatistics?
    private(set) var categoryDistribution: [CategoryStatistics] = []

    var isLoading = false
    var errorMessage: String?

    // MARK: - 依赖

    private let statisticsService: any StatisticsServiceProtocol
    private let calendarProvider: CalendarProvider
    private let dateProvider: any DateProvider

    /// V1 统计时区跟随设备当前时区(reporting_timezone 设置随 V1.1 提供)
    private var timezoneID: String { TimeZone.current.identifier }

    init(
        statisticsService: any StatisticsServiceProtocol,
        calendarProvider: CalendarProvider = CalendarProvider(),
        dateProvider: any DateProvider = SystemDateProvider()
    ) {
        self.statisticsService = statisticsService
        self.calendarProvider = calendarProvider
        self.dateProvider = dateProvider
    }

    // MARK: - 周期标题与导航

    var canGoNext: Bool { !isCurrentPeriod }

    var periodTitle: String {
        if isCurrentPeriod { return period.thisPeriodTitle }
        guard let range = currentRange else { return period.thisPeriodTitle }
        // 历史周期显示具体日期范围(结束边界为开区间,显示时回退 1 秒)
        let startText = JUEDateFormat.dateString(range.start)
        let endText = JUEDateFormat.dateString(range.end.addingTimeInterval(-1))
        return "\(startText) – \(endText)"
    }

    func goPrevious() async {
        shiftAnchor(direction: -1)
        await load()
    }

    func goNext() async {
        shiftAnchor(direction: 1)
        await load()
    }

    private var isCurrentPeriod: Bool {
        guard let range = currentRange else { return true }
        let now = dateProvider.now
        return now >= range.start && now < range.end
    }

    private var currentRange: DateInterval? {
        switch period {
        case .day:
            return calendarProvider.dayInterval(of: anchorDate, timezoneID: timezoneID)
        case .week:
            return calendarProvider.weekInterval(of: anchorDate, timezoneID: timezoneID)
        case .month:
            return calendarProvider.monthInterval(of: anchorDate, timezoneID: timezoneID)
        case .year:
            let year = calendarProvider.calendar(timezoneID: timezoneID).component(.year, from: anchorDate)
            return calendarProvider.yearInterval(of: year, timezoneID: timezoneID)
        }
    }

    private var currentUnit: Calendar.Component {
        switch period {
        case .day: return .day
        case .week: return .weekOfYear
        case .month: return .month
        case .year: return .year
        }
    }

    private func shiftAnchor(direction: Int) {
        let calendar = calendarProvider.calendar(timezoneID: timezoneID)
        anchorDate = calendar.date(byAdding: currentUnit, value: direction, to: anchorDate) ?? anchorDate
    }

    // MARK: - 加载

    func load() async {
        isLoading = true
        defer { isLoading = false }
        guard let range = currentRange else {
            errorMessage = "无法计算周期范围"
            return
        }
        do {
            switch period {
            case .day:
                dailyStatistics = try await statisticsService.getDailyStatistics(date: range.start, timezoneID: timezoneID)
            case .week:
                weeklyStatistics = try await statisticsService.getWeeklyStatistics(date: range.start, timezoneID: timezoneID)
            case .month:
                monthlyStatistics = try await statisticsService.getMonthlyStatistics(date: range.start, timezoneID: timezoneID)
            case .year:
                let year = calendarProvider.calendar(timezoneID: timezoneID).component(.year, from: range.start)
                yearlyStatistics = try await statisticsService.getYearlyStatistics(year: year, timezoneID: timezoneID)
            }
            categoryDistribution = try await statisticsService.getCategoryDistribution(from: range.start, to: range.end, mode: nil)
            errorMessage = nil
        } catch {
            errorMessage = error.jueDisplayMessage
        }
    }

    // MARK: - 展示汇总(口径全部来自 StatisticsService 的返回模型)

    var summaryItems: [(title: String, value: String)] {
        switch period {
        case .day:
            guard let s = dailyStatistics else { return [] }
            return [
                ("总觉察", "\(s.totalCount)"),
                ("静坐觉察", "\(s.meditationCount)"),
                ("日常觉察", "\(s.dailyCount)"),
                ("静坐时长", JUEFormat.durationText(s.meditationDuration)),
                ("静坐场次", "\(s.sessionCount)"),
                ("回归率", s.returnRate.map(JUEFormat.percentText) ?? "—"),
            ]
        case .week:
            guard let s = weeklyStatistics else { return [] }
            return [
                ("总觉察", "\(s.totalCount)"),
                ("静坐时长", JUEFormat.durationText(s.meditationDuration)),
                ("静坐场次", "\(s.sessionCount)"),
                ("记录天数", "\(s.daysRecorded) 天"),
                ("日均记录", String(format: "%.1f", s.averagePerDay)),
                ("静坐/日常", "\(s.meditationCount)/\(s.dailyCount)"),
            ]
        case .month:
            guard let s = monthlyStatistics else { return [] }
            return [
                ("总觉察", "\(s.totalCount)"),
                ("静坐时长", JUEFormat.durationText(s.meditationDuration)),
                ("静坐场次", "\(s.sessionCount)"),
                ("记录天数", "\(s.daysRecorded) 天"),
                ("日均记录", String(format: "%.1f", s.averagePerDay)),
                ("静坐/日常", "\(s.meditationCount)/\(s.dailyCount)"),
            ]
        case .year:
            guard let s = yearlyStatistics else { return [] }
            return [
                ("总觉察", "\(s.totalCount)"),
                ("静坐时长", JUEFormat.durationText(s.meditationDuration)),
                ("静坐场次", "\(s.sessionCount)"),
                ("记录天数", "\(s.daysRecorded) 天"),
                ("静坐天数", "\(s.meditationDays) 天"),
                ("静坐/日常", "\(s.meditationCount)/\(s.dailyCount)"),
            ]
        }
    }

    /// 趋势折线数据点(日视图 V1 不提供趋势线;小时分布属 V1.1 趋势分析页)
    var trendPoints: [TrendPoint] {
        switch period {
        case .day: return []
        case .week: return weeklyStatistics?.points ?? []
        case .month: return monthlyStatistics?.points ?? []
        case .year: return yearlyStatistics?.points ?? []
        }
    }

    /// 当前周期是否无数据(空状态展示,PRD §3.8)
    var isPeriodEmpty: Bool {
        let totalCount: Int
        switch period {
        case .day: totalCount = dailyStatistics?.totalCount ?? 0
        case .week: totalCount = weeklyStatistics?.totalCount ?? 0
        case .month: totalCount = monthlyStatistics?.totalCount ?? 0
        case .year: totalCount = yearlyStatistics?.totalCount ?? 0
        }
        return totalCount == 0 && categoryDistribution.isEmpty
    }
}
