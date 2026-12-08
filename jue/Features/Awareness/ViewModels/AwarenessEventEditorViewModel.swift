//
//  AwarenessEventEditorViewModel.swift
//  jue
//
//  觉察事件编辑 ViewModel(PRD §3.6 编辑规则:修改分类/场景/备注/主观评价/删除)。
//  修改后所有相关统计同步更新——统计从原始事件实时计算,无需额外操作(PRD §4.6)。
//

import Foundation
import Observation

@MainActor
@Observable
final class AwarenessEventEditorViewModel {

    // MARK: - 可编辑状态(从原事件初始化)

    var categoryID: UUID?
    var contextID: UUID?
    var delayLevel: AwarenessDelayLevel
    var returnStatus: ReturnStatus
    var returnTime: Date?
    var note: String

    // MARK: - 选项与状态

    private(set) var categories: [ThoughtCategory] = []
    private(set) var contexts: [AwarenessContext] = []
    private(set) var isSaving = false
    var errorMessage: String?

    /// 原事件(不可变字段来源:时间/模式/场次)
    let event: AwarenessEvent

    // MARK: - 依赖

    private let awarenessService: any AwarenessServiceProtocol
    private let dateProvider: any DateProvider

    init(
        event: AwarenessEvent,
        awarenessService: any AwarenessServiceProtocol,
        dateProvider: any DateProvider = SystemDateProvider()
    ) {
        self.event = event
        self.awarenessService = awarenessService
        self.dateProvider = dateProvider
        self.categoryID = event.categoryID
        self.contextID = event.contextID
        self.delayLevel = event.delayLevel
        self.returnStatus = event.returnStatus
        self.returnTime = event.returnTime
        self.note = event.note ?? ""
    }

    // MARK: - 加载

    func loadOptions() async {
        do {
            async let categoriesTask = awarenessService.fetchCategories()
            async let contextsTask = awarenessService.fetchContexts()
            categories = try await categoriesTask
            contexts = try await contextsTask
            errorMessage = nil
        } catch {
            errorMessage = error.jueDisplayMessage
        }
    }

    // MARK: - 回归状态(数据库 CHECK:return_status=1 要求 return_time 非空)

    func setReturnStatus(_ status: ReturnStatus) {
        returnStatus = status
        switch status {
        case .returned:
            // 确认回归时间:首次标记取当前时间,已有值保留
            if returnTime == nil { returnTime = dateProvider.now }
        case .notReturned, .notSpecified:
            returnTime = nil
        }
    }

    // MARK: - 保存与删除

    /// 保存:先更新基础字段,再更新回归状态(两次单事件幂等更新)
    func save() async -> Bool {
        guard !isSaving else { return false }
        isSaving = true
        defer { isSaving = false }
        do {
            let trimmedNote = note.trimmingCharacters(in: .whitespacesAndNewlines)
            try await awarenessService.updateEvent(
                id: event.id,
                categoryID: categoryID,
                contextID: contextID,
                delayLevel: delayLevel,
                note: trimmedNote.isEmpty ? nil : trimmedNote
            )
            try await awarenessService.updateReturnStatus(
                id: event.id,
                status: returnStatus,
                returnTime: returnTime
            )
            errorMessage = nil
            return true
        } catch {
            errorMessage = error.jueDisplayMessage
            return false
        }
    }

    /// 删除(软删除;UI 层负责二次确认,PRD §4.6)
    func delete() async -> Bool {
        do {
            try await awarenessService.deleteEvent(id: event.id)
            HapticFeedback.deleteOccurred()
            return true
        } catch {
            errorMessage = error.jueDisplayMessage
            return false
        }
    }
}
