//
//  JUEFormat.swift
//  jue
//
//  时长/密度/百分比文本格式化(首页、静坐报告、统计页共用)。
//  时刻显示统一使用 Text(date, format:)(系统本地时区,PRD §4.7),
//  本文件只处理时长与比率文本。
//

import Foundation

enum JUEFormat {

    /// 时长文本:0 → "0分钟";不足 1 分钟 → "X秒";
    /// ≥60 分钟 → "X小时Y分钟"(整小时省略分钟)
    static func durationText(_ seconds: Int) -> String {
        guard seconds > 0 else { return "0分钟" }
        guard seconds >= 60 else { return "\(seconds)秒" }
        let minutes = seconds / 60
        let hours = minutes / 60
        guard hours > 0 else { return "\(minutes)分钟" }
        let restMinutes = minutes % 60
        return restMinutes > 0 ? "\(hours)小时\(restMinutes)分钟" : "\(hours)小时"
    }

    /// 觉察密度文本(次/小时,保留 1 位小数)
    static func densityText(_ density: Double) -> String {
        String(format: "%.1f次/小时", density)
    }

    /// 比率文本(百分比,取整)
    static func percentText(_ ratio: Double) -> String {
        "\(Int((ratio * 100).rounded()))%"
    }

    /// 每日问候语(PRD §3.1 A,按日轮换)
    private static let greetings = [
        "此刻,你的心在哪里?",
        "念起即觉,觉而不随。",
        "不必追逐念头,只需看见它。",
        "心有所觉,便是修行。",
    ]

    static func dailyGreeting(dayOfYear: Int) -> String {
        greetings[abs(dayOfYear) % greetings.count]
    }
}
