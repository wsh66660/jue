//
//  TodayCounterCard.swift
//  jue
//
//  今日觉察数据卡片(PRD §3.1 B):总次数 / 静坐 / 日常 / 静坐时长。
//  数字使用 .monospacedDigit() 避免变化时布局抖动(开发文档 §10.2);
//  数字变化动画 200~300ms(开发文档 §10.5)。
//

import SwiftUI

struct TodayCounterCard: View {

    let statistics: DailyStatistics?

    var body: some View {
        JUECard {
            VStack(spacing: JUESpacing.md) {
                Text("今日觉察")
                    .font(JUETypography.sectionHeader)
                    .foregroundStyle(JUEColors.textSecondary)

                // 总次数大数字(PRD §6.3 首页次数使用较大字号)
                Text("\(statistics?.totalCount ?? 0)")
                    .font(JUETypography.statNumber)
                    .fontWeight(.semibold)
                    .monospacedDigit()
                    .foregroundStyle(JUEColors.textPrimary)
                    .animation(JUEAnimation.countChange, value: statistics?.totalCount)
                    .accessibilityLabel("今日总觉察 \(statistics?.totalCount ?? 0) 次")

                Text("每一次觉察,都是一次清醒")
                    .font(JUETypography.caption)
                    .foregroundStyle(JUEColors.textSecondary)

                Rectangle()
                    .fill(JUEColors.divider)
                    .frame(height: 1)
                    .accessibilityHidden(true)

                HStack(spacing: 0) {
                    modeStat(icon: "leaf.fill", title: "静坐觉察", count: statistics?.meditationCount ?? 0)
                    Rectangle()
                        .fill(JUEColors.divider)
                        .frame(width: 1, height: 36)
                        .accessibilityHidden(true)
                    modeStat(icon: "sun.max.fill", title: "日常觉察", count: statistics?.dailyCount ?? 0)
                }

                // 今日静坐时长(PRD §3.1 B 示例)
                Text("今日静坐时长:\(JUEFormat.durationText(statistics?.meditationDuration ?? 0))")
                    .font(JUETypography.caption)
                    .foregroundStyle(JUEColors.textSecondary)
                    .accessibilityLabel("今日静坐时长 \(JUEFormat.durationText(statistics?.meditationDuration ?? 0))")
            }
            .frame(maxWidth: .infinity)
        }
    }

    private func modeStat(icon: String, title: String, count: Int) -> some View {
        VStack(spacing: JUESpacing.xs) {
            HStack(spacing: JUESpacing.xs) {
                Image(systemName: icon)
                    .font(.caption)
                    .accessibilityHidden(true)
                Text(title)
                    .font(JUETypography.caption)
                    .foregroundStyle(JUEColors.textSecondary)
            }
            Text("\(count)")
                .font(.title2)
                .monospacedDigit()
                .foregroundStyle(JUEColors.textPrimary)
                .animation(JUEAnimation.countChange, value: count)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(title) \(count) 次")
    }
}
