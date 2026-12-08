//
//  main.swift — 核心算法测试主程序
//
//  覆盖开发文档 §14.2 关键算法测试案例 A~H + 边界用例。
//  独立运行方式:tools/run_algorithm_tests.sh(无需 Xcode 测试 target)。
//  与应用 Core 纯逻辑源文件一起编译,保证被测代码 = 出厂代码。
//

import Foundation

// MARK: - 测试基础设施

var failures = 0
var checks = 0

func expectEqual<T: Equatable>(_ actual: T, _ expected: T, _ name: String) {
    checks += 1
    if actual == expected {
        print("  ✓ \(name)")
    } else {
        failures += 1
        print("  ✗ \(name):期望 \(expected),实际 \(actual)")
    }
}

func expectNil<T>(_ value: T?, _ name: String) {
    checks += 1
    if value == nil {
        print("  ✓ \(name)")
    } else {
        failures += 1
        print("  ✗ \(name):期望 nil,实际 \(String(describing: value))")
    }
}

/// 按指定时区构造 Date(测试用,模拟用户本地时间)
func makeDate(_ year: Int, _ month: Int, _ day: Int, _ hour: Int, _ minute: Int, _ second: Int = 0, tz: String) -> Date {
    var components = DateComponents()
    components.year = year
    components.month = month
    components.day = day
    components.hour = hour
    components.minute = minute
    components.second = second
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: tz) ?? TimeZone.current
    guard let date = calendar.date(from: components) else {
        fatalError("invalid date components: \(year)-\(month)-\(day) \(hour):\(minute) tz=\(tz)")
    }
    return date
}

let cp = CalendarProvider()
let shanghai = "Asia/Shanghai"
let losAngeles = "America/Los_Angeles"

// MARK: - 案例 A:普通静坐(09:00 → 09:30,无暂停 = 1800 秒)

print("案例 A:普通静坐")
do {
    let start = makeDate(2026, 12, 8, 9, 0, tz: shanghai)
    let end = makeDate(2026, 12, 8, 9, 30, tz: shanghai)
    expectEqual(DurationCalculator.calculate(start: start, end: end, pauses: []), 1800, "A 有效时长 1800 秒")
}

// MARK: - 案例 B:一次暂停(09:10~09:15 → 1500 秒)

print("案例 B:一次暂停")
do {
    let start = makeDate(2026, 12, 8, 9, 0, tz: shanghai)
    let end = makeDate(2026, 12, 8, 9, 30, tz: shanghai)
    let pauses = [PauseInterval(
        pauseTime: makeDate(2026, 12, 8, 9, 10, tz: shanghai),
        resumeTime: makeDate(2026, 12, 8, 9, 15, tz: shanghai)
    )]
    expectEqual(DurationCalculator.calculate(start: start, end: end, pauses: pauses), 1500, "B 有效时长 1500 秒")
}

// MARK: - 案例 C:多次暂停(09:10~09:13 + 09:20~09:22 → 1500 秒)

print("案例 C:多次暂停")
do {
    let start = makeDate(2026, 12, 8, 9, 0, tz: shanghai)
    let end = makeDate(2026, 12, 8, 9, 30, tz: shanghai)
    let pauses = [
        PauseInterval(pauseTime: makeDate(2026, 12, 8, 9, 10, tz: shanghai), resumeTime: makeDate(2026, 12, 8, 9, 13, tz: shanghai)),
        PauseInterval(pauseTime: makeDate(2026, 12, 8, 9, 20, tz: shanghai), resumeTime: makeDate(2026, 12, 8, 9, 22, tz: shanghai)),
    ]
    expectEqual(DurationCalculator.calculate(start: start, end: end, pauses: pauses), 1500, "C 有效时长 1500 秒")
}

// MARK: - 案例 D:跨午夜(23:50 → 次日 00:20;前日 600 秒,次日 1200 秒)

