//
//  PracticeRepositoryProtocol.swift
//  jue
//
//  修行计划数据访问契约(V1.1 开发文档 §4.1.8)
//  计划与执行记录分离:原始觉察/静坐数据是事实,计划完成记录是派生数据
//

import Foundation

protocol PracticeRepositoryProtocol: Sendable {

    /// 创建计划
    func insertPlan(_ plan: PracticePlan) async throws

    /// 更新计划
    func updatePlan(_ plan: PracticePlan) async throws

    /// 按 ID 查询计划(未删除)
    func fetchPlan(id: UUID) async throws -> PracticePlan?

    /// 查询计划列表(按状态筛选;status 为 nil 时返回全部未删除)
    func fetchPlans(status: PracticePlanStatus?) async throws -> [PracticePlan]

    /// 创建或更新执行记录(upsert;唯一索引 plan_id+completion_date 保证)
    func upsertCompletion(_ completion: PracticeCompletion) async throws

    /// 查询某计划的执行记录(日期范围 [from, to],含两端)
    func fetchCompletions(
        planID: UUID,
        from: String,
        to: String
    ) async throws -> [PracticeCompletion]

    /// 查询某日期范围的所有执行记录(用于今日进度计算)
    func fetchCompletionsInRange(
        from: String,
        to: String
    ) async throws -> [PracticeCompletion]

    /// 软删除计划
    func softDeletePlan(id: UUID, at date: Date) async throws
}
