//
//  MeditationFlowView.swift
//  jue
//
//  静坐流程容器(fullScreenCover 入口,开发文档 §7.3 静坐流程):
//  准备 → 进行 →(暂停/恢复)→ 报告;recovery 阶段处理异常中断确认(§7.2)。
//  每个阶段为全屏页面;流程结束(保存/放弃/关闭)时关闭并通知宿主页刷新。
//  错误横幅在流程层统一展示,各阶段视图专注内容。
//

import SwiftUI

struct MeditationFlowView: View {

    let container: AppContainer
    /// 流程结束(报告保存/放弃)→ 通知宿主页刷新今日数据
    var onFlowComplete: (() -> Void)? = nil

    @State private var viewModel: MeditationFlowViewModel
    @Environment(\.dismiss) private var dismiss

    init(container: AppContainer, onFlowComplete: (() -> Void)? = nil) {
        self.container = container
        self.onFlowComplete = onFlowComplete
        _viewModel = State(initialValue: MeditationFlowViewModel(
            meditationService: container.meditationService,
            awarenessService: container.awarenessService
        ))
    }

    var body: some View {
        ZStack {
            JUEColors.background
                .ignoresSafeArea()

            switch viewModel.phase {
            case .prepare:
                MeditationPrepareView(viewModel: viewModel)
            case .recovery:
                MeditationRecoveryView(viewModel: viewModel) {
                    completeFlow()
                }
            case .running:
                MeditationRunningView(viewModel: viewModel)
            case .report:
                MeditationReportView(viewModel: viewModel) {
                    completeFlow()
                }
            }
        }
        .task {
            // 进入流程即查询未结束场次(开发文档 §7.2 启动恢复)
            await viewModel.checkActiveSession()
        }
        .overlay(alignment: .top) {
            if let errorMessage = viewModel.errorMessage {
                errorBanner(errorMessage)
                    .padding(.horizontal, JUESpacing.lg)
                    .padding(.top, JUESpacing.sm)
                    .zIndex(10)
            }
        }
        .animation(JUEAnimation.pageTransition, value: viewModel.errorMessage)
    }

    private func completeFlow() {
        onFlowComplete?()
        dismiss()
    }

    private func errorBanner(_ text: String) -> some View {
        HStack(spacing: JUESpacing.md) {
            Image(systemName: "exclamationmark.circle.fill")
                .foregroundStyle(JUEColors.destructive)
                .accessibilityHidden(true)
            Text(text)
                .font(JUETypography.caption)
                .foregroundStyle(JUEColors.textPrimary)
            Spacer()
            Button {
                viewModel.errorMessage = nil
            } label: {
                Image(systemName: "xmark")
                    .font(.caption)
                    .foregroundStyle(JUEColors.textSecondary)
                    .frame(width: 32, height: 32)
                    .accessibilityLabel("关闭提示")
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, JUESpacing.lg)
        .padding(.vertical, JUESpacing.sm)
        .background(JUEColors.surface, in: Capsule())
        .shadow(color: Color.black.opacity(0.10), radius: 10, y: 3)
        .accessibilityElement(children: .combine)
    }
}
