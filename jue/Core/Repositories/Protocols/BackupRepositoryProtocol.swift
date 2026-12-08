//
//  BackupRepositoryProtocol.swift
//  jue
//
//  数据备份与恢复的数据访问契约(详细开发文档 §6.6、§12)。
//  导入在单一事务中执行,失败自动回滚(开发文档 §12.2)。
//

import Foundation

/// 备份导入模式(开发文档 §6.6)
enum BackupImportMode: Sendable {
    /// 合并:相同 UUID 视为同一记录,跳过不插入;
    /// 不自动覆盖较新的用户数据,冲突计入报告
    case merge
    /// 覆盖:先清空全部业务数据(含派生缓存)再写入。
    /// UI 层必须二次确认并先执行数据库备份
    case replace
}

/// 全量转储(13 张业务表;daily_summary 为派生缓存,可从原始数据重算,不导出)
struct AllTablesDump: Sendable {
    let profile: [UserProfileRecord]
    let awarenessEvents: [AwarenessEventRecord]
    let meditationSessions: [MeditationSessionRecord]
    let meditationPauses: [MeditationPauseRecord]
    let thoughtCategories: [ThoughtCategoryRecord]
    let awarenessContexts: [AwarenessContextRecord]
    let journals: [DailyJournalRecord]
    let practicePlans: [PracticePlanRecord]
    let practiceCompletions: [PracticeCompletionRecord]
    let quotes: [QuoteRecord]
    let quoteFavorites: [QuoteFavoriteRecord]
    let reminderSettings: [ReminderSettingRecord]
    let appSettings: [AppSettingRecord]

    /// 导入预览用行数(开发文档 §12.2)
    var rowCountSummary: [(table: String, count: Int)] {
        [
            ("user_profile", profile.count),
            ("awareness_event", awarenessEvents.count),
            ("meditation_session", meditationSessions.count),
            ("meditation_pause", meditationPauses.count),
            ("thought_category", thoughtCategories.count),
            ("awareness_context", awarenessContexts.count),
            ("daily_journal", journals.count),
            ("practice_plan", practicePlans.count),
            ("practice_completion", practiceCompletions.count),
            ("quote", quotes.count),
            ("quote_favorite", quoteFavorites.count),
            ("reminder_setting", reminderSettings.count),
            ("app_settings", appSettings.count),
        ]
    }
}

/// 导入结果报告
struct BackupImportReport: Sendable {
    struct TableCount: Sendable {
        let table: String
        let imported: Int
        let skipped: Int
    }

    var tables: [TableCount] = []

    var totalImported: Int { tables.reduce(0) { $0 + $1.imported } }
    var totalSkipped: Int { tables.reduce(0) { $0 + $1.skipped } }

    mutating func add(_ table: String, imported: Int, skipped: Int) {
        tables.append(TableCount(table: table, imported: imported, skipped: skipped))
    }
}

protocol BackupRepositoryProtocol: Sendable {

    /// 导出全部业务表数据(含软删除记录,保证恢复后状态一致)
    func dumpAll() async throws -> AllTablesDump

    /// 事务导入。merge 跳过相同 UUID;replace 先清空再写入。
    /// 任何一步失败整个事务回滚(开发文档 §12.2)
    func importAll(_ dump: AllTablesDump, mode: BackupImportMode) async throws -> BackupImportReport

    /// 一致性数据库备份(受控条件:单机应用、备份时刻无并发写入;
    /// 复制主库文件 + WAL + SHM,SQLite 打开时重组完整状态,开发文档 §12.3)
    func createDatabaseBackup(to url: URL) async throws

    /// 清除所有业务数据(个人中心"清除所有数据",PRD §3.12;UI 层负责二次确认)
    func deleteAllBusinessData() async throws
}
