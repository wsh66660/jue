//
//  JUEStateViews.swift
//  jue
//
//  空态/加载/错误状态组件(详细开发文档 §10.4)。
//  图表与列表必须支持空数据状态(PRD §3.8);
//  错误状态可恢复,不允许静默吞掉数据库错误(开发文档 §9.2)。
//

import SwiftUI

/// 空状态
struct JUEEmptyState: View {
    let systemImage: String
    let title: String
    var message: String? = nil

    init(_ systemImage: String, title: String, message: String? = nil) {
        self.systemImage = systemImage
        self.title = title
        self.message = message
    }

    var body: some View {
        VStack(spacing: JUESpacing.md) {
            Image(systemName: systemImage)
                .font(.system(size: 40, weight: .light))
                .foregroundStyle(JUEColors.textSecondary)
                .accessibilityHidden(true)
            Text(title)
                .font(JUETypography.sectionHeader)
                .foregroundStyle(JUEColors.textPrimary)
                .multilineTextAlignment(.center)
            if let message {
                Text(message)
                    .font(JUETypography.caption)
                    .foregroundStyle(JUEColors.textSecondary)
                    .multilineTextAlignment(.center)
            }
        }
        .padding(JUESpacing.xxl)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}

/// 加载状态
struct JUELoadingView: View {
    var message: String? = nil

    var body: some View {
        VStack(spacing: JUESpacing.md) {
            ProgressView()
                .accessibilityLabel("加载中")
            if let message {
                Text(message)
                    .font(JUETypography.caption)
                    .foregroundStyle(JUEColors.textSecondary)
            }
        }
        .padding(JUESpacing.xl)
        .frame(maxWidth: .infinity, minHeight: 120)
        .accessibilityElement(children: .combine)
    }
}

/// 错误状态(可恢复:提供重试图)
struct JUEErrorView: View {
    let message: String
    var retryTitle: String = "重试"
    var retry: (() -> Void)? = nil

    init(message: String, retryTitle: String = "重试", retry: (() -> Void)? = nil) {
        self.message = message
        self.retryTitle = retryTitle
        self.retry = retry
    }

    var body: some View {
        VStack(spacing: JUESpacing.md) {
            Image(systemName: "exclamationmark.triangle")
                .font(.system(size: 36, weight: .light))
                .foregroundStyle(JUEColors.accent)
                .accessibilityHidden(true)
            Text("出现了一点问题")
                .font(JUETypography.sectionHeader)
                .foregroundStyle(JUEColors.textPrimary)
            Text(message)
                .font(JUETypography.caption)
                .foregroundStyle(JUEColors.textSecondary)
                .multilineTextAlignment(.center)
            if let retry {
                Button(retryTitle, action: retry)
                    .jueSecondaryButton()
                    .padding(.top, JUESpacing.sm)
            }
        }
        .padding(JUESpacing.xxl)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}

extension Error {
    /// 错误信息转 UI 文案(不暴露底层细节,不泄露私人数据,开发文档 §16.5)
    var jueDisplayMessage: String {
        (self as? LocalizedError)?.errorDescription ?? "发生未知错误,请稍后重试。"
    }
}
