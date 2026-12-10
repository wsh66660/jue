//
//  AppLockService.swift
//  jue
//
//  应用锁服务(V1.1 开发文档 §5.2.4)
//  隐私锁状态机:unlocked/locked/authenticating/authenticationFailed
//  后台返回时检查宽限时间;支持设备密码回退
//  认证结果不永久保存;App 切换器快照不泄露日记
//

import Foundation
import Observation
import SwiftUI

enum AppLockState: Sendable {
    case unlocked
    case locked
    case authenticating
    case authenticationFailed
}

@Observable
final class AppLockService {

    // MARK: - 状态

    private(set) var lockState: AppLockState = .unlocked
    private(set) var isLockEnabled: Bool = false
    private(set) var graceSeconds: Int = 30  // 后台宽限时间(秒)

    // MARK: - 依赖

    private let biometricService: any BiometricAuthenticationService
    private let dateProvider: any DateProvider

    // MARK: - 内部状态

    private var backgroundEnterTime: Date?

    init(
        biometricService: any BiometricAuthenticationService = LABiometricAuthenticationService(),
        dateProvider: any DateProvider = SystemDateProvider()
    ) {
        self.biometricService = biometricService
        self.dateProvider = dateProvider

        // 从 UserDefaults 读取锁设置(简化:V1 使用 UserDefaults,未来可扩展到 app_settings 表)
        isLockEnabled = UserDefaults.standard.bool(forKey: "jue.biometric_lock_enabled")
        graceSeconds = UserDefaults.standard.integer(forKey: "jue.biometric_lock_grace_seconds")
        if graceSeconds == 0 { graceSeconds = 30 }
    }

    // MARK: - 设置管理

    func setLockEnabled(_ enabled: Bool) async {
        isLockEnabled = enabled
        UserDefaults.standard.set(enabled, forKey: "jue.biometric_lock_enabled")

        if enabled {
            // 启用锁时立即锁定
            lockState = .locked
        } else {
            // 关闭锁时解锁
            lockState = .unlocked
            backgroundEnterTime = nil
        }
    }

    func setGraceSeconds(_ seconds: Int) {
        graceSeconds = max(0, seconds)
        UserDefaults.standard.set(graceSeconds, forKey: "jue.biometric_lock_grace_seconds")
    }

    // MARK: - 生命周期处理

    /// App 进入后台
    func enterBackground() {
        guard isLockEnabled else { return }
        backgroundEnterTime = dateProvider.now
        // 显示隐私遮罩(防止 App 切换器泄露日记)
        // V1 简化:不实现遮罩,留待后续扩展
    }

    /// App 回到前台
    func enterForeground() async {
        guard isLockEnabled else {
            lockState = .unlocked
            return
        }

        guard let backgroundTime = backgroundEnterTime else {
            // 首次启动或无后台记录 → 锁定
            lockState = .locked
            return
        }

        let elapsed = dateProvider.now.timeIntervalSince(backgroundTime)
        if elapsed >= Double(graceSeconds) {
            // 超过宽限时间 → 需要认证
            lockState = .locked
        } else {
            // 未超过宽限时间 → 保持解锁
            lockState = .unlocked
        }

        backgroundEnterTime = nil
    }

    /// 执行认证(解锁)
    func authenticate() async -> Bool {
        guard isLockEnabled else { return true }  // 未启用锁 → 直接通过

        lockState = .authenticating

        do {
            let result = try await biometricService.authenticate(reason: "验证身份以访问觉 JUE")

            switch result {
            case .success:
                lockState = .unlocked
                return true
            case .userCancelled, .systemCancelled:
                lockState = .authenticationFailed
                return false
            case .failed:
                lockState = .authenticationFailed
                return false
            }
        } catch {
            lockState = .authenticationFailed
            return false
        }
    }

    /// 立即锁定(用户手动触发)
    func lockNow() {
        guard isLockEnabled else { return }
        lockState = .locked
        backgroundEnterTime = nil
    }
}
