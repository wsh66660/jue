//
//  BackupService.swift
//  jue
//
//  数据备份与恢复服务(详细开发文档 §6.6、§12,PRD §3.12)。
//  所有数据导入导出必须经过本服务(开发文档 §20.2)。
//
//  导入流程(开发文档 §12.2):
//  选择文件 → 读取 → JSON 格式检查 → schema_version 检查 → 导入预览 →
//  选择合并/覆盖 → 自动备份当前数据库 → 事务导入 → 结果报告。
//
//  数据关联合完整性由导入事务保证:外键/约束违反时整体回滚,
//  原有数据不会被破坏(开发文档 §13.5 验收)。
//

import Foundation
import CryptoKit

/// 版本化备份文件结构(开发文档 §12.1)。
/// 所有表数组均为可选:缺失的表视为空,兼容未来版本文件结构
struct JUEBackupFile: Codable, Sendable {

    static let appIdentifier = "JUE"
    static var currentSchemaVersion: Int { DatabaseMigrations.schemaVersion }

    var app: String
    var schemaVersion: Int
    var exportTime: Date

    var profile: [UserProfileRecord]?
    var awarenessEvents: [AwarenessEventRecord]?
    var meditationSessions: [MeditationSessionRecord]?
    var meditationPauses: [MeditationPauseRecord]?
    var thoughtCategories: [ThoughtCategoryRecord]?
    var awarenessContexts: [AwarenessContextRecord]?
    var journals: [DailyJournalRecord]?
    var practicePlans: [PracticePlanRecord]?
    var practiceCompletions: [PracticeCompletionRecord]?
    var quotes: [QuoteRecord]?
    var quoteFavorites: [QuoteFavoriteRecord]?
    var reminderSettings: [ReminderSettingRecord]?
    var appSettings: [AppSettingRecord]?
    /// SHA-256 完整性校验和(规范序列化比对,优化文档 5.4)
    var checksum: String?

    enum CodingKeys: String, CodingKey {
        case app
        case schemaVersion = "schema_version"
        case exportTime = "export_time"
        case profile
        case awarenessEvents = "awareness_events"
        case meditationSessions = "meditation_sessions"
        case meditationPauses = "meditation_pauses"
        case thoughtCategories = "thought_categories"
        case awarenessContexts = "awareness_contexts"
        case journals
        case practicePlans = "practice_plans"
        case practiceCompletions = "practice_completions"
        case quotes
        case quoteFavorites = "quote_favorites"
        case reminderSettings = "reminder_settings"
        case appSettings = "app_settings"
        case checksum
    }

    init(
        app: String,
        schemaVersion: Int,
        exportTime: Date,
        profile: [UserProfileRecord]? = nil,
        awarenessEvents: [AwarenessEventRecord]? = nil,
        meditationSessions: [MeditationSessionRecord]? = nil,
        meditationPauses: [MeditationPauseRecord]? = nil,
        thoughtCategories: [ThoughtCategoryRecord]? = nil,
        awarenessContexts: [AwarenessContextRecord]? = nil,
        journals: [DailyJournalRecord]? = nil,
        practicePlans: [PracticePlanRecord]? = nil,
        practiceCompletions: [PracticeCompletionRecord]? = nil,
        quotes: [QuoteRecord]? = nil,
        quoteFavorites: [QuoteFavoriteRecord]? = nil,
        reminderSettings: [ReminderSettingRecord]? = nil,
        appSettings: [AppSettingRecord]? = nil,
        checksum: String? = nil
    ) {
        self.app = app
        self.schemaVersion = schemaVersion
        self.exportTime = exportTime
        self.profile = profile
        self.awarenessEvents = awarenessEvents
        self.meditationSessions = meditationSessions
        self.meditationPauses = meditationPauses
        self.thoughtCategories = thoughtCategories
        self.awarenessContexts = awarenessContexts
        self.journals = journals
        self.practicePlans = practicePlans
        self.practiceCompletions = practiceCompletions
        self.quotes = quotes
        self.quoteFavorites = quoteFavorites
        self.reminderSettings = reminderSettings
        self.appSettings = appSettings
        self.checksum = checksum
    }

