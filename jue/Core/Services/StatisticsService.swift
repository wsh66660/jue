//
//  StatisticsService.swift
//  jue
//
//  统计计算服务(详细开发文档 §6.4、§7.3~§7.8,PRD §3.7)。
//  所有统计必须经过本服务,页面不得自行实现统计口径(开发文档 §20.2)。
//
//  统一口径(开发文档 §7.7、§7.8):
//  - 统计区间统一 [start, end);自然日/周/月/年由用户时区划分(CalendarProvider,夏令时安全)。
//  - 软删除记录不进入统计。
//  - 静坐时长按有效活动区间分摊到自然日,暂停期间不计入任何一天(PRD §7.3)。
//  - 觉察密度/回归完成率无数据时返回 nil,不返回 0(开发文档 §7.5、§7.6)。
//  - 统计只描述客观记录,不推断修行境界(PRD §3.7 统计原则)。
//

import Foundation

protocol StatisticsServiceProtocol: Sendable {

    /// 今日统计(date 为当日任意时刻)
    func getDailyStatistics(date: Date, timezoneID: String) async throws -> DailyStatistics

    /// 每周统计(date 为本周任意一天)
    func getWeeklyStatistics(date: Date, timezoneID: String) async throws -> WeeklyStatistics

    /// 每月统计(date 为本月任意一天)
    func getMonthlyStatistics(date: Date, timezoneID: String) async throws -> MonthlyStatistics

    /// 年度统计
    func getYearlyStatistics(year: Int, timezoneID: String) async throws -> YearlyStatistics

    /// 时间范围内念头分类分布(可选模式;按数量降序)
    func getCategoryDistribution(from start: Date, to end: Date, mode: AwarenessMode?) async throws -> [CategoryStatistics]

    /// 时间范围内觉察场景分布
    func getContextDistribution(from start: Date, to end: Date) async throws -> [ContextStatistics]

    /// 按日觉察趋势(折线图数据;起点会对齐到自然日边界)
    func getAwarenessTrend(from start: Date, to end: Date, timezoneID: String) async throws -> [TrendPoint]

    /// 时间范围内觉察密度(静坐觉察 ÷ 有效静坐小时);无静坐时长返回 nil
    func getAwarenessDensity(from start: Date, to end: Date) async throws -> Double?

    /// 时间范围内回归完成率;无已填写状态的记录返回 nil
    func getReturnRate(from start: Date, to end: Date) async throws -> Double?
}

final class StatisticsService: StatisticsServiceProtocol {

    private let statisticsRepository: any StatisticsRepositoryProtocol
    private let meditationRepository: any MeditationRepositoryProtocol
    private let awarenessRepository: any AwarenessRepositoryProtocol
    private let calendarProvider: CalendarProvider
    private let dateProvider: any DateProvider

    init(
        statisticsRepository: any StatisticsRepositoryProtocol,
        meditationRepository: any MeditationRepositoryProtocol,
        awarenessRepository: any AwarenessRepositoryProtocol,
        calendarProvider: CalendarProvider = CalendarProvider(),
        dateProvider: any DateProvider = SystemDateProvider()
    ) {
        self.statisticsRepository = statisticsRepository
        self.meditationRepository = meditationRepository
        self.awarenessRepository = awarenessRepository
        self.calendarProvider = calendarProvider
        self.dateProvider = dateProvider
    }

    // MARK: - 日/周/月/年统计

    func getDailyStatistics(date: Date, timezoneID: String) async throws -> DailyStatistics {
        guard let dayInterval = calendarProvider.dayInterval(of: date, timezoneID: timezoneID) else {
            throw JUEError.databaseError(underlying: "unable to compute day interval")
        }
        let aggregate = try await aggregate(range: dayInterval, timezoneID: timezoneID)
        let (returned, evaluated) = returnStats(aggregate.rows)

        return DailyStatistics(
            date: date,
            dayStart: dayInterval.start,
            dayEnd: dayInterval.end,
            totalCount: aggregate.totalCount,
            meditationCount: aggregate.meditationCount,
            dailyCount: aggregate.dailyCount,
            meditationDuration: aggregate.durationSeconds,
            sessionCount: aggregate.sessionCount,
            categoryDistribution: try await categoryDistribution(rows: aggregate.rows, mode: nil),
            contextDistribution: try await contextDistribution(rows: aggregate.rows),
            returnRate: StatisticsFormulas.returnRate(returned: returned, evaluated: evaluated)
        )
    }

