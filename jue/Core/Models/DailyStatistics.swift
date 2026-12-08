//
//  DailyStatistics.swift
//  jue
//
//  统计结果模型(详细开发文档 §6.4、PRD §3.7)
//  统计统一由 StatisticsService 计算,页面不得自行实现统计口径。
//

import Foundation

/// 念头分类统计项
struct CategoryStatistics: Sendable, Hashable {
    let categoryID: UUID?
    let name: String
    let count: Int
}

/// 觉察场景统计项
struct ContextStatistics: Sendable, Hashable {
    let contextID: UUID?
    let name: String
    let count: Int
}

/// 趋势数据点:按自然日(或月/周)聚合的觉察数量与静坐时长。
/// date 为聚合桶的起点(用户时区)。
struct TrendPoint: Identifiable, Sendable, Hashable {
    var id: Date { date }
    let date: Date
    let meditationCount: Int
    let dailyCount: Int
    /// 该桶内有效静坐时长(秒),跨午夜静坐按自然日分摊
    let meditationDuration: Int

    var totalCount: Int { meditationCount + dailyCount }
}

/// 今日统计
struct DailyStatistics: Sendable {
    let date: Date
    let dayStart: Date?
    let dayEnd: Date?
    let totalCount: Int
    let meditationCount: Int
    let dailyCount: Int
    /// 今日静坐有效总时长(秒)
    let meditationDuration: Int
    let sessionCount: Int
    let categoryDistribution: [CategoryStatistics]
    let contextDistribution: [ContextStatistics]
    /// 回归完成率;无已填写回归状态的记录时为 nil(不返回 0%)
    let returnRate: Double?
}

/// 每周统计
struct WeeklyStatistics: Sendable {
    let weekStart: Date?
    let weekEnd: Date?
    /// 每日趋势点
    let points: [TrendPoint]
    let totalCount: Int
    let meditationCount: Int
    let dailyCount: Int
    let meditationDuration: Int
    let sessionCount: Int
    /// 本周有觉察记录的天数
    let daysRecorded: Int
    /// 平均每日记录次数
    let averagePerDay: Double
}

/// 每月统计
struct MonthlyStatistics: Sendable {
    let monthStart: Date?
    let monthEnd: Date?
    /// 每日趋势点
    let points: [TrendPoint]
    let totalCount: Int
    let meditationCount: Int
    let dailyCount: Int
    let meditationDuration: Int
    let sessionCount: Int
    let daysRecorded: Int
    let averagePerDay: Double
}

/// 年度统计
struct YearlyStatistics: Sendable {
    let year: Int
    let yearStart: Date?
    let yearEnd: Date?
    /// 每月趋势点
    let points: [TrendPoint]
    let totalCount: Int
    let meditationCount: Int
    let dailyCount: Int
    let meditationDuration: Int
    let sessionCount: Int
    /// 全年有觉察记录的天数
    let daysRecorded: Int
    /// 全年有静坐的天数
    let meditationDays: Int
}

/// 统计公式(开发文档 §7.5、§7.6)
enum StatisticsFormulas {
    /// 回归完成率 = 已回归 ÷ 已填写回归状态;未填写不进入分母。
    /// 没有任何已填写记录时返回 nil(不返回 0%)。
    static func returnRate(returned: Int, evaluated: Int) -> Double? {
        guard evaluated > 0 else { return nil }
        return Double(returned) / Double(evaluated)
    }

    /// 觉察密度 = 觉察次数 ÷ 有效静坐小时数;无静坐时长返回 nil。
    /// 只统计静坐觉察,不混入日常觉察。
    static func awarenessDensity(count: Int, durationSeconds: Int) -> Double? {
        guard durationSeconds > 0 else { return nil }
        let hours = Double(durationSeconds) / 3600.0
        guard hours > 0 else { return nil }
        return Double(count) / hours
    }
}
