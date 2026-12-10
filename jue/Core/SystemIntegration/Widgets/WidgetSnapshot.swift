//
//  WidgetSnapshot.swift
//  jue
//
//  Widget 数据快照模型(V1.1 开发文档 §6.1.3)
//  轻量 JSON 快照保存在 App Group 容器内;主 App 更新快照,Widget 读取快照
//  不包含日记正文、念头备注、私人描述
//

import Foundation

struct WidgetSnapshot: Codable, Sendable {

    /// 本地日期(yyyy-MM-dd)
    let localDate: String

    /// 今日觉察总数
    let dailyCount: Int

    /// 今日静坐场次数
    let meditationCount: Int

    /// 今日日常觉察次数
    let dailyAwarenessCount: Int

    /// 今日静坐总时长(秒)
    let meditationDuration: Int

    /// 快照更新时间
    let updatedAt: Date

    init(
        localDate: String,
        dailyCount: Int,
        meditationCount: Int,
        dailyAwarenessCount: Int,
        meditationDuration: Int,
        updatedAt: Date = Date()
    ) {
        self.localDate = localDate
        self.dailyCount = dailyCount
        self.meditationCount = meditationCount
        self.dailyAwarenessCount = dailyAwarenessCount
        self.meditationDuration = meditationDuration
        self.updatedAt = updatedAt
    }

    /// 占位快照(无数据时展示)
    static var placeholder: WidgetSnapshot {
        WidgetSnapshot(
            localDate: "---- -- --",
            dailyCount: 0,
            meditationCount: 0,
            dailyAwarenessCount: 0,
            meditationDuration: 0,
            updatedAt: Date.distantPast
        )
    }
}
