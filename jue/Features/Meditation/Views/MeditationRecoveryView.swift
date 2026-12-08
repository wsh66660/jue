//
//  MeditationRecoveryView.swift
//  jue
//
//  未结束静坐场次的恢复确认页(详细开发文档 §7.2 恢复流程):
//  启动发现 running/paused 场次 → 展示上次检查点与累计时长 →
//  继续 / 结束并保存 / 放弃。
//  不得未经用户确认就把数小时甚至数天的中断时间计入静坐(开发文档 §7.2)。
//

import SwiftUI

struct MeditationRecoveryView: View {

    let viewModel: MeditationFlowViewModel
    /// 放弃后退出流程(回到首页)
    var onComplete: () -> Void

    @Environment(\.dismiss) private var dismiss

    @State private var showDiscardConfirmation = false
    @State private var isProcessing = false

    var body: some View {
        ScrollView {
            VStack(spacing: JUESpacing.xl) {
                VStack(spacing: JUESpacing.sm) {
                    Image(systemName: "pause.circle.fill")
                        .font(.system(size: 44, weight: .light))
                        .foregroundStyle(JUEColors.accent)
                        .accessibilityHidden(true)
                    Text("检测到未完成的静坐")
                        .font(JUETypography.pageTitle)
                        .foregroundStyle(JUEColors.textPrimary)
                        .accessibilityAddTraits(.isHeader)
                    Text(sessionInfoText)
                        .font(JUETypography.caption)
                        .foregroundStyle(JUEColors.textSecondary)
                        .multilineTextAlignment(.center)
                }
                .padding(.top, JUESpacing.xxl)

                // 时长说明(中性措辞)
                JUECard {
                    VStack(alignment: .leading, spacing: JUESpacing.sm) {
                        HStack {
                            Text(viewModel.activeSession?.status == .paused ? "当前已暂停" : "当前进行中")
                                .font(JUETypography.caption)
                                .foregroundStyle(JUEColors.textSecondary)
                            Spacer()
                            Text("累计 \(JUEFormat.durationText(viewModel.displayElapsedSeconds))")
                                .font(JUETypography.sectionHeader)
                                .monospacedDigit()
                                .foregroundStyle(JUEColors.textPrimary)
                        }
                        Text("这段时间可能包含静坐被中断的时长。选择「结束并保存」将把当前累计时间计入报告;选择「继续」从当前状态接着静坐。")
                            .font(JUETypography.caption)
                            .foregroundStyle(JUEColors.textSecondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }

                // 三个选项(开发文档 §7.2:继续 / 结束保存 / 放弃)
                VStack(spacing: JUESpacing.md) {
                    Button {
                        continueSession()
                    } label: {
                        Text("继续静坐")
                    }
                    .juePrimaryButton()
                    .disabled(isProcessing)
                    .accessibilityHint("从中断处继续这次静坐")

                    Button {
                        finishAndSave()
                    } label: {
                        Text("结束并保存")
                    }
                    .jueSecondaryButton()
                    .disabled(isProcessing)
                    .accessibilityHint("生成静坐报告并保存累计时长")

                    Button(role: .destructive) {
                        showDiscardConfirmation = true
                    } label: {
                        Text("放弃这次静坐")
                            .font(JUETypography.button)
                            .foregroundStyle(JUEColors.destructive)
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .disabled(isProcessing)
                    .accessibilityHint("删除这次静坐及其觉察记录")
                }
                .padding(.horizontal, JUESpacing.xl)

                Spacer(minLength: JUESpacing.xl)
            }
            .padding(.horizontal, JUESpacing.lg)
        }
        .background(JUEColors.background)
        .overlay(alignment: .topTrailing) {
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.title3)
                    .foregroundStyle(JUEColors.textSecondary)
                    .frame(width: 44, height: 44)
                    .accessibilityLabel("稍后处理")
            }
            .buttonStyle(.plain)
            .padding(.trailing, JUESpacing.md)
            .padding(.top, JUESpacing.sm)
        }
        .confirmationDialog(
            "确定放弃这次静坐?",
            isPresented: $showDiscardConfirmation,
            titleVisibility: .visible
        ) {
            Button("放弃", role: .destructive) {
                discardSession()
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("将删除这次静坐及其中的觉察记录,此操作无法恢复。")
        }
    }

    private var sessionInfoText: String {
        guard let session = viewModel.activeSession else { return "" }
        var text = "开始于 \(JUEDateFormat.dateTimeString(session.startTime))"
        if session.status == .paused {
            text += ",当前已暂停"
        }
        if let checkpoint = session.lastCheckpointAt {
            text += "\n最后检查点 \(JUEDateFormat.dateTimeString(checkpoint))"
        }
        return text
    }

    // MARK: - 决策处理

    private func continueSession() {
        Task {
            isProcessing = true
            _ = await viewModel.recover(decision: .resume)
            isProcessing = false
        }
    }

    private func finishAndSave() {
        Task {
            isProcessing = true
            _ = await viewModel.recover(decision: .finish)
            isProcessing = false
        }
    }

    private func discardSession() {
        Task {
            isProcessing = true
            let shouldExit = await viewModel.recover(decision: .discard)
            isProcessing = false
            if shouldExit {
                onComplete()
            }
        }
    }
}
