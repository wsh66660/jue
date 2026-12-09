//
//  PracticeService.swift
//  jue
//
//  修行计划服务(V1.1 开发文档 §4.1.8)
//  计划进度从原始记录实时计算;执行记录是派生数据,可重建快照
//  每日静坐时长计算使用 DurationCalculator;每日觉察/日记判断存在性
//

import Foundation

struct PracticeProgress: Sendable {
    let plan: PracticePlan
    let date: String           // yyyy-MM-dd
    let actualValue: Int       // 当日实际值(静坐秒数/觉察次数/日记存在性)
    let isCompleted: Bool
    let completionRecord: PracticeCompletion?  // 已有快照(可空)
}

protocol PracticeServiceProtocol: Sendable {

    /// 创建计划
    func createPlan(
        name: String,
        description: String?,
        type: PracticePlanType,
        targetValue: Int,
        targetUnit: PracticeTargetUnit,
        repeatRule: RepeatRule,
        startDate: String,
        endDate: String?
    ) async throws -> PracticePlan

    /// 更新计划
    func updatePlan(
        id: UUID,
        name: String?,
        description: String?,
        targetValue: Int?,
        targetUnit: PracticeTargetUnit?,
        repeatRule: RepeatRule?,
        endDate: String?
    ) async throws

    /// 暂停计划
    func pausePlan(id: UUID) async throws

    /// 恢复计划
    func resumePlan(id: UUID) async throws

    /// 结束计划
    func endPlan(id: UUID) async throws

    /// 查询计划列表
    func fetchPlans(status: PracticePlanStatus?) async throws -> [PracticePlan]

    /// 计算某日所有启用计划的进度
    func fetchDailyProgress(
        date: Date,
        timezoneID: String
    ) async throws -> [PracticeProgress]

    /// 重新计算并保存某计划某日的进度快照
    func recalculateProgress(
        planID: UUID,
        date: Date,
        timezoneID: String
    ) async throws -> PracticeProgress

    /// 删除计划(软删除)
    func deletePlan(id: UUID) async throws
}

final class PracticeService: PracticeServiceProtocol {

    private let practiceRepository: any PracticeRepositoryProtocol
    private let awarenessRepository: any AwarenessRepositoryProtocol
    private let meditationRepository: any MeditationRepositoryProtocol
    private let journalRepository: any JournalRepositoryProtocol
    private let calendarProvider: CalendarProvider
    private let dateProvider: any DateProvider

    init(
        practiceRepository: any PracticeRepositoryProtocol,
        awarenessRepository: any AwarenessRepositoryProtocol,
        meditationRepository: any MeditationRepositoryProtocol,
        journalRepository: any JournalRepositoryProtocol,
        calendarProvider: CalendarProvider = CalendarProvider(),
        dateProvider: any DateProvider = SystemDateProvider()
    ) {
        self.practiceRepository = practiceRepository
        self.awarenessRepository = awarenessRepository
        self.meditationRepository = meditationRepository
        self.journalRepository = journalRepository
        self.calendarProvider = calendarProvider
        self.dateProvider = dateProvider
    }

    func createPlan(
        name: String,
        description: String?,
        type: PracticePlanType,
        targetValue: Int,
        targetUnit: PracticeTargetUnit,
        repeatRule: RepeatRule,
        startDate: String,
        endDate: String?
    ) async throws -> PracticePlan {
        guard targetValue > 0 else { throw JUEError.invalidDuration }
        let now = dateProvider.now
        let plan = PracticePlan(
            name: name,
            description: description,
            type: type,
            targetValue: targetValue,
            targetUnit: targetUnit,
            repeatRule: repeatRule,
            startDate: startDate,
            endDate: endDate,
            status: .active,
            createdAt: now,
            updatedAt: now
        )
        try await practiceRepository.insertPlan(plan)
        return plan
    }

    func updatePlan(
        id: UUID,
        name: String?,
        description: String?,
        targetValue: Int?,
        targetUnit: PracticeTargetUnit?,
        repeatRule: RepeatRule?,
        endDate: String?
    ) async throws {
        guard var plan = try await practiceRepository.fetchPlan(id: id) else {
            throw JUEError.planNotFound
        }
        guard plan.status == .active else { throw JUEError.invalidSession }  // 已暂停/已结束的计划不可修改

        if let name { plan.name = name }
        plan.description = description ?? plan.description
        if let targetValue { plan.targetValue = targetValue }
        if let targetUnit { plan.targetUnit = targetUnit }
        if let repeatRule { plan.repeatRule = repeatRule }
        plan.endDate = endDate ?? plan.endDate
        plan.updatedAt = dateProvider.now
        try await practiceRepository.updatePlan(plan)
    }

    func pausePlan(id: UUID) async throws {
        guard var plan = try await practiceRepository.fetchPlan(id: id) else {
            throw JUEError.planNotFound
        }
        guard plan.status == .active else { throw JUEError.invalidSession }
        plan.status = .paused
        plan.updatedAt = dateProvider.now
        try await practiceRepository.updatePlan(plan)
    }

    func resumePlan(id: UUID) async throws {
        guard var plan = try await practiceRepository.fetchPlan(id: id) else {
            throw JUEError.planNotFound
        }
        guard plan.status == .paused else { throw JUEError.invalidSession }
        plan.status = .active
        plan.updatedAt = dateProvider.now
        try await practiceRepository.updatePlan(plan)
    }

    func endPlan(id: UUID) async throws {
        guard var plan = try await practiceRepository.fetchPlan(id: id) else {
            throw JUEError.planNotFound
        }
        guard plan.status != .ended else { throw JUEError.invalidSession }
        plan.status = .ended
        plan.updatedAt = dateProvider.now
        try await practiceRepository.updatePlan(plan)
    }