    func getWeeklyStatistics(date: Date, timezoneID: String) async throws -> WeeklyStatistics {
        guard let weekInterval = calendarProvider.weekInterval(of: date, timezoneID: timezoneID) else {
            throw JUEError.databaseError(underlying: "unable to compute week interval")
        }
        let aggregate = try await aggregate(range: weekInterval, timezoneID: timezoneID)
        let dayBuckets = dayBuckets(in: weekInterval, timezoneID: timezoneID)
        let points = trendPoints(
            rows: aggregate.rows,
            durationByBucket: aggregate.durationByDay,
            buckets: dayBuckets,
            rangeEnd: weekInterval.end
        )
        return WeeklyStatistics(
            weekStart: weekInterval.start,
            weekEnd: weekInterval.end,
            points: points,
            totalCount: aggregate.totalCount,
            meditationCount: aggregate.meditationCount,
            dailyCount: aggregate.dailyCount,
            meditationDuration: aggregate.durationSeconds,
            sessionCount: aggregate.sessionCount,
            daysRecorded: points.filter { $0.totalCount > 0 }.count,
            averagePerDay: Double(aggregate.totalCount) / Double(max(1, dayBuckets.count))
        )
    }

    func getMonthlyStatistics(date: Date, timezoneID: String) async throws -> MonthlyStatistics {
        guard let monthInterval = calendarProvider.monthInterval(of: date, timezoneID: timezoneID) else {
            throw JUEError.databaseError(underlying: "unable to compute month interval")
        }
        let aggregate = try await aggregate(range: monthInterval, timezoneID: timezoneID)
        let dayBuckets = dayBuckets(in: monthInterval, timezoneID: timezoneID)
        let points = trendPoints(
            rows: aggregate.rows,
            durationByBucket: aggregate.durationByDay,
            buckets: dayBuckets,
            rangeEnd: monthInterval.end
        )
        return MonthlyStatistics(
            monthStart: monthInterval.start,
            monthEnd: monthInterval.end,
            points: points,
            totalCount: aggregate.totalCount,
            meditationCount: aggregate.meditationCount,
            dailyCount: aggregate.dailyCount,
            meditationDuration: aggregate.durationSeconds,
            sessionCount: aggregate.sessionCount,
            daysRecorded: points.filter { $0.totalCount > 0 }.count,
            averagePerDay: Double(aggregate.totalCount) / Double(max(1, dayBuckets.count))
        )
    }

    func getYearlyStatistics(year: Int, timezoneID: String) async throws -> YearlyStatistics {
        guard let yearInterval = calendarProvider.yearInterval(of: year, timezoneID: timezoneID) else {
            throw JUEError.databaseError(underlying: "unable to compute year interval for \(year)")
        }
        let aggregate = try await aggregate(range: yearInterval, timezoneID: timezoneID)
        let monthBuckets = monthBuckets(in: yearInterval, timezoneID: timezoneID)
        // 年度趋势点按月聚合:把按日的时长汇总到所在月桶
        let durationByMonth = aggregateDurationByBucket(
            aggregate.durationByDay,
            buckets: monthBuckets
        )
        let points = trendPoints(
            rows: aggregate.rows,
            durationByBucket: durationByMonth,
            buckets: monthBuckets,
            rangeEnd: yearInterval.end
        )
        // 记录天数/静坐天数:按用户时区的自然日去重
        let recordedDays = Set(
            aggregate.rows.map { calendarProvider.localDateString($0.eventTime, timezoneID: timezoneID) }
        ).count
        let meditationDays = aggregate.durationByDay.values.filter { $0 > 0 }.count

        return YearlyStatistics(
            year: year,
            yearStart: yearInterval.start,
            yearEnd: yearInterval.end,
            points: points,
            totalCount: aggregate.totalCount,
            meditationCount: aggregate.meditationCount,
            dailyCount: aggregate.dailyCount,
            meditationDuration: aggregate.durationSeconds,
            sessionCount: aggregate.sessionCount,
            daysRecorded: recordedDays,
            meditationDays: meditationDays
        )
    }

