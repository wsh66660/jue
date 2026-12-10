//
//  AppDelegate.swift
//  jue
//
//  UIApplicationDelegate 适配(V1.1 设计文档 §7.7)
//  处理 Quick Action 回调:
//  - 热启动(App 已运行):performActionFor
//  - 冷启动(App 未运行):didFinishLaunchingWithOptions 的 launchOptions
//  - SwiftUI 生命周期:需要 SceneDelegate 或 connectionOptions
//

import UIKit

final class AppDelegate: NSObject, UIApplicationDelegate {

    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        // 冷启动场景:从 launchOptions 获取 Quick Action
        if let shortcutItem = launchOptions?[.shortcutItem] as? UIApplicationShortcutItem {
            handleShortcutItem(shortcutItem)
        }
        return true
    }

    /// App 已运行时,用户长按图标选择 Quick Action 的回调(热启动)
    func application(
        _ application: UIApplication,
        performActionFor shortcutItem: UIApplicationShortcutItem,
        completionHandler: @escaping (Bool) -> Void
    ) {
        let handled = handleShortcutItem(shortcutItem)
        completionHandler(handled)
    }

    /// 处理 Quick Action(入队到协调器)
    private func handleShortcutItem(_ shortcutItem: UIApplicationShortcutItem) -> Bool {
        guard let type = QuickActionType(rawValue: shortcutItem.type) else {
            return false
        }
        // 入队到协调器(等数据库初始化完成后再执行)
        QuickActionCoordinator.shared.enqueue(type)
        return true
    }
}
