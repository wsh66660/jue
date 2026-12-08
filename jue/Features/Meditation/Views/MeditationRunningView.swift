//
//  MeditationRunningView.swift
//  jue
//
//  静坐进行中页(PRD §3.3 B/C、详细开发文档 §8.5)。
//  - 计时显示用 TimelineView 每秒刷新,只负责界面;实际时长来自 ViewModel
//    (基线 + ContinuousClock,前台返回时用数据库绝对时间重同步,开发文档 §7.2)。
//  - 觉察按钮始终容易点击;每次点击都允许记录,不自动合并(PRD §3.2)。
//  - 暂停期间不累计时长、禁用觉察按钮(PRD §3.3 C)。
//  - 静坐期间保持屏幕常亮(V1 默认策略;用户设置项后续提供)。
//

import SwiftUI
import UIKit

struct MeditationRunningView: View {

    let viewModel: MeditationFlowViewModel

    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase

    @State private var showFinishConfirmation = false

    var body: some View {
        VStack(spacing: JUESpacing.xxl) {
            Spacer()

            timerSection

            progressRing

            awarenessButton

            controlsSection

            Spacer()
        }
        .padding(.horizontal, JUESpacing.lg)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(JUEColors.background)
        .overlay(alignment: .topTrailing) {
            // 离开仅关闭流程;静坐场次仍在数据库中计时,再次进入会提示恢复
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.title3)
                    .foregroundStyle(JUEColors.textSecondary)
                    .frame(width: 44, height: 44)
                    .accessibilityLabel("离开,静坐在后台继续计时")
            }
            .buttonStyle(.plain)
            .padding(.trailing, JUESpacing.md)
            .padding(.top, JUESpacing.sm)
        }
        // 静坐期间保持屏幕常亮,离开本页面恢复(开发文档 §8.5 锁屏保持计时)
        .onAppear { UIApplication.shared.isIdleTimerDisabled = true }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
        // 回到前台:根据数据库绝对时间重新计算显示时长(开发文档 §7.2)
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .active {
                Task { await viewModel.syncFromDatabase() }
            }
        }
        .confirmationDialog(
            "结束这次静坐?",
            isPresented: $showFinishConfirmation,
            titleVisibility: .visible
        ) {
            Button("结束") {
                Task { await viewModel.enterReportPhase() }
            }
            Button("继续静坐", role: .cancel) {}
        } message: {
            Text("将生成静坐报告;已记录的觉察事件会保留。")
        }
    }

    // MARK: - 计时显示(TimelineView 每秒刷新,仅显示用)

    private var timerSection: some View {
        VStack(spacing: JUESpacing.sm) {
            Text(viewModel.isPaused ? "已暂停" : "静坐中")
                .font(JUETypography.caption)
                .foregroundStyle(viewModel.isPaused ? JUEColors.accent : JUEColors.textSecondary)
                .accessibilityAddTraits(.isHeader)

            TimelineView(.periodic(from: .now, by: 1.0)) { _ in
                Text(Self.formatElapsed(viewModel.displayElapsedSeconds))
                    .font(.system(size: 52, weight: .light, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(JUEColors.textPrimary)
                    .accessibilityLabel("已静坐 \(Self.formatElapsed(viewModel.displayElapsedSeconds))")
            }

            Text(viewModel.isPaused ? "暂停期间不累计时长" : "已经静坐")
                .font(JUETypography.caption)
                .foregroundStyle(JUEColors.textSecondary)

            Text(targetInfoText)
                .font(JUETypography.caption)
                .foregroundStyle(viewModel.remainingSeconds <= 0 ? JUEColors.accent : JUEColors.textSecondary)
                .accessibilityLabel(targetInfoText)
        }
    }

    private var targetInfoText: String {
        guard let target = viewModel.activeSession?.targetDuration else { return "" }
        if viewModel.remainingSeconds > 0 {
            return "目标 \(target / 60) 分钟 · 剩余 \(Self.formatElapsed(viewModel.remainingSeconds))"
        }
        return "目标 \(target / 60) 分钟 · 已达成"
    }

    /// mm:ss(不足 1 小时)或 h:mm:ss
    static func formatElapsed(_ seconds: Int) -> String {
        let s = max(0, seconds)
        let hours = s / 3600
        let minutes = (s % 3600) / 60
        let secs = s % 60
        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, secs)
        }
        return String(format: "%02d:%02d", minutes, secs)
    }

    // MARK: - 进度环 + 本次觉察计数

    private var progressRing: some View {
        let progress = ringProgress
        return ZStack {
            Circle()
                .stroke(JUEColors.divider, lineWidth: 6)
            Circle()
                .trim(from: 0, to: progress)
                .stroke(JUEColors.primary, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(
                    JUEAnimation.resolved(.linear(duration: 1), reduceMotion: UIAccessibility.isReduceMotionEnabled),
                    value: progress
                )
            VStack(spacing: JUESpacing.xs) {
                Text("\(viewModel.awarenessCount)")
                    .font(JUETypography.statNumber)
                    .fontWeight(.semibold)
                    .monospacedDigit()
                    .foregroundStyle(JUEColors.textPrimary)
                Text("本次觉察")
                    .font(JUETypography.caption)
                    .foregroundStyle(JUEColors.textSecondary)
            }
        }
        .frame(width: 180, height: 180)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("本次觉察 \(viewModel.awarenessCount) 次,目标进度 \(Int((progress * 100).rounded()))%")
    }

    private var ringProgress: Double {
        guard let target = viewModel.activeSession?.targetDuration, target > 0 else { return 0 }
        return min(1, Double(viewModel.displayElapsedSeconds) / Double(target))
    }

    // MARK: - 觉察按钮(大号圆形,始终容易点击)

    private var awarenessButton: some View {
        Button {
            Task { await viewModel.recordAwareness() }
        } label: {
            VStack(spacing: JUESpacing.xs) {
                Image(systemName: "eye.fill")
                    .font(.title2)
                    .accessibilityHidden(true)
                Text("觉察 +1")
                    .font(JUETypography.sectionHeader)
                    .fontWeight(.semibold)
            }
            .foregroundStyle(JUEColors.onPrimary)
        }
        .buttonStyle(MeditationAwarenessButtonStyle())
        .disabled(viewModel.isPaused)
        .opacity(viewModel.isPaused ? 0.5 : 1)
        .accessibilityHint("记录一次静坐中的觉察")
    }

    // MARK: - 控制(暂停/恢复 + 结束)

    private var controlsSection: some View {
        HStack(spacing: JUESpacing.xl) {
            if viewModel.isPaused {
                Button {
                    Task { await viewModel.resume() }
                } label: {
                    Text("继续静坐")
                }
                .juePrimaryButton()
            } else {
                Button {
                    Task { await viewModel.pause() }
                } label: {
                    Text("暂停")
                }
                .jueSecondaryButton()
            }

            Button {
                showFinishConfirmation = true
            } label: {
                Text("结束")
            }
            .juePlainButton()
            .accessibilityHint("结束后生成静坐报告")
        }
        .frame(maxWidth: .infinity)
    }
}

/// 静坐觉察按钮样式:主色大圆 + 按压轻微缩放(150~200ms,开发文档 §10.5)
struct MeditationAwarenessButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .frame(width: 128, height: 128)
            .background(Circle().fill(JUEColors.primary))
            .scaleEffect(configuration.isPressed ? 0.96 : 1.0)
            .animation(
                JUEAnimation.resolved(JUEAnimation.buttonPress, reduceMotion: UIAccessibility.isReduceMotionEnabled),
                value: configuration.isPressed
            )
            .contentShape(Circle())
    }
}