    var toDump: AllTablesDump {
        AllTablesDump(
            profile: profile ?? [],
            awarenessEvents: awarenessEvents ?? [],
            meditationSessions: meditationSessions ?? [],
            meditationPauses: meditationPauses ?? [],
            thoughtCategories: thoughtCategories ?? [],
            awarenessContexts: awarenessContexts ?? [],
            journals: journals ?? [],
            practicePlans: practicePlans ?? [],
            practiceCompletions: practiceCompletions ?? [],
            quotes: quotes ?? [],
            quoteFavorites: quoteFavorites ?? [],
            reminderSettings: reminderSettings ?? [],
            appSettings: appSettings ?? []
        )
    }
}

/// 备份文件校验结果(导入预览,开发文档 §12.2)
struct BackupValidationResult: Sendable {
    let isValid: Bool
    let schemaVersion: Int
    let exportTime: Date
    let preview: [(table: String, count: Int)]
}

/// 备份导入结果报告(开发文档 §6.6:冲突记录生成报告)
struct BackupImportResult: Sendable {
    let mode: BackupImportMode
    let totalImported: Int
    /// merge 模式下因 UUID 已存在而跳过的记录数
    let totalSkipped: Int
    let perTable: [(table: String, imported: Int, skipped: Int)]
    /// 导入前自动创建的数据库备份路径
    let databaseBackupURL: URL
}

protocol BackupServiceProtocol: Sendable {

    /// 导出全部数据为版本化 JSON 文件,返回文件 URL。
    /// UI 层负责让用户主动选择保存位置(开发文档 §12.3)
    func exportAll() async throws -> URL

    /// 校验备份文件(JSON 格式/app 标识/schema_version),返回导入预览
    func validateBackup(fileURL: URL) async throws -> BackupValidationResult

    /// 导入备份文件。导入前自动备份当前数据库;
    /// merge 跳过相同 UUID,replace 先清空再写入(UI 层负责二次确认)
    func importBackup(fileURL: URL, mode: BackupImportMode) async throws -> BackupImportResult

    /// 创建一致性数据库备份(Application Support/JUE/backups/)
    func createDatabaseBackup() async throws -> URL

    /// 清除所有业务数据并回到新装状态(重建默认分类/场景;UI 层负责二次确认)
    func deleteAllData() async throws
}

final class BackupService: BackupServiceProtocol {

    private let backupRepository: any BackupRepositoryProtocol
    private let dateProvider: any DateProvider

    init(
        backupRepository: any BackupRepositoryProtocol,
        dateProvider: any DateProvider = SystemDateProvider()
    ) {
        self.backupRepository = backupRepository
        self.dateProvider = dateProvider
    }

    // MARK: - 导出

    func exportAll() async throws -> URL {
        let dump = try await backupRepository.dumpAll()
        var file = JUEBackupFile(
            app: JUEBackupFile.appIdentifier,
            schemaVersion: DatabaseMigrations.schemaVersion,
            exportTime: dateProvider.now,
            profile: dump.profile,
            awarenessEvents: dump.awarenessEvents,
            meditationSessions: dump.meditationSessions,
            meditationPauses: dump.meditationPauses,
            thoughtCategories: dump.thoughtCategories,
            awarenessContexts: dump.awarenessContexts,
            journals: dump.journals,
            practicePlans: dump.practicePlans,
            practiceCompletions: dump.practiceCompletions,
            quotes: dump.quotes,
            quoteFavorites: dump.quoteFavorites,
            reminderSettings: dump.reminderSettings,
            appSettings: dump.appSettings
        )
        // 完整性校验和(优化文档 5.4:导出时写入 SHA-256)
        do {
            file.checksum = try canonicalChecksum(file)
        } catch {
            throw JUEError.databaseError(underlying: "checksum failed: \(error.localizedDescription)")
        }

        let data: Data
        do {
            data = try JSONEncoderFactory.makeBackupEncoder().encode(file)
        } catch {
            throw JUEError.databaseError(underlying: "backup encode failed: \(error.localizedDescription)")
        }

        let url = Self.exportDirectory().appendingPathComponent(Self.exportFileName(dateProvider.now))
        do {
            try data.write(to: url, options: .completeFileProtectionUntilFirstUserAuthentication)
        } catch {
            throw JUEError.databaseError(underlying: "backup write failed: \(error.localizedDescription)")
        }
        return url
    }

    // MARK: - 校验与导入

