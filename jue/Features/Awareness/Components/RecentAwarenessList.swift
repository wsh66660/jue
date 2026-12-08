//
//  RecentAwarenessList.swift
//  jue
//
//  首页最近记录区(PRD §3.1 D:显示最近 3~5 条觉察记录;
//  点击记录卡片可修改分类和备注,PRD §3.1 交互规则 4)。
//

import SwiftUI

struct RecentAwarenessList: View {

    let events: [AwarenessEvent]
    var resolveCategory: (UUID?) -> String?
    var resolveContext: (UUID?) -> String?
    var selectEvent: (AwarenessEvent) -> Void
    var seeAll: () -> Void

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
                VStack(spacing: JUESpacing.sm) {
                    ForEach(events) { event in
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
