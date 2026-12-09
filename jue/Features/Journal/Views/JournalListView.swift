//
//  JournalListView.swift
//  jue
//
//  修行日记历史列表(V1.1 开发文档 §3.3.2)
//  按日期降序展示;点击进入编辑页
//

import SwiftUI

struct JournalListView: View {

    let container: AppContainer

    @State private var viewModel: JournalListViewModel
    @State private var showEditor = false

    init(container: AppContainer) {
        self.container = container
        _viewModel = State(initialValue: JournalListViewModel(
            journalService: container.journalService
        ))
    }

    var body: some View {
        Group {
            if viewModel.isLoading && viewModel.entries.isEmpty {
                JUELoadingView(message: "加载日记")
            } else if viewModel.entries.isEmpty {
                JUEEmptyState(
                    "book.closed",
                    title: "还没有修行日记",
                    message: "在修行中心创建第一篇日记,记录今天的觉察与感悟。"
                )
            } else {
                List {
                    ForEach(viewModel.entries) { entry in
                        JournalRow(entry: entry)
                            .contentShape(Rectangle())
                            .onTapGesture {
                                // V1 简化:点击打开今日日记编辑器(历史日记编辑留待后续)
                                showEditor = true
                            }
                            .accessibilityHint("查看或编辑这篇日记")
                    }
                }
                .listStyle(.plain)
            }
        }
        .background(JUEColors.background)
        .navigationTitle("修行日记")
        .task {
            await viewModel.load()
        }
        .sheet(isPresented: $showEditor) {
            NavigationStack {
                JournalEditorView(container: container)
            }
        }
    }
}

struct JournalRow: View {
    let entry: DailyJournal

    var body: some View {
        HStack(spacing: JUESpacing.md) {
            VStack(alignment: .leading, spacing: JUESpacing.xs) {
                Text(entry.journalDate)
                    .font(JUETypography.sectionHeader)
                    .foregroundStyle(JUEColors.textPrimary)

                Text(entry.content.isEmpty ? "(空白)" : entry.content)
                    .font(JUETypography.caption)
                    .foregroundStyle(JUEColors.textSecondary)
                    .lineLimit(2)

                if let rating = entry.selfRating {
                    HStack(spacing: 2) {
                        ForEach(1...5, id: \.self) { star in
                            Image(systemName: star <= rating ? "star.fill" : "star")
                                .font(.caption2)
                                .foregroundStyle(star <= rating ? JUEColors.accent : JUEColors.textSecondary)
                        }
                    }
                    .accessibilityLabel("\(rating) 星评价")
                }
            }

            Spacer()

            Image(systemName: "chevron.right")
                .font(.caption)
                .foregroundStyle(JUEColors.textSecondary)
                .accessibilityHidden(true)
        }
        .padding(.vertical, JUESpacing.sm)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(entry.journalDate) 的日记")
    }
}
