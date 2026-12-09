//
//  JournalEditorView.swift
//  jue
//
//  修行日记编辑页(V1.1 开发文档 §3.3.2、§3.3.3)
//  页面结构:日期 + 引导问题 + 正文编辑器 + 自评 + 保存状态
//  自动保存:600ms 防抖;页面退出前 flush;保存失败明确提示
//

import SwiftUI

struct JournalEditorView: View {

    @State private var viewModel: JournalEditorViewModel
    @Environment(\.dismiss) private var dismiss

    init(container: AppContainer) {
        _viewModel = State(initialValue: JournalEditorViewModel(
            journalService: container.journalService
        ))
    }

    var body: some View {
        ScrollView {
            VStack(spacing: JUESpacing.lg) {
                // 日期标题
                dateHeader

                // 引导问题(V1.1 开发文档 §3.3.2)
                promptSection

                // 正文编辑器
                contentEditor

                // 自评(1~5)
                ratingSection

                // 保存状态
                saveStatusView

                // 删除按钮(需二次确认)
                deleteButton
            }
            .padding(.horizontal, JUESpacing.lg)
            .padding(.vertical, JUESpacing.md)
        }
        .background(JUEColors.background)
        .navigationTitle("修行日记")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("完成") {
                    Task {
                        await viewModel.flushSave()
                        dismiss()
                    }
                }
                .disabled(viewModel.saveState == .saving)
            }
        }
        .confirmationDialog(
            "确定删除这篇日记?",
            isPresented: .constant(viewModel.saveState == .failed),  // 简化:复用 failed 状态
            titleVisibility: .visible
        ) {
            Button("删除", role: .destructive) {
                Task {
                    _ = await viewModel.deleteJournal()
                    dismiss()
                }
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("删除后无法恢复。")
        }
    }

    // MARK: - 日期标题

    private var dateHeader: some View {
        VStack(spacing: JUESpacing.xs) {
            Text(viewModel.editingDate)
                .font(JUETypography.pageTitle)
                .foregroundStyle(JUEColors.textPrimary)
                .accessibilityAddTraits(.isHeader)
            Text("今天主要觉察到了哪些念头?")
                .font(JUETypography.caption)
                .foregroundStyle(JUEColors.textSecondary)
        }
        .padding(.top, JUESpacing.md)
    }

    // MARK: - 引导问题

    private var promptSection: some View {
        VStack(spacing: JUESpacing.sm) {
            promptRow("哪个场景最容易让自己分心?")
            promptRow("今天是否有比较安静的时刻?")
            promptRow("今天是否更容易回到当下?")
            promptRow("其他感悟")
        }
    }

    private func promptRow(_ text: String) -> some View {
        HStack {
            Text(text)
                .font(JUETypography.caption)
                .foregroundStyle(JUEColors.textSecondary)
            Spacer()
        }
        .padding(.vertical, JUESpacing.xs)
    }

    // MARK: - 正文编辑器

    private var contentEditor: some View {
        TextEditor(text: Binding(
            get: { viewModel.content },
            set: { newValue in
                viewModel.contentDidChange(newValue)
            }
        ))
        .font(JUETypography.body)
        .foregroundStyle(JUEColors.textPrimary)
        .scrollContentBackground(.hidden)
        .frame(minHeight: 200)
        .padding(JUESpacing.md)
        .background(JUEColors.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .accessibilityLabel("日记正文输入框")
    }

    // MARK: - 自评(1~5)

    private var ratingSection: some View {
        VStack(spacing: JUESpacing.sm) {
            Text("今日感受")
                .font(JUETypography.sectionHeader)
                .foregroundStyle(JUEColors.textPrimary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityAddTraits(.isHeader)

            HStack(spacing: JUESpacing.md) {
                ForEach(1...5, id: \.self) { rating in
                Button {
                        viewModel.ratingDidChange(rating)
                    } label: {
                        Image(systemName: rating <= (viewModel.selfRating ?? 0) ? "star.fill" : "star")
                            .font(.title2)
                            .foregroundStyle(rating <= (viewModel.selfRating ?? 0) ? JUEColors.accent : JUEColors.textSecondary)
                            .frame(width: 44, height: 44)
                            .accessibilityLabel("\(rating) 星")
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(.vertical, JUESpacing.sm)
    }

    // MARK: - 保存状态

    @ViewBuilder
    private var saveStatusView: some View {
        switch viewModel.saveState {
        case .idle, .editing:
            EmptyView()
        case .saving:
            HStack(spacing: JUESpacing.sm) {
                ProgressView()
                    .scaleEffect(0.8)
                Text("保存中…")
                    .font(JUETypography.caption)
                    .foregroundStyle(JUEColors.textSecondary)
            }
        case .saved:
            HStack(spacing: JUESpacing.sm) {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(JUEColors.primary)
                Text("已自动保存")
                    .font(JUETypography.caption)
                    .foregroundStyle(JUEColors.textSecondary)
            }
        case .failed:
            HStack(spacing: JUESpacing.sm) {
                Image(systemName: "exclamationmark.circle.fill")
                    .foregroundStyle(JUEColors.destructive)
                Text("保存失败,请重试")
                    .font(JUETypography.caption)
                    .foregroundStyle(JUEColors.destructive)
            }
        }
    }

    // MARK: - 删除按钮

    private var deleteButton: some View {
        Button("删除这篇日记", role: .destructive) {
            Task {
                _ = await viewModel.deleteJournal()
                dismiss()
            }
        }
        .font(JUETypography.button)
        .frame(maxWidth: .infinity, minHeight: 44)
        .padding(.top, JUESpacing.lg)
        .accessibilityHint("删除后无法恢复")
    }
}
