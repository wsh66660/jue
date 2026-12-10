//
//  RootView.swift
//  jue
//
//  根导航:底部四 Tab(详细开发文档 §8.1、PRD §2.1)。
//  每个 Tab 拥有独立 NavigationStack,避免切换 Tab 时丢失导航状态。
//

import SwiftUI

/// 底部四 Tab(开发文档 §8.1)
enum AppTab: Hashable {
    /// 觉察(首页):一键记录、静坐、日常觉察
    case awareness
    /// 统计(数据中心):日、周、月、年分析
    case statistics
    /// 修行(修行中心):静坐计划、日记、语录、练习
    case practice
    /// 我的(个人中心):设置、提醒、数据备份
    case profile
}

struct RootView: View {

    let container: AppContainer

    @State private var selectedTab: AppTab = .awareness
    @Environment(\.scenePhase) private var scenePhase

    /// Quick Action 执行器(V1.1 设计文档 §7.7)
    @State private var quickActionExecutor: QuickActionExecutor?

    var body: some View {
        TabView(selection: $selectedTab) {

            // 每个 Tab 拥有独立 NavigationStack,避免切换 Tab 时丢失导航状态(开发文档 §8.1)
            NavigationStack {
                HomeView(container: container)
            }
                .tabItem {
                    Label("觉察", systemImage: "eye")
                }
                .tag(AppTab.awareness)

            NavigationStack {
                StatisticsView(container: container)
            }
                .tabItem {
                    Label("统计", systemImage: "chart.bar")
                }
                .tag(AppTab.statistics)

            NavigationStack {
                PracticeCenterView(container: container)
            }
                .tabItem {
                    Label("修行", systemImage: "leaf")
                }
                .tag(AppTab.practice)

            NavigationStack {
                ProfileView(container: container)
            }
                .tabItem {
                    Label("我的", systemImage: "person")
                }
                .tag(AppTab.profile)
        }
        .tint(JUEColors.primary)
        .onChange(of: scenePhase) { _, newPhase in
            handleScenePhase(newPhase)
        }
        .task {
            // Quick Action 执行器初始化(等待数据库初始化完成后执行待处理操作)
            quickActionExecutor = QuickActionExecutor(containerProvider: { [container] in
                return container
            })

            // 延迟检查 pendingAction(AppDelegate 回调可能晚于 RootView.task)
            // 轮询检查最多 2 秒(每 100ms 一次)
            for _ in 0..<20 {
                if QuickActionCoordinator.shared.pendingAction != nil {
                    break
                }
                try? await Task.sleep(nanoseconds: 100_000_000)  // 100ms
            }

            await quickActionExecutor?.executePendingIfNeeded()
        }
    }

    /// 后台处理(开发文档 §7.2):
    /// App 进入后台时尽力保存静坐检查点。iOS 不保证终止前收到清理回调,
    /// 因此恢复逻辑必须以数据库时间点为准;检查点失败不影响主流程。
    private func handleScenePhase(_ phase: ScenePhase) {
        guard phase == .background || phase == .inactive else { return }
        Task {
            guard let session = try? await container.meditationService.fetchActiveSession() else { return }
            try? await container.meditationService.saveCheckpoint(sessionID: session.id)
        }
    }
}
