//
//  GRDBBackupRepository.swift
//  jue
//
//  数据备份与恢复 GRDB 实现(开发文档 §6.6、§12)。
//  导入/清空在单一 write 事务中执行,失败自动回滚。
//

import Foundation
import GRDB

struct GRDBBackupRepository: BackupRepositoryProtocol {

    private let dbPool: DatabasePool
    private let databaseURL: URL

    init(dbPool: DatabasePool, databaseURL: URL) {
        self.dbPool = dbPool
        self.databaseURL = databaseURL
    }

    // MARK: - 导出

    func dumpAll() async throws -> AllTablesDump {
        try await dbPool.read { db in
            // 含软删除记录:恢复后数据状态与导出时一致
            AllTablesDump(
                profile: try UserProfileRecord.fetchAll(db),
                awarenessEvents: try AwarenessEventRecord.fetchAll(db),
                meditationSessions: try MeditationSessionRecord.fetchAll(db),
                meditationPauses: try MeditationPauseRecord.fetchAll(db),
                thoughtCategories: try ThoughtCategoryRecord.fetchAll(db),
                awarenessContexts: try AwarenessContextRecord.fetchAll(db),
                journals: try DailyJournalRecord.fetchAll(db),
                practicePlans: try PracticePlanRecord.fetchAll(db),
                practiceCompletions: try PracticeCompletionRecord.fetchAll(db),
                quotes: try QuoteRecord.fetchAll(db),
                quoteFavorites: try QuoteFavoriteRecord.fetchAll(db),
                reminderSettings: try ReminderSettingRecord.fetchAll(db),
                appSettings: try AppSettingRecord.fetchAll(db)
            )
        }
    }

    // MARK: - 导入

    func importAll(_ dump: AllTablesDump, mode: BackupImportMode) async throws -> BackupImportReport {
        try await dbPool.write { db in
            var report = BackupImportReport()

            if mode == .replace {
                // 覆盖模式:先清空全部业务数据(含派生缓存 daily_summary)
                try Self.clearAllBusinessData(db)
            }

            // 导入顺序:父表在前、子表在后,满足外键依赖方向
            try Self.add(&report, db, dump.profile, keyPath: \.id, table: "user_profile")
            try Self.add(&report, db, dump.thoughtCategories, keyPath: \.id, table: "thought_category")
            try Self.add(&report, db, dump.awarenessContexts, keyPath: \.id, table: "awareness_context")
            try Self.add(&report, db, dump.meditationSessions, keyPath: \.id, table: "meditation_session")
            try Self.add(&report, db, dump.meditationPauses, keyPath: \.id, table: "meditation_pause")
            try Self.add(&report, db, dump.awarenessEvents, keyPath: \.id, table: "awareness_event")
            try Self.add(&report, db, dump.journals, keyPath: \.id, table: "daily_journal")
            try Self.add(&report, db, dump.practicePlans, keyPath: \.id, table: "practice_plan")
            try Self.add(&report, db, dump.practiceCompletions, keyPath: \.id, table: "practice_completion")
            try Self.add(&report, db, dump.quotes, keyPath: \.id, table: "quote")
            try Self.add(&report, db, dump.quoteFavorites, keyPath: \.id, table: "quote_favorite")
            try Self.add(&report, db, dump.reminderSettings, keyPath: \.id, table: "reminder_setting")
            try Self.add(&report, db, dump.appSettings, keyPath: \.key, table: "app_settings")

            return report
        }
    }

    /// 泛型导入:相同主键已存在则跳过(merge 语义,不覆盖较新的用户数据,开发文档 §6.6)
    private static func add<T>(
        _ report: inout BackupImportReport,
        _ db: Database,
        _ records: [T],
        keyPath: WritableKeyPath<T, String>,
        table: String
    ) throws where T: PersistableRecord & FetchableRecord & Codable {
        var imported = 0
        var skipped = 0
        for record in records {
            let key = record[keyPath: keyPath]
            if try T.fetchOne(db, key: key) != nil {
                skipped += 1
                continue
            }
            try record.insert(db)
            imported += 1
        }
        report.add(table, imported: imported, skipped: skipped)
    }

    /// 清空全部业务表。子表在前、父表在后,满足外键 RESTRICT(开发文档 §3.4)
    private static func clearAllBusinessData(_ db: Database) throws {
        try db.execute(sql: "DELETE FROM awareness_event")
        try db.execute(sql: "DELETE FROM meditation_pause")
        try db.execute(sql: "DELETE FROM meditation_session")
        try db.execute(sql: "DELETE FROM practice_completion")
        try db.execute(sql: "DELETE FROM practice_plan")
        try db.execute(sql: "DELETE FROM quote_favorite")
        try db.execute(sql: "DELETE FROM quote")
        try db.execute(sql: "DELETE FROM daily_journal")
        try db.execute(sql: "DELETE FROM daily_summary")
        try db.execute(sql: "DELETE FROM reminder_setting")
        try db.execute(sql: "DELETE FROM app_settings")
        try db.execute(sql: "DELETE FROM thought_category")
        try db.execute(sql: "DELETE FROM awareness_context")
        try db.execute(sql: "DELETE FROM user_profile")
    }

    // MARK: - 数据库备份与清除

    func createDatabaseBackup(to url: URL) async throws {
        // 受控条件下的一致性备份(开发文档 §12.3):
        // 单机本地应用,备份时刻无并发写入;复制主库 + WAL + SHM 三件套,
        // SQLite 打开时依据 WAL 重组完整状态。
        // (不使用 VACUUM INTO:GRDB 的 read/write 均包裹事务,SQLite 禁止事务内 VACUUM)
        let fm = FileManager.default
        guard fm.fileExists(atPath: databaseURL.path) else {
            throw JUEError.databaseError(underlying: "database file not found")
        }
        if fm.fileExists(atPath: url.path) {
            try fm.removeItem(at: url)
        }
        try fm.copyItem(at: databaseURL, to: url)
        try? fm.setAttributes(
            [.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication],
            ofItemAtPath: url.path
        )
        for suffix in ["-wal", "-shm"] {
            let sidecar = URL(fileURLWithPath: databaseURL.path + suffix)
            guard fm.fileExists(atPath: sidecar.path) else { continue }
            let destination = URL(fileURLWithPath: url.path + suffix)
            if fm.fileExists(atPath: destination.path) {
                try fm.removeItem(at: destination)
            }
            try fm.copyItem(at: sidecar, to: destination)
            try? fm.setAttributes(
                [.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication],
                ofItemAtPath: destination.path
            )
        }
    }

    func deleteAllBusinessData() async throws {
        try await dbPool.write { db in
            try Self.clearAllBusinessData(db)
            // 回到「新装」状态:重建默认分类与场景
            // (迁移只执行一次,不会自动重播种;PRD §3.12 清除所有数据)
            try DatabaseMigrations.seedDefaultTaxonomy(db)
        }
    }
}
