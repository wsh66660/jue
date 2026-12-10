//
//  WidgetSnapshotService.swift
//  jue
//
//  Widget 快照服务(V1.1 开发文档 §6.1.4)
//  主 App 在以下时机刷新:新增觉察后/删除觉察后/静坐结束后/日期变化后/首页统计刷新后/App 从后台返回时
//  快照建议使用 Codable JSON 文件,保存在 App Group 容器内;文件写入使用原子替换
//

import Foundation

protocol WidgetSnapshotServiceProtocol: Sendable {

    /// 刷新快照(从原始数据计算并写入 App Group 容器)
    func refreshSnapshot() async throws

    /// 加载快照(供 Widget Extension 读取)
    func loadSnapshot() async throws -> WidgetSnapshot

    /// 清除快照(隐私关闭时调用)
    func clearSnapshot() async throws
}

final class WidgetSnapshotService: WidgetSnapshotServiceProtocol {

    private let statisticsService: any StatisticsServiceProtocol
    private let calendarProvider: CalendarProvider
    private let dateProvider: any DateProvider
    private let appGroupIdentifier: String

    // App Group 容器路径(需要在 Xcode 中配置 App Groups entitlement)
    private var snapshotURL: URL {
        // V1 简化:使用 Application Support 目录(未来扩展到 App Group)
        // 实际 Widget Extension 需要 App Group 才能访问;V1 先实现主 App 侧逻辑
        let paths = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)
        let dir = paths[0].appendingPathComponent("JUE", isDirectory: true)
        return dir.appendingPathComponent("widget-snapshot.json")
    }

    init(
        statisticsService: any StatisticsServiceProtocol,
        calendarProvider: CalendarProvider = CalendarProvider(),
        dateProvider: any DateProvider = SystemDateProvider(),
        appGroupIdentifier: String = "group.com.wsh.jue"  // 未来配置 App Groups 后使用
    ) {
        self.statisticsService = statisticsService
        self.calendarProvider = calendarProvider
        self.dateProvider = dateProvider
        self.appGroupIdentifier = appGroupIdentifier
    }

    func refreshSnapshot() async throws {
        let now = dateProvider.now
        let timezoneID = TimeZone.current.identifier

        // 从 StatisticsService 获取今日统计(复用现有统计口径)
        let stats = try await statisticsService.getDailyStatistics(date: now, timezoneID: timezoneID)

        // 构建快照(不包含私人内容)
        let snapshot = WidgetSnapshot(
            localDate: calendarProvider.localDateString(now, timezoneID: timezoneID),
            dailyCount: stats.totalCount,
            meditationCount: stats.meditationCount,
            dailyAwarenessCount: stats.dailyCount,
            meditationDuration: stats.meditationDuration,
            updatedAt: now
        )

        // 原子写入 JSON 文件
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(snapshot)

        // 确保目录存在
        let dir = snapshotURL.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)

        // 原子替换(避免 Widget 读取到一半写入的文件)
        try data.write(to: snapshotURL, options: .atomic)
    }

    func loadSnapshot() async throws -> WidgetSnapshot {
        // 读取快照文件
        guard FileManager.default.fileExists(atPath: snapshotURL.path) else {
            return .placeholder
        }

        let data = try Data(contentsOf: snapshotURL)
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601

        do {
            return try decoder.decode(WidgetSnapshot.self, from: data)
        } catch {
            // 快照损坏 → 返回占位
            return .placeholder
        }
    }

    func clearSnapshot() async throws {
        if FileManager.default.fileExists(atPath: snapshotURL.path) {
            try FileManager.default.removeItem(at: snapshotURL)
        }
    }
}