    func validateBackup(fileURL: URL) async throws -> BackupValidationResult {
        let file = try readBackupFile(fileURL)
        try checkSchemaVersion(file.schemaVersion)
        return BackupValidationResult(
            isValid: true,
            schemaVersion: file.schemaVersion,
            exportTime: file.exportTime,
            preview: file.toDump.rowCountSummary
        )
    }

    func importBackup(fileURL: URL, mode: BackupImportMode) async throws -> BackupImportResult {
        let file = try readBackupFile(fileURL)
        try checkSchemaVersion(file.schemaVersion)

        // 导入前自动备份当前数据库(开发文档 §6.6、§12.2)
        let databaseBackupURL = try await createDatabaseBackup()

        // 事务导入:任何一步失败整体回滚,原有数据不被破坏
        let report = try await backupRepository.importAll(file.toDump, mode: mode)

        return BackupImportResult(
            mode: mode,
            totalImported: report.totalImported,
            totalSkipped: report.totalSkipped,
            perTable: report.tables.map { ($0.table, $0.imported, $0.skipped) },
            databaseBackupURL: databaseBackupURL
        )
    }

    // MARK: - 数据库备份与清除

    func createDatabaseBackup() async throws -> URL {
        let url = Self.backupDirectory().appendingPathComponent(Self.backupFileName(dateProvider.now))
        try await backupRepository.createDatabaseBackup(to: url)
        return url
    }

    func deleteAllData() async throws {
        // 清除后回到新装状态:Repository 在同一事务中重建默认分类/场景
        try await backupRepository.deleteAllBusinessData()
    }

    // MARK: - 私有

    private func readBackupFile(_ url: URL) throws -> JUEBackupFile {
        // 文件大小门槛(优化文档 5.4:防止超大文件内存峰值)
        if let attrs = try? FileManager.default.attributesOfItem(atPath: url.path),
           let size = attrs[.size] as? Int,
           size > Self.maxImportBytes {
            throw JUEError.backupInvalid
        }
        let data: Data
        do {
            data = try Data(contentsOf: url)
        } catch {
            throw JUEError.backupInvalid
        }
        let file: JUEBackupFile
        do {
            file = try JSONEncoderFactory.makeBackupDecoder().decode(JUEBackupFile.self, from: data)
        } catch {
            throw JUEError.backupInvalid
        }
        guard file.app == JUEBackupFile.appIdentifier else {
            throw JUEError.backupInvalid
        }
        // 完整性校验和比对(优化文档 5.4:防截断/篡改;旧格式无校验和的文件拒绝导入)
        guard let provided = file.checksum, !provided.isEmpty else {
            throw JUEError.backupInvalid
        }
        guard try canonicalChecksum(file) == provided else {
            throw JUEError.backupInvalid
        }
        return file
    }

    private static let maxImportBytes = 50 * 1024 * 1024

    /// 规范序列化校验和:对 checksum 置空占位、sortedKeys 的 JSON 字节做 SHA-256。
    /// 与原文件排版无关,导入端可确定性重算(优化文档 5.4)。
    private func canonicalChecksum(_ file: JUEBackupFile) throws -> String {
        var canonical = file
        canonical.checksum = ""
        var encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.sortedKeys]
        let data = try encoder.encode(canonical)
        return SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }

    private func checkSchemaVersion(_ version: Int) throws {
        // 高于当前程序支持的版本 → 拒绝导入(开发文档 §12.2 第 1 步)
        guard version <= DatabaseMigrations.schemaVersion else {
            throw JUEError.backupVersionUnsupported(version: version)
        }
    }

    private static func timestamp(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        return formatter.string(from: date)
    }

    private static func exportFileName(_ date: Date) -> String {
        "JUE-backup-\(timestamp(date)).json"
    }

    private static func backupFileName(_ date: Date) -> String {
        "jue-database-\(timestamp(date)).sqlite"
    }

    /// 导出暂存目录(UI 层立即通过分享面板/文件选择器转存到用户位置)
    private static func exportDirectory() -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("JUE-exports", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    /// 数据库备份目录:Application Support/JUE/backups/
    private static func backupDirectory() -> URL {
        guard let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else {
            return FileManager.default.temporaryDirectory
                .appendingPathComponent("JUE-backups", isDirectory: true)
        }
        let dir = base.appendingPathComponent("JUE/backups", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }
}
