//
//  RecentAwarenessList.swift
//  jue
//
//  首页最近记录区(PRD §3.1 D:显示最近 3~5 条觉察记录;
//  点击记录卡片可修改分类和备注,PRD §3.1 交互规则 4)。
//  按日期分组展示:今天/昨天/更早,每组显示日期标题。
//

import SwiftUI

struct RecentAwarenessList: View {

    let events: [AwarenessEvent]
    var resolveCategory: (UUID?) -> String?
    var resolveContext: (UUID?) -> String?
    var selectEvent: (AwarenessEvent) -> Void
    var seeAll: () -> Void

    // 按日期分组(今天/昨天/更早)
    private var groupedEvents: [(dateKey: String, title: String, events: [AwarenessEvent])] {
        let calendar = Calendar.current
        let now = Date()
        let todayStart = calendar.startOfDay(for: now)
        let yesterdayStart = calendar.date(byAdding: .day, value: -1, to: todayStart) ?? todayStart

        var groups: [String: [AwarenessEvent]] = [:]

        for event in events {
            let eventDay = calendar.startOfDay(for: event.eventTime)
            var key: String
            var title: String

            if eventDay >= todayStart {
                key = "today"
                title = "今天"
            } else if eventDay >= yesterdayStart {
                key = "yesterday"
                title = "昨天"
            } else {
                key = "earlier"
                title = JUEDateFormat.dateString(event.eventTime)  // 显示具体日期
            }

            groups[key, default: []].append(event)
        }

        // 排序:今天 > 昨天 > 更早(更早按日期降序)
        var result: [(dateKey: String, title: String, events: [AwarenessEvent])] = []
        if let todayEvents = groups["today"], !todayEvents.isEmpty {
            result.append(("today", "今天", todayEvents))
        }
        if let yesterdayEvents = groups["yesterday"], !yesterdayEvents.isEmpty {
            result.append(("yesterday", "昨天", yesterdayEvents))
        }
        if let earlierEvents = groups["earlier"], !earlierEvents.isEmpty {
            // 更早的按日期分组
            let earlierGroups = Dictionary(grouping: earlierEvents) { event in
                JUEDateFormat.dateString(event.eventTime)
            }
            for (dateKey, dateEvents) in earlierGroups.sorted(by: { $0.key > $1.key }) {
                result.append((dateKey, dateKey, dateEvents))
            }
        }

        return result
    }

    var body: some View {
        VStack(spacing: JUESpacing.sm) {
            JUESectionHeader(title: "最近记录", actionTitle: "查看全部", action: seeAll)

            if events.isEmpty {
                JUEEmptyState(
                    "eye.slash",
                    title: "还没有觉察记录",
                    message: "点击下方「日常觉察」,记录第一次清醒。"
                )
            } else {
                VStack(spacing: JUESpacing.md) {
                    ForEach(groupedEvents, id: \.dateKey) { group in
                        // 日期分组标题
                        HStack {
                            Text(group.title)
                                .font(JUETypography.caption)
                                .foregroundStyle(JUEColors.textSecondary)
                            Spacer()
                        }
                        .padding(.horizontal, JUESpacing.sm)
                        .accessibilityAddTraits(.isHeader)

                        // 该日期的记录列表
                        VStack(spacing: JUESpacing.sm) {
                            ForEach(group.events) { event in
                                Button {
                                    selectEvent(event)
                                } label: {
                                    AwarenessEventRow(
                                        event: event,
                                        categoryName: resolveCategory(event.categoryID),
                                        contextName: resolveContext(event.contextID)
                                    )
                                }
                                .buttonStyle(.plain)
                                .accessibilityHint("编辑这条觉察记录")
                            }
                        }
                    }
                }
            }
        }
    }
}
