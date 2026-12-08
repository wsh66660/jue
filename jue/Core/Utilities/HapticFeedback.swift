//
//  HapticFeedback.swift
//  jue
//
//  触觉反馈(详细开发文档 §10.6):
//  觉察记录成功使用轻量触觉反馈;暂停和结束使用不同反馈;
//  用户可以关闭(开发文档 §10.6、PRD §13.6)。
//  V1 开关存于 UserDefaults,未来可迁移至 app_settings 表(开发文档 §3.15)。
//

import UIKit

enum HapticFeedback {

    private static let enabledKey = "jue.hapticEnabled"

    /// 用户触觉开关(默认开启)
    static var isEnabled: Bool {
        get {
            UserDefaults.standard.object(forKey: enabledKey) as? Bool ?? true
        }
        set {
            UserDefaults.standard.set(newValue, forKey: enabledKey)
        }
    }

    /// 觉察记录成功:轻量
    static func awarenessRecorded() {
        impact(.light)
    }

    /// 静坐暂停:中等
    static func meditationPaused() {
        impact(.medium)
    }

    /// 静坐结束:成功提示
    static func meditationFinished() {
        notification(.success)
    }

    /// 删除/撤销:警告提示
    static func deleteOccurred() {
        notification(.warning)
    }

    private static func impact(_ style: UIImpactFeedbackGenerator.FeedbackStyle) {
        guard isEnabled else { return }
        UIImpactFeedbackGenerator(style: style).impactOccurred()
    }

    private static func notification(_ type: UINotificationFeedbackGenerator.FeedbackType) {
        guard isEnabled else { return }
        UINotificationFeedbackGenerator().notificationOccurred(type)
    }
}
