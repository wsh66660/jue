//
//  JournalEditorViewModel.swift
//  jue
//
//  修行日记编辑 ViewModel(V1.1 开发文档 §3.3.8)
//  自动保存算法:600ms 防抖 + 版本号防止旧请求覆盖新内容
//  日记内容不进入普通日志(开发文档 §16.4)
//

import Foundation
import Observation

enum JournalSaveState: Equatable {
    case idle
    case editing
    case saving
    case saved
    case failed
}

@MainActor
@Observable
final class JournalEditorViewModel {

    // MARK: - 状态

    private(set) var journal: DailyJournal?
    private(set) var saveState: JournalSaveState = .idle
    var content: String = ""
    var selfRating: Int?

    // MARK: - 自动保存内部状态

    private var editRevision = 0
    private var saveTask: Task<Void, Never>?
    private let autoSaveDelay: Duration = .milliseconds(600)

    // MARK: - 依赖

    private let journalService: any JournalServiceProtocol
    private let calendarProvider: CalendarProvider
    private let dateProvider: any DateProvider

    /// 当前编辑的日期(yyyy-MM-dd)
    private(set) var editingDate: String

    init(
        journalService: any JournalServiceProtocol,
        calendarProvider: CalendarProvider = CalendarProvider(),
        dateProvider: any DateProvider = SystemDateProvider()
    ) {
        self.journalService = journalService
        self.calendarProvider = calendarProvider
        self.dateProvider = dateProvider

        let now = dateProvider.now
        let timezoneID = TimeZone.current.identifier
        self.editingDate = calendarProvider.localDateString(now, timezoneID: timezoneID)

        Task {
            await loadJournal()
        }
    }

    // MARK: - 加载

    private func loadJournal() async {
        do {
            // 将 editingDate 转换为 Date 再加载(简化:直接使用当前日期)
            let now = dateProvider.now
            let loaded = try await journalService.loadJournal(for: now, timezoneID: TimeZone.current.identifier)
            journal = loaded
            content = loaded?.content ?? ""
            selfRating = loaded?.selfRating
            saveState = .idle
        } catch {
            saveState = .failed
        }
    }

    // MARK: - 内容变化(自动保存防抖)

    func contentDidChange(_ newContent: String) {
        content = newContent
        saveState = .editing

        editRevision += 1
        let revision = editRevision

        // 取消上一次保存 Task
        saveTask?.cancel()

        saveTask = Task {
            // 等待防抖延迟
            try? await Task.sleep(for: autoSaveDelay)

            // 检查是否被取消
            guard !Task.isCancelled else { return }

            // 检查版本号(防止旧请求覆盖新内容)
            guard revision == editRevision else { return }

            // 执行保存
            await save()
        }
    }

    func ratingDidChange(_ newRating: Int?) {
        selfRating = newRating
        Task {
            await save()
        }
    }

    // MARK: - 保存

    private func save() async {
        saveState = .saving

        do {
            let now = dateProvider.now
            let timezoneID = TimeZone.current.identifier

            if journal == nil {
                // 创建新日记
                let saved = try await journalService.saveDraft(
                    for: now,
                    timezoneID: timezoneID,
                    content: content
                )
                journal = saved
                selfRating = saved.selfRating
            } else {
                // 更新现有日记
                let saved = try await journalService.saveDraft(
                    for: now,
                    timezoneID: timezoneID,
                    content: content
                )
                journal = saved

                // 单独更新自评
                try await journalService.updateRating(journalID: saved.id, rating: selfRating)
            }

            saveState = .saved
        } catch {
            saveState = .failed
        }
    }

    /// 手动触发保存(页面退出前 flush)
    func flushSave() async {
        saveTask?.cancel()
        await save()
    }

    // MARK: - 删除

    func deleteJournal() async -> Bool {
        guard let journalID = journal?.id else { return false }

        do {
            try await journalService.deleteJournal(id: journalID)
            journal = nil
            content = ""
            selfRating = nil
            saveState = .idle
            return true
        } catch {
            return false
        }
    }
}
