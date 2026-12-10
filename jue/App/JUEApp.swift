//
//  JUEApp.swift
//  jue
//
//  App 入口(详细开发文档 §2 App/ 目录、§9.1 依赖注入)。
//  启动引导失败(数据库损坏/迁移失败)时显示恢复提示,不崩溃
//  (开发文档 §4.1:迁移失败必须终止启动流程并提供恢复提示)。
//

import SwiftUI

@main
struct JUEApp: App {

    /// UIApplicationDelegate 适配(V1.1 设计文档 §7.7:处理 Quick Action 回调)
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    /// 启动结果:成功持有容器,失败持有错误
    private enum BootstrapState {
        case ready(AppContainer)
        case failed(Error)
    }

    @State private var bootstrapState: BootstrapState
    @AppStorage("jue.onboardingCompleted") private var onboardingCompleted = false

    init() {
        do {
            _bootstrapState = State(initialValue: .ready(try AppContainer()))
        } catch {
            _bootstrapState = State(initialValue: .failed(error))
            // 日志规范:只记录技术性错误,不输出私人数据(开发文档 §16.5)
            NSLog("JUE bootstrap failed: %{public}@", error.localizedDescription)
        }
    }

    var body: some Scene {
        WindowGroup {
            Group {
                switch bootstrapState {
                case .ready(let container):
                    if onboardingCompleted {
                        RootView(container: container)
                    } else {
                        WelcomeView(onCompleted: { onboardingCompleted = true })
                    }
                case .failed(let error):
                    BootstrapErrorView(error: error) {
                        retryBootstrap()
                    }
                }
            }
            .tint(JUEColors.primary)
            // 系统控件(图表坐标轴等)的日期/数字格式化统一使用中文区域设置
            .environment(\.locale, Locale(identifier: "zh_CN"))
            .background(JUEColors.background.ignoresSafeArea())
        }
    }

    /// 重新初始化(数据库恢复重试;持续失败会再次显示错误)
    @MainActor
    private func retryBootstrap() {
        do {
            bootstrapState = .ready(try AppContainer())
        } catch {
            bootstrapState = .failed(error)
        }
    }
}

/// 数据库初始化失败恢复提示页(开发文档 §4.1、§17 严重错误)
struct BootstrapErrorView: View {
    let error: Error
    let retry: () -> Void

    init(error: Error, retry: @escaping () -> Void) {
        self.error = error
        self.retry = retry
    }

    var body: some View {
        JUEErrorView(
            message: "应用数据初始化失败。\n\(error.jueDisplayMessage)\n请重试;若持续失败,数据可能需要在「我的-数据管理」中进一步处理。",
            retryTitle: "重试",
            retry: retry
        )
        .background(JUEColors.background.ignoresSafeArea())
    }
}

#Preview {
    // 预览使用内存级临时库,避免污染正式数据
    BootstrapErrorView(error: JUEError.databaseError(underlying: "preview"), retry: {})
}
