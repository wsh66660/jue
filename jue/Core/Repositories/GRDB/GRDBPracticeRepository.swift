//
//  GRDBPracticeRepository.swift
//  jue
//
//  修行计划数据访问 GRDB 实现(V1.1 开发文档 §4.1.8)
//  计划与执行记录分离;upsertCompletion 使用唯一索引 plan_id+completion_date
//

import Foundation
import GRDB

struct GRDBPracticeRepository: PracticeRepositoryProtocol {

    private let dbPool: DatabasePool

    init(dbPool: DatabasePool) {
        self.dbPool = dbPool
    }

    func insertPlan(_ plan: PracticePlan) async throws {
        try await dbPool.write { db in
            try PracticePlanRecord(
                id: plan.id.uuidString,
                name: plan.name,
                description: plan.description,
                planType: plan.type.rawValue,
                targetValue: plan.targetValue,
                targetUnit: plan.targetUnit.rawValue,
                repeatRule: (try? JSONEncoder().encodeString(plan.repeatRule)) ?? "{}",
                startDate: plan.startDate,
                endDate: plan.endDate,
                isEnabled: (plan.status == .active) ? 1 : 0,
                createdAt: RecordConverters.millis(plan.createdAt),
                updatedAt: RecordConverters.millis(plan.updatedAt),
                deletedAt: plan.deletedAt.map { RecordConverters.millis($0) }
            ).insert(db)
        }
    }

    func updatePlan(_ plan: PracticePlan) async throws {
        try await dbPool.write { db in
            guard var record = try PracticePlanRecord.fetchOne(db, key: plan.id.uuidString) else {
                throw JUEError.planNotFound
            }
            guard record.deletedAt == nil else { throw JUEError.planNotFound }
            record.name = plan.name
            record.description = plan.description
            record.planType = plan.type.rawValue
            record.targetValue = plan.targetValue
            record.targetUnit = plan.targetUnit.rawValue
            record.repeatRule = (try? JSONEncoder().encodeString(plan.repeatRule)) ?? "{}"
            record.startDate = plan.startDate
            record.endDate = plan.endDate
            record.isEnabled = (plan.status == .active) ? 1 : 0
            record.updatedAt = RecordConverters.millis(plan.updatedAt)
            try record.update(db)
        }
    }

    func fetchPlan(id: UUID) async throws -> PracticePlan? {
        try await dbPool.read { db in
            let record = try PracticePlanRecord
                .filter(Column("id") == id.uuidString)
                .filter(Column("deleted_at") == nil)
                .fetchOne(db)
            return try record.map { try self.toDomain($0) }
        }
    }

    func fetchPlans(status: PracticePlanStatus?) async throws -> [PracticePlan] {
        try await dbPool.read { db in
            var query = PracticePlanRecord
                .filter(Column("deleted_at") == nil)

            if let status {
                let isEnabled = (status == .active) ? 1 : 0
                query = query.filter(Column("is_enabled") == isEnabled)
            }

            query = query.order(Column("created_at").desc)
            let records = try query.fetchAll(db)
            return try records.map { try self.toDomain($0) }
        }
    }

    func upsertCompletion(_ completion: PracticeCompletion) async throws {
        try await dbPool.write { db in
            // 查询是否已存在(唯一索引 plan_id+completion_date)
            let existing = try PracticeCompletionRecord
                .filter(Column("plan_id") == completion.planID.uuidString)
                .filter(Column("completion_date") == completion.completionDate)
                .fetchOne(db)

            if let existingRecord = existing {
                // 更新
                var updated = existingRecord
                updated.actualValue = completion.actualValue
                updated.isCompleted = completion.isCompleted ? 1 : 0
                updated.note = completion.note
                updated.updatedAt = RecordConverters.millis(completion.updatedAt)
                try updated.update(db)
            } else {
                // 插入
                try PracticeCompletionRecord(
                    id: completion.id.uuidString,
                    planID: completion.planID.uuidString,
                    completionDate: completion.completionDate,
                    actualValue: completion.actualValue,
                    isCompleted: completion.isCompleted ? 1 : 0,
                    note: completion.note,
                    createdAt: RecordConverters.millis(completion.createdAt),
                    updatedAt: RecordConverters.millis(completion.updatedAt)
                ).insert(db)
            }
        }
    }

    func fetchCompletions(
        planID: UUID,
        from: String,
        to: String
    ) async throws -> [PracticeCompletion] {
        try await dbPool.read { db in
            let records = try PracticeCompletionRecord
                .filter(Column("plan_id") == planID.uuidString)
                .filter(Column("completion_date") >= from)
                .filter(Column("completion_date") <= to)
                .order(Column("completion_date").desc)
                .fetchAll(db)
            return try records.map { self.toDomain($0) }
        }
    }

    func fetchCompletionsInRange(
        from: String,
        to: String
    ) async throws -> [PracticeCompletion] {
        try await dbPool.read { db in
            let records = try PracticeCompletionRecord
                .filter(Column("completion_date") >= from)
                .filter(Column("completion_date") <= to)
                .order(Column("completion_date").desc)
                .fetchAll(db)
            return try records.map { self.toDomain($0) }
        }
    }

    func softDeletePlan(id: UUID, at date: Date) async throws {
        try await dbPool.write { db in
            guard var record = try PracticePlanRecord.fetchOne(db, key: id.uuidString) else {
                throw JUEError.planNotFound
            }
            guard record.deletedAt == nil else { return }
            let now = RecordConverters.millis(date)
            record.deletedAt = now
            record.updatedAt = now
            try record.update(db)
        }
    }

    // MARK: - Record → Domain 转换辅助

    private func toDomain(_ record: PracticePlanRecord) throws -> PracticePlan {
        let decoder = JSONDecoder()
        let repeatRuleData = record.repeatRule.data(using: .utf8) ?? Data()
        let repeatRuleObj = (try? decoder.decode(RepeatRule.self, from: repeatRuleData)) ?? RepeatRule(type: .daily)

        return PracticePlan(
            id: try RecordConverters.uuid(record.id),
            name: record.name,
            description: record.description,
            type: PracticePlanType(rawValue: record.planType) ?? .custom,
            targetValue: record.targetValue,
            targetUnit: PracticeTargetUnit(rawValue: record.targetUnit) ?? .count,
            repeatRule: repeatRuleObj,
            startDate: record.startDate,
            endDate: record.endDate,
            status: record.isEnabled == 1 ? .active : .paused,  // V1 简化:isEnabled 1=active, 0=paused
            createdAt: RecordConverters.date(record.createdAt),
            updatedAt: RecordConverters.date(record.updatedAt),
            deletedAt: record.deletedAt.map { RecordConverters.date($0) }
        )
    }

    private func toDomain(_ record: PracticeCompletionRecord) -> PracticeCompletion {
        PracticeCompletion(
            id: (try? RecordConverters.uuid(record.id)) ?? UUID(),
            planID: (try? RecordConverters.uuid(record.planID)) ?? UUID(),
            completionDate: record.completionDate,
            timezoneID: nil,  // V1 Record 无 timezone_id 字段
            actualValue: record.actualValue,
            isCompleted: record.isCompleted == 1,
            note: record.note,
            createdAt: RecordConverters.date(record.createdAt),
            updatedAt: RecordConverters.date(record.updatedAt),
            deletedAt: nil  // V1 Record 无 deleted_at 字段
        )
    }
}

// MARK: - JSON 编码辅助

extension JSONEncoder {
    func encodeString<T: Encodable>(_ value: T) throws -> String {
        let data = try self.encode(value)
        return String(data: data, encoding: .utf8) ?? ""
    }
}
