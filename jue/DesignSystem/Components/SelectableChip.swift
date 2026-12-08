//
//  SelectableChip.swift
//  jue
//
//  可选中的标签芯片(开发文档 §10.4 CategoryChip 的通用化实现;
//  念头分类/场景/迟缓程度/回归状态/筛选面板共用)。
//  选中态同时用底色与 isSelected 辅助特性表达,不仅依赖颜色(PRD §10.7)。
//

import SwiftUI
import UIKit

struct SelectableChip: View {

    let title: String
    var isSelected: Bool
    var action: () -> Void

    init(_ title: String, isSelected: Bool, action: @escaping () -> Void) {
        self.title = title
        self.isSelected = isSelected
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(JUETypography.caption)
                .padding(.horizontal, JUESpacing.md)
                .padding(.vertical, JUESpacing.sm)
                .frame(minHeight: 32)
                .background(isSelected ? JUEColors.primary : JUEColors.secondary, in: Capsule())
                .foregroundStyle(isSelected ? JUEColors.onPrimary : JUEColors.textPrimary)
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .scaleEffect(isSelected ? 1.0 : 0.98)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
        .accessibilityLabel(title)
    }
}

/// 芯片网格由使用方直接采用 LazyVGrid(adaptive) 实现自适应换行,
/// 避免引入自定义 Layout 的兼容成本;选项过多时再升级为 LayoutProtocol 流式布局。
