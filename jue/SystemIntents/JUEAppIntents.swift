//
//  JUEAppIntents.swift
//  jue
//
//  App Intents 定义(V1.1 开发文档 §6.2、doc/05 §八)
//  所有 App Intent 必须复用现有 Service;不能直接写 SQL
//  Intent 可能在主 App 未运行时执行;必须能够独立初始化依赖
//

import AppIntents
import Foundation

// MARK: - 记录一次觉察

struct RecordAwarenessIntent: AppIntent {

    static let title: LocalizedStringResource = "记录一次觉察"

    static let description = IntentDescription("记录一次日常觉察")

    static let openAppWhenRun: Bool = true

    func perform() async throws -> some IntentResult & ProvidesDialog {
        // 初始化 AppContainer(独立于主 App 内存状态)
        let container = try IntentDependencies.makeContainer()

        // 调用现有 AwarenessService.recordDaily(at:)
        _ = try await container.awarenessService.recordDaily(at: Date())

        // 查询今日觉察数量(复用 StatisticsService)
        let now = Date()
        let stats = try await container.statisticsService.getDailyStatistics(date: now, timezoneID: TimeZone.current.identifier)

        return .result(
            dialog: IntentDialog(stringLiteral: "已记录一次觉察。今日共 \(stats.totalCount) 次。")
        )
    }
}

// MARK: - 开始静坐

struct StartMeditationIntent: AppIntent {

    static let title: LocalizedStringResource = "开始静坐"

    static let description = IntentDescription("开始一次静坐练习")

    static let openAppWhenRun: Bool = true

    @Parameter(title: "目标时长(分钟)")
    var durationMinutes: Int

    init() {
        durationMinutes = 15  // 默认 15 分钟
    }

    func perform() async throws -> some IntentResult & ProvidesDialog {
        // 参数校验(5~60 分钟)
        guard durationMinutes >= 5 && durationMinutes <= 60 else {
            return .result(
                dialog: IntentDialog(stringLiteral: "目标时长需在 5~60 分钟之间。")
            )
        }

        let container = try IntentDependencies.makeContainer()

        // 调用现有 MeditationService.startSession(targetDuration:type:)
        // 复用 V2 单一活动场次索引(并发安全)
        do {
            let sessionID = try await container.meditationService.startSession(
                targetDuration: durationMinutes * 60,
                type: .free
            )
            return .result(
                dialog: IntentDialog(stringLiteral: "静坐已开始,目标 \(durationMinutes) 分钟。")
            )
        } catch {
            // 已有活动静坐场次 → 返回现有场次信息
            return .result(
                dialog: IntentDialog(stringLiteral: "已有静坐正在进行,请打开觉 JUE 查看。")
            )
        }
    }
}

// MARK: - 查询今日觉察数量

struct TodayAwarenessIntent: AppIntent {

    static let title: LocalizedStringResource = "查询今日觉察次数"

    static let description = IntentDescription("查询今日觉察记录数量")

    static let openAppWhenRun: Bool = false  // 查询类 Intent 不需要打开 App

    func perform() async throws -> some IntentResult & ProvidesDialog {
        let container = try IntentDependencies.makeContainer()

        // 调用现有 StatisticsService(复用统计口径)
        let now = Date()
        let stats = try await container.statisticsService.getDailyStatistics(date: now, timezoneID: TimeZone.current.identifier)

        return .result(
            dialog: IntentDialog(stringLiteral: "今日已觉察 \(stats.totalCount) 次。")
        )
    }
}

// MARK: - Intent 依赖初始化

enum IntentDependencies {

    /// 创建 AppContainer(独立于主 App 内存状态)
    /// 注意:App Intent 可能在 Extension 或后台执行;数据库路径必须与主 App 一致
    static func makeContainer() throws -> AppContainer {
        // V1 简化:使用默认数据库路径(Application Support/JUE/jue.sqlite)
        // 未来如果 App Intents 放入独立 Extension,需要重新验证数据库访问方式
        return try AppContainer()
    }
}

// MARK: - AppShortcutsProvider

struct JUEAppShortcuts: AppShortcutsProvider {

    static var appShortcuts: [AppShortcut] {

        AppShortcut(
            intent: RecordAwarenessIntent(),
            phrases: [
                "在\(.applicationName)记录一次觉察",
                "使用\(.applicationName)记录觉察",
                "\(.applicationName)记录觉察"
            ],
            shortTitle: "记录觉察",
            systemImageName: "eye"
        )

        AppShortcut(
            intent: StartMeditationIntent(),
            phrases: [
                "在\(.applicationName)开始静坐",
                "使用\(.applicationName)开始静坐",
                "\(.applicationName)静坐"
            ],
            shortTitle: "开始静坐",
            systemImageName: "figure.mind.and.body"
        )

        AppShortcut(
            intent: TodayAwarenessIntent(),
            phrases: [
                "查询\(.applicationName)今日觉察",
                "查看\(.applicationName)今日觉察次数",
                "\(.applicationName)今日觉察"
            ],
            shortTitle: "今日觉察",
            systemImageName: "chart.bar"
        )
    }
}
