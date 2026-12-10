//
//  QuickActionHandler.swift
//  jue
//
//  Quick Action 处理器(V1.1 设计文档 §7.6)
//  分发快捷操作、调用业务 Service;不直接执行 SQL
//  所有数据写入仍由现有 Service 和 Repository 负责
//

import Foundation

enum QuickActionError: Error, LocalizedError {
    case databaseUnavailable
    case operationFailed(String)

    var errorDescription: String? {
        switch self {
        case .databaseUnavailable:
            return "暂时无法记录,请打开觉 JUE 重试"
        case .operationFailed(let message):
            return message
        }
    }
}

final class QuickActionHandler: @unchecked Sendable {

    private let containerProvider: @Sendable () throws -> AppContainer

    init(containerProvider: @escaping @Sendable () throws -> AppContainer) {
        self.containerProvider = containerProvider
    }

    /// 处理 Quick Action(非 MainActor,避免无意义地把数据库业务执行放到主线程)
    func handle(_ type: QuickActionType) async throws -> QuickActionCoordinator.QuickActionResult {
        let container = try containerProvider()

        switch type {
        case .recordAwareness:
            // 调用现有 AwarenessService.recordDaily(at:)
            // 返回类型按当前项目实际接口适配
            let eventID = try await container.awarenessService.recordDaily(at: Date())

            // 查询今日觉察总数(复用 StatisticsService)
            let now = Date()
            let stats = try await container.statisticsService.getDailyStatistics(date: now, timezoneID: TimeZone.current.identifier)

            return .recordSuccess(dailyCount: stats.totalCount)

        case .startMeditation:
            // 调用现有 MeditationService.startSession(targetDuration:type:)
            // 实际接口按当前项目适配
            let sessionID = try await container.meditationService.startSession(targetDuration: 15 * 60, type: .free)  // 默认 15 分钟,自由静坐
            return .meditationStarted(sessionID: sessionID)

        case .todayAwareness:
            // 查询今日觉察数量(复用 StatisticsService)
            let now = Date()
            let stats = try await container.statisticsService.getDailyStatistics(date: now, timezoneID: TimeZone.current.identifier)
            return .todayCount(count: stats.totalCount)
        }
    }
}
