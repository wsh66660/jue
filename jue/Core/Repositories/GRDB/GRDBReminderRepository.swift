//
//  GRDBReminderRepository.swift
//  jue
//
//  提醒设置数据访问 GRDB 实现(V1.1 开发文档 §5.1.4)
//  提醒配置保存在本地数据库;通知系统中的待处理通知不需要直接导出
//

import Foundation
import GRDB

struct GRDBReminderRepository: ReminderRepositoryProtocol {

    private let dbPool: DatabasePool

    init(dbPool: DatabasePool) {
        self.dbPool = dbPool
    }

    func insert(_ setting: ReminderSetting) async throws {
        try await dbPool.write { db in
            try ReminderSettingRecord(
                id: setting.id.uuidString,
                reminderType: setting.reminderType.rawValue,
                title: setting.title,
                hour: setting.hour,
                minute: setting.minute,
                weekdays: setting.weekdays.map { $0.map(String.init).joined(separator: ",") },
                isEnabled: setting.isEnabled ? 1 : 0,
                createdAt: RecordConverters.millis(setting.createdAt),
                updatedAt: RecordConverters.millis(setting.updatedAt)
            ).insert(db)
        }
    }

    func update(_ setting: ReminderSetting) async throws {
        try await dbPool.write { db in
            guard var record = try ReminderSettingRecord.fetchOne(db, key: setting.id.uuidString) else {
                throw JUEError.reminderNotFound
            }
            record.title = setting.title
            record.hour = setting.hour
            record.minute = setting.minute
            record.weekdays = setting.weekdays.map { $0.map(String.init).joined(separator: ",") }
            record.isEnabled = setting.isEnabled ? 1 : 0
            record.updatedAt = RecordConverters.millis(setting.updatedAt)
            try record.update(db)
        }
    }

    func fetch(id: UUID) async throws -> ReminderSetting? {
        try await dbPool.read { db in
            let record = try ReminderSettingRecord.fetchOne(db, key: id.uuidString)
            return try record.map { try self.toDomain($0) }
        }
    }

    func fetchAll() async throws -> [ReminderSetting] {
        try await dbPool.read { db in
            let records = try ReminderSettingRecord
                .order(Column("created_at").desc)
                .fetchAll(db)
            return try records.map { try self.toDomain($0) }
        }
    }

    func fetchEnabled() async throws -> [ReminderSetting] {
        try await dbPool.read { db in
            let records = try ReminderSettingRecord
                .filter(Column("is_enabled") == 1)
                .order(Column("created_at").desc)
                .fetchAll(db)
            return try records.map { try self.toDomain($0) }
        }
    }

    func softDelete(id: UUID, at date: Date) async throws {
        try await dbPool.write { db in
            _ = try ReminderSettingRecord.deleteOne(db, key: id.uuidString)
        }
    }

    // MARK: - Record → Domain 转换辅助

    private func toDomain(_ record: ReminderSettingRecord) throws -> ReminderSetting {
        let weekdaysArray: [Int]? = record.weekdays.flatMap { weekdaysString in
            weekdaysString.split(separator: ",").compactMap { Int($0) }
        }

        return ReminderSetting(
            id: try RecordConverters.uuid(record.id),
            reminderType: ReminderType(rawValue: record.reminderType) ?? .custom,
            title: record.title,
            hour: record.hour,
            minute: record.minute,
            weekdays: weekdaysArray,
            isEnabled: record.isEnabled == 1,
            timezoneMode: .deviceLocal,  // V1 Record 无 timezone_mode 字段,默认跟随设备
            createdAt: RecordConverters.date(record.createdAt),
            updatedAt: RecordConverters.date(record.updatedAt)
        )
    }
}
