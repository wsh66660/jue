//
//  AwarenessButton.swift
//  jue
//
//  一键觉察按钮(详细开发文档 §8.3、PRD §3.2)。
//  点击后:按钮轻微缩放动画(150~200ms)、显示「已觉察」、
//  轻量触觉反馈、数字增加。支持减少动态效果(开发文档 §10.5、§10.7)。
//  每次真实点击都允许记录,不做限流(PRD §3.2 防重复记录规则)。
//

import SwiftUI
import UIKit

struct AwarenessButton: View {

    /// 记录动作;返回 nil 表示失败(错误信息由 ViewModel 承载)
    var action: () async -> UUID?

    @State private var acknowledged = false
    /// 闪烁世代计数:防止连续点击时旧的隐藏任务提前熄灭新反馈
    @State private var flashGeneration = 0

    var body: some View {
        Button(action: tap) {
            label
        }
        .buttonStyle(JUEAwarenessButtonStyle())
    }

    private func tap() {
        Task {
            let id = await action()
            guard id != nil else { return }
            // 记录成功:轻量触觉反馈(PRD §3.2 快速反馈)
            HapticFeedback.awarenessRecorded()
            flashGeneration += 1
            acknowledged = true
            let generation = flashGeneration
            try? await Task.sleep(for: .milliseconds(1200))
            if flashGeneration == generation {
                acknowledged = false
            }
        }
    }

    private var label: some View {
        VStack(spacing: JUESpacing.sm) {
            Image(systemName: acknowledged ? "checkmark.seal.fill" : "eye.fill")
                .font(.system(size: 30, weight: .regular))
                .accessibilityHidden(true)
            Text(acknowledged ? "已觉察" : "日常觉察")
                .font(JUETypography.sectionHeader)
                .fontWeight(.semibold)
            Text("点击记录一次觉察")
                .font(JUETypography.caption)
        }
        .foregroundStyle(JUEColors.onPrimary)
        .frame(maxWidth: .infinity)
        .padding(.vertical, JUESpacing.xl)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(acknowledged ? "已觉察" : "日常觉察")
        .accessibilityHint("记录一次日常觉察")
    }
}

/// 觉察按钮专用样式:主色大圆角卡片 + 按压轻微缩放
struct JUEAwarenessButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(JUEColors.primary, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .scaleEffect(configuration.isPressed ? 0.97 : 1.0)
            .animation(
                JUEAnimation.resolved(JUEAnimation.buttonPress, reduceMotion: UIAccessibility.isReduceMotionEnabled),
                value: configuration.isPressed
            )
            .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}
