//
//  JUECard.swift
//  jue
//
//  卡片与区块标题(详细开发文档 §10.4:StatisticsCard 等展示组件基于此)。
//  平面化设计:surface 与 background 存在明度差,不用重阴影(关键词:克制)。
//

import SwiftUI

/// 通用卡片容器
struct JUECard<Content: View>: View {
    private let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        content
            .padding(JUESpacing.lg)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(JUEColors.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

/// 区块标题(可选"查看全部"动作)
struct JUESectionHeader: View {
    let title: String
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(JUETypography.sectionHeader)
                .foregroundStyle(JUEColors.textPrimary)
                .accessibilityAddTraits(.isHeader)
            Spacer()
            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .juePlainButton()
                    .accessibilityLabel("\(actionTitle),\(title)")
            }
        }
        .padding(.horizontal, JUESpacing.xs)
        .padding(.top, JUESpacing.sm)
    }
}
