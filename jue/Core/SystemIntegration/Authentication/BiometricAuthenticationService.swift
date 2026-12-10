//
//  BiometricAuthenticationService.swift
//  jue
//
//  生物认证服务(V1.1 开发文档 §5.2.3)
//  使用 LocalAuthentication 框架;Face ID 是应用访问控制,不等于数据库加密
//  支持设备密码回退(.deviceOwnerAuthentication)
//

import Foundation
import LocalAuthentication

enum BiometricAvailability: Sendable {
    case available        // 设备支持 Face ID/Touch ID
    case notAvailable     // 设备不支持
    case denied           // 用户拒绝权限
}

enum AuthenticationResult: Sendable {
    case success
    case failed(Error)
    case userCancelled
    case systemCancelled
}

protocol BiometricAuthenticationService: Sendable {

    func canAuthenticate() async -> BiometricAvailability

    func authenticate(reason: String) async throws -> AuthenticationResult
}

final class LABiometricAuthenticationService: BiometricAuthenticationService {

    func canAuthenticate() async -> BiometricAvailability {
        let context = LAContext()
        var error: NSError?

        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else {
            if let error = error as NSError? {
                switch error.code {
                case LAError.biometryNotAvailable.rawValue:
                    return .notAvailable
                case LAError.appCancel.rawValue, LAError.userCancel.rawValue:
                    return .denied
                default:
                    return .notAvailable
                }
            }
            return .notAvailable
        }

        return .available
    }

    func authenticate(reason: String) async throws -> AuthenticationResult {
        let context = LAContext()
        var error: NSError?

        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else {
            return .failed(error ?? NSError(domain: LAErrorDomain, code: LAError.biometryNotAvailable.rawValue))
        }

        do {
            let success = try await context.evaluatePolicy(
                .deviceOwnerAuthentication,
                localizedReason: reason
            )
            return success ? .success : .userCancelled
        } catch let error as NSError {
            switch error.code {
            case LAError.userCancel.rawValue, LAError.appCancel.rawValue:
                return .userCancelled
            case LAError.systemCancel.rawValue:
                return .systemCancelled
            default:
                return .failed(error)
            }
        }
    }
}
