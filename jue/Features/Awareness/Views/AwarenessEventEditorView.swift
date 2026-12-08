//
//  AwarenessEventEditorView.swift
//  jue
//
//  觉察事件编辑页(PRD §3.6 编辑规则:修改分类/场景/备注/主观评价/删除)。
//  编辑历史数据后所有相关统计同步更新——统计从原始事件实时计算(PRD §4.6)。
//  删除需二次确认(PRD §4.6)。
//

import SwiftUI

struct AwarenessEventEditorView: View {

    @State private var viewModel: AwarenessEventEditorViewModel
    @Environment(\.dismiss) private var dismiss

    let onSaved: () -> Void
    let onDeleted: () -> Void

    @State private var showDeleteConfirmation = false

    init(
        event: AwarenessEvent,
        awarenessService: any AwarenessServiceProtocol,
        onSaved: @escaping () -> Void,
        onDeleted: @escaping () -> Void
    ) {
        _viewModel = State(initialValue: AwarenessEventEditorViewModel(
            event: event,
            awarenessService: awarenessService
        ))
        self.onSaved = onSaved
        self.onDeleted = onDeleted
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: JUESpacing.lg) {
                    eventInfoCard
                    categorySection
                    contextSection
                    delaySection
                    returnSection
                    noteSection
                    deleteSection
                    saveButton
                }
                .padding(.horizontal, JUESpacing.lg)
                .padding(.vertical, JUESpacing.md)
            }
            .background(JUEColors.background)
            .navigationTitle("觉察详情")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .accessibilityLabel("关闭")
                    }
                }
            }
            .task {
                await viewModel.loadOptions()
            }
            .overlay(alignment: .top) {
                if let errorMessage = viewModel.errorMessage {
                    errorBanner(errorMessage)
                        .padding(.horizontal, JUESpacing.lg)
                        .padding(.top, JUESpacing.sm)
                }
            }
            .confirmationDialog(
                "确定删除这条觉察记录?",
                isPresented: $showDeleteConfirmation,
                titleVisibility: .visible
            ) {
                Button("删除", role: .destructive) {
                    Task {
                        if await viewModel.delete() {
                            onDeleted()
                            dismiss()
                        }
                    }
                }
                Button("取消", role: .cancel) {}
            } message: {
                Text("删除后相关统计会同步更新。")
            }
        }
    }

    // MARK: - 事件信息(只读)

    private var eventInfoCard: some View {
        JUECard {
            VStack(alignment: .leading, spacing: JUESpacing.sm) {
                HStack(spacing: JUESpacing.sm) {
                    Image(systemName: viewModel.event.mode == .meditation ? "leaf.fill" : "sun.max.fill")
                        .foregroundStyle(JUEColors.primary)
                        .accessibilityHidden(true)
                    Text("\(viewModel.event.mode.displayName)觉察")
                        .font(JUETypography.sectionHeader)
                        .foregroundStyle(JUEColors.textPrimary)
                }
                Text(JUEDateFormat.dateTimeString(viewModel.event.eventTime))
                    .font(JUETypography.caption)
                    .foregroundStyle(JUEColors.textSecondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    // MARK: - 念头分类(PRD §3.5)

    private var categorySection: some View {
        VStack(alignment: .leading, spacing: JUESpacing.sm) {
            sectionTitle("念头分类")
            LazyVGrid(
                columns: [GridItem(.adaptive(minimum: 84, maximum: 132), spacing: JUESpacing.sm)],
                spacing: JUESpacing.sm
            ) {
                SelectableChip("未分类", isSelected: viewModel.categoryID == nil) {
                    viewModel.categoryID = nil
                }
                ForEach(viewModel.categories) { category in
                    SelectableChip(category.name, isSelected: viewModel.categoryID == category.id) {
                        viewModel.categoryID = category.id
                    }
                }
            }
        }
    }

    // MARK: - 觉察场景(PRD §3.4)

    private var contextSection: some View {
        VStack(alignment: .leading, spacing: JUESpacing.sm) {
            sectionTitle("觉察场景")
            LazyVGrid(
                columns: [GridItem(.adaptive(minimum: 84, maximum: 132), spacing: JUESpacing.sm)],
                spacing: JUESpacing.sm
            ) {
                SelectableChip("不填写", isSelected: viewModel.contextID == nil) {
                    viewModel.contextID = nil
                }
                ForEach(viewModel.contexts) { context in
                    SelectableChip(context.name, isSelected: viewModel.contextID == context.id) {
                        viewModel.contextID = context.id
                    }
                }
            }
        }
    }

    // MARK: - 觉察迟缓程度(PRD §4.5 主观选择,不换算秒数)

    private var delaySection: some View {
        VStack(alignment: .leading, spacing: JUESpacing.sm) {
            sectionTitle("觉察迟缓程度")
            LazyVGrid(
                columns: [GridItem(.adaptive(minimum: 84, maximum: 132), spacing: JUESpacing.sm)],
                spacing: JUESpacing.sm
            ) {
                ForEach(AwarenessDelayLevel.allCases, id: \.self) { level in
                    SelectableChip(level.displayName, isSelected: viewModel.delayLevel == level) {
                        viewModel.delayLevel = level
                    }
                }
            }
        }
    }

    // MARK: - 回归状态(PRD §3.2 可选操作)

    private var returnSection: some View {
        VStack(alignment: .leading, spacing: JUESpacing.sm) {
            sectionTitle("是否已回到当下")
            LazyVGrid(
                columns: [GridItem(.adaptive(minimum: 84, maximum: 132), spacing: JUESpacing.sm)],
                spacing: JUESpacing.sm
            ) {
                ForEach(ReturnStatus.allCases, id: \.self) { status in
                    SelectableChip(status.displayName, isSelected: viewModel.returnStatus == status) {
                        viewModel.setReturnStatus(status)
                    }
                }
            }
            Text("可选操作:标记「已回归」帮助记录你回到当下的能力。")
                .font(JUETypography.caption)
                .foregroundStyle(JUEColors.textSecondary)
        }
    }

    // MARK: - 备注

    private var noteSection: some View {
        VStack(alignment: .leading, spacing: JUESpacing.sm) {
            sectionTitle("备注")
            TextEditor(text: $viewModel.note)
                .font(JUETypography.body)
                .foregroundStyle(JUEColors.textPrimary)
                .scrollContentBackground(.hidden)
                .padding(JUESpacing.sm)
                .frame(height: 110)
                .background(JUEColors.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .accessibilityLabel("备注输入框")
        }
    }

    // MARK: - 删除与保存

    private var deleteSection: some View {
        Button("删除这条记录", role: .destructive) {
            showDeleteConfirmation = true
        }
        .font(JUETypography.button)
        .frame(maxWidth: .infinity, minHeight: 44)
        .accessibilityHint("需要二次确认;删除后统计同步更新")
    }

    private var saveButton: some View {
        Button("保存") {
            Task {
                if await viewModel.save() {
                    onSaved()
                    dismiss()
                }
            }
        }
        .juePrimaryButton()
        .disabled(viewModel.isSaving)
        .accessibilityLabel(viewModel.isSaving ? "保存中" : "保存")
    }

    // MARK: - 私有辅助

    private func sectionTitle(_ text: String) -> some View {
        Text(text)
            .font(JUETypography.sectionHeader)
            .foregroundStyle(JUEColors.textPrimary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityAddTraits(.isHeader)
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
