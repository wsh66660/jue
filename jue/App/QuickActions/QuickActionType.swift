//
//  QuickActionType.swift
//  jue
//
//  Home Screen Quick Actions 类型常量(V1.1 设计文档 §7.5)
//  类型字符串必须稳定且唯一,与 Info.plist 中 UIApplicationShortcutItems 对应
//

import Foundation

enum QuickActionType: String, Sendable {
    /// 记录一次日常觉察
    case recordAwareness = "com.dashun.jue.quickaction.record-awareness"

    /// 开始静坐(复用现有 MeditationService)
    case startMeditation = "com.dashun.jue.quickaction.start-meditation"

    /// 查询今日觉察数量
    case todayAwareness = "com.dashun.jue.quickaction.today-awareness"
}
