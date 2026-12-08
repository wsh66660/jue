//
//  JUEColors.swift
//  jue
//
//  色彩体系(详细开发文档 §10.1)。
//  以 Swift 动态色集中管理(浅色/深色自动切换),等效于 Color Asset Catalog
//  方案但避免色值散落各页面;所有颜色必须支持系统深浅模式(开发文档 §10.1)。
//

import SwiftUI
import UIKit

enum JUEColors {

    /// 页面背景
    static let background = dynamic(light: 0xF7F6F1, dark: 0x171C19)
    /// 卡片
    static let surface = dynamic(light: 0xFFFFFF, dark: 0x222A24)
    /// 主色(墨绿)
    static let primary = dynamic(light: 0x354B3D, dark: 0xA6BDA9)
    /// 次色(浅绿)
    static let secondary = dynamic(light: 0xDCE7DD, dark: 0x34463A)
    /// 主文字
    static let textPrimary = dynamic(light: 0x242A26, dark: 0xE8ECE8)
    /// 次文字
    static let textSecondary = dynamic(light: 0x858D85, dark: 0xA3ADA4)
    /// 强调色(淡金)
    static let accent = dynamic(light: 0xC7AD78, dark: 0xD2BA88)
    /// 分割线
    static let divider = dynamic(light: 0xE8E7E0, dark: 0x343D36)

    /// 破坏性操作(删除等)使用系统语义色,不属于品牌色板
    static let destructive = Color.red

    /// 主色按钮上的文字色:浅色模式下为暖米白,深色模式下为深色背景色,
    /// 利用背景/主色的明暗反转自动保证对比度
    static let onPrimary = dynamic(light: 0xF7F6F1, dark: 0x171C19)

    private static func dynamic(light: UInt32, dark: UInt32) -> Color {
        Color(uiColor: UIColor { trait in
            trait.userInterfaceStyle == .dark
                ? UIColor(jueHex: dark)
                : UIColor(jueHex: light)
        })
    }
}

extension UIColor {
    convenience init(jueHex hex: UInt32) {
        self.init(
            red: CGFloat((hex >> 16) & 0xFF) / 255.0,
            green: CGFloat((hex >> 8) & 0xFF) / 255.0,
            blue: CGFloat(hex & 0xFF) / 255.0,
            alpha: 1.0
        )
    }
}