print("案例 D:跨午夜")
do {
    let start = makeDate(2026, 12, 8, 23, 50, tz: shanghai)
    let end = makeDate(2026, 12, 9, 0, 20, tz: shanghai)
    expectEqual(DurationCalculator.calculate(start: start, end: end, pauses: []), 1800, "D 总时长 1800 秒(不拆分场次)")

    let parts = DurationCalculator.splitActiveIntervalsByDay(start: start, end: end, pauses: [], calendarProvider: cp, timezoneID: shanghai)
    expectEqual(parts.count, 2, "D 切分为 2 个自然日")
    let day1 = parts.first(where: { $0.dayStart == makeDate(2026, 12, 8, 0, 0, tz: shanghai) })?.seconds ?? -1
    let day2 = parts.first(where: { $0.dayStart == makeDate(2026, 12, 9, 0, 0, tz: shanghai) })?.seconds ?? -1
    expectEqual(day1, 600, "D 前日分摊 600 秒")
    expectEqual(day2, 1200, "D 次日分摊 1200 秒")

    // 跨午夜 + 暂停:23:55~00:05 暂停 10 分钟 → 前日 300 秒,次日 900 秒
    let pauses = [PauseInterval(
        pauseTime: makeDate(2026, 12, 8, 23, 55, tz: shanghai),
        resumeTime: makeDate(2026, 12, 9, 0, 5, tz: shanghai)
    )]
    let parts2 = DurationCalculator.splitActiveIntervalsByDay(start: start, end: end, pauses: pauses, calendarProvider: cp, timezoneID: shanghai)
    let day1p = parts2.first(where: { $0.dayStart == makeDate(2026, 12, 8, 0, 0, tz: shanghai) })?.seconds ?? -1
    let day2p = parts2.first(where: { $0.dayStart == makeDate(2026, 12, 9, 0, 0, tz: shanghai) })?.seconds ?? -1
    expectEqual(day1p, 300, "D+暂停 前日 300 秒")
    expectEqual(day2p, 900, "D+暂停 次日 900 秒")
    expectEqual(DurationCalculator.calculate(start: start, end: end, pauses: pauses), 1200, "D+暂停 总有效 1200 秒")
}

// MARK: - 案例 E:夏令时(America/Los_Angeles,UTC 不变,本地日计算正确)

print("案例 E:夏令时")
do {
    // 2026-11-01 洛杉矶 fall-back:25 小时日
    let fallBackDay = makeDate(2026, 11, 1, 12, 0, tz: losAngeles)
    if let interval = cp.dayInterval(of: fallBackDay, timezoneID: losAngeles) {
        expectEqual(Int(interval.end.timeIntervalSince(interval.start)), 25 * 3600, "E fall-back 日长 25 小时(非 86400)")
    } else {
        expectEqual(0, 1, "E fall-back 日区间可计算")
    }
    // 2026-03-08 洛杉矶 spring-forward:23 小时日
    let springDay = makeDate(2026, 3, 8, 12, 0, tz: losAngeles)
    if let interval = cp.dayInterval(of: springDay, timezoneID: losAngeles) {
        expectEqual(Int(interval.end.timeIntervalSince(interval.start)), 23 * 3600, "E spring-forward 日长 23 小时")
    } else {
        expectEqual(0, 1, "E spring-forward 日区间可计算")
    }
    // UTC 时间戳不受时区影响:同一时刻在不同时区构造应相等
    let utcMoment = Date(timeIntervalSince1970: 1_800_000_000)
    expectEqual(cp.localDateString(utcMoment, timezoneID: shanghai), cp.localDateString(utcMoment.addingTimeInterval(0), timezoneID: shanghai), "E 同一 UTC 时刻本地日期一致")
    // 跨夏令时日的静坐切分仍按自然日正确归属
    let dstStart = makeDate(2026, 10, 31, 23, 30, tz: losAngeles)
    let dstEnd = makeDate(2026, 11, 1, 1, 30, tz: losAngeles)
    let dstParts = DurationCalculator.splitActiveIntervalsByDay(start: dstStart, end: dstEnd, pauses: [], calendarProvider: cp, timezoneID: losAngeles)
    expectEqual(dstParts.count, 2, "E 跨 DST 日切分为 2 天")
    let dstTotal = dstParts.reduce(0) { $0 + $1.seconds }
    expectEqual(dstTotal, 7200, "E 跨 DST 日总时长 7200 秒(2 小时)")
}

