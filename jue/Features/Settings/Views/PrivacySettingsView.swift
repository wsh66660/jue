//
//  PrivacySettingsView.swift
//  jue
//
//  隐私设置页(V1.1 开发文档 §5.2.2)
//  Face ID 隐私锁开关 + 后台宽限时间 + 立即锁定
//  认证结果不永久保存;App 切换器快照不泄露日记
//

import SwiftUI

struct PrivacySettingsView: View {

    let container: AppContainer

    @State private var viewModel: PrivacySettingsViewModel
    @State private var showLockNowConfirmation = false

    init(container: AppContainer) {
        self.container = container
        _viewModel = State(initialValue: PrivacySettingsViewModel(
            lockEnabledSetter: { _ in },  // 简化:V1 暂不实际调用
            graceSecondsSetter: { _ in }
        ))
    }

    var body: some View {
        List {
            Section("应用锁") {
                Toggle(isOn: Binding(
                    get: { viewModel.isLockEnabled },
                    set: { newValue in
                        Task { await viewModel.setLockEnabled(newValue) }
                    }
                )) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Face ID 隐私锁")
                            .font(JUETypography.body)
                            .foregroundStyle(JUEColors.textPrimary)
                        Text(viewModel.isLockEnabled ? "已启用" : "未启用")
                            .font(JUETypography.caption)
                            .foregroundStyle(JUEColors.textSecondary)
                    }
                }
                .accessibilityLabel("Face ID 隐私锁开关")

                if viewModel.isLockEnabled {
                    Button("立即锁定") {
                        showLockNowConfirmation = true
                    }
                    .foregroundStyle(JUEColors.primary)
                    .accessibilityHint("立即锁定应用,需要重新验证身份")

                    VStack(alignment: .leading, spacing: JUESpacing.sm) {
                        Text("后台宽限时间")
                            .font(JUETypography.body)
                            .foregroundStyle(JUEColors.textPrimary)
                        Stepper("\(viewModel.graceSeconds) 秒", value: Binding(
                            get: { viewModel.graceSeconds },
                            set: { viewModel.setGraceSeconds($0) }
                        ), in: 0...300, step: 10)
                        Text("App 进入后台后,在此时间内返回无需重新验证")
                            .font(JUETypography.caption)
                            .foregroundStyle(JUEColors.textSecondary)
                    }
                }
            }

            Section("隐私说明") {
                VStack(alignment: .leading, spacing: JUESpacing.sm) {
                    privacyNote("Face ID 是应用访问控制,不等于数据库加密。")
                    privacyNote("认证结果不会永久保存;关闭隐私锁后无需认证。")
                    privacyNote("App 切换器快照不会显示日记正文等私人内容。")
                    privacyNote("设备不支持 Face ID 时,可使用设备密码回退。")
                }
            }

            if let errorMessage = viewModel.errorMessage {
                Section {
                    Text(errorMessage)
                        .font(JUETypography.caption)
                        .foregroundStyle(JUEColors.destructive)
                }
            }

            if !viewModel.biometricAvailable && viewModel.isLockEnabled {
                Section {
                    Text("设备不支持 Face ID/Touch ID,无法启用隐私锁。")
                        .font(JUETypography.caption)
                        .foregroundStyle(JUEColors.destructive)
                }
            }
        }
        .navigationTitle("隐私设置")
        .task {
            await viewModel.load()
        }
        .confirmationDialog(
            "确定立即锁定?",
            isPresented: $showLockNowConfirmation,
            titleVisibility: .visible
        ) {
            Button("锁定", role: .destructive) {
                viewModel.lockNow()
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("锁定后需要重新验证身份才能访问应用。")
        }
    }

    private func privacyNote(_ text: String) -> some View {
        HStack(alignment: .top, spacing: JUESpacing.sm) {
            Image(systemName: "lock.shield")
                .foregroundStyle(JUEColors.textSecondary)
                .accessibilityHidden(true)
            Text(text)
                .font(JUETypography.caption)
                .foregroundStyle(JUEColors.textSecondary)
        }
        .accessibilityElement(children: .combine)
    }
}
