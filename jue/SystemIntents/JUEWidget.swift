//
//  JUEWidget.swift
//  jue
//
//  Widget 定义(V1.1 开发文档 §6.1)
//  小尺寸:今日觉察数量 + 快速打开 App
//  中尺寸:今日觉察概览 + 静坐入口 + 快速觉察入口
//  第一版不实现复杂图表 Widget;Widget 目标是快速查看和快速操作
//
//  注意:此文件需要放入独立的 Widget Extension Target(待后续配置)
//  V1 先实现代码结构,Target 配置留作手动步骤
//

import WidgetKit
import SwiftUI

// MARK: - Widget Entry

struct JUEWidgetEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot
}

// MARK: - Timeline Provider

struct JUEWidgetProvider: TimelineProvider {

    func placeholder(in context: Context) -> JUEWidgetEntry {
        JUEWidgetEntry(date: Date(), snapshot: .placeholder)
    }

    func getSnapshot(in context: Context, completion: @escaping (JUEWidgetEntry) -> Void) {
        // V1 简化:使用占位快照(实际应从 App Group 读取 WidgetSnapshotService.loadSnapshot())
        // Widget Extension 需要 App Group  entitlement 才能访问主 App 的快照文件
        let entry = JUEWidgetEntry(date: Date(), snapshot: .placeholder)
        completion(entry)
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<JUEWidgetEntry>) -> Void) {
        // V1 简化:使用占位快照 + 30 分钟后刷新
        // 实际应从 App Group 读取快照;主 App 刷新快照后调用 WidgetCenter.shared.reloadTimelines
        let entry = JUEWidgetEntry(date: Date(), snapshot: .placeholder)
        let nextUpdate = Calendar.current.date(byAdding: .minute, value: 30, to: Date()) ?? Date()
        let timeline = Timeline(entries: [entry], policy: .after(nextUpdate))
        completion(timeline)
    }
}

// MARK: - Widget View(小尺寸)

struct JUEWidgetSmallView: View {
    let entry: JUEWidgetEntry

    var body: some View {
        VStack(spacing: 8) {
            Text("觉 JUE")
                .font(.caption)
                .foregroundStyle(.secondary)

            Text("\(entry.snapshot.dailyCount)")
                .font(.system(size: 36, weight: .bold))
                .foregroundStyle(.primary)

            Text("今日觉察")
                .font(.caption2)
                .foregroundStyle(.secondary)

            Spacer()

            // 快速打开 App(深链或 URL Scheme)
            Link(destination: URL(string: "jue://home")!) {
                Text("打开")
                    .font(.caption)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Color.blue.opacity(0.2))
                    .cornerRadius(8)
            }
        }
        .padding()
        .containerBackground(for: .widget) {
            Color(.systemBackground)
        }
    }
}

// MARK: - Widget View(中尺寸)

struct JUEWidgetMediumView: View {
    let entry: JUEWidgetEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // 标题
            HStack {
                Text("觉 JUE")
                    .font(.headline)
                Spacer()
                Text(entry.snapshot.localDate)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            // 今日觉察概览
            HStack(spacing: 20) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("\(entry.snapshot.dailyCount)")
                        .font(.system(size: 28, weight: .bold))
                    Text("今日觉察")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text("\(entry.snapshot.meditationCount)")
                        .font(.system(size: 28, weight: .bold))
                    Text("静坐")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(formatDuration(entry.snapshot.meditationDuration))
                        .font(.system(size: 28, weight: .bold))
                    Text("静坐时长")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Spacer()

            // 操作按钮
            HStack(spacing: 12) {
                // 快速觉察(深链)
                Link(destination: URL(string: "jue://record")!) {
                    Label("记录觉察", systemImage: "eye")
                        .font(.caption)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(Color.blue.opacity(0.2))
                        .cornerRadius(8)
                }

                // 静坐入口(深链)
                Link(destination: URL(string: "jue://meditate")!) {
                    Label("开始静坐", systemImage: "figure.mind.and.body")
                        .font(.caption)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(Color.green.opacity(0.2))
                        .cornerRadius(8)
                }

                Spacer()

                // 打开 App
                Link(destination: URL(string: "jue://home")!) {
                    Image(systemName: "arrow.forward.circle")
                        .font(.title3)
                }
            }
        }
        .padding()
        .containerBackground(for: .widget) {
            Color(.systemBackground)
        }
    }

    private func formatDuration(_ seconds: Int) -> String {
        let minutes = seconds / 60
        if minutes >= 60 {
            let hours = minutes / 60
            let remainingMinutes = minutes % 60
            return "\(hours)h\(remainingMinutes)m"
        }
        return "\(minutes)m"
    }
}

// MARK: - Widget Bundle(待放入 Widget Extension Target)

// 注意:以下代码需要放入独立的 Widget Extension Target(如 JUEWidgetExtension)
// 主 App Target 中不能直接包含 WidgetBundle(会导致编译错误)
// V1 先注释掉,Target 配置后再启用

/*
@main
struct JUEWidgetBundle: WidgetBundle {
    var body: some Widget {
        JUESmallWidget()
        JUEMediumWidget()
    }
}

struct JUESmallWidget: Widget {
    let kind: String = "JUESmallWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: JUEWidgetProvider()) { entry in
            JUEWidgetSmallView(entry: entry)
        }
        .configurationDisplayName("今日觉察")
        .description("快速查看今日觉察数量")
        .supportedFamilies([.systemSmall])
    }
}

struct JUEMediumWidget: Widget {
    let kind: String = "JUEMediumWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: JUEWidgetProvider()) { entry in
            JUEWidgetMediumView(entry: entry)
        }
        .configurationDisplayName("觉察概览")
        .description("今日觉察、静坐与时长概览")
        .supportedFamilies([.systemMedium])
    }
}
*/