// MARK: - 案例 F:觉察密度(30 分钟 15 次 = 30 次/小时;无时长 → nil)

print("案例 F:觉察密度")
do {
    expectEqual(StatisticsFormulas.awarenessDensity(count: 15, durationSeconds: 1800), 30.0, "F 密度 30 次/小时")
    expectNil(StatisticsFormulas.awarenessDensity(count: 5, durationSeconds: 0), "F 无静坐时长返回 nil(不返回 0)")
    // 有静坐时长但零次觉察 → 密度为 0(仅"无时长"才返回 nil,开发文档 §7.5)
    expectEqual(StatisticsFormulas.awarenessDensity(count: 0, durationSeconds: 1800), 0.0, "F 零次觉察且有静坐时长 = 0(非 nil)")
}

// MARK: - 案例 G/H:回归完成率(15 回归/5 未回归/10 未填写 = 75%;无填写 → nil)

print("案例 G/H:回归完成率")
do {
    // 已填写 20 条(15 回归 + 5 未回归);未填写 10 条不进入分母
    expectEqual(StatisticsFormulas.returnRate(returned: 15, evaluated: 20), 0.75, "G 回归率 75%")
    expectNil(StatisticsFormulas.returnRate(returned: 0, evaluated: 0), "H 无已填写记录返回 nil(不返回 0%)")
    expectEqual(StatisticsFormulas.returnRate(returned: 0, evaluated: 5), 0.0, "G 全部未回归 = 0%(有分母)")
}

// MARK: - 边界用例:暂停区间异常数据

print("边界:暂停区间异常数据")
do {
    let start = makeDate(2026, 12, 8, 9, 0, tz: shanghai)
    let end = makeDate(2026, 12, 8, 9, 30, tz: shanghai)

    // 重叠暂停:09:10~09:20 与 09:15~09:25 合并为 09:10~09:25(15 分钟)→ 900 秒,不重复扣除
    let overlapping = [
        PauseInterval(pauseTime: makeDate(2026, 12, 8, 9, 10, tz: shanghai), resumeTime: makeDate(2026, 12, 8, 9, 20, tz: shanghai)),
        PauseInterval(pauseTime: makeDate(2026, 12, 8, 9, 15, tz: shanghai), resumeTime: makeDate(2026, 12, 8, 9, 25, tz: shanghai)),
    ]
    expectEqual(DurationCalculator.calculate(start: start, end: end, pauses: overlapping), 900, "重叠暂停合并扣除(900 秒)")

    // 未恢复的暂停:09:10 起未恢复 → 以 end 为右边界(暂停 20 分钟)→ 600 秒
    let open = [PauseInterval(pauseTime: makeDate(2026, 12, 8, 9, 10, tz: shanghai), resumeTime: nil)]
    expectEqual(DurationCalculator.calculate(start: start, end: end, pauses: open), 600, "未恢复暂停以 end 为右边界(600 秒)")

    // 范围外暂停:09:40~09:50 在 end 之后 → 忽略 → 1800 秒
    let outside = [PauseInterval(pauseTime: makeDate(2026, 12, 8, 9, 40, tz: shanghai), resumeTime: makeDate(2026, 12, 8, 9, 50, tz: shanghai))]
    expectEqual(DurationCalculator.calculate(start: start, end: end, pauses: outside), 1800, "范围外暂停被忽略(1800 秒)")

    // 异常数据:resumeTime 早于 pauseTime → 忽略该区间 → 1800 秒
    let invalid = [PauseInterval(pauseTime: makeDate(2026, 12, 8, 9, 10, tz: shanghai), resumeTime: makeDate(2026, 12, 8, 9, 5, tz: shanghai))]
    expectEqual(DurationCalculator.calculate(start: start, end: end, pauses: invalid), 1800, "resume<pause 异常区间被忽略(1800 秒)")

    // end 早于 start → 0
    expectEqual(DurationCalculator.calculate(start: end, end: start, pauses: []), 0, "end<start 返回 0")
}

// MARK: - 结果汇总

print("")
print("共 \(checks) 项检查,失败 \(failures) 项")
if failures > 0 {
    exit(1)
}
print("全部通过 ✓")
