//
//  QuickActionExecutor.swift
//  jue
//
//  Quick Action 执行器(V1.1 设计文档 §7.7)
//  等待数据库初始化完成后执行待处理的 Quick Action
//  支持冷启动(App 未运行)与热启动(App 已运行)
//

import Foundation
import SwiftUI

@MainActor
final class QuickActionExecutor {

    private let handler: QuickActionHandler
    private let coordinator = QuickActionCoordinator.shared

    init(containerProvider: @escaping @Sendable () throws -> AppContainer) {
        self.handler = QuickActionHandler(containerProvider: containerProvider)
    }

    /// 执行待处理的 Quick Action(由 RootView 或首页在数据库初始化完成后调用)
    func executePendingIfNeeded() async {
        guard let action = coordinator.pendingAction else { return }

        // 清除待执行标记(防止重复执行)
        coordinator.clearPending()

        do {
            let result = try await handler.handle(action)
            coordinator.setResult(result)

            // 延迟清除结果反馈(供首页显示后清除)
            try? await Task.sleep(nanoseconds: 5_000_000_000)  // 5 秒
            coordinator.clearResult()
        } catch {
            coordinator.setResult(.failure(message: error.localizedDescription))
            try? await Task.sleep(nanoseconds: 5_000_000_000)
            coordinator.clearResult()
        }
    }
}
