//
//  AppDelegate.swift
//  jue
//
//  UIApplicationDelegate 适配(V1.1 设计文档 §7.7)
//  处理 Quick Action 回调:App 已运行时的 performActionFor
//  冷启动场景由 SceneDelegate 或 SwiftUI 生命周期处理
//

import UIKit

final class AppDelegate: NSObject, UIApplicationDelegate {

    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        // App 启动完成(数据库初始化在 AppContainer 中完成)
        return true
    }

    /// App 已运行时,用户长按图标选择 Quick Action 的回调
    func application(
        _ application: UIApplication,
        performActionFor shortcutItem: UIApplicationShortcutItem,
        completionHandler: @escaping (Bool) -> Void
    ) {
        guard let type = QuickActionType(rawValue: shortcutItem.type) else {
            completionHandler(false)
            return
        }

        // 入队到协调器(等数据库初始化完成后再执行)
        QuickActionCoordinator.shared.enqueue(type)
        completionHandler(true)
    }
}