    // MARK: - 分布与趋势(自定义范围)

    func getCategoryDistribution(from start: Date, to end: Date, mode: AwarenessMode?) async throws -> [CategoryStatistics] {
        let rows = try await filteredRows(from: start, to: end, mode: mode)
        return try await categoryDistribution(rows: rows, mode: mode)
    }

    func getContextDistribution(from start: Date, to end: Date) async throws -> [ContextStatistics] {
        let rows = try await filteredRows(from: start, to: end, mode: nil)
        return try await contextDistribution(rows: rows)
    }

    func getAwarenessTrend(from start: Date, to end: Date, timezoneID: String) async throws -> [TrendPoint] {
        guard end > start else { throw JUEError.invalidDuration }
        // 起点对齐到自然日边界,避免自定义区间两端丢失部分日数据
        let alignedStart = calendarProvider.dayInterval(of: start, timezoneID: timezoneID)?.start ?? start
        let range = DateInterval(start: alignedStart, end: end)
        let (startMillis, endMillis) = millisRange(of: range)
        let rows = try await statisticsRepository.fetchEventStatsRows(startMillis: startMillis, endMillis: endMillis)
        let duration = try await durationSplit(range: range, timezoneID: timezoneID)
        let buckets = dayBuckets(in: range, timezoneID: timezoneID)
        return trendPoints(rows: rows, durationByBucket: duration.byDay, buckets: buckets, rangeEnd: range.end)
    }

    func getAwarenessDensity(from start: Date, to end: Date) async throws -> Double? {
        guard end > start else { throw JUEError.invalidDuration }
        let range = DateInterval(start: start, end: end)
        let (startMillis, endMillis) = millisRange(of: range)
        // 密度只统计静坐觉察(开发文档 §7.5)
        let meditationCount = try await statisticsRepository.countEvents(
            startMillis: startMillis,
            endMillis: endMillis,
            mode: .meditation
        )
        // 分母为范围内有效静坐小时;总时长与总经过时长相关,无需自然日切分(时区无关)
        let durationSeconds = try await totalActiveDuration(range: range)
        return StatisticsFormulas.awarenessDensity(count: meditationCount, durationSeconds: durationSeconds)
    }

    func getReturnRate(from start: Date, to end: Date) async throws -> Double? {
        guard end > start else { throw JUEError.invalidDuration }
        let range = DateInterval(start: start, end: end)
        let (startMillis, endMillis) = millisRange(of: range)
        let rows = try await statisticsRepository.fetchEventStatsRows(startMillis: startMillis, endMillis: endMillis)
        let (returned, evaluated) = returnStats(rows)
        return StatisticsFormulas.returnRate(returned: returned, evaluated: evaluated)
    }

    // MARK: - 私有:聚合与分桶

    /// 单一绝对时间范围的聚合结果(单次取数,供各维度复用,避免 N+1 查询)
    private struct RangeAggregate {
        let rows: [EventStatsRow]
        let totalCount: Int
        let meditationCount: Int
        let dailyCount: Int
        let sessionCount: Int
        let durationSeconds: Int
        let durationByDay: [Date: Int]
    }

    private func aggregate(range: DateInterval, timezoneID: String) async throws -> RangeAggregate {
        let (startMillis, endMillis) = millisRange(of: range)
        let rows = try await statisticsRepository.fetchEventStatsRows(startMillis: startMillis, endMillis: endMillis)
        let meditationCount = rows.filter { $0.mode == .meditation }.count
        let sessionCount = try await statisticsRepository.countSessionsStarting(startMillis: startMillis, endMillis: endMillis)
        let duration = try await durationSplit(range: range, timezoneID: timezoneID)
        return RangeAggregate(
            rows: rows,
            totalCount: rows.count,
            meditationCount: meditationCount,
            dailyCount: rows.count - meditationCount,
            sessionCount: sessionCount,
            durationSeconds: duration.total,
            durationByDay: duration.byDay
        )
    }

