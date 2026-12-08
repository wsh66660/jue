//
//  JUEDateFormat.swift
//  jue
//
//  统一日期/时间文本格式(PRD §4.7:显示使用设备本地时区)。
//  统一采用数字格式「2026-12-08 12:11:11」(国内主流格式):
//  en_US_POSIX 固定区域设置 + 24 小时制,不受系统语言影响;
//  星期使用中文(周日~周六)。
//

import Foundation

enum JUEDateFormat {

    /// 完整日期时间:2026-12-08 12:11:11
    static func dateTimeString(_ date: Date) -> String {
        string(from: date, pattern: "yyyy-MM-dd HH:mm:ss")
    }

    /// 日期:2026-12-08
    static func dateString(_ date: Date) -> String {
        string(from: date, pattern: "yyyy-MM-dd")
    }

    /// 日期 + 中文星期:2026-12-08 周二
    static func dateStringWithWeekday(_ date: Date) -> String {
        let base = dateString(date)
        // weekday: 1=周日 ... 7=周六
        let weekday = Calendar(identifier: .gregorian).component(.weekday, from: date)
        guard (1...7).contains(weekday) else { return base }
        let names = ["周日", "周一", "周二", "周三", "周四", "周五", "周六"]
        return "\(base) \(names[weekday - 1])"
    }

    /// 时间(24 小时制):14:05 或 14:05:09
    static func timeString(_ date: Date, withSeconds: Bool = false) -> String {
        string(from: date, pattern: withSeconds ? "HH:mm:ss" : "HH:mm")
    }

    private static func string(from date: Date, pattern: String) -> String {
        let formatter = DateFormatter()
        // en_US_POSIX:数字格式不受系统语言、纪元名、12/24 小时制设置影响
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = pattern
        // 时区:跟随设备当前时区(PRD §4.7 默认规则)
        return formatter.string(from: date)
    }
}
