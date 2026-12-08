//
//  DatabaseMigrator.swift
//  jue
//
//  数据库迁移与版本管理(详细开发文档 §3、§4)。
//  规则:
//  1. 已发布的迁移不能修改;结构变化必须创建新迁移。
//  2. 迁移在事务中执行(GRDB 保证),失败终止启动流程。
//  3. DDL 与开发文档 §3 的建表语句保持一致。
//  4. GRDB 自行维护迁移元数据,不另建重复的迁移表(开发文档 §3.2)。
//

import Foundation
import GRDB

/// 数据库迁移(命名避开 GRDB 的 DatabaseMigrator,防止模块内名称遮蔽)
enum DatabaseMigrations {

    /// 当前 schema 版本(BackupService 导出/校验使用,开发文档 §12.1)
    static let schemaVersion = 1

    static func migrate(_ dbPool: DatabasePool) throws {
        var migrator = DatabaseMigrator()

        migrator.registerMigration("v1_initial") { db in
            try createUserProfileTable(db)
            try createMeditationTables(db)
            try createTaxonomyTables(db)
            try createAwarenessEventTable(db)
            try createJournalTable(db)
            try createPracticeTables(db)
            try createQuoteTables(db)
            try createReminderTable(db)
            try createAppSettingsTable(db)
            try createDailySummaryTable(db)
            try seedDefaultTaxonomy(db)
        }

        // v2:数据库级「单一活动静坐场次」保护(优化文档 5.1;已发布迁移不修改,新增迁移)。
        // 表达式唯一索引:活动行(running/paused 且未删除)取值 1,多行即唯一冲突;
        // 非活动行取 NULL,不参与唯一性。
        migrator.registerMigration("v2_one_active_session") { db in
            try db.execute(sql: """
            CREATE UNIQUE INDEX idx_one_active_meditation_session
            ON meditation_session((CASE WHEN session_status IN (0, 1) AND deleted_at IS NULL THEN 1 END));
            """)
        }

        try migrator.migrate(dbPool)
    }

    // MARK: - 建表(DDL 对齐开发文档 §3.3 ~ §3.16)

    private static func createUserProfileTable(_ db: Database) throws {
        try db.execute(sql: """
        CREATE TABLE user_profile (
            id TEXT PRIMARY KEY,
            nickname TEXT NOT NULL DEFAULT '修行者',
            avatar_path TEXT,
            timezone_id TEXT NOT NULL DEFAULT 'Asia/Shanghai',
            created_at INTEGER NOT NULL,
            updated_at INTEGER NOT NULL
        );
        """)
    }

    private static func createMeditationTables(_ db: Database) throws {
        try db.execute(sql: """
        CREATE TABLE meditation_session (
            id TEXT PRIMARY KEY,
            start_time INTEGER NOT NULL,
            end_time INTEGER,
            target_duration INTEGER NOT NULL DEFAULT 900,
            actual_duration INTEGER NOT NULL DEFAULT 0,
            session_status INTEGER NOT NULL DEFAULT 0,
            session_type INTEGER NOT NULL DEFAULT 1,
            self_rating INTEGER,
            note TEXT,
            last_checkpoint_at INTEGER,
            created_at INTEGER NOT NULL,
            updated_at INTEGER NOT NULL,
            deleted_at INTEGER,
            CHECK (target_duration > 0),
            CHECK (actual_duration >= 0),
            CHECK (session_status BETWEEN 0 AND 4),
            CHECK (session_type BETWEEN 1 AND 5),
            CHECK (self_rating IS NULL OR self_rating BETWEEN 1 AND 5),
            CHECK (end_time IS NULL OR end_time >= start_time)
        );
        """)
        try db.execute(sql: """
        CREATE INDEX idx_meditation_session_start
        ON meditation_session(start_time)
        WHERE deleted_at IS NULL;
        """)
        try db.execute(sql: """
        CREATE INDEX idx_meditation_session_status
        ON meditation_session(session_status)
        WHERE deleted_at IS NULL;
        """)

        try db.execute(sql: """
        CREATE TABLE meditation_pause (
            id TEXT PRIMARY KEY,
            session_id TEXT NOT NULL,
            pause_time INTEGER NOT NULL,
            resume_time INTEGER,
            created_at INTEGER NOT NULL,
            CHECK (resume_time IS NULL OR resume_time >= pause_time),
            FOREIGN KEY (session_id)
                REFERENCES meditation_session(id)
                ON DELETE RESTRICT
        );
        """)
        try db.execute(sql: "CREATE INDEX idx_meditation_pause_session ON meditation_pause(session_id);")
        try db.execute(sql: "CREATE INDEX idx_meditation_pause_time ON meditation_pause(pause_time);")
        // 同一场次最多允许存在一条尚未恢复的暂停记录
        try db.execute(sql: """
        CREATE UNIQUE INDEX idx_meditation_pause_open
        ON meditation_pause(session_id)
        WHERE resume_time IS NULL;
        """)
    }