    func fetchPlans(status: PracticePlanStatus?) async throws -> [PracticePlan] {
        try await practiceRepository.fetchPlans(status: status)
    }

    func fetchDailyProgress(
        date: Date,
        timezoneID: String
    ) async throws -> [PracticeProgress] {
        let dateStr = calendarProvider.localDateString(date, timezoneID: timezoneID)
        let plans = try await practiceRepository.fetchPlans(status: .active)

        var progressList: [PracticeProgress] = []
        for plan in plans {
            // 检查计划是否在该日期应执行
            guard isPlanApplicable(plan, on: date, timezoneID: timezoneID) else { continue }

            let progress = try await calculateProgress(for: plan, on: date, timezoneID: timezoneID)
            progressList.append(progress)
        }
        return progressList
    }

    func recalculateProgress(
        planID: UUID,
        date: Date,
        timezoneID: String
    ) async throws -> PracticeProgress {
        guard let plan = try await practiceRepository.fetchPlan(id: planID) else {
            throw JUEError.planNotFound
        }
        let progress = try await calculateProgress(for: plan, on: date, timezoneID: timezoneID)

        // 保存快照
        let now = dateProvider.now
        let completion = PracticeCompletion(
            planID: planID,
            completionDate: progress.date,
            timezoneID: timezoneID,
            actualValue: progress.actualValue,
            isCompleted: progress.isCompleted,
            note: nil,
            createdAt: now,
            updatedAt: now
        )
        try await practiceRepository.upsertCompletion(completion)
        return progress
    }

    func deletePlan(id: UUID) async throws {
        try await practiceRepository.softDeletePlan(id: id, at: dateProvider.now)
    }

    // MARK: - 私有:进度计算

    private func isPlanApplicable(_ plan: PracticePlan, on date: Date, timezoneID: String) -> Bool {
        let dateStr = calendarProvider.localDateString(date, timezoneID: timezoneID)

        // 检查开始日期
        guard dateStr >= plan.startDate else { return false }

        // 检查结束日期
        if let endDate = plan.endDate, dateStr > endDate { return false }

        // 检查重复规则
        return plan.repeatRule.shouldExecute(on: date, timezoneID: timezoneID)
    }

    private func calculateProgress(for plan: PracticePlan, on date: Date, timezoneID: String) async throws -> PracticeProgress {
        let dateStr = calendarProvider.localDateString(date, timezoneID: timezoneID)

        var actualValue = 0
        var isCompleted = false

        switch plan.type {
        case .meditation:
            // 每日静坐:计算当日有效静坐时长(秒)
            actualValue = try await calculateDailyMeditationDuration(date: date, timezoneID: timezoneID)
            let targetSeconds = plan.targetUnit == .minutes ? plan.targetValue * 60 :
                              plan.targetUnit == .hours ? plan.targetValue * 3600 :
                              plan.targetValue  // count 单位对静坐无意义,简化为秒
            isCompleted = actualValue >= targetSeconds

        case .dailyAwareness:
            // 每日觉察:判断当日是否存在觉察记录(不强制次数)
            let awarenessCount = try await countDailyAwareness(date: date, timezoneID: timezoneID)
            actualValue = awarenessCount
            isCompleted = awarenessCount > 0  // 存在即完成

        case .journal:
            // 每日日记:判断当日是否存在有效日记(内容非空)
            let hasJournal = try await checkDailyJournalExists(date: date, timezoneID: timezoneID)
            actualValue = hasJournal ? 1 : 0
            isCompleted = hasJournal

        case .combined, .custom:
            // 综合计划/自定义:V1 简化为手动完成(实际值=目标值)
            actualValue = plan.targetValue
            isCompleted = true  // 简化:默认完成;未来可扩展子项目计算
        }

        // 查询已有快照
        let existingCompletions = try await practiceRepository.fetchCompletions(
            planID: plan.id,
            from: dateStr,
            to: dateStr
        )

        return PracticeProgress(
            plan: plan,
            date: dateStr,
            actualValue: actualValue,
            isCompleted: isCompleted,
            completionRecord: existingCompletions.first
        )
    }

    private func calculateDailyMeditationDuration(date: Date, timezoneID: String) async throws -> Int {
        // 获取当日静坐场次(跨午夜按自然日分摊)
        let dayStart = calendarProvider.dayInterval(of: date, timezoneID: timezoneID)?.start ?? date
        let sessions = try await meditationRepository.fetchSessions(range: dayStart, end: dayStart.addingTimeInterval(24 * 3600))

        var totalDuration = 0
        for session in sessions {
            // 只计算已完成/提前结束的场次
            guard session.status == .completed || session.status == .endedEarly else { continue }
            totalDuration += session.actualDuration
        }

        // V1 简化:不跨午夜分摊(未来可用 DurationCalculator.splitActiveIntervalsByDay)
        return totalDuration
    }

    private func countDailyAwareness(date: Date, timezoneID: String) async throws -> Int {
        let dayStart = calendarProvider.dayInterval(of: date, timezoneID: timezoneID)?.start ?? date
        let events = try await awarenessRepository.fetchEvents(
            range: dayStart,
            end: dayStart.addingTimeInterval(24 * 3600),
            mode: nil,
            categoryID: nil,
            contextID: nil,
            returnStatus: nil,
            limit: nil,
            offset: 0
        )
        // 只计算日常觉察(排除静坐觉察)
        return events.filter { $0.mode == .daily }.count
    }

    private func checkDailyJournalExists(date: Date, timezoneID: String) async throws -> Bool {
        let dateStr = calendarProvider.localDateString(date, timezoneID: timezoneID)
        guard let journal = try await journalRepository.fetch(journalDate: dateStr) else {
            return false
        }
        // 内容非空才算完成
        return !journal.content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}
