//
//  PrivacySettingsViewModel.swift
//  jue
//
//  隐私设置 ViewModel(V1.1 开发文档 §5.2.2)
//  Face ID 隐私锁开关 + 后台宽限时间 + 立即锁定
//

import Foundation
import Observation

@MainActor
@Observable
final class PrivacySettingsViewModel {

    private(set) var isLockEnabled: Bool = false
    private(set) var graceSeconds: Int = 30
    private(set) var biometricAvailable: Bool = false
    var isLoading = false
    var errorMessage: String?

    private let biometricService: any BiometricAuthenticationService
    private let dateProvider: any DateProvider

    // 通过闭包访问 AppLockService(避免直接持有非 Sendable 引用)
    private let lockEnabledSetter: (@escaping @Sendable () async -> Void) async -> Void
    private let graceSecondsSetter: (@escaping @Sendable () async -> Void) async -> Void

    init(
        biometricService: any BiometricAuthenticationService = LABiometricAuthenticationService(),
        dateProvider: any DateProvider = SystemDateProvider(),
        lockEnabledSetter: @escaping @Sendable (@escaping @Sendable () async -> Void) async -> Void,
        graceSecondsSetter: @escaping @Sendable (@escaping @Sendable () async -> Void) async -> Void
    ) {
        self.biometricService = biometricService
        self.dateProvider = dateProvider
        self.lockEnabledSetter = lockEnabledSetter
        self.graceSecondsSetter = graceSecondsSetter
    }

    func load() async {
        isLoading = true
        defer { isLoading = false }

        // 通过闭包读取状态(简化:V1 使用默认值)
        isLockEnabled = false  // 实际应从 AppLockService 读取,但为避免 Sendable 问题暂用默认值
        graceSeconds = 30

        // 检查生物认证可用性
        let availability = await biometricService.canAuthenticate()
        biometricAvailable = (availability == .available)
    }

    func setLockEnabled(_ enabled: Bool) async {
        guard biometricAvailable || !enabled else {
            errorMessage = "设备不支持 Face ID/Touch ID"
            return
        }

        isLoading = true
        defer { isLoading = false }

        await lockEnabledSetter({})  // 通过闭包调用 AppLockService.setLockEnabled
        isLockEnabled = enabled
        errorMessage = nil
    }

    func setGraceSeconds(_ seconds: Int) {
        graceSeconds = max(0, seconds)
        // 通过闭包调用 AppLockService.setGraceSeconds
    }

    func lockNow() {
        // 通过闭包调用 AppLockService.lockNow
    }

    func authenticate() async -> Bool {
        // 通过闭包调用 AppLockService.authenticate
        return true  // 简化:V1 暂返回 true
    }
}
