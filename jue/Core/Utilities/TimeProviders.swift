//
//  TimeProviders.swift
//  jue
//
//  时间提供与自然日/周/月/年区间计算(详细开发文档 §7.4、§7.7)
//  统一使用 Calendar 日期运算处理夏令时,禁止 start + 86400。
//  统计区间统一为 [start, end):包含开始,不包含结束。
//

import Foundation

protocol DateProvider: Sendable {
    var now: Date { get }
}

struct SystemDateProvider: DateProvider {
    init() {}
    var now: Date { Date() }
}

struct CalendarProvider: Sendable {

    func calendar(timezoneID: String) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: timezoneID) ?? .current
        return calendar
    }

    // MARK: - 区间计算(基于用户时区的自然日/周/月/年)

    func dayInterval(of date: Date, timezoneID: String) -> DateInterval? {
        calendar(timezoneID: timezoneID).dateInterval(of: .day, for: date)
    }

    func weekInterval(of date: Date, timezoneID: String) -> DateInterval? {
        calendar(timezoneID: timezoneID).dateInterval(of: .weekOfYear, for: date)
    }

    func monthInterval(of date: Date, timezoneID: String) -> DateInterval? {
        calendar(timezoneID: timezoneID).dateInterval(of: .month, for: date)
    }

    func yearInterval(of year: Int, timezoneID: String) -> DateInterval? {
        // 先构造该年 1月1日 00:00(用户时区),再取年区间;Calendar 运算,夏令时安全
        var components = DateComponents()
        components.year = year
        components.month = 1
        components.day = 1
        let calendar = calendar(timezoneID: timezoneID)
        guard let janFirst = calendar.date(from: components) else { return nil }
        return calendar.dateInterval(of: .year, for: janFirst)
    }

    /// `date` 所在自然日的下一天起始(即该日区间的右边界)。
    /// interval.end 已是下一天起点,不可再加单位,否则会跳日/跳周/跳月
    func nextDayStart(after date: Date, timezoneID: String) -> Date? {
        dayInterval(of: date, timezoneID: timezoneID)?.end
    }

    /// `date` 所在周的下一周起始
    func nextWeekStart(after date: Date, timezoneID: String) -> Date? {
        weekInterval(of: date, timezoneID: timezoneID)?.end
    }

    /// `date` 所在月的下一月起始
    func nextMonthStart(after date: Date, timezoneID: String) -> Date? {
        monthInterval(of: date, timezoneID: timezoneID)?.end
    }

    // MARK: - SQL 统计用毫秒时间戳 [start, end)

    func dayRangeMillis(of date: Date, timezoneID: String) -> (start: Int64, end: Int64)? {
        millisRange(dayInterval(of: date, timezoneID: timezoneID))
    }

    func weekRangeMillis(of date: Date, timezoneID: String) -> (start: Int64, end: Int64)? {
        millisRange(weekInterval(of: date, timezoneID: timezoneID))
    }

    func monthRangeMillis(of date: Date, timezoneID: String) -> (start: Int64, end: Int64)? {
        millisRange(monthInterval(of: date, timezoneID: timezoneID))
    }

    func yearRangeMillis(of year: Int, timezoneID: String) -> (start: Int64, end: Int64)? {
        millisRange(yearInterval(of: year, timezoneID: timezoneID))
    }

    private func millisRange(_ interval: DateInterval?) -> (start: Int64, end: Int64)? {
        guard let interval else { return nil }
        return (Int64((interval.start.timeIntervalSince1970 * 1000).rounded()),
                Int64((interval.end.timeIntervalSince1970 * 1000).rounded()))
    }

    // MARK: - 本地日期字符串与小时

    /// 本地自然日字符串,格式 yyyy-MM-dd(日记、统计归属使用)
    func localDateString(_ date: Date, timezoneID: String) -> String {
        let components = calendar(timezoneID: timezoneID).dateComponents([.year, .month, .day], from: date)
        guard let year = components.year, let month = components.month, let day = components.day else {
            return ""
        }
        return String(format: "%04d-%02d-%02d", year, month, day)
    }

    /// 事件在用户时区下的小时(0...23),用于时间分布统计
    func hourOfDay(_ date: Date, timezoneID: String) -> Int {
        calendar(timezoneID: timezoneID).component(.hour, from: date)
    }

    /// 判断 date 是否落在 [start, end) 内
    func contains(_ date: Date, start: Date, end: Date) -> Bool {
        date >= start && date < end
    }
}
