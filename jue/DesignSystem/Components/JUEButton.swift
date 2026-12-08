//
//  JUEButton.swift
//  jue
//
//  按钮规范(详细开发文档 §10.4:PrimaryButton / SecondaryButton)。
//  按压反馈 150~200ms 轻微缩放(§10.5),支持减少动态效果;
//  点击区域通过内边距保证接近 44×44pt(§10.7)。
//

import SwiftUI
import UIKit

/// 主按钮:墨绿底(深色模式为浅绿底),文字色随明暗反转自动保证对比度
struct JUEPrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(JUETypography.button)
            .fontWeight(.medium)
            .foregroundStyle(JUEColors.onPrimary)
            .padding(.vertical, JUESpacing.md)
            .padding(.horizontal, JUESpacing.xl)
            .frame(minHeight: 44)
            .background(JUEColors.primary, in: Capsule())
            .contentShape(Capsule())
            .scaleEffect(configuration.isPressed ? 0.97 : 1.0)
            .animation(JUEAnimation.resolved(JUEAnimation.buttonPress, reduceMotion: UIAccessibility.isReduceMotionEnabled), value: configuration.isPressed)
            .accessibilityHint(configuration.isPressed ? "" : "点按确认")
    }
}

/// 次按钮:浅绿底(深色模式为深绿底),主文字色
struct JUESecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(JUETypography.button)
            .fontWeight(.medium)
            .foregroundStyle(JUEColors.textPrimary)
            .padding(.vertical, JUESpacing.md)
            .padding(.horizontal, JUESpacing.xl)
            .frame(minHeight: 44)
            .background(JUEColors.secondary, in: Capsule())
            .contentShape(Capsule())
            .scaleEffect(configuration.isPressed ? 0.97 : 1.0)
            .animation(JUEAnimation.resolved(JUEAnimation.buttonPress, reduceMotion: UIAccessibility.isReduceMotionEnabled), value: configuration.isPressed)
    }
}

/// 文字按钮:无底色,用于"查看全部""重试"等轻量操作
struct JUEPlainButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(JUETypography.button)
            .foregroundStyle(JUEColors.textSecondary)
            .padding(.vertical, JUESpacing.sm)
            .padding(.horizontal, JUESpacing.sm)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
            .opacity(configuration.isPressed ? 0.7 : 1.0)
            .animation(JUEAnimation.resolved(JUEAnimation.buttonPress, reduceMotion: UIAccessibility.isReduceMotionEnabled), value: configuration.isPressed)
    }
}

extension View {
    func juePrimaryButton() -> some View { buttonStyle(JUEPrimaryButtonStyle()) }
    func jueSecondaryButton() -> some View { buttonStyle(JUESecondaryButtonStyle()) }
    func juePlainButton() -> some View { buttonStyle(JUEPlainButtonStyle()) }
}
