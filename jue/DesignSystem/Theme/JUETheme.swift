//
//  JUETheme.swift
//  jue
//
//  间距与字体规范(详细开发文档 §10.2、§10.3)。
//  字体统一使用系统语义字号,原生支持 Dynamic Type(开发文档 §10.7);
//  数字在用处配合 .monospacedDigit(),避免计时/计数变化时布局抖动。
//

import CoreGraphics
import SwiftUI

/// 间距规范:4pt 基础网格(开发文档 §10.3)
enum JUESpacing {
    static let xs: CGFloat = 4
    static let sm: CGFloat = 8
    static let md: CGFloat = 12
    static let lg: CGFloat = 16
    static let xl: CGFloat = 24
    static let xxl: CGFloat = 32
}

/// 字体规范(开发文档 §10.2 的字号区间由语义字号在各动态字号下覆盖)
enum JUETypography {
    /// 页面标题(24~28pt 区间,.title 默认约 28pt)
    static let pageTitle: Font = .title
    /// 统计数字/首页计数(36~48pt 区间,.largeTitle 默认约 34pt,随动态字号放大)
    static let statNumber: Font = .largeTitle
    /// 静坐计时数字(.largeTitle + 用处叠加 monospacedDigit 与字重)
    static let timerNumber: Font = .largeTitle
    /// 区块标题(17~20pt 区间)
    static let sectionHeader: Font = .headline
    /// 正文(15~17pt 区间)
    static let body: Font = .body
    /// 辅助文字(12~14pt 区间)
    static let caption: Font = .footnote
    /// 按钮文字(15~17pt 区间)
    static let button: Font = .subheadline
}

/// 动效规范(开发文档 §10.5):按钮反馈 150~200ms、数字变化 200~300ms、
/// 页面过渡 200~300ms;全部支持系统"减少动态效果"设置
enum JUEAnimation {
    static let buttonPress: Animation = .spring(duration: 0.18, bounce: 0.1)
    static let countChange: Animation = .easeInOut(duration: 0.25)
    static let pageTransition: Animation = .easeInOut(duration: 0.25)

    /// 减少动态效果时返回 nil(不播放动画)
    static func resolved(_ animation: Animation, reduceMotion: Bool) -> Animation? {
        reduceMotion ? nil : animation
    }
}
