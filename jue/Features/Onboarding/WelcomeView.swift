//
//  WelcomeView.swift
//  jue
//
//  首次使用引导(PRD §7.1):品牌介绍 → 核心理念 → 两种模式简介 → 进入首页。
//  首次使用不强制注册账号;提醒开启步骤随通知服务(V1.1)提供。
//

import SwiftUI

struct WelcomeView: View {

    var onCompleted: () -> Void

    var body: some View {
        VStack(spacing: JUESpacing.xl) {
            Spacer()

            // 品牌区
            VStack(spacing: JUESpacing.sm) {
                Text("觉")
                    .font(.system(size: 88, weight: .light, design: .rounded))
                    .foregroundStyle(JUEColors.primary)
                    .accessibilityHidden(true)
                Text("觉 JUE")
                    .font(JUETypography.pageTitle)
                    .foregroundStyle(JUEColors.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                Text("记录每一次觉察,见证每一次清醒。")
                    .font(JUETypography.body)
                    .foregroundStyle(JUEColors.textSecondary)
            }

            // 核心理念(PRD §16.1)
            JUECard {
                VStack(spacing: JUESpacing.sm) {
                    Text("念起即觉,觉而不随。")
                        .font(JUETypography.sectionHeader)
                        .foregroundStyle(JUEColors.primary)
                    Text("不追求少念,不追求无念。\n只训练觉察,记录成长。")
                        .font(JUETypography.caption)
                        .foregroundStyle(JUEColors.textSecondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
            }

            // 两种模式简介(PRD §2.1)
            VStack(spacing: JUESpacing.md) {
                modeRow(
                    systemImage: "leaf.fill",
                    title: "静坐觉察",
                    subtitle: "静坐中每一次发现自己走神,一键记录。"
                )
                modeRow(
                    systemImage: "sun.max.fill",
                    title: "日常觉察",
                    subtitle: "工作、学习、生活中,培养发现念头的能力。"
                )
            }

            Spacer()

            Button("开始使用") {
                onCompleted()
            }
            .juePrimaryButton()
            .padding(.horizontal, JUESpacing.xl)
            .accessibilityHint("进入觉察首页")
        }
        .padding(JUESpacing.lg)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(JUEColors.background.ignoresSafeArea())
    }

    private func modeRow(systemImage: String, title: String, subtitle: String) -> some View {
        HStack(spacing: JUESpacing.md) {
            Image(systemName: systemImage)
                .font(.title3)
                .foregroundStyle(JUEColors.primary)
                .frame(width: 32)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(JUETypography.sectionHeader)
                    .foregroundStyle(JUEColors.textPrimary)
                Text(subtitle)
                    .font(JUETypography.caption)
                    .foregroundStyle(JUEColors.textSecondary)
            }
            Spacer()
        }
        .padding(JUESpacing.md)
        .background(JUEColors.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    WelcomeView(onCompleted: {})
}