    private func filteredRows(from start: Date, to end: Date, mode: AwarenessMode?) async throws -> [EventStatsRow] {
        guard end > start else { throw JUEError.invalidDuration }
        let (startMillis, endMillis) = millisRange(of: DateInterval(start: start, end: end))
        var rows = try await statisticsRepository.fetchEventStatsRows(startMillis: startMillis, endMillis: endMillis)
        if let mode { rows = rows.filter { $0.mode == mode } }
        return rows
    }

    private func millisRange(of interval: DateInterval) -> (Int64, Int64) {
        (Int64((interval.start.timeIntervalSince1970 * 1000).rounded()),
         Int64((interval.end.timeIntervalSince1970 * 1000).rounded()))
    }

    /// 范围内有效静坐时长:与范围重叠的场次 + 暂停区间,按自然日切分后
    /// 只累加落在 [range.start, range.end) 内的部分(跨午夜,PRD §7.3)
    private func durationSplit(range: DateInterval, timezoneID: String) async throws -> (total: Int, byDay: [Date: Int]) {
        let (startMillis, endMillis) = millisRange(of: range)
        let sessions = try await statisticsRepository.fetchSessionsOverlapping(startMillis: startMillis, endMillis: endMillis)
        guard !sessions.isEmpty else { return (0, [:]) }
        let pauses = try await meditationRepository.fetchPauses(sessionIDs: sessions.map(\.id))
        var pausesBySession: [UUID: [PauseInterval]] = [:]
        for (sessionID, pause) in pauses {
            pausesBySession[sessionID, default: []].append(pause)
        }

        var byDay: [Date: Int] = [:]
        let now = dateProvider.now
        for session in sessions {
            // 未结束场次(异常中断待处理)以当前时间为右边界,并裁剪到范围末
            let sessionEnd = min(session.endTime ?? now, range.end)
            let parts = DurationCalculator.splitActiveIntervalsByDay(
                start: session.startTime,
                end: sessionEnd,
                pauses: pausesBySession[session.id] ?? [],
                calendarProvider: calendarProvider,
                timezoneID: timezoneID
            )
            for part in parts where part.dayStart >= range.start && part.dayStart < range.end {
                byDay[part.dayStart, default: 0] += part.seconds
            }
        }
        return (byDay.values.reduce(0, +), byDay)
    }

    /// 时区无关的有效静坐总时长(场次有效活动区间与范围的交集之和),供觉察密度使用
    private func totalActiveDuration(range: DateInterval) async throws -> Int {
        let (startMillis, endMillis) = millisRange(of: range)
        let sessions = try await statisticsRepository.fetchSessionsOverlapping(startMillis: startMillis, endMillis: endMillis)
        guard !sessions.isEmpty else { return 0 }
        let pauses = try await meditationRepository.fetchPauses(sessionIDs: sessions.map(\.id))
        var pausesBySession: [UUID: [PauseInterval]] = [:]
        for (sessionID, pause) in pauses {
            pausesBySession[sessionID, default: []].append(pause)
        }
        var total = 0
        let now = dateProvider.now
        for session in sessions {
            let sessionEnd = min(session.endTime ?? now, range.end)
            // calculate 内部会把暂停区间裁剪到 [start, end],交集时长准确
            total += DurationCalculator.calculate(
                start: max(session.startTime, range.start),
                end: sessionEnd,
                pauses: pausesBySession[session.id] ?? []
            )
        }
        return total
    }

    /// 回归统计(开发文档 §7.8):
    /// returned = return_status=1 的数量;evaluated = 已填写状态(1 或 2)的数量
    private func returnStats(_ rows: [EventStatsRow]) -> (returned: Int, evaluated: Int) {
        var returned = 0
        var evaluated = 0
        for row in rows {
            switch row.returnStatus {
            case .returned:
                returned += 1
                evaluated += 1
            case .notReturned:
                evaluated += 1
            case .notSpecified:
                break
            }
        }
        return (returned, evaluated)
    }

    private func categoryDistribution(rows: [EventStatsRow], mode: AwarenessMode?) async throws -> [CategoryStatistics] {
        let filtered = mode == nil ? rows : rows.filter { $0.mode == mode }
        let categories = try await awarenessRepository.fetchEnabledCategories()
        let nameMap = Dictionary(uniqueKeysWithValues: categories.map { ($0.id, $0.name) })
        return bucketDistribution(
            filtered,
            idOf: { $0.categoryID },
            names: nameMap,
            make: CategoryStatistics.init(categoryID:name:count:)
        )
    }

