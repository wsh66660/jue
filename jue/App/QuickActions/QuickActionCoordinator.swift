//
//  QuickActionCoordinator.swift
//  jue
//
//  Quick Action 协调器(V1.1 设计文档 §7.7)
//  暂存收到的 Quick Action,等数据库初始化完成后再执行
//  支持冷启动(App 未运行)与热启动(App 已运行)两种场景
//

import Foundation
import Observation

@MainActor
@Observable
final class QuickActionCoordinator {

    static let shared = QuickActionCoordinator()

    private init() {}

    /// 待执行的 Quick Action 类型( nil 表示无待执行操作)
    private(set) var pendingAction: QuickActionType?

    /// 执行结果反馈(供首页显示)
    private(set) var lastResult: QuickActionResult?

    enum QuickActionResult: Sendable {
        case recordSuccess(dailyCount: Int)
        case meditationStarted(sessionID: UUID)
        case meditationAlreadyActive(sessionID: UUID)
        case todayCount(count: Int)
        case failure(message: String)
    }

    /// 入队 Quick Action(由 AppDelegate 或 SceneDelegate 调用)
    func enqueue(_ type: QuickActionType) {
        pendingAction = type
    }

    /// 清除待执行操作(执行完成后调用)
    func clearPending() {
        pendingAction = nil
    }

    /// 设置执行结果(供首页显示反馈)
    func setResult(_ result: QuickActionResult?) {
        lastResult = result
    }

    /// 清除执行结果(反馈显示后调用)
    func clearResult() {
        lastResult = nil
    }
}