    private static func createTaxonomyTables(_ db: Database) throws {
        try db.execute(sql: """
        CREATE TABLE thought_category (
            id TEXT PRIMARY KEY,
            name TEXT NOT NULL,
            icon TEXT,
            sort_order INTEGER NOT NULL DEFAULT 0,
            is_default INTEGER NOT NULL DEFAULT 0,
            is_enabled INTEGER NOT NULL DEFAULT 1,
            created_at INTEGER NOT NULL,
            updated_at INTEGER NOT NULL,
            deleted_at INTEGER,
            CHECK (is_default IN (0, 1)),
            CHECK (is_enabled IN (0, 1))
        );
        """)
        try db.execute(sql: """
        CREATE TABLE awareness_context (
            id TEXT PRIMARY KEY,
            name TEXT NOT NULL,
            sort_order INTEGER NOT NULL DEFAULT 0,
            is_default INTEGER NOT NULL DEFAULT 0,
            is_enabled INTEGER NOT NULL DEFAULT 1,
            created_at INTEGER NOT NULL,
            updated_at INTEGER NOT NULL,
            deleted_at INTEGER,
            CHECK (is_default IN (0, 1)),
            CHECK (is_enabled IN (0, 1))
        );
        """)
    }

    private static func createAwarenessEventTable(_ db: Database) throws {
        // 整个应用最重要的数据表(开发文档 §3.4)
        try db.execute(sql: """
        CREATE TABLE awareness_event (
            id TEXT PRIMARY KEY,
            session_id TEXT,
            mode INTEGER NOT NULL,
            event_time INTEGER NOT NULL,
            category_id TEXT,
            context_id TEXT,
            delay_level INTEGER NOT NULL DEFAULT 0,
            return_status INTEGER NOT NULL DEFAULT 0,
            return_time INTEGER,
            note TEXT,
            created_at INTEGER NOT NULL,
            updated_at INTEGER NOT NULL,
            deleted_at INTEGER,
            CHECK (mode IN (1, 2)),
            CHECK (
                (mode = 1 AND session_id IS NOT NULL)
                OR
                (mode = 2 AND session_id IS NULL)
            ),
            CHECK (delay_level BETWEEN 0 AND 3),
            CHECK (return_status IN (0, 1, 2)),
            CHECK (
                (return_status = 1 AND return_time IS NOT NULL)
                OR
                (return_status != 1 AND return_time IS NULL)
            ),
            FOREIGN KEY (session_id)
                REFERENCES meditation_session(id)
                ON DELETE RESTRICT,
            FOREIGN KEY (category_id)
                REFERENCES thought_category(id)
                ON DELETE RESTRICT,
            FOREIGN KEY (context_id)
                REFERENCES awareness_context(id)
                ON DELETE RESTRICT
        );
        """)
        try db.execute(sql: """
        CREATE INDEX idx_awareness_event_time
        ON awareness_event(event_time)
        WHERE deleted_at IS NULL;
        """)
        try db.execute(sql: """
        CREATE INDEX idx_awareness_event_mode_time
        ON awareness_event(mode, event_time)
        WHERE deleted_at IS NULL;
        """)
        try db.execute(sql: """
        CREATE INDEX idx_awareness_event_category_time
        ON awareness_event(category_id, event_time)
        WHERE deleted_at IS NULL;
        """)
        try db.execute(sql: """
        CREATE INDEX idx_awareness_event_context_time
        ON awareness_event(context_id, event_time)
        WHERE deleted_at IS NULL;
        """)
        try db.execute(sql: """
        CREATE INDEX idx_awareness_event_session
        ON awareness_event(session_id)
        WHERE deleted_at IS NULL;
        """)
    }

    private static func createJournalTable(_ db: Database) throws {
        try db.execute(sql: """
        CREATE TABLE daily_journal (
            id TEXT PRIMARY KEY,
            journal_date TEXT NOT NULL,
            timezone_id TEXT NOT NULL,
            content TEXT NOT NULL DEFAULT '',
            self_rating INTEGER,
            created_at INTEGER NOT NULL,
            updated_at INTEGER NOT NULL,
            deleted_at INTEGER,
            CHECK (self_rating IS NULL OR self_rating BETWEEN 1 AND 5)
        );
        """)
        // 一个本地日期默认对应一篇日记
        try db.execute(sql: """
        CREATE UNIQUE INDEX idx_daily_journal_date
        ON daily_journal(journal_date)
        WHERE deleted_at IS NULL;
        """)
        try db.execute(sql: "CREATE INDEX idx_daily_journal_updated ON daily_journal(updated_at);")
    }

