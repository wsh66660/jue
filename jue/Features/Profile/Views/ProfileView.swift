//
//  ProfileView.swift
//  jue
//
//  个人中心(PRD §3.12 P012、详细开发文档 §8.15、§12)。
//  V1.0:个人信息展示 / 外观与反馈(触觉开关)/ 数据管理(导出/导入/清除)/ 关于。
//  目标设置/提醒设置/Face ID 隐私锁随 V1.1(通知与认证服务)提供。
//  导出文件由用户主动选择保存位置(开发文档 §12.3);
//  覆盖恢复与清除数据均需二次确认(PRD §4.6)。
//

import SwiftUI
import UniformTypeIdentifiers

struct ProfileView: View {

    let container: AppContainer

    @State private var hapticsEnabled = HapticFeedback.isEnabled
    @State private var isBusy = false

    // 导出
    @State private var exportFileURL: URL?
    @State private var showExportSheet = false

    // 导入
    @State private var showFileImporter = false
    @State private var pendingImportURL: URL?
    @State private var importValidation: BackupValidationResult?
    @State private var showImportPreview = false
    @State private var showReplaceConfirmation = false

    // 清除
    @State private var showDeleteAllConfirmation = false

    // 结果提示
    @State private var resultMessage: String?
    @State private var showResultAlert = false

