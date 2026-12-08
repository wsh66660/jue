//
//  MeditationReportView.swift
//  jue
//
//  静坐报告页(PRD §3.3 D、详细开发文档 §8.6)。
//  报告字段:有效时长/觉察次数/觉察密度/暂停次数/目标对照/主观安定程度/备注。
//  觉察密度在有效时长为零时隐藏(开发文档 §8.6)。
//  不因觉察次数多而降低静坐评价(PRD §3.3 D)——评分为用户自由选择,无评判文案。
//  「写入修行日记」随 V1.1 日记功能提供。
//

import SwiftUI

struct MeditationReportView: View {

    let viewModel: MeditationFlowViewModel
    /// 保存并结束后退出流程(回到首页)
    var onComplete: () -> Void

    @State private var rating: Int?
    @State private var note: String = ""
    @State private var isSaving = false

    /// 主观安定程度(PRD §3.3 D:散乱/一般/平静/清明/安定,对应 1...5)
    private static let ratingOptions = ["散乱", "一般", "平静", "清明", "安定"]

    init(viewModel: MeditationFlowViewModel, onComplete: @escaping () -> Void) {
        self.viewModel = viewModel
        self.onComplete = onComplete
        // 预填已有自评与备注(恢复流程重进报告的场景)
        _rating = State(initialValue: viewModel.activeSession?.selfRating)
        _note = State(initialValue: viewModel.activeSession?.note ?? "")
    }

    var body: some View {
        ScrollView {
            VStack(spacing: JUESpacing.xl) {
                titleSection

                summaryCard

                ratingSection

                noteSection

                Button {
                    Task {
                        guard !isSaving else { return }
                        isSaving = true
                        let trimmed = note.trimmingCharacters(in: .whitespacesAndNewlines)
                        if await viewModel.saveReport(rating: rating, note: trimmed.isEmpty ? nil : trimmed) {
                            onComplete()
                        } else {
                            isSaving = false
                        }
                    }
                } label: {
                    Text("保存并结束")
                }
                .juePrimaryButton()
                .disabled(isSaving)
                .padding(.horizontal, JUESpacing.xl)
                .accessibilityHint("保存本次静坐报告并回到首页")

                Spacer(minLength: JUESpacing.xl)
            }
            .padding(.horizontal, JUESpacing.lg)
        }
        .background(JUEColors.background)
        .task {
            // 加载报告补充信息(暂停次数,开发文档 §8.6)
            await viewModel.loadReportExtras()
        }
    }

    private var titleSection: some View {
        VStack(spacing: JUESpacing.sm) {
            Text("本次静坐")
                .font(JUETypography.pageTitle)
                .foregroundStyle(JUEColors.textPrimary)
                .accessibilityAddTraits(.isHeader)
            Text(viewModel.activeSession?.sessionType.displayName ?? "")
                .font(JUETypography.caption)
                .foregroundStyle(JUEColors.textSecondary)
        }
        .padding(.top, JUESpacing.xxl)
    }

    private var summaryCard: some View {
        JUECard {
            VStack(spacing: JUESpacing.md) {
                summaryRow(icon: "clock.fill", title: "有效时长", value: JUEFormat.durationText(viewModel.reportDurationSeconds))
                summaryRow(icon: "eye.fill", title: "觉察次数", value: "\(viewModel.awarenessCount) 次")
                // 觉察密度:有效时长为零时隐藏(开发文档 §8.6)
                if let density = viewModel.reportDensity {
                    summaryRow(icon: "chart.bar.fill", title: "觉察密度", value: JUEFormat.densityText(density))
                }
                summaryRow(icon: "pause.circle.fill", title: "暂停次数", value: "\(viewModel.pauseCount) 次")
                if let target = viewModel.activeSession?.targetDuration {
                    summaryRow(icon: "leaf.fill", title: "目标时长", value: "\(target / 60) 分钟")
                }
            }
        }
    }

    private func summaryRow(icon: String, title: String, value: String) -> some View {
        HStack(spacing: JUESpacing.md) {
            Image(systemName: icon)
                .foregroundStyle(JUEColors.primary)
                .frame(width: 24)
                .accessibilityHidden(true)
            Text(title)
                .font(JUETypography.body)
                .foregroundStyle(JUEColors.textSecondary)
            Spacer()
            Text(value)
                .font(JUETypography.body)
                .fontWeight(.medium)
                .monospacedDigit()
                .foregroundStyle(JUEColors.textPrimary)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(title) \(value)")
    }

    // MARK: - 主观安定程度(用户自由选择,不评判)

    private var ratingSection: some View {
        VStack(spacing: JUESpacing.md) {
            Text("本次感受如何?")
                .font(JUETypography.sectionHeader)
                .foregroundStyle(JUEColors.textPrimary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityAddTraits(.isHeader)

            LazyVGrid(
                columns: [GridItem(.adaptive(minimum: 84, maximum: 132), spacing: JUESpacing.sm)],
                spacing: JUESpacing.sm
            ) {
                ForEach(0..<5, id: \.self) { index in
                    SelectableChip(Self.ratingOptions[index], isSelected: rating == index + 1) {
                        rating = (rating == index + 1) ? nil : index + 1
                    }
                }
            }

            Text("按真实感受选择即可;觉察次数多少不影响对这次静坐的评价。")
                .font(JUETypography.caption)
                .foregroundStyle(JUEColors.textSecondary)
        }
    }

    // MARK: - 备注

    private var noteSection: some View {
        VStack(spacing: JUESpacing.sm) {
            Text("备注(可选)")
                .font(JUETypography.sectionHeader)
                .foregroundStyle(JUEColors.textPrimary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityAddTraits(.isHeader)
            TextEditor(text: $note)
                .font(JUETypography.body)
                .foregroundStyle(JUEColors.textPrimary)
                .scrollContentBackground(.hidden)
                .padding(JUESpacing.sm)
                .frame(height: 90)
                .background(JUEColors.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .accessibilityLabel("静坐备注输入框")
        }
    }
}