    private static func createPracticeTables(_ db: Database) throws {
        try db.execute(sql: """
        CREATE TABLE practice_plan (
            id TEXT PRIMARY KEY,
            name TEXT NOT NULL,
            description TEXT,
            plan_type INTEGER NOT NULL,
            target_value INTEGER NOT NULL DEFAULT 1,
            target_unit INTEGER NOT NULL DEFAULT 1,
            repeat_rule TEXT NOT NULL,
            start_date TEXT NOT NULL,
            end_date TEXT,
            is_enabled INTEGER NOT NULL DEFAULT 1,
            created_at INTEGER NOT NULL,
            updated_at INTEGER NOT NULL,
            deleted_at INTEGER,
            CHECK (plan_type BETWEEN 1 AND 5),
            CHECK (target_value > 0),
            CHECK (target_unit BETWEEN 1 AND 4),
            CHECK (is_enabled IN (0, 1))
        );
        """)
        try db.execute(sql: """
        CREATE TABLE practice_completion (
            id TEXT PRIMARY KEY,
            plan_id TEXT NOT NULL,
            completion_date TEXT NOT NULL,
            actual_value INTEGER NOT NULL DEFAULT 0,
            is_completed INTEGER NOT NULL DEFAULT 0,
            note TEXT,
            created_at INTEGER NOT NULL,
            updated_at INTEGER NOT NULL,
            FOREIGN KEY (plan_id)
                REFERENCES practice_plan(id)
                ON DELETE RESTRICT,
            CHECK (actual_value >= 0),
            CHECK (is_completed IN (0, 1))
        );
        """)
        try db.execute(sql: """
        CREATE INDEX idx_practice_completion_plan_date
        ON practice_completion(plan_id, completion_date);
        """)
    }

    private static func createQuoteTables(_ db: Database) throws {
        try db.execute(sql: """
        CREATE TABLE quote (
            id TEXT PRIMARY KEY,
            content TEXT NOT NULL,
            author TEXT,
            source TEXT,
            explanation TEXT,
            category TEXT,
            sort_order INTEGER NOT NULL DEFAULT 0,
            created_at INTEGER NOT NULL
        );
        """)
        try db.execute(sql: """
        CREATE TABLE quote_favorite (
            id TEXT PRIMARY KEY,
            quote_id TEXT NOT NULL,
            created_at INTEGER NOT NULL,
            FOREIGN KEY (quote_id)
                REFERENCES quote(id)
                ON DELETE RESTRICT
        );
        """)
        try db.execute(sql: "CREATE UNIQUE INDEX idx_quote_favorite_unique ON quote_favorite(quote_id);")
    }

    private static func createReminderTable(_ db: Database) throws {
        try db.execute(sql: """
        CREATE TABLE reminder_setting (
            id TEXT PRIMARY KEY,
            reminder_type INTEGER NOT NULL,
            title TEXT NOT NULL,
            hour INTEGER NOT NULL,
            minute INTEGER NOT NULL,
            weekdays TEXT,
            is_enabled INTEGER NOT NULL DEFAULT 1,
            created_at INTEGER NOT NULL,
            updated_at INTEGER NOT NULL,
            CHECK (reminder_type BETWEEN 1 AND 4),
            CHECK (hour BETWEEN 0 AND 23),
            CHECK (minute BETWEEN 0 AND 59),
            CHECK (is_enabled IN (0, 1))
        );
        """)
    }

    private static func createAppSettingsTable(_ db: Database) throws {
        // 注意:敏感凭证不能保存在此表,应使用 Keychain(开发文档 §3.15)
        try db.execute(sql: """
        CREATE TABLE app_settings (
            key TEXT PRIMARY KEY,
            value TEXT NOT NULL,
            updated_at INTEGER NOT NULL
        );
        """)
    }

    private static func createDailySummaryTable(_ db: Database) throws {
        // 派生数据缓存表:原始数据始终是真实数据源(开发文档 §3.16)
        try db.execute(sql: """
        CREATE TABLE daily_summary (
            id TEXT PRIMARY KEY,
            local_date TEXT NOT NULL,
            timezone_id TEXT NOT NULL,
            daily_count INTEGER NOT NULL DEFAULT 0,
            meditation_count INTEGER NOT NULL DEFAULT 0,
            daily_awareness_count INTEGER NOT NULL DEFAULT 0,
            meditation_duration INTEGER NOT NULL DEFAULT 0,
            meditation_sessions INTEGER NOT NULL DEFAULT 0,
            updated_at INTEGER NOT NULL,
            CHECK (daily_count >= 0),
            CHECK (meditation_count >= 0),
            CHECK (daily_awareness_count >= 0),
            CHECK (meditation_duration >= 0)
        );
        """)
        try db.execute(sql: """
        CREATE UNIQUE INDEX idx_daily_summary_date_timezone
        ON daily_summary(local_date, timezone_id);
        """)
    }

    // MARK: - 默认数据种子

    /// 初始化默认念头分类与觉察场景(开发文档 §3.7、§3.8)。
    /// ID 由 UUID 生成且一经写入即稳定;时间字段取真实 UTC 时间。
    /// internal:「清除所有数据」回到新装状态后由 BackupRepository 复用重建
    static func seedDefaultTaxonomy(_ db: Database) throws {
        for seed in DefaultThoughtCategories.seeds {
            let category = ThoughtCategory(
                name: seed.name,
                icon: seed.icon,
                sortOrder: seed.sortOrder,
                isDefault: true
            )
            try ThoughtCategoryRecord(category).insert(db)
        }
        for seed in DefaultAwarenessContexts.seeds {
            let context = AwarenessContext(
                name: seed.name,
                sortOrder: seed.sortOrder,
                isDefault: true
            )
            try AwarenessContextRecord(context).insert(db)
        }
    }
}
