//
//  AppContainer.swift
//  jue
//
//  统一管理 Service 与 Repository 实例(详细开发文档 §9.1)。
//  所有 ViewModel 从 AppContainer 获取依赖;
//  页面不允许自行创建 DatabaseManager(开发文档 §9.1)。
//

import Foundation
import GRDB

final class AppContainer {

    let database: DatabaseManager

    let awarenessService: any AwarenessServiceProtocol
    let meditationService: any MeditationServiceProtocol
    let statisticsService: any StatisticsServiceProtocol
    let journalService: any JournalServiceProtocol
    let practiceService: any PracticeServiceProtocol
    let quoteService: any QuoteServiceProtocol
    let reminderService: any ReminderServiceProtocol
    let backupService: any BackupServiceProtocol

    /// 应用锁服务(V1.1 第三阶段:Face ID 隐私锁)
    let appLockService: AppLockService

    /// 正式环境:Application Support/JUE/jue.sqlite
    convenience init() throws {
        try self.init(databaseURL: try DatabaseManager.defaultURL())
    }

    /// 可注入数据库路径(测试/预览使用临时库,开发文档 §14.3)
    init(databaseURL: URL) throws {
        let database = try DatabaseManager(databaseURL: databaseURL)
        self.database = database

        let dateProvider = SystemDateProvider()
        let dbPool = database.dbPool

        // GRDB Repositories(SQL 与事务边界封装于此)
        let awarenessRepository = GRDBAwarenessRepository(dbPool: dbPool, dateProvider: dateProvider)
        let meditationRepository = GRDBMeditationRepository(dbPool: dbPool, dateProvider: dateProvider)
        let statisticsRepository = GRDBStatisticsRepository(dbPool: dbPool)
        let journalRepository = GRDBJournalRepository(dbPool: dbPool, dateProvider: dateProvider)
        let practiceRepository = GRDBPracticeRepository(dbPool: dbPool)
        let quoteRepository = GRDBQuoteRepository(dbPool: dbPool)
        let backupRepository = GRDBBackupRepository(dbPool: dbPool, databaseURL: databaseURL)

        // Services(统一业务入口,开发文档 §20.2)
        self.awarenessService = AwarenessService(
            awarenessRepository: awarenessRepository,
            meditationRepository: meditationRepository,
            dateProvider: dateProvider
        )
        self.meditationService = MeditationService(
            meditationRepository: meditationRepository,
            awarenessRepository: awarenessRepository,
            dateProvider: dateProvider
        )
        self.statisticsService = StatisticsService(
            statisticsRepository: statisticsRepository,
            meditationRepository: meditationRepository,
            awarenessRepository: awarenessRepository,
            dateProvider: dateProvider
        )
        self.journalService = JournalService(
            journalRepository: journalRepository,
            dateProvider: dateProvider
        )
        self.practiceService = PracticeService(
            practiceRepository: practiceRepository,
            awarenessRepository: awarenessRepository,
            meditationRepository: meditationRepository,
            journalRepository: journalRepository,
            dateProvider: dateProvider
        )
        self.quoteService = QuoteService(
            quoteRepository: quoteRepository
        )
        let reminderRepository = GRDBReminderRepository(dbPool: dbPool)
        self.reminderService = ReminderService(
            reminderRepository: reminderRepository,
            dateProvider: dateProvider
        )
        self.appLockService = AppLockService(
            biometricService: LABiometricAuthenticationService(),
            dateProvider: dateProvider
        )
        self.backupService = BackupService(
            backupRepository: backupRepository,
            dateProvider: dateProvider
        )

        // 确保本地用户资料存在(首次使用不强制注册,PRD §7.1)
        try Self.ensureDefaultProfile(dbPool: dbPool, dateProvider: dateProvider)
    }

    /// 幂等确保默认 user_profile 记录存在
    private static func ensureDefaultProfile(dbPool: DatabasePool, dateProvider: any DateProvider) throws {
        try dbPool.write { db in
            guard try UserProfileRecord.fetchCount(db) == 0 else { return }
            let now = RecordConverters.millis(dateProvider.now)
            try UserProfileRecord(
                id: UUID().uuidString,
                nickname: "修行者",
                avatarPath: nil,
                timezoneID: TimeZone.current.identifier,
                createdAt: now,
                updatedAt: now
            ).insert(db)
        }
    }
}
