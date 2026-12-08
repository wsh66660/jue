//
//  AwarenessEventRow.swift
//  jue
//
//  觉察事件行(首页最近记录与历史记录列表共用,PRD §3.1 D、§3.6)。
//  显示:时间 / 所属模式 / 念头分类 / 场景 / 是否已回归 / 备注摘要。
//  状态用图标+文本表达,不仅依赖颜色(PRD §10.7);
//  children: .combine 让 VoiceOver 自动朗读全部子元素(含时间)。
//

import SwiftUI

struct AwarenessEventRow: View {

    let event: AwarenessEvent
    var categoryName: String? = nil
    var contextName: String? = nil

    var body: some View {
        HStack(spacing: JUESpacing.md) {
            // 时间(系统本地时区显示,PRD §4.7)
            Text(JUEDateFormat.timeString(event.eventTime))
                .font(JUETypography.caption)
                .monospacedDigit()
                .foregroundStyle(JUEColors.textSecondary)
                .frame(width: 44, alignment: .leading)

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: JUESpacing.sm) {
                    modeChip
                    let details = [categoryName, contextName].compactMap { $0 }.joined(separator: " · ")
                    if !details.isEmpty {
                        Text(details)
                            .font(JUETypography.caption)
                            .foregroundStyle(JUEColors.textSecondary)
                            .lineLimit(1)
                    }
                }
                if let note = event.note, !note.isEmpty {
                    Text(note)
                        .font(JUETypography.caption)
                        .foregroundStyle(JUEColors.textSecondary)
                        .lineLimit(1)
                }
            }

            Spacer(minLength: 0)

            returnStatusIcon
        }
        .padding(JUESpacing.md)
        .background(JUEColors.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    /// 模式芯片:图标+文字,静坐/日常明确区分(PRD §3.1 D)
    private var modeChip: some View {
        HStack(spacing: JUESpacing.xs) {
            Image(systemName: event.mode == .meditation ? "leaf.fill" : "sun.max.fill")
                .font(.caption2)
                .accessibilityHidden(true)
            Text(event.mode.displayName)
                .font(.caption)
        }
        .padding(.horizontal, JUESpacing.sm)
        .padding(.vertical, 2)
        .background(JUEColors.secondary, in: Capsule())
        .foregroundStyle(JUEColors.textPrimary)
        .accessibilityLabel("\(event.mode.displayName)觉察")
    }

    /// 回归状态图标(可选字段:未填写不显示,PRD §3.2)
    @ViewBuilder
    private var returnStatusIcon: some View {
        switch event.returnStatus {
        case .returned:
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(JUEColors.primary)
                .accessibilityLabel("已回归")
        case .notReturned:
            Image(systemName: "circle")
                .foregroundStyle(JUEColors.textSecondary)
                .accessibilityLabel("尚未回归")
        case .notSpecified:
            EmptyView()
        }
    }
}
