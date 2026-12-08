//
//  DurationCalculator.swift
//  jue
//
//  静坐有效时长计算(详细开发文档 §7.1)
//  有效时长 = 总经过时长 - 暂停时长
//  重叠/异常的暂停区间先合并再扣除,避免重复扣除。
//

import Foundation

enum DurationCalculator {

    /// 计算有效静坐时长(秒)。
    /// - Parameters:
    ///   - start: 静坐开始时间(S)
    ///   - end: 静坐结束时间(E);进行中的会话传"当前时间"
    ///   - pauses: 暂停区间列表;未恢复的暂停以 `end` 为右边界
    /// - Returns: 有效秒数,最小为 0
    static func calculate(start: Date, end: Date, pauses: [PauseInterval]) -> Int {
        guard end > start else { return 0 }

        // 1. 将每个暂停区间裁剪到 [start, end] 并丢弃无效区间
        var intervals: [(left: Date, right: Date)] = []
        for pause in pauses {
            if let resume = pause.resumeTime, resume <= pause.pauseTime {
                // 异常数据:恢复时间早于暂停时间,忽略该区间
                continue
            }
            let right = pause.resumeTime ?? end
            guard pause.pauseTime < end, right > start else { continue }
            intervals.append((max(start, pause.pauseTime), min(end, right)))
        }

        // 2. 按左边界排序并合并重叠/相邻区间,防止重复扣除
        intervals.sort { $0.left < $1.left }
        var merged: [(left: Date, right: Date)] = []
        merged.reserveCapacity(intervals.count)
        for interval in intervals {
            if let last = merged.popLast() {
                if interval.left <= last.right {
                    merged.append((last.left, max(last.right, interval.right)))
                } else {
                    merged.append(last)
                    merged.append(interval)
                }
            } else {
                merged.append(interval)
            }
        }

        // 3. 总时长减去合并后的暂停时长
        let total = end.timeIntervalSince(start)
        let paused = merged.reduce(0.0) { $0 + $1.right.timeIntervalSince($1.left) }
        return max(0, Int((total - paused).rounded(.down)))
    }

    /// 将有效静坐区间按自然日切分(跨午夜统计,开发文档 §7.3)。
    /// 暂停期间不计入任何一天。
    /// - Returns: 每个自然日的 [start, end) 毫秒时间戳对与该日内的有效秒数
    static func splitActiveIntervalsByDay(
        start: Date,
        end: Date,
        pauses: [PauseInterval],
        calendarProvider: CalendarProvider,
        timezoneID: String
    ) -> [(dayStart: Date, seconds: Int)] {
        guard end > start else { return [] }

        // 重建活动区间(去掉暂停);重叠/异常区间在结构上被跳过,防止重复扣除
        var active: [(left: Date, right: Date)] = []
        var cursor = start
        let sortedPauses = pauses
            .filter { $0.pauseTime < end }
            .sorted { $0.pauseTime < $1.pauseTime }
        for pause in sortedPauses {
            if let resume = pause.resumeTime, resume <= pause.pauseTime { continue }
            let pauseStart = max(start, pause.pauseTime)
            guard pauseStart > cursor else { continue }
            active.append((cursor, pauseStart))
            cursor = max(cursor, pause.resumeTime ?? end)
            if cursor >= end { break }
        }
        if cursor < end {
            active.append((cursor, end))
        }

        // 按自然日切分活动区间:使用 Calendar 日运算处理夏令时(23/25 小时日),不用 +86400
        var daySeconds: [Date: Int] = [:]
        var dayOrder: [Date] = []
        for segment in active {
            var bucketStart = calendarProvider.dayInterval(of: segment.left, timezoneID: timezoneID)?.start ?? segment.left
            var remaining = segment.left
            while remaining < segment.right {
                guard let interval = calendarProvider.dayInterval(of: remaining, timezoneID: timezoneID) else { break }
                let segEnd = min(segment.right, interval.end)
                let seconds = max(0, Int(segEnd.timeIntervalSince(remaining).rounded(.down)))
                if seconds > 0 {
                    if daySeconds[bucketStart] == nil { dayOrder.append(bucketStart) }
                    daySeconds[bucketStart, default: 0] += seconds
                }
                remaining = segEnd
                // 当前日区间的右边界即下一天起点
                bucketStart = interval.end
            }
        }
        return dayOrder.map { (dayStart: $0, seconds: daySeconds[$0] ?? 0) }
    }
}