    var body: some View {
        ScrollView {
            VStack(spacing: JUESpacing.lg) {
                headerCard
                appearanceSection

                // V1.1 提醒设置入口
                reminderSettingsEntry

                // V1.1 隐私设置入口
                privacySettingsEntry

                dataSection
                aboutSection
                Spacer(minLength: JUESpacing.xl)
            }
            .padding(.horizontal, JUESpacing.lg)
            .padding(.vertical, JUESpacing.md)
        }
        .background(JUEColors.background)
        .navigationTitle("我的")
        // 导出完成 → 保存到「文件」
        .sheet(isPresented: $showExportSheet) {
            exportSheet
        }
        // 导入文件选择
        .fileImporter(isPresented: $showFileImporter, allowedContentTypes: [.json]) { result in
            handleImportFileSelection(result)
        }
        // 导入预览(开发文档 §12.2:展示预览 → 选择合并或覆盖)
        .sheet(isPresented: $showImportPreview) {
            if let validation = importValidation {
                importPreviewSheet(validation)
            }
        }
        .confirmationDialog(
            "覆盖恢复现有数据?",
            isPresented: $showReplaceConfirmation,
            titleVisibility: .visible
        ) {
            Button("覆盖恢复", role: .destructive) {
                importWith(mode: .replace)
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("将清空现有全部觉察记录、静坐、日记与设置,并以备份文件内容恢复。导入前会自动备份当前数据库。")
        }
        .confirmationDialog(
            "清除所有数据?",
            isPresented: $showDeleteAllConfirmation,
            titleVisibility: .visible
        ) {
            Button("清除", role: .destructive) {
                deleteAllData()
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("将删除全部觉察记录、静坐场次、日记与设置,并恢复默认状态。清除前会自动备份数据库。此操作无法在应用内撤销。")
        }
        .alert("提示", isPresented: $showResultAlert) {
            Button("好的", role: .cancel) {}
        } message: {
            Text(resultMessage ?? "")
        }
    }

    // MARK: - 个人信息(V1 最小展示)

    private var headerCard: some View {
        JUECard {
            HStack(spacing: JUESpacing.md) {
                Image(systemName: "person.crop.circle.fill")
                    .font(.system(size: 44))
                    .foregroundStyle(JUEColors.primary)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text("修行者")
                        .font(.title3)
                        .fontWeight(.semibold)
                        .foregroundStyle(JUEColors.textPrimary)
                    Text("本地数据 · 隐私优先 · 无需注册")
                        .font(JUETypography.caption)
                        .foregroundStyle(JUEColors.textSecondary)
                }
                Spacer()
            }
        }
    }

    // MARK: - 外观与反馈(开发文档 §10.6:触觉反馈可关闭)

    private var appearanceSection: some View {
        settingsSection(title: "外观与反馈") {
            Toggle(isOn: $hapticsEnabled) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("触觉反馈")
                        .font(JUETypography.body)
                        .foregroundStyle(JUEColors.textPrimary)
                    Text("记录觉察时提供轻量振动")
                        .font(JUETypography.caption)
                        .foregroundStyle(JUEColors.textSecondary)
                }
            }
            .tint(JUEColors.primary)
            .padding(.vertical, JUESpacing.xs)
            .onChange(of: hapticsEnabled) { _, newValue in
                HapticFeedback.isEnabled = newValue
            }

            Rectangle()
                .fill(JUEColors.divider)
                .frame(height: 1)
                .accessibilityHidden(true)

            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("主题")
                        .font(JUETypography.body)
                        .foregroundStyle(JUEColors.textPrimary)
                    Text("跟随系统,深色模式已自动适配")
                        .font(JUETypography.caption)
                        .foregroundStyle(JUEColors.textSecondary)
                }
                Spacer()
            }
            .padding(.vertical, JUESpacing.xs)
            .accessibilityElement(children: .combine)
        }
    }

    // MARK: - 数据管理(PRD §3.12、开发文档 §12)

    private var dataSection: some View {
        settingsSection(title: "数据管理") {
            dataRow(
                icon: "square.and.arrow.up",
                title: "导出所有数据",
                subtitle: "导出为版本化 JSON 备份文件",
                destructive: false
            ) {
                exportData()
            }

            Rectangle()
                .fill(JUEColors.divider)
                .frame(height: 1)
                .accessibilityHidden(true)

            dataRow(
                icon: "square.and.arrow.down",
                title: "导入数据",
                subtitle: "从 JSON 备份文件恢复(合并或覆盖)",
                destructive: false
            ) {
                showFileImporter = true
            }

            Rectangle()
                .fill(JUEColors.divider)
                .frame(height: 1)
                .accessibilityHidden(true)

            dataRow(
                icon: "trash",
                title: "清除所有数据",
                subtitle: "删除全部本地数据并恢复默认状态",
                destructive: true
            ) {
                showDeleteAllConfirmation = true
            }
        }
    }

    private func dataRow(
        icon: String,
        title: String,
        subtitle: String,
        destructive: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: JUESpacing.md) {
                Image(systemName: icon)
                    .foregroundStyle(destructive ? JUEColors.destructive : JUEColors.primary)
                    .frame(width: 24)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(JUETypography.body)
                        .foregroundStyle(destructive ? JUEColors.destructive : JUEColors.textPrimary)
                    Text(subtitle)
                        .font(JUETypography.caption)
                        .foregroundStyle(JUEColors.textSecondary)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption)
                    .foregroundStyle(JUEColors.textSecondary)
                    .accessibilityHidden(true)
            }
            .padding(.vertical, JUESpacing.xs)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(isBusy)
        .opacity(isBusy ? 0.6 : 1)
        .accessibilityHint(subtitle)
    }

    private func settingsSection<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: JUESpacing.sm) {
            Text(title)
                .font(JUETypography.sectionHeader)
                .foregroundStyle(JUEColors.textPrimary)
                .padding(.horizontal, JUESpacing.xs)
                .accessibilityAddTraits(.isHeader)
            JUECard {
                VStack(spacing: JUESpacing.sm) {
                    content()
                }
            }
        }
    }

    // MARK: - 关于

    private var aboutSection: some View {
        settingsSection(title: "关于") {
            VStack(spacing: JUESpacing.sm) {
                Text("觉 JUE")
                    .font(.title3)
                    .fontWeight(.semibold)
                    .foregroundStyle(JUEColors.textPrimary)
                Text("念起即觉,觉而不随。")
                    .font(JUETypography.caption)
                    .foregroundStyle(JUEColors.accent)
                Text("版本 \(Self.appVersionString)")
                    .font(JUETypography.caption)
                    .foregroundStyle(JUEColors.textSecondary)
                Text(Self.privacyStatement)
                    .font(JUETypography.caption)
                    .foregroundStyle(JUEColors.textSecondary)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, JUESpacing.xs)
            .accessibilityElement(children: .combine)
        }
    }

    private static var appVersionString: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
    }

    /// 隐私声明(PRD §9.3 Local First)
    private static let privacyStatement = "所有数据仅保存在此设备,不上传服务器、不发送给 AI、不含广告追踪。备份文件由你主动选择保存位置。"

    // MARK: - 导出流程

    private var exportSheet: some View {
        VStack(spacing: JUESpacing.lg) {
            Text("导出完成")
                .font(JUETypography.pageTitle)
                .foregroundStyle(JUEColors.textPrimary)
                .accessibilityAddTraits(.isHeader)

            Text("所有觉察记录、静坐、日记与设置已打包为版本化 JSON 文件。")
                .font(JUETypography.body)
                .foregroundStyle(JUEColors.textSecondary)
                .multilineTextAlignment(.center)

            if let exportFileURL {
                ShareLink(item: exportFileURL) {
                    Label("保存到「文件」", systemImage: "square.and.arrow.up")
                }
                .padding(.vertical, JUESpacing.sm)
            }

            Button("完成") {
                showExportSheet = false
            }
            .jueSecondaryButton()
        }
        .padding(JUESpacing.xl)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(JUEColors.background)
    }

    private func exportData() {
        Task {
            guard !isBusy else { return }
            isBusy = true
            defer { isBusy = false }
            do {
                exportFileURL = try await container.backupService.exportAll()
                showExportSheet = true
            } catch {
                showResult(error.jueDisplayMessage)
            }
        }
    }

    // MARK: - 导入流程(开发文档 §12.2)

    private func handleImportFileSelection(_ result: Result<URL, Error>) {
        guard let selectedURL = try? result.get() else { return }
        Task {
            // 在 security-scoped 访问期内把文件复制进应用沙盒,
            // 后续预览/导入/重试都不再依赖系统授权有效期
            guard selectedURL.startAccessingSecurityScopedResource() else {
                showResult("无法访问所选文件")
                return
            }
            defer { selectedURL.stopAccessingSecurityScopedResource() }
            do {
                let localCopy = FileManager.default.temporaryDirectory
                    .appendingPathComponent("jue-import-\(UUID().uuidString).json")
                try FileManager.default.copyItem(at: selectedURL, to: localCopy)
                pendingImportURL = localCopy
                importValidation = try await container.backupService.validateBackup(fileURL: localCopy)
                showImportPreview = true
            } catch {
                showResult(error.jueDisplayMessage)
            }
        }
    }

    private func importPreviewSheet(_ validation: BackupValidationResult) -> some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: JUESpacing.lg) {
                    VStack(spacing: JUESpacing.xs) {
                        Text("导出时间:\(JUEDateFormat.dateTimeString(validation.exportTime))")
                            .font(JUETypography.caption)
                            .foregroundStyle(JUEColors.textSecondary)
                        Text("文件版本:v\(validation.schemaVersion)")
                            .font(JUETypography.caption)
                            .foregroundStyle(JUEColors.textSecondary)
                    }

                    // 导入预览:各表行数(开发文档 §12.2)
                    JUECard {
                        VStack(spacing: JUESpacing.sm) {
                            ForEach(Array(validation.preview.enumerated()), id: \.offset) { _, item in
                                previewRow(item)
                            }
                        }
                    }

                    Button("合并导入") {
                        importWith(mode: .merge)
                    }
                    .juePrimaryButton()
                    .disabled(isBusy)
                    .accessibilityHint("相同 ID 的记录将被跳过,不覆盖现有数据")

                    Button("覆盖恢复") {
                        showReplaceConfirmation = true
                    }
                    .jueSecondaryButton()
                    .disabled(isBusy)
                    .accessibilityHint("需要二次确认;将清空现有数据")

                    Button("取消") {
                        showImportPreview = false
                    }
                    .juePlainButton()
                }
                .padding(.horizontal, JUESpacing.lg)
                .padding(.vertical, JUESpacing.md)
            }
            .background(JUEColors.background)
            .navigationTitle("导入预览")
            .navigationBarTitleDisplayMode(.inline)
        }
        .presentationDetents([.medium, .large])
    }

    private func previewRow(_ item: (table: String, count: Int)) -> some View {
        HStack {
            Text(item.table)
                .font(JUETypography.caption)
                .foregroundStyle(JUEColors.textSecondary)
            Spacer()
            Text("\(item.count)")
                .font(JUETypography.caption)
                .monospacedDigit()
                .foregroundStyle(JUEColors.textPrimary)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(item.table) \(item.count) 条")
    }

    private func importWith(mode: BackupImportMode) {
        Task {
            guard !isBusy, let url = pendingImportURL else { return }
            isBusy = true
            defer { isBusy = false }
            do {
                let result = try await container.backupService.importBackup(fileURL: url, mode: mode)
                // 清理临时副本
                try? FileManager.default.removeItem(at: url)
                pendingImportURL = nil
                showImportPreview = false

                switch mode {
                case .merge:
                    showResult("合并导入完成:新增 \(result.totalImported) 条记录,跳过 \(result.totalSkipped) 条(已存在相同 ID)。")
                case .replace:
                    showResult("覆盖恢复完成:导入 \(result.totalImported) 条记录。导入前已自动备份当前数据库。")
                }
            } catch {
                showResult(error.jueDisplayMessage)
            }
        }
    }

    // MARK: - V1.1 提醒设置入口

    private var reminderSettingsEntry: some View {
        NavigationLink {
            ReminderSettingsView(container: container)
        } label: {
            HStack(spacing: JUESpacing.md) {
                Image(systemName: "bell.fill")
                    .font(.title3)
                    .foregroundStyle(JUEColors.primary)
                    .frame(width: 32)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text("提醒设置")
                        .font(JUETypography.sectionHeader)
                        .foregroundStyle(JUEColors.textPrimary)
                    Text("静坐/觉察/日记提醒,支持星期重复")
                        .font(JUETypography.caption)
                        .foregroundStyle(JUEColors.textSecondary)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption)
                    .foregroundStyle(JUEColors.textSecondary)
                    .accessibilityHidden(true)
            }
            .padding(JUESpacing.md)
            .background(JUEColors.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .accessibilityElement(children: .combine)
            .accessibilityHint("打开提醒设置")
        }
    }

    // MARK: - V1.1 隐私设置入口

    private var privacySettingsEntry: some View {
        NavigationLink {
            PrivacySettingsView(container: container)
        } label: {
            HStack(spacing: JUESpacing.md) {
                Image(systemName: "lock.shield.fill")
                    .font(.title3)
                    .foregroundStyle(JUEColors.primary)
                    .frame(width: 32)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text("隐私设置")
                        .font(JUETypography.sectionHeader)
                        .foregroundStyle(JUEColors.textPrimary)
                    Text("Face ID 隐私锁,保护私人记录")
                        .font(JUETypography.caption)
                        .foregroundStyle(JUEColors.textSecondary)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption)
                    .foregroundStyle(JUEColors.textSecondary)
                    .accessibilityHidden(true)
            }
            .padding(JUESpacing.md)
            .background(JUEColors.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .accessibilityElement(children: .combine)
            .accessibilityHint("打开隐私设置")
        }
    }

    // MARK: - 清除所有数据

    private func deleteAllData() {
        Task {
            guard !isBusy else { return }
            isBusy = true
            defer { isBusy = false }
            do {
                // 清除前自动备份(安全网:Application Support/JUE/backups/)
                _ = try await container.backupService.createDatabaseBackup()
                try await container.backupService.deleteAllData()
                showResult("所有数据已清除并恢复默认状态。清除前已自动备份数据库。建议重启应用以刷新所有页面。")
            } catch {
                showResult(error.jueDisplayMessage)
            }
        }
    }

    private func showResult(_ message: String) {
        resultMessage = message
        showResultAlert = true
    }
}