    private func contextDistribution(rows: [EventStatsRow]) async throws -> [ContextStatistics] {
        let contexts = try await awarenessRepository.fetchEnabledContexts()
        let nameMap = Dictionary(uniqueKeysWithValues: contexts.map { ($0.id, $0.name) })
        return bucketDistribution(
            rows,
            idOf: { $0.contextID },
            names: nameMap,
            make: ContextStatistics.init(contextID:name:count:)
        )
    }

    /// 按分类/场景 ID 分组计数;未分类(nil)单独成组;按数量降序(开发文档 §7.8)
    private func bucketDistribution<T>(
        _ rows: [EventStatsRow],
        idOf: (EventStatsRow) -> UUID?,
        names: [UUID: String],
        make: (UUID?, String, Int) -> T
    ) -> [T] {
        var counts: [UUID: Int] = [:]
        var nilCount = 0
        for row in rows {
            if let id = idOf(row) {
                counts[id, default: 0] += 1
            } else {
                nilCount += 1
            }
        }
        var items: [(id: UUID?, name: String, count: Int)] = []
        for (id, count) in counts {
            items.append((id, names[id] ?? "未知", count))
        }
        if nilCount > 0 {
            items.append((nil, "未分类", nilCount))
        }
        items.sort { $0.count > $1.count }
        return items.map { make($0.id, $0.name, $0.count) }
    }

    /// 区间内升序的自然日起点列表(Calendar 日运算,夏令时安全)
    private func dayBuckets(in range: DateInterval, timezoneID: String) -> [Date] {
        var buckets: [Date] = []
        var cursor = range.start
        var safety = 0
        while cursor < range.end && safety < 400 {
            buckets.append(cursor)
            guard let next = calendarProvider.nextDayStart(after: cursor, timezoneID: timezoneID) else { break }
            cursor = next
            safety += 1
        }
        return buckets
    }

    /// 区间内升序的月起点列表
    private func monthBuckets(in range: DateInterval, timezoneID: String) -> [Date] {
        var buckets: [Date] = []
        var cursor = range.start
        var safety = 0
        while cursor < range.end && safety < 24 {
            buckets.append(cursor)
            guard let next = calendarProvider.nextMonthStart(after: cursor, timezoneID: timezoneID) else { break }
            cursor = next
            safety += 1
        }
        return buckets
    }

    /// 把按日的时长汇总到所在桶(年度趋势按月)
    private func aggregateDurationByBucket(_ byDay: [Date: Int], buckets: [Date]) -> [Date: Int] {
        guard !buckets.isEmpty else { return [:] }
        var result: [Date: Int] = [:]
        for (dayStart, seconds) in byDay {
            if let index = buckets.lastIndex(where: { $0 <= dayStart }) {
                result[buckets[index], default: 0] += seconds
            }
        }
        return result
    }

    /// 生成趋势点。rows 按 event_time 升序,用移动指针顺带分桶,
    /// 避免对每行重复调用 Calendar(开发文档 §15.3)
    private func trendPoints(
        rows: [EventStatsRow],
        durationByBucket: [Date: Int],
        buckets: [Date],
        rangeEnd: Date
    ) -> [TrendPoint] {
        var result: [TrendPoint] = []
        result.reserveCapacity(buckets.count)
        var rowIndex = 0
        for (index, bucketStart) in buckets.enumerated() {
            let bucketEnd = index + 1 < buckets.count ? buckets[index + 1] : rangeEnd
            var meditation = 0
            var daily = 0
            while rowIndex < rows.count && rows[rowIndex].eventTime < bucketEnd {
                if rows[rowIndex].mode == .meditation {
                    meditation += 1
                } else {
                    daily += 1
                }
                rowIndex += 1
            }
            result.append(TrendPoint(
                date: bucketStart,
                meditationCount: meditation,
                dailyCount: daily,
                meditationDuration: durationByBucket[bucketStart] ?? 0
            ))
        }
        return result
    }
}
