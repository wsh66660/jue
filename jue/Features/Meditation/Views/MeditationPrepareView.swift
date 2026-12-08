//
//  MeditationPrepareView.swift
//  jue
//
//  静坐准备页(PRD §3.3 A、详细开发文档 §8.4)。
//  目标时长默认 15 分钟;预设 5/10/15/20/30/45/60 分钟,支持自定义。
//  结束提醒/环境音/结束后日记随 V1.1(通知与日记服务)提供。
//

import SwiftUI

struct MeditationPrepareView: View {

    let viewModel: MeditationFlowViewModel

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(spacing: JUESpacing.xl) {
                titleSection
                durationSection
                typeSection

                Button {
                    Task { await viewModel.startNewSession() }
                } label: {
                    Text("开始静坐")
                }
                .juePrimaryButton()
                .disabled(viewModel.isLoading)
                .padding(.horizontal, JUESpacing.xl)
                .accessibilityHint("开始一场新的静坐练习")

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
                    .accessibilityLabel("关闭")
            }
            .buttonStyle(.plain)
            .padding(.trailing, JUESpacing.md)
            .padding(.top, JUESpacing.sm)
        }
    }

    private var titleSection: some View {
        VStack(spacing: JUESpacing.sm) {
            Image(systemName: "leaf.fill")
                .font(.system(size: 44, weight: .light))
                .foregroundStyle(JUEColors.primary)
                .accessibilityHidden(true)
            Text("静坐")
                .font(JUETypography.pageTitle)
                .foregroundStyle(JUEColors.textPrimary)
                .accessibilityAddTraits(.isHeader)
            Text("道家静坐、调息、守一及其他静心练习")
                .font(JUETypography.caption)
                .foregroundStyle(JUEColors.textSecondary)
        }
        .padding(.top, JUESpacing.xxl)
    }

    // MARK: - 目标时长(预设 + 自定义微调)

    private var durationSection: some View {
        VStack(spacing: JUESpacing.md) {
            sectionTitle("目标时长")

            LazyVGrid(
                columns: [GridItem(.adaptive(minimum: 84, maximum: 132), spacing: JUESpacing.sm)],
                spacing: JUESpacing.sm
            ) {
                ForEach(MeditationFlowViewModel.presetDurations, id: \.self) { seconds in
                    SelectableChip("\(seconds / 60)分钟", isSelected: viewModel.targetDuration == seconds) {
                        viewModel.targetDuration = seconds
                    }
                }
            }

            // 自定义:1 分钟步进微调(1~300 分钟)
            HStack(spacing: JUESpacing.lg) {
                Button {
                    viewModel.targetDuration = max(60, viewModel.targetDuration - 60)
                } label: {
                    Image(systemName: "minus.circle.fill")
                        .font(.title2)
                        .foregroundStyle(JUEColors.primary)
                        .frame(width: 44, height: 44)
                        .accessibilityLabel("减少一分钟")
                }
                .buttonStyle(.plain)

                Text("\(viewModel.targetDuration / 60) 分钟")
                    .font(.title3)
                    .monospacedDigit()
                    .foregroundStyle(JUEColors.textPrimary)
                    .frame(maxWidth: .infinity)
                    .accessibilityLabel("自定义目标时长 \(viewModel.targetDuration / 60) 分钟")

                Button {
                    viewModel.targetDuration = min(300 * 60, viewModel.targetDuration + 60)
                } label: {
                    Image(systemName: "plus.circle.fill")
                        .font(.title2)
                        .foregroundStyle(JUEColors.primary)
                        .frame(width: 44, height: 44)
                        .accessibilityLabel("增加一分钟")
                }
                .buttonStyle(.plain)
            }
            .padding(JUESpacing.md)
            .background(JUEColors.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
    }

    // MARK: - 练习类型(开发文档 §3.5 session_type)

    private var typeSection: some View {
        VStack(spacing: JUESpacing.md) {
            sectionTitle("练习类型")

            LazyVGrid(
                columns: [GridItem(.adaptive(minimum: 84, maximum: 132), spacing: JUESpacing.sm)],
                spacing: JUESpacing.sm
            ) {
                ForEach(MeditationSessionType.allCases, id: \.self) { type in
                    SelectableChip(type.displayName, isSelected: viewModel.sessionType == type) {
                        viewModel.sessionType = type
                    }
                }
            }
        }
    }

    private func sectionTitle(_ text: String) -> some View {
        Text(text)
            .font(JUETypography.sectionHeader)
            .foregroundStyle(JUEColors.textPrimary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityAddTraits(.isHeader)
    }
}
